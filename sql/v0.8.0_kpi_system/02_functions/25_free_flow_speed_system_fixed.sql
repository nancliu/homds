-- ============================================================================
-- v0.8.0 KPI系统 - 长期自由流速度计算系统（修复版）
-- ============================================================================
-- 文件: 25_free_flow_speed_system_fixed.sql
-- 功能:
-- 1) 修复批次自由流速度计算函数中的列引用歧义
-- 2) 修复批次更新函数中的列引用歧义
-- 3) 修复初始化函数中的列引用歧义
-- ============================================================================

-- 4. 批次自由流速度计算函数（修复版）
CREATE OR REPLACE FUNCTION public.user_calculate_batch_free_flow_speed(
    p_batch_id VARCHAR,
    p_threshold_factor NUMERIC DEFAULT 0.3,
    p_min_samples INTEGER DEFAULT 5
) RETURNS TABLE (
    gantry_id VARCHAR,
    pattern_type VARCHAR,
    hour INTEGER,
    free_flow_speed NUMERIC,
    speed_stddev NUMERIC,
    sample_count INTEGER,
    low_flow_threshold NUMERIC
) LANGUAGE plpgsql AS $$
DECLARE
    v_batch_exists BOOLEAN;
BEGIN
    -- 检查批次是否存在
    SELECT EXISTS(
        SELECT 1 FROM baseline.baseflow_pattern_gantry bg
        WHERE bg.batch_id = p_batch_id LIMIT 1
    ) INTO v_batch_exists;
    
    IF NOT v_batch_exists THEN
        RAISE EXCEPTION '批次 % 不存在', p_batch_id;
    END IF;
    
    -- 删除已存在的同批次数据
    DELETE FROM highway.historical_free_flow_speed hffs WHERE hffs.batch_id = p_batch_id;
    
    -- 计算并插入新的自由流速度数据
    INSERT INTO highway.historical_free_flow_speed (
        batch_id, gantry_id, pattern_type, hour,
        free_flow_speed, speed_stddev, sample_count, low_flow_threshold,
        created_at
    )
    WITH dwd_with_features AS (
        SELECT
            f.*,
            t.pattern_type,
            t.hour_of_day
        FROM dwd.dwd_flow_gantry_weekly f
        JOIN LATERAL public.user_extract_time_features(f.start_time) t ON TRUE
        JOIN baseline.baseflow_pattern_gantry b 
            ON f.start_gantryid = b.gantry_id 
            AND t.pattern_type = b.pattern_type 
            AND t.hour_of_day = b.hour
        WHERE b.batch_id = p_batch_id
            AND f.avg_speed IS NOT NULL
    ),
    flow_thresholds AS (
        SELECT
            d.start_gantryid,
            d.pattern_type,
            d.hour_of_day,
            PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY d.total) * p_threshold_factor as low_flow_threshold
        FROM dwd_with_features d
        GROUP BY d.start_gantryid, d.pattern_type, d.hour_of_day
    ),
    free_flow_data AS (
        SELECT
            d.start_gantryid AS gantry_id,
            d.pattern_type,
            d.hour_of_day AS hour,
            -- 自由流速度计算
            PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY d.avg_speed) 
                FILTER (WHERE d.total < ft.low_flow_threshold) AS free_flow_speed,
            -- 速度标准差
            STDDEV_POP(d.avg_speed) 
                FILTER (WHERE d.total < ft.low_flow_threshold) AS speed_stddev,
            -- 样本数量
            COUNT(*) FILTER (WHERE d.total < ft.low_flow_threshold) AS sample_count,
            -- 低流量阈值
            ft.low_flow_threshold
        FROM dwd_with_features d
        JOIN flow_thresholds ft 
            ON d.start_gantryid = ft.start_gantryid 
            AND d.pattern_type = ft.pattern_type 
            AND d.hour_of_day = ft.hour_of_day
        GROUP BY d.start_gantryid, d.pattern_type, d.hour_of_day, ft.low_flow_threshold
    )
    SELECT
        p_batch_id,
        ffd.gantry_id,
        ffd.pattern_type,
        ffd.hour,
        CASE WHEN ffd.sample_count >= p_min_samples THEN ffd.free_flow_speed ELSE NULL END,
        CASE WHEN ffd.sample_count >= p_min_samples THEN ffd.speed_stddev ELSE NULL END,
        ffd.sample_count,
        ffd.low_flow_threshold,
        NOW()
    FROM free_flow_data ffd;
    
    -- 返回计算结果
    RETURN QUERY
    SELECT
        hffs.gantry_id,
        hffs.pattern_type,
        hffs.hour,
        hffs.free_flow_speed,
        hffs.speed_stddev,
        hffs.sample_count,
        hffs.low_flow_threshold
    FROM highway.historical_free_flow_speed hffs
    WHERE hffs.batch_id = p_batch_id;
END;
$$;

COMMENT ON FUNCTION public.user_calculate_batch_free_flow_speed IS '计算指定批次的自由流速度并保存到历史表';

-- 5. 批次更新函数（修复版）
CREATE OR REPLACE FUNCTION public.user_update_free_flow_speed_for_batch(
    p_batch_id VARCHAR,
    p_threshold_factor NUMERIC DEFAULT 0.3,
    p_min_samples INTEGER DEFAULT 5,
    p_force_recalculate BOOLEAN DEFAULT FALSE
) RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE
    v_record_count INTEGER;
    v_batch_exists BOOLEAN;
    v_already_calculated BOOLEAN;
BEGIN
    -- 检查批次是否存在
    SELECT EXISTS(
        SELECT 1 FROM baseline.baseflow_pattern_gantry bg
        WHERE bg.batch_id = p_batch_id LIMIT 1
    ) INTO v_batch_exists;
    
    IF NOT v_batch_exists THEN
        RAISE EXCEPTION '批次 % 不存在于baseline表中', p_batch_id;
    END IF;
    
    -- 检查是否已计算
    SELECT EXISTS(
        SELECT 1 FROM highway.historical_free_flow_speed hffs
        WHERE hffs.batch_id = p_batch_id LIMIT 1
    ) INTO v_already_calculated;
    
    -- 如果已计算且不强制重新计算，则跳过
    IF v_already_calculated AND NOT p_force_recalculate THEN
        RAISE NOTICE '批次 % 已计算自由流速度，跳过计算（使用force_recalculate=true可强制重新计算）', p_batch_id;
        
        SELECT COUNT(*) INTO v_record_count 
        FROM highway.historical_free_flow_speed hffs
        WHERE hffs.batch_id = p_batch_id;
        
        RETURN v_record_count;
    END IF;
    
    -- 计算自由流速度
    PERFORM public.user_calculate_batch_free_flow_speed(
        p_batch_id,
        p_threshold_factor,
        p_min_samples
    );
    
    -- 获取记录数
    SELECT COUNT(*) INTO v_record_count 
    FROM highway.historical_free_flow_speed hffs
    WHERE hffs.batch_id = p_batch_id;
    
    RAISE NOTICE '批次 % 自由流速度计算完成，共 % 条记录', p_batch_id, v_record_count;
    
    RETURN v_record_count;
END;
$$;

COMMENT ON FUNCTION public.user_update_free_flow_speed_for_batch IS '更新指定批次的自由流速度，如已存在则跳过（除非强制重新计算）';

-- 6. 初始化函数（修复版）
CREATE OR REPLACE FUNCTION public.user_initialize_free_flow_speed(
    p_threshold_factor NUMERIC DEFAULT 0.3,
    p_min_samples INTEGER DEFAULT 5,
    p_batch_limit INTEGER DEFAULT NULL
) RETURNS TABLE (
    batch_id VARCHAR,
    records_count INTEGER
) LANGUAGE plpgsql AS $$
DECLARE
    v_batch RECORD;
    v_count INTEGER;
    v_total_count INTEGER := 0;
    v_processed_batches INTEGER := 0;
BEGIN
    -- 创建表（如果不存在）
    CREATE TABLE IF NOT EXISTS highway.historical_free_flow_speed (
        batch_id VARCHAR(20) NOT NULL,
        gantry_id VARCHAR(50) NOT NULL,
        pattern_type VARCHAR(50) NOT NULL,
        hour INTEGER NOT NULL CHECK (hour >= 0 AND hour <= 23),
        free_flow_speed NUMERIC(10,2),
        speed_stddev NUMERIC(10,2),
        sample_count INTEGER NOT NULL,
        low_flow_threshold NUMERIC(10,2),
        created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (batch_id, gantry_id, pattern_type, hour)
    );
    
    -- 创建索引（如果不存在）
    IF NOT EXISTS (
        SELECT 1 FROM pg_indexes 
        WHERE tablename = 'historical_free_flow_speed' 
        AND indexname = 'idx_hist_ffs_gantry_pattern_hour'
    ) THEN
        CREATE INDEX idx_hist_ffs_gantry_pattern_hour 
        ON highway.historical_free_flow_speed (gantry_id, pattern_type, hour);
    END IF;
    
    IF NOT EXISTS (
        SELECT 1 FROM pg_indexes 
        WHERE tablename = 'historical_free_flow_speed' 
        AND indexname = 'idx_hist_ffs_batch'
    ) THEN
        CREATE INDEX idx_hist_ffs_batch 
        ON highway.historical_free_flow_speed (batch_id);
    END IF;
    
    -- 处理所有批次（修复列引用歧义）
    FOR v_batch IN 
        SELECT DISTINCT b.batch_id 
        FROM baseline.baseflow_pattern_gantry b
        ORDER BY b.batch_id DESC
        LIMIT p_batch_limit
    LOOP
        BEGIN
            v_count := public.user_update_free_flow_speed_for_batch(
                v_batch.batch_id,
                p_threshold_factor,
                p_min_samples,
                FALSE -- 不强制重新计算
            );
            
            v_total_count := v_total_count + v_count;
            v_processed_batches := v_processed_batches + 1;
            
            RETURN QUERY SELECT v_batch.batch_id, v_count;
            
        EXCEPTION WHEN OTHERS THEN
            RAISE WARNING '处理批次 % 时出错: %', v_batch.batch_id, SQLERRM;
            RETURN QUERY SELECT v_batch.batch_id, -1;
        END;
    END LOOP;
    
    RAISE NOTICE '初始化完成，共处理 % 个批次，生成 % 条记录', v_processed_batches, v_total_count;
    
    RETURN;
END;
$$;

COMMENT ON FUNCTION public.user_initialize_free_flow_speed IS '初始化自由流速度历史表，处理所有现有批次';