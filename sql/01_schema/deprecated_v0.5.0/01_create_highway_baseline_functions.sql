-- =====================================================================
-- Highway Schema: Baseline Functions
-- =====================================================================
-- 用途：基准数据管理函数（模式识别、初始化、更新）
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. 模式类型识别函数（支持4种模式）
-- =====================================================================

-- 函数：get_pattern_type_v2
-- 作用：基于 dim.dim_holidays 表判断日期属于哪种流量模式
-- 输入：日期
-- 输出：模式类型（workday/weekend/holiday_free/holiday_nofree）
CREATE OR REPLACE FUNCTION highway.get_pattern_type_v2(p_date DATE)
RETURNS VARCHAR AS $$
DECLARE
    v_dow INT;
    v_holiday RECORD;
BEGIN
    -- 获取星期几（0=周日, 1=周一, ..., 6=周六）
    v_dow := EXTRACT(DOW FROM p_date);

    -- 查询 dim.dim_holidays 表
    SELECT * INTO v_holiday
    FROM dim.dim_holidays
    WHERE holiday_date = p_date;

    IF FOUND THEN
        -- 是节假日记录
        IF v_holiday.is_workday THEN
            -- 调休上班日（如春节前/后的周末上班）
            RETURN 'workday';
        ELSIF v_holiday.is_free THEN
            -- 节假日免费通行（如春节、国庆）
            RETURN 'holiday_free';
        ELSE
            -- 节假日不免费通行（如部分小长假）
            RETURN 'holiday_nofree';
        END IF;
    ELSE
        -- 非节假日，按星期判断
        IF v_dow IN (0, 6) THEN
            RETURN 'weekend';
        ELSE
            RETURN 'workday';
        END IF;
    END IF;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION highway.get_pattern_type_v2(DATE) IS
'识别日期的流量模式类型（4种）：workday, weekend, holiday_free, holiday_nofree';

-- =====================================================================
-- 2. 初始化函数：从 baseline 全量导入
-- =====================================================================

-- 函数：initialize_baseline_from_source
-- 作用：从 baseline.baseflow_pattern_gantry 全量导入数据到 highway schema
-- 输入：无
-- 输出：执行结果消息
CREATE OR REPLACE FUNCTION highway.initialize_baseline_from_source()
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_gantry_inserted_count INT;
    v_baseline_start_time TIMESTAMP;
    v_baseline_end_time TIMESTAMP;
    v_error_msg TEXT;
BEGIN
    -- 开始处理
    RAISE NOTICE 'Starting baseline initialization from source...';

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

    -- Step 3: 导入门架层基准（含3种模式）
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
            gantry_id,
            pattern_type,
            hour,
            mean,
            median,
            p75,
            p85,
            ROUND(p85 * 1.1, 2) AS p95_flow,  -- 估算 P95
            stddev,
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            data_points_count,
            batch_id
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

        -- 更新元数据为失败状态
        UPDATE highway.baseline_metadata
        SET highway_process_status = 'failed',
            quality_issues = 'Gantry import failed: ' || v_error_msg,
            updated_at = CURRENT_TIMESTAMP
        WHERE baseline_batch_id = v_batch_id;

        RETURN 'ERROR: Gantry import failed - ' || v_error_msg;
    END;

    -- Step 4: 更新批次元数据（完成状态）
    UPDATE highway.baseline_metadata
    SET highway_process_time = CURRENT_TIMESTAMP,
        highway_process_status = 'completed',
        gantry_records = v_gantry_inserted_count,
        -- TODO: facility_records 和 network_records 在 Phase 2 实现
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
            WHEN v_gantry_inserted_count >= 3888 THEN 95.0  -- 54门架 × 3模式 × 24小时
            WHEN v_gantry_inserted_count >= 3000 THEN 80.0
            ELSE 60.0
        END,
        notes = 'Phase 1: Gantry baseline only. Facility and network aggregation pending.',
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    -- 返回成功消息
    RETURN FORMAT(
        'SUCCESS: Initialized baseline from batch %s (%s to %s). Gantry records: %s. Missing holiday_free records: %s. Quality score: %s',
        v_batch_id,
        v_baseline_start_time::DATE,
        v_baseline_end_time::DATE,
        v_gantry_inserted_count,
        (SELECT missing_holiday_free_count FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id),
        (SELECT data_quality_score FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id)
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in initialize_baseline_from_source: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.initialize_baseline_from_source() IS
'从 baseline.baseflow_pattern_gantry 全量导入基准数据到 highway schema（Phase 1：仅门架层）';

-- =====================================================================
-- 3. 辅助查询函数
-- =====================================================================

-- 函数：get_baseline_hourly_simple
-- 作用：简单查询函数，获取特定门架/模式/小时的基准数据
-- 输入：门架ID, 模式类型, 小时
-- 输出：基准数据记录
CREATE OR REPLACE FUNCTION highway.get_baseline_hourly_simple(
    p_gantry_id VARCHAR,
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
    FROM highway.baseline_gantry_hourly h
    WHERE h.gantry_id = p_gantry_id
      AND h.pattern_type = p_pattern_type
      AND h.hour = p_hour;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION highway.get_baseline_hourly_simple(VARCHAR, VARCHAR, INT) IS
'查询特定门架/模式/小时的基准数据';

-- =====================================================================
-- 测试查询示例
-- =====================================================================

-- 示例 1: 测试模式识别函数
-- SELECT
--     '2024-02-04'::DATE AS date,
--     highway.get_pattern_type_v2('2024-02-04'::DATE) AS pattern;  -- 应返回 workday（调休上班）

-- SELECT
--     '2024-02-10'::DATE AS date,
--     highway.get_pattern_type_v2('2024-02-10'::DATE) AS pattern;  -- 应返回 holiday_free（春节）

-- 示例 2: 执行初始化
-- SELECT highway.initialize_baseline_from_source();

-- 示例 3: 查看批次汇总
-- SELECT * FROM highway.v_baseline_summary;

-- 示例 4: 查询特定门架基准
-- SELECT * FROM highway.get_baseline_hourly_simple('G001', 'workday', 8);

-- =====================================================================
-- 完成
-- =====================================================================
DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Highway 基准函数创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建函数：';
    RAISE NOTICE '  - highway.get_pattern_type_v2(DATE)';
    RAISE NOTICE '  - highway.initialize_baseline_from_source()';
    RAISE NOTICE '  - highway.get_baseline_hourly_simple(VARCHAR, VARCHAR, INT)';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  1. 执行初始化函数导入 baseline 数据';
    RAISE NOTICE '  2. 执行: SELECT highway.initialize_baseline_from_source();';
    RAISE NOTICE '========================================';
END $$;
