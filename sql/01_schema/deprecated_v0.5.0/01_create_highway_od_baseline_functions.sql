-- =====================================================================
-- Highway Schema: OD Baseline Functions (Phase 2C)
-- =====================================================================
-- 用途：Top-500 热点OD基准管理函数（导入、查询）
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- =====================================================================

-- =====================================================================
-- 1. OD基准导入函数 - Top-500热点OD
-- =====================================================================

-- 函数：import_od_top500_baseline
-- 作用：从 baseline.baseflow_pattern_od 导入Top-500热点OD基准
-- 输入：batch_id（可选，默认使用最新批次）
-- 输出：执行结果消息
CREATE OR REPLACE FUNCTION highway.import_od_top500_baseline(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_od_inserted_count INT := 0;
    v_unique_od_pairs INT := 0;
    v_error_msg TEXT;
BEGIN
    -- 开始处理
    RAISE NOTICE 'Starting Top-500 OD baseline import...';

    -- Step 1: 获取批次ID（如果未提供，使用最新批次）
    IF p_batch_id IS NULL THEN
        SELECT batch_id INTO v_batch_id
        FROM baseline.baseflow_batch_stat
        WHERE is_latest = true AND data_type = 'gantry'
        LIMIT 1;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    IF v_batch_id IS NULL THEN
        RETURN 'ERROR: No valid batch found';
    END IF;

    RAISE NOTICE 'Using batch: %', v_batch_id;

    -- Step 2: 导入Top-500 OD基准
    -- 策略：按平均流量排序，选择Top-500 OD对
    RAISE NOTICE 'Importing Top-500 OD baseline data...';

    BEGIN
        WITH od_avg_flow AS (
            -- 计算每个OD对的平均流量
            SELECT
                origin_id,
                destination_id,
                od_type_combination,
                origin_type,
                destination_type,
                AVG(mean) as avg_flow
            FROM baseline.baseflow_pattern_od
            WHERE batch_id = v_batch_id
            GROUP BY origin_id, destination_id, od_type_combination,
                     origin_type, destination_type
        ),
        top500_od AS (
            -- 选择Top-500高流量OD对
            SELECT
                origin_id,
                destination_id,
                od_type_combination,
                origin_type,
                destination_type,
                avg_flow,
                ROW_NUMBER() OVER (ORDER BY avg_flow DESC) as od_rank
            FROM od_avg_flow
            ORDER BY avg_flow DESC
            LIMIT 500
        )
        -- 导入Top-500 OD的所有时间片数据
        INSERT INTO highway.baseline_od_top500_hourly (
            origin_id, destination_id, od_type_combination, pattern_type, hour,
            origin_type, destination_type,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            avg_travel_time,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            od_rank, avg_flow_rank,
            sample_count, baseline_batch_id
        )
        SELECT
            od.origin_id,
            od.destination_id,
            od.od_type_combination,
            od.pattern_type,
            od.hour,
            od.origin_type,
            od.destination_type,
            od.mean,
            od.median,
            od.p75,
            od.p85,
            ROUND(od.p85 * 1.1, 2) AS p95_flow,
            od.stddev,
            od.avg_travel_time,
            od.passenger_small,
            od.passenger_large,
            od.truck_small,
            od.truck_large,
            od.special_small,
            od.special_large,
            od.truck_ratio,
            t.od_rank,
            t.avg_flow,
            od.data_points_count,
            od.batch_id
        FROM baseline.baseflow_pattern_od od
        INNER JOIN top500_od t
            ON od.origin_id = t.origin_id
           AND od.destination_id = t.destination_id
           AND od.od_type_combination = t.od_type_combination
        WHERE od.batch_id = v_batch_id
        ON CONFLICT (origin_id, destination_id, pattern_type, hour) DO UPDATE SET
            mean_flow = EXCLUDED.mean_flow,
            median_flow = EXCLUDED.median_flow,
            p75_flow = EXCLUDED.p75_flow,
            p85_flow = EXCLUDED.p85_flow,
            p95_flow = EXCLUDED.p95_flow,
            stddev_flow = EXCLUDED.stddev_flow,
            avg_travel_time = EXCLUDED.avg_travel_time,
            passenger_small = EXCLUDED.passenger_small,
            passenger_large = EXCLUDED.passenger_large,
            truck_small = EXCLUDED.truck_small,
            truck_large = EXCLUDED.truck_large,
            special_small = EXCLUDED.special_small,
            special_large = EXCLUDED.special_large,
            truck_ratio = EXCLUDED.truck_ratio,
            od_rank = EXCLUDED.od_rank,
            avg_flow_rank = EXCLUDED.avg_flow_rank,
            sample_count = EXCLUDED.sample_count,
            baseline_batch_id = EXCLUDED.baseline_batch_id,
            updated_at = CURRENT_TIMESTAMP;

        GET DIAGNOSTICS v_od_inserted_count = ROW_COUNT;
        RAISE NOTICE 'Top-500 OD baseline imported: % records', v_od_inserted_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error importing OD baseline: %', v_error_msg;
        RETURN 'ERROR: OD import failed - ' || v_error_msg;
    END;

    -- Step 3: 统计唯一OD对数量
    SELECT COUNT(DISTINCT (origin_id, destination_id))
    INTO v_unique_od_pairs
    FROM highway.baseline_od_top500_hourly
    WHERE baseline_batch_id = v_batch_id;

    RAISE NOTICE 'Unique OD pairs: %', v_unique_od_pairs;

    -- Step 4: 更新 baseline_metadata
    UPDATE highway.baseline_metadata
    SET od_top500_records = v_od_inserted_count,
        od_unique_pairs = v_unique_od_pairs,
        notes = COALESCE(notes, '') || FORMAT(' OD Top-500: %s pairs, %s records.', v_unique_od_pairs, v_od_inserted_count),
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    -- 返回成功消息
    RETURN FORMAT(
        'SUCCESS: Imported Top-500 OD baseline from batch %s. Records: %s, Unique OD pairs: %s',
        v_batch_id,
        v_od_inserted_count,
        v_unique_od_pairs
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in import_od_top500_baseline: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.import_od_top500_baseline(VARCHAR) IS
'从 baseline.baseflow_pattern_od 导入Top-500热点OD基准（按平均流量排序）';

-- =====================================================================
-- 2. OD基准查询函数
-- =====================================================================

-- 函数：get_od_baseline
-- 作用：查询特定OD对/模式/小时的基准数据
-- 输入：起点ID, 终点ID, 模式类型, 小时
-- 输出：基准数据记录
CREATE OR REPLACE FUNCTION highway.get_od_baseline(
    p_origin_id VARCHAR,
    p_destination_id VARCHAR,
    p_pattern_type VARCHAR,
    p_hour INT
)
RETURNS TABLE (
    mean_flow NUMERIC,
    median_flow NUMERIC,
    p85_flow NUMERIC,
    p95_flow NUMERIC,
    stddev_flow NUMERIC,
    avg_travel_time NUMERIC,
    truck_ratio NUMERIC,
    od_rank INT,
    sample_count INT,
    baseline_batch_id VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        h.mean_flow,
        h.median_flow,
        h.p85_flow,
        h.p95_flow,
        h.stddev_flow,
        h.avg_travel_time,
        h.truck_ratio,
        h.od_rank,
        h.sample_count,
        h.baseline_batch_id
    FROM highway.baseline_od_top500_hourly h
    WHERE h.origin_id = p_origin_id
      AND h.destination_id = p_destination_id
      AND h.pattern_type = p_pattern_type
      AND h.hour = p_hour;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION highway.get_od_baseline(VARCHAR, VARCHAR, VARCHAR, INT) IS
'查询特定OD对/模式/小时的基准数据';

-- =====================================================================
-- 3. 热点OD查询函数
-- =====================================================================

-- 函数：get_top_od_pairs
-- 作用：获取Top-N热点OD对（按排名）
-- 输入：Top-N数量, 模式类型（可选）
-- 输出：OD对列表
CREATE OR REPLACE FUNCTION highway.get_top_od_pairs(
    p_limit INT DEFAULT 10,
    p_pattern_type VARCHAR DEFAULT NULL
)
RETURNS TABLE (
    od_rank INT,
    origin_id VARCHAR,
    destination_id VARCHAR,
    od_type_combination VARCHAR,
    avg_flow NUMERIC,
    avg_travel_time NUMERIC,
    pattern_type VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT ON (h.od_rank, h.origin_id, h.destination_id)
        h.od_rank,
        h.origin_id,
        h.destination_id,
        h.od_type_combination,
        h.avg_flow_rank,
        h.avg_travel_time,
        h.pattern_type
    FROM highway.baseline_od_top500_hourly h
    WHERE p_pattern_type IS NULL OR h.pattern_type = p_pattern_type
    ORDER BY h.od_rank, h.origin_id, h.destination_id, h.pattern_type
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION highway.get_top_od_pairs(INT, VARCHAR) IS
'获取Top-N热点OD对（按流量排名）';

-- =====================================================================
-- 测试查询示例
-- =====================================================================

-- 示例 1: 执行OD导入
-- SELECT highway.import_od_top500_baseline();

-- 示例 2: 查看OD汇总
-- SELECT * FROM highway.v_od_top500_summary;

-- 示例 3: 查询特定OD基准
-- SELECT * FROM highway.get_od_baseline('G000551044001020010', 'G000551044000220010', 'workday', 8);

-- 示例 4: 获取Top-10热点OD（工作日）
-- SELECT * FROM highway.get_top_od_pairs(10, 'workday');

-- 示例 5: 查看批次汇总（含OD统计）
-- SELECT * FROM highway.v_baseline_summary;

-- =====================================================================
-- 完成
-- =====================================================================
DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Highway OD基准函数创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建函数：';
    RAISE NOTICE '  - highway.import_od_top500_baseline(batch_id)';
    RAISE NOTICE '  - highway.get_od_baseline(origin, dest, pattern, hour)';
    RAISE NOTICE '  - highway.get_top_od_pairs(limit, pattern)';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  1. 执行OD导入函数';
    RAISE NOTICE '  2. 执行: SELECT highway.import_od_top500_baseline();';
    RAISE NOTICE '========================================';
END $$;
