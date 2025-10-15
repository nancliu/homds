-- ============================================================================
-- v0.8.0 KPI系统 - 长期自由流速度计算系统
-- ============================================================================
-- 文件: 25_free_flow_speed_system.sql
-- 功能:
-- 1) 创建历史批次自由流速度表
-- 2) 创建当前最优自由流速度视图
-- 3) 创建时段聚合视图
-- 4) 提供批次自由流速度计算函数
-- 5) 提供批次更新函数
-- 6) 提供初始化函数
-- 7) 提供获取自由流速度函数
-- ============================================================================

-- 1. 创建历史批次自由流速度表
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

-- 索引
CREATE INDEX IF NOT EXISTS idx_hist_ffs_gantry_pattern_hour 
ON highway.historical_free_flow_speed (gantry_id, pattern_type, hour);

CREATE INDEX IF NOT EXISTS idx_hist_ffs_batch 
ON highway.historical_free_flow_speed (batch_id);

COMMENT ON TABLE highway.historical_free_flow_speed IS '历史批次自由流速度表，保存每个批次的计算结果';

-- 2. 创建当前最优自由流速度视图
CREATE OR REPLACE VIEW highway.v_current_free_flow_speed AS
WITH ranked_speeds AS (
    SELECT 
        gantry_id,
        pattern_type,
        hour,
        CASE 
            WHEN hour BETWEEN 0 AND 5 OR hour BETWEEN 22 AND 23 THEN 'night'
            ELSE 'day'
        END AS time_period,
        free_flow_speed,
        speed_stddev,
        sample_count,
        batch_id,
        ROW_NUMBER() OVER (
            PARTITION BY gantry_id, pattern_type, hour 
            ORDER BY batch_id DESC
        ) AS rn
    FROM highway.historical_free_flow_speed
    WHERE free_flow_speed IS NOT NULL
),
recent_batches AS (
    SELECT DISTINCT batch_id
    FROM highway.historical_free_flow_speed
    ORDER BY batch_id DESC
    LIMIT 5
),
weighted_avg AS (
    SELECT 
        h.gantry_id,
        h.pattern_type,
        h.hour,
        CASE 
            WHEN h.hour BETWEEN 0 AND 5 OR h.hour BETWEEN 22 AND 23 THEN 'night'
            ELSE 'day'
        END AS time_period,
        SUM(h.free_flow_speed * h.sample_count) / NULLIF(SUM(h.sample_count), 0) AS weighted_free_flow_speed,
        SQRT(SUM(POWER(h.speed_stddev, 2) * h.sample_count) / NULLIF(SUM(h.sample_count), 0)) AS combined_stddev,
        SUM(h.sample_count) AS total_samples,
        COUNT(DISTINCT h.batch_id) AS batch_count,
        MAX(h.batch_id) AS latest_batch
    FROM highway.historical_free_flow_speed h
    JOIN recent_batches rb ON h.batch_id = rb.batch_id
    WHERE h.free_flow_speed IS NOT NULL
    GROUP BY h.gantry_id, h.pattern_type, h.hour
)
SELECT 
    w.gantry_id,
    w.pattern_type,
    w.hour,
    w.time_period,
    w.weighted_free_flow_speed AS free_flow_speed,
    w.combined_stddev AS speed_stddev,
    w.total_samples AS sample_count,
    w.batch_count,
    CASE
        WHEN w.total_samples >= 30 AND w.batch_count >= 3 THEN 'high'
        WHEN w.total_samples >= 10 AND w.batch_count >= 2 THEN 'medium'
        ELSE 'low'
    END AS confidence_level,
    w.latest_batch,
    r.free_flow_speed AS latest_free_flow_speed,
    r.sample_count AS latest_sample_count
FROM weighted_avg w
LEFT JOIN ranked_speeds r ON 
    w.gantry_id = r.gantry_id AND 
    w.pattern_type = r.pattern_type AND 
    w.hour = r.hour AND 
    r.rn = 1;

COMMENT ON VIEW highway.v_current_free_flow_speed IS '当前最优自由流速度视图，基于最近5个批次的加权平均';

-- 3. 创建时段聚合视图
CREATE OR REPLACE VIEW highway.v_period_free_flow_speed AS
WITH period_data AS (
    SELECT 
        gantry_id,
        pattern_type,
        time_period,
        SUM(sample_count) AS total_samples,
        SUM(free_flow_speed * sample_count) / NULLIF(SUM(sample_count), 0) AS period_free_flow_speed,
        COUNT(*) AS hour_count,
        MIN(confidence_level) AS min_confidence,
        MAX(confidence_level) AS max_confidence
    FROM highway.v_current_free_flow_speed
    GROUP BY gantry_id, pattern_type, time_period
)
SELECT 
    pd.gantry_id,
    pd.pattern_type,
    pd.time_period,
    pd.period_free_flow_speed AS free_flow_speed,
    pd.total_samples,
    pd.hour_count,
    CASE
        WHEN pd.min_confidence = 'high' THEN 'high'
        WHEN pd.min_confidence = 'low' THEN 'low'
        ELSE 'medium'
    END AS confidence_level
FROM period_data pd;

COMMENT ON VIEW highway.v_period_free_flow_speed IS '按时段(夜间/白天)聚合的自由流速度视图';

-- 4. 批次自由流速度计算函数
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
    v_start_ts TIMESTAMP;
    v_end_ts   TIMESTAMP;
BEGIN
    -- 检查批次是否存在
    SELECT EXISTS(
        SELECT 1 FROM baseline.baseflow_pattern_gantry 
        WHERE batch_id = p_batch_id LIMIT 1
    ) INTO v_batch_exists;
    
    IF NOT v_batch_exists THEN
        RAISE EXCEPTION '批次 % 不存在', p_batch_id;
    END IF;
    
    -- 解析批次ID获取自然周时间范围（YYYYMMDD_YYYYMMDD）
    v_start_ts := to_timestamp(split_part(p_batch_id, '_', 1), 'YYYYMMDD');
    v_end_ts   := to_timestamp(split_part(p_batch_id, '_', 2), 'YYYYMMDD') + time '23:59:59';
    
    -- 删除已存在的同批次数据
    DELETE FROM highway.historical_free_flow_speed WHERE batch_id = p_batch_id;
    
    -- 计算并插入新的自由流速度数据
    INSERT INTO highway.historical_free_flow_speed (
        batch_id, gantry_id, pattern_type, hour,
        free_flow_speed, speed_stddev, sample_count, low_flow_threshold,
        created_at
    )
    WITH dwd_with_features AS (
        SELECT
            f.start_gantryid,
            f.total,
            f.avg_speed,
            t.pattern_type,
            t.hour_of_day
        FROM dwd.dwd_flow_gantry_weekly f
        JOIN LATERAL public.user_extract_time_features(f.start_time) t ON TRUE
        JOIN baseline.baseflow_pattern_gantry b 
            ON f.start_gantryid = b.gantry_id 
            AND t.pattern_type = b.pattern_type 
            AND t.hour_of_day = b.hour
        WHERE b.batch_id = p_batch_id
          AND f.start_time >= v_start_ts
          AND f.start_time <= v_end_ts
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

-- 5. 批次更新函数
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
        SELECT 1 FROM baseline.baseflow_pattern_gantry 
        WHERE batch_id = p_batch_id LIMIT 1
    ) INTO v_batch_exists;
    
    IF NOT v_batch_exists THEN
        RAISE EXCEPTION '批次 % 不存在于baseline表中', p_batch_id;
    END IF;
    
    -- 检查是否已计算
    SELECT EXISTS(
        SELECT 1 FROM highway.historical_free_flow_speed 
        WHERE batch_id = p_batch_id LIMIT 1
    ) INTO v_already_calculated;
    
    -- 如果已计算且不强制重新计算，则跳过
    IF v_already_calculated AND NOT p_force_recalculate THEN
        RAISE NOTICE '批次 % 已计算自由流速度，跳过计算（使用force_recalculate=true可强制重新计算）', p_batch_id;
        
        SELECT COUNT(*) INTO v_record_count 
        FROM highway.historical_free_flow_speed
        WHERE batch_id = p_batch_id;
        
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
    FROM highway.historical_free_flow_speed
    WHERE batch_id = p_batch_id;
    
    RAISE NOTICE '批次 % 自由流速度计算完成，共 % 条记录', p_batch_id, v_record_count;
    
    RETURN v_record_count;
END;
$$;

COMMENT ON FUNCTION public.user_update_free_flow_speed_for_batch IS '更新指定批次的自由流速度，如已存在则跳过（除非强制重新计算）';

-- 6. 初始化函数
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
    
    -- 处理所有批次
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

-- 7. 获取自由流速度函数
CREATE OR REPLACE FUNCTION public.user_get_free_flow_speed(
    p_gantry_id VARCHAR,
    p_pattern_type VARCHAR,
    p_hour INTEGER,
    p_use_period_fallback BOOLEAN DEFAULT TRUE
) RETURNS NUMERIC LANGUAGE plpgsql AS $$
DECLARE
    v_free_flow_speed NUMERIC;
    v_period_speed NUMERIC;
    v_time_period VARCHAR;
BEGIN
    -- 尝试获取小时级自由流速度
    SELECT free_flow_speed INTO v_free_flow_speed
    FROM highway.v_current_free_flow_speed
    WHERE gantry_id = p_gantry_id
      AND pattern_type = p_pattern_type
      AND hour = p_hour;
    
    -- 如果没有小时级数据且启用了时段回退
    IF v_free_flow_speed IS NULL AND p_use_period_fallback THEN
        -- 确定时段
        IF p_hour BETWEEN 0 AND 5 OR p_hour BETWEEN 22 AND 23 THEN
            v_time_period := 'night';
        ELSE
            v_time_period := 'day';
        END IF;
        
        -- 获取时段级自由流速度
        SELECT free_flow_speed INTO v_period_speed
        FROM highway.v_period_free_flow_speed
        WHERE gantry_id = p_gantry_id
          AND pattern_type = p_pattern_type
          AND time_period = v_time_period;
          
        RETURN v_period_speed;
    END IF;
    
    RETURN v_free_flow_speed;
END;
$$;

COMMENT ON FUNCTION public.user_get_free_flow_speed IS '获取指定门架、模式和小时的自由流速度，可选使用时段级数据作为回退';

-- 8. 与批次生成流程集成的钩子函数
CREATE OR REPLACE FUNCTION public.user_update_free_flow_speed_after_batch(
    p_batch_id VARCHAR
) RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE
    v_record_count INTEGER;
BEGIN
    -- 更新自由流速度
    v_record_count := public.user_update_free_flow_speed_for_batch(
        p_batch_id,
        0.3,  -- 低流量阈值系数
        5,    -- 最小样本数
        FALSE -- 不强制重新计算
    );
    
    RETURN v_record_count;
END;
$$;

COMMENT ON FUNCTION public.user_update_free_flow_speed_after_batch IS '批次生成后的钩子函数，用于更新自由流速度';
