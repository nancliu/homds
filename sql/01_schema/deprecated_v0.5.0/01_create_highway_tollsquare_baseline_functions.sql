-- =====================================================================
-- Highway Schema: Tollsquare Baseline Functions (Phase 2B)
-- =====================================================================
-- 用途：收费广场基准管理函数（导入、查询）
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- =====================================================================

-- =====================================================================
-- 1. 扩展初始化函数 - 新增收费广场导入
-- =====================================================================

-- 函数：initialize_baseline_from_source_v2
-- 作用：从 baseline 全量导入门架+收费广场数据到 highway schema
-- 输入：无
-- 输出：执行结果消息
CREATE OR REPLACE FUNCTION highway.initialize_baseline_from_source_v2()
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_gantry_inserted_count INT;
    v_tollsquare_entry_inserted_count INT := 0;
    v_tollsquare_exit_inserted_count INT := 0;
    v_baseline_start_time TIMESTAMP;
    v_baseline_end_time TIMESTAMP;
    v_error_msg TEXT;
    v_result_msg TEXT;
BEGIN
    -- 开始处理
    RAISE NOTICE 'Starting baseline initialization (v2 - with tollsquare data)...';

    -- Step 1: 获取 baseline 最新批次
    SELECT batch_id, start_time, end_time
    INTO v_batch_id, v_baseline_start_time, v_baseline_end_time
    FROM baseline.baseflow_batch_stat
    WHERE is_latest = true AND data_type = 'gantry'
    LIMIT 1;

    IF v_batch_id IS NULL THEN
        RETURN 'ERROR: No latest batch found in baseline.baseflow_batch_stat';
    END IF;

    RAISE NOTICE 'Found latest batch: %, period: % to %',
        v_batch_id, v_baseline_start_time, v_baseline_end_time;

    -- Step 2: 插入批次元数据（先创建记录）
    INSERT INTO highway.baseline_metadata (
        baseline_batch_id,
        baseline_start_time,
        baseline_end_time,
        highway_process_time,
        highway_process_status,
        created_at
    ) VALUES (
        v_batch_id,
        v_baseline_start_time,
        v_baseline_end_time,
        CURRENT_TIMESTAMP,
        'processing',
        CURRENT_TIMESTAMP
    ) ON CONFLICT (baseline_batch_id) DO UPDATE SET
        highway_process_time = CURRENT_TIMESTAMP,
        highway_process_status = 'processing',
        updated_at = CURRENT_TIMESTAMP;

    -- ========================================
    -- Step 3: 导入门架层基准
    -- ========================================
    RAISE NOTICE 'Importing gantry baseline data...';

    BEGIN
        INSERT INTO highway.baseline_gantry_hourly (
            gantry_id, pattern_type, hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            sample_count, baseline_batch_id
        )
        SELECT
            gantry_id, pattern_type, hour,
            mean, median, p75, p85,
            ROUND(p85 * 1.1, 2) AS p95_flow,
            stddev,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            data_points_count, batch_id
        FROM baseline.baseflow_pattern_gantry
        WHERE batch_id = v_batch_id
        ON CONFLICT (gantry_id, pattern_type, hour) DO UPDATE SET
            mean_flow = EXCLUDED.mean_flow,
            median_flow = EXCLUDED.median_flow,
            p75_flow = EXCLUDED.p75_flow,
            p85_flow = EXCLUDED.p85_flow,
            p95_flow = EXCLUDED.p95_flow,
            stddev_flow = EXCLUDED.stddev_flow,
            passenger_small = EXCLUDED.passenger_small,
            passenger_large = EXCLUDED.passenger_large,
            truck_small = EXCLUDED.truck_small,
            truck_large = EXCLUDED.truck_large,
            special_small = EXCLUDED.special_small,
            special_large = EXCLUDED.special_large,
            truck_ratio = EXCLUDED.truck_ratio,
            sample_count = EXCLUDED.sample_count,
            baseline_batch_id = EXCLUDED.baseline_batch_id,
            updated_at = CURRENT_TIMESTAMP;

        GET DIAGNOSTICS v_gantry_inserted_count = ROW_COUNT;
        RAISE NOTICE 'Gantry baseline imported: % records', v_gantry_inserted_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error importing gantry baseline: %', v_error_msg;

        UPDATE highway.baseline_metadata
        SET highway_process_status = 'failed',
            quality_issues = 'Gantry import failed: ' || v_error_msg,
            updated_at = CURRENT_TIMESTAMP
        WHERE baseline_batch_id = v_batch_id;

        RETURN 'ERROR: Gantry import failed - ' || v_error_msg;
    END;

    -- ========================================
    -- Step 4: 导入收费广场入口基准 (Phase 2B)
    -- ========================================
    RAISE NOTICE 'Importing tollsquare entry baseline data...';

    BEGIN
        INSERT INTO highway.baseline_tollsquare_entry_hourly (
            square_code, pattern_type, hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            sample_count, baseline_batch_id
        )
        SELECT
            square_code, pattern_type, hour,
            mean, median, p75, p85,
            ROUND(p85 * 1.1, 2) AS p95_flow,
            stddev,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            data_points_count, batch_id
        FROM baseline.baseflow_pattern_tollsquare_on
        WHERE batch_id = v_batch_id
        ON CONFLICT (square_code, pattern_type, hour) DO UPDATE SET
            mean_flow = EXCLUDED.mean_flow,
            median_flow = EXCLUDED.median_flow,
            p75_flow = EXCLUDED.p75_flow,
            p85_flow = EXCLUDED.p85_flow,
            p95_flow = EXCLUDED.p95_flow,
            stddev_flow = EXCLUDED.stddev_flow,
            passenger_small = EXCLUDED.passenger_small,
            passenger_large = EXCLUDED.passenger_large,
            truck_small = EXCLUDED.truck_small,
            truck_large = EXCLUDED.truck_large,
            special_small = EXCLUDED.special_small,
            special_large = EXCLUDED.special_large,
            truck_ratio = EXCLUDED.truck_ratio,
            sample_count = EXCLUDED.sample_count,
            baseline_batch_id = EXCLUDED.baseline_batch_id,
            updated_at = CURRENT_TIMESTAMP;

        GET DIAGNOSTICS v_tollsquare_entry_inserted_count = ROW_COUNT;
        RAISE NOTICE 'Tollsquare entry baseline imported: % records', v_tollsquare_entry_inserted_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error importing tollsquare entry baseline: %', v_error_msg;
        -- 不中断，继续处理出口数据
    END;

    -- ========================================
    -- Step 5: 导入收费广场出口基准 (Phase 2B)
    -- ========================================
    RAISE NOTICE 'Importing tollsquare exit baseline data...';

    BEGIN
        INSERT INTO highway.baseline_tollsquare_exit_hourly (
            square_code, pattern_type, hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            sample_count, baseline_batch_id
        )
        SELECT
            square_code, pattern_type, hour,
            mean, median, p75, p85,
            ROUND(p85 * 1.1, 2) AS p95_flow,
            stddev,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            data_points_count, batch_id
        FROM baseline.baseflow_pattern_tollsquare_off
        WHERE batch_id = v_batch_id
        ON CONFLICT (square_code, pattern_type, hour) DO UPDATE SET
            mean_flow = EXCLUDED.mean_flow,
            median_flow = EXCLUDED.median_flow,
            p75_flow = EXCLUDED.p75_flow,
            p85_flow = EXCLUDED.p85_flow,
            p95_flow = EXCLUDED.p95_flow,
            stddev_flow = EXCLUDED.stddev_flow,
            passenger_small = EXCLUDED.passenger_small,
            passenger_large = EXCLUDED.passenger_large,
            truck_small = EXCLUDED.truck_small,
            truck_large = EXCLUDED.truck_large,
            special_small = EXCLUDED.special_small,
            special_large = EXCLUDED.special_large,
            truck_ratio = EXCLUDED.truck_ratio,
            sample_count = EXCLUDED.sample_count,
            baseline_batch_id = EXCLUDED.baseline_batch_id,
            updated_at = CURRENT_TIMESTAMP;

        GET DIAGNOSTICS v_tollsquare_exit_inserted_count = ROW_COUNT;
        RAISE NOTICE 'Tollsquare exit baseline imported: % records', v_tollsquare_exit_inserted_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error importing tollsquare exit baseline: %', v_error_msg;
        -- 不中断，继续处理
    END;

    -- ========================================
    -- Step 6: 更新批次元数据（完成状态）
    -- ========================================
    UPDATE highway.baseline_metadata
    SET highway_process_time = CURRENT_TIMESTAMP,
        highway_process_status = 'completed',
        gantry_records = v_gantry_inserted_count,
        tollsquare_entry_records = v_tollsquare_entry_inserted_count,
        tollsquare_exit_records = v_tollsquare_exit_inserted_count,
        -- TODO: facility_records 和 network_records 在 Phase 2A 实现
        facility_records = 0,
        network_records = 0,
        missing_holiday_free_count = (
            -- 统计缺失 holiday_free 模式的记录数
            SELECT COUNT(DISTINCT gantry_id) * 24
            FROM highway.baseline_gantry_hourly
            WHERE baseline_batch_id = v_batch_id
              AND gantry_id NOT IN (
                  SELECT gantry_id
                  FROM highway.baseline_gantry_hourly
                  WHERE baseline_batch_id = v_batch_id
                    AND pattern_type = 'holiday_free'
              )
        ),
        data_quality_score = CASE
            WHEN v_gantry_inserted_count >= 3888 THEN 95.0
            WHEN v_gantry_inserted_count >= 3000 THEN 80.0
            ELSE 60.0
        END,
        notes = FORMAT('Phase 2B: Gantry + Tollsquare baseline. Facility/network aggregation pending. Entry: %s, Exit: %s',
                       v_tollsquare_entry_inserted_count, v_tollsquare_exit_inserted_count),
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    -- 构建结果消息
    v_result_msg := FORMAT(
        E'SUCCESS: Initialized baseline from batch %s (%s to %s)\n' ||
        '  - Gantry records: %s\n' ||
        '  - Tollsquare entry records: %s\n' ||
        '  - Tollsquare exit records: %s\n' ||
        '  - Missing holiday_free: %s\n' ||
        '  - Quality score: %s',
        v_batch_id,
        v_baseline_start_time::DATE,
        v_baseline_end_time::DATE,
        v_gantry_inserted_count,
        v_tollsquare_entry_inserted_count,
        v_tollsquare_exit_inserted_count,
        (SELECT missing_holiday_free_count FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id),
        (SELECT data_quality_score FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id)
    );

    RETURN v_result_msg;

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in initialize_baseline_from_source_v2: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.initialize_baseline_from_source_v2() IS
'从 baseline 全量导入门架+收费广场基准数据到 highway schema（Phase 2B）';

-- =====================================================================
-- 2. 收费广场基准查询函数
-- =====================================================================

-- 函数：get_tollsquare_baseline
-- 作用：查询特定收费广场/方向/模式/小时的基准数据
-- 输入：收费广场编码, 方向(entry/exit), 模式类型, 小时
-- 输出：基准数据记录
CREATE OR REPLACE FUNCTION highway.get_tollsquare_baseline(
    p_square_code VARCHAR,
    p_direction VARCHAR,      -- 'entry' 或 'exit'
    p_pattern_type VARCHAR,
    p_hour INT
)
RETURNS TABLE (
    mean_flow NUMERIC,
    median_flow NUMERIC,
    p85_flow NUMERIC,
    p95_flow NUMERIC,
    stddev_flow NUMERIC,
    truck_ratio NUMERIC,
    sample_count INT,
    baseline_batch_id VARCHAR
) AS $$
BEGIN
    IF p_direction = 'entry' THEN
        RETURN QUERY
        SELECT
            h.mean_flow,
            h.median_flow,
            h.p85_flow,
            h.p95_flow,
            h.stddev_flow,
            h.truck_ratio,
            h.sample_count,
            h.baseline_batch_id
        FROM highway.baseline_tollsquare_entry_hourly h
        WHERE h.square_code = p_square_code
          AND h.pattern_type = p_pattern_type
          AND h.hour = p_hour;
    ELSIF p_direction = 'exit' THEN
        RETURN QUERY
        SELECT
            h.mean_flow,
            h.median_flow,
            h.p85_flow,
            h.p95_flow,
            h.stddev_flow,
            h.truck_ratio,
            h.sample_count,
            h.baseline_batch_id
        FROM highway.baseline_tollsquare_exit_hourly h
        WHERE h.square_code = p_square_code
          AND h.pattern_type = p_pattern_type
          AND h.hour = p_hour;
    ELSE
        RAISE EXCEPTION 'Invalid direction: %. Must be "entry" or "exit".', p_direction;
    END IF;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION highway.get_tollsquare_baseline(VARCHAR, VARCHAR, VARCHAR, INT) IS
'查询特定收费广场/方向/模式/小时的基准数据';

-- =====================================================================
-- 测试查询示例
-- =====================================================================

-- 示例 1: 执行初始化（v2版本，含收费广场）
-- SELECT highway.initialize_baseline_from_source_v2();

-- 示例 2: 查看批次汇总（含收费广场统计）
-- SELECT * FROM highway.v_baseline_summary;

-- 示例 3: 查询收费广场入口基准
-- SELECT * FROM highway.get_tollsquare_baseline('G00055100200104010', 'entry', 'workday', 8);

-- 示例 4: 查询收费广场出口基准
-- SELECT * FROM highway.get_tollsquare_baseline('G00055100200104010', 'exit', 'workday', 8);

-- 示例 5: 统计收费广场基准覆盖度
-- SELECT
--     pattern_type,
--     COUNT(DISTINCT square_code) AS unique_squares,
--     COUNT(*) AS total_records
-- FROM highway.baseline_tollsquare_entry_hourly
-- GROUP BY pattern_type;

-- =====================================================================
-- 完成
-- =====================================================================
DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Highway 收费广场基准函数创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建函数：';
    RAISE NOTICE '  - highway.initialize_baseline_from_source_v2()';
    RAISE NOTICE '  - highway.get_tollsquare_baseline(square_code, direction, pattern, hour)';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  1. 执行初始化函数导入收费广场数据';
    RAISE NOTICE '  2. 执行: SELECT highway.initialize_baseline_from_source_v2();';
    RAISE NOTICE '========================================';
END $$;
