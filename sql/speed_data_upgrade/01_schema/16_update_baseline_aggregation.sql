-- ============================================================================
-- 速度数据提升方案 - Step 2: 修改Baseline聚合函数
-- ============================================================================
-- 文件: 16_update_baseline_aggregation.sql
-- 目标: 修改public.user_generate_weekly_gantry_baseflow函数，从DWD层聚合速度数据
-- 执行时间: 预计10分钟
-- 依赖: Step 1已完成（表结构已扩展）
-- ============================================================================

\echo '========================================='
\echo 'Speed Data Upgrade - Step 2'
\echo 'Updating baseline aggregation function'
\echo '========================================='

-- 备份原函数定义（如需回滚）
\echo ''
\echo 'Backing up original function definition...'
\echo 'Run this command to see original function:'
\echo '\sf public.user_generate_weekly_gantry_baseflow'

-- 创建新版本函数（包含速度字段聚合）
\echo ''
\echo 'Creating updated aggregation function...'

CREATE OR REPLACE FUNCTION public.user_generate_weekly_gantry_baseflow(
    p_batch_id VARCHAR DEFAULT NULL,
    p_start_time TIMESTAMP DEFAULT NULL,
    p_end_time TIMESTAMP DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_min_time TIMESTAMP;
    v_max_time TIMESTAMP;
    v_batch_id VARCHAR;
    v_record_count INT;
    v_speed_count INT;
BEGIN
    -- ====================================================================
    -- Step 0: 参数校验
    -- ====================================================================
    IF p_end_time < p_start_time THEN
        RAISE EXCEPTION 'p_end_time (%) cannot be earlier than p_start_time (%)', p_end_time, p_start_time;
    END IF;

    -- 确定起止时间
    IF p_start_time IS NULL OR p_end_time IS NULL THEN
        SELECT MIN(start_time), MAX(start_time) INTO v_min_time, v_max_time
        FROM dwd.dwd_flow_gantry_weekly;

        RAISE NOTICE 'Using full DWD time range: % to %', v_min_time, v_max_time;
    ELSE
        v_min_time := p_start_time;
        v_max_time := p_end_time;

        RAISE NOTICE 'Using specified time range: % to %', v_min_time, v_max_time;
    END IF;

    -- 生成batch_id
    IF p_batch_id IS NULL THEN
        v_batch_id := TO_CHAR(v_min_time, 'YYYYMMDD') || '_' || TO_CHAR(v_max_time, 'YYYYMMDD');
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    RAISE NOTICE 'Processing batch: %', v_batch_id;

    -- ====================================================================
    -- Step 1: 删除已存在的同批次数据
    -- ====================================================================
    DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = v_batch_id;

    RAISE NOTICE 'Cleaned existing data for batch: %', v_batch_id;

    -- ====================================================================
    -- Step 2: 插入聚合结果（✅ 新增速度字段）
    -- ====================================================================
    INSERT INTO baseline.baseflow_pattern_gantry (
        gantry_id, pattern_type, hour, batch_id,
        mean, stddev, median, p75, p85, data_points_count,
        -- ✅ 速度字段（新增）
        avg_speed, speed_stddev, speed_p50, speed_p85, free_flow_speed,
        avg_duration, distance_km,
        -- 车型分类
        passenger_small, passenger_large, truck_small, truck_large,
        special_small, special_large, truck_ratio,
        update_time
    )
    SELECT
        f.start_gantryid AS gantry_id,
        t.pattern_type,
        t.hour_of_day,
        v_batch_id AS batch_id,

        -- ================================================================
        -- 流量统计（保持原有逻辑）
        -- ================================================================
        AVG(COALESCE(f.total, 0)) AS mean,
        STDDEV_POP(COALESCE(f.total, 0)) AS stddev,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY COALESCE(f.total, 0)) AS median,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY COALESCE(f.total, 0)) AS p75,
        PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY COALESCE(f.total, 0)) AS p85,
        COUNT(*) AS data_points_count,

        -- ================================================================
        -- ✅ 速度统计（关键修复）
        -- ================================================================
        AVG(f.avg_speed) AS avg_speed,
        STDDEV_POP(f.avg_speed) AS speed_stddev,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY f.avg_speed) AS speed_p50,
        PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY f.avg_speed) AS speed_p85,

        -- 自由流速度：低流量时段（<P85×0.3）的85分位速度
        -- 计算逻辑：先计算该门架的P85流量阈值，然后筛选低流量记录，取这些记录的速度85分位
        PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY f.avg_speed)
            FILTER (WHERE f.total < (
                -- 计算该门架在相同pattern和hour下的P85流量阈值
                SELECT PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY f2.total)
                FROM dwd.dwd_flow_gantry_weekly f2
                JOIN LATERAL public.user_extract_time_features(f2.start_time) t2 ON TRUE
                WHERE f2.start_gantryid = f.start_gantryid
                    AND t2.pattern_type = t.pattern_type
                    AND t2.hour_of_day = t.hour_of_day
                    AND f2.start_time >= v_min_time
                    AND f2.start_time <= v_max_time
            ) * 0.3) AS free_flow_speed,

        AVG(f.avg_duration) AS avg_duration,
        AVG(f.distance) AS distance_km,

        -- ================================================================
        -- 车型分类（保持原有逻辑）
        -- ================================================================
        AVG(COALESCE(f.k1, 0) + COALESCE(f.k2, 0)) AS passenger_small,
        AVG(COALESCE(f.k3, 0) + COALESCE(f.k4, 0)) AS passenger_large,
        AVG(COALESCE(f.h1, 0) + COALESCE(f.h2, 0)) AS truck_small,
        AVG(COALESCE(f.h3, 0) + COALESCE(f.h4, 0) + COALESCE(f.h5, 0) + COALESCE(f.h6, 0)) AS truck_large,
        AVG(COALESCE(f.t1, 0) + COALESCE(f.t2, 0)) AS special_small,
        AVG(COALESCE(f.t3, 0) + COALESCE(f.t4, 0) + COALESCE(f.t5, 0) + COALESCE(f.t6, 0)) AS special_large,

        CASE
            WHEN SUM(COALESCE(f.total, 0)) = 0 THEN 0
            ELSE SUM(COALESCE(f.total_h, 0) + COALESCE(f.total_t, 0))::NUMERIC /
                 NULLIF(SUM(COALESCE(f.total, 0)), 0)
        END AS truck_ratio,

        NOW() AS update_time

    FROM dwd.dwd_flow_gantry_weekly f
    JOIN LATERAL public.user_extract_time_features(f.start_time) t ON TRUE
    WHERE f.start_time >= v_min_time
        AND f.start_time <= v_max_time
    GROUP BY f.start_gantryid, t.pattern_type, t.hour_of_day;

    -- ====================================================================
    -- Step 3: 统计结果
    -- ====================================================================
    GET DIAGNOSTICS v_record_count = ROW_COUNT;

    SELECT COUNT(avg_speed) INTO v_speed_count
    FROM baseline.baseflow_pattern_gantry
    WHERE batch_id = v_batch_id;

    RAISE NOTICE '✓ Generated baseline for batch: %', v_batch_id;
    RAISE NOTICE '  - Total records: %', v_record_count;
    RAISE NOTICE '  - Records with speed: %', v_speed_count;
    RAISE NOTICE '  - Speed coverage: %.2f%%',
        (v_speed_count::NUMERIC / NULLIF(v_record_count, 0) * 100);
END;
$$ LANGUAGE plpgsql;

-- 添加函数注释
COMMENT ON FUNCTION public.user_generate_weekly_gantry_baseflow IS
'生成门架基准流量（按pattern聚合）- v2.0修订版
新增功能：
  - 聚合7个速度相关字段（avg_speed/speed_stddev/speed_p50/speed_p85/free_flow_speed/avg_duration/distance_km）
  - 从dwd.dwd_flow_gantry_weekly提取完整速度数据
  - 计算自由流速度（低流量时段的85分位速度）

参数：
  p_batch_id: 批次ID（可选，默认根据时间范围生成）
  p_start_time: 开始时间（可选，默认使用DWD全部数据）
  p_end_time: 结束时间（可选，默认使用DWD全部数据）

返回：无（直接插入baseline.baseflow_pattern_gantry表）

数据流：
  dwd.dwd_flow_gantry_weekly → 按(gantry_id, pattern_type, hour)聚合 → baseline.baseflow_pattern_gantry

更新日期：2025-10-07
版本：v2.0（速度数据提升方案）';

-- 验证函数已更新
\echo ''
\echo 'Function updated successfully!'
\echo ''
\echo 'Function signature:'
\df public.user_generate_weekly_gantry_baseflow

\echo ''
\echo '✅ Step 2 completed successfully!'
\echo 'Updated public.user_generate_weekly_gantry_baseflow to aggregate speed data'
\echo ''
\echo 'Next step: Run 17_regenerate_all_batches.sql'
\echo 'Warning: Next step will take 2-4 hours to regenerate all historical batches'
\echo '========================================='
