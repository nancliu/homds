-- ============================================================================
-- 可选优化：移除不必要的"Cleaned"提示
-- ============================================================================
-- 如果想去掉"Cleaned existing data"提示，可以修改聚合函数
-- ============================================================================

-- 方案1：仅在有数据时提示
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
    v_deleted_count INT;  -- 新增：记录删除的行数
BEGIN
    -- 获取时间范围
    IF p_start_time IS NULL OR p_end_time IS NULL THEN
        SELECT MIN(start_time), MAX(start_time)
        INTO v_min_time, v_max_time
        FROM dwd.dwd_flow_gantry_weekly;
        RAISE NOTICE 'Using full DWD time range: % to %', v_min_time, v_max_time;
    ELSE
        v_min_time := p_start_time;
        v_max_time := p_end_time;
        RAISE NOTICE 'Using specified time range: % to %', v_min_time, v_max_time;
    END IF;

    IF p_batch_id IS NULL THEN
        v_batch_id := TO_CHAR(v_min_time, 'YYYYMMDD') || '_' || TO_CHAR(v_max_time, 'YYYYMMDD');
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    RAISE NOTICE 'Processing batch: %', v_batch_id;

    -- 删除已存在的同批次数据（改进：仅在有数据时提示）
    DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = v_batch_id;
    GET DIAGNOSTICS v_deleted_count = ROW_COUNT;

    IF v_deleted_count > 0 THEN
        RAISE NOTICE 'Cleaned % existing records for batch: %', v_deleted_count, v_batch_id;
    END IF;

    -- 插入聚合结果（保持不变，此处省略...）
    -- ... INSERT语句 ...

    -- 统计结果
    SELECT COUNT(*), COUNT(avg_speed)
    INTO v_record_count, v_speed_count
    FROM baseline.baseflow_pattern_gantry
    WHERE batch_id = v_batch_id;

    RAISE NOTICE '✓ Generated baseline for batch: %', v_batch_id;
    RAISE NOTICE '  - Total records: %', v_record_count;
    RAISE NOTICE '  - Records with speed: %', v_speed_count;
    RAISE NOTICE '  - Speed coverage: %.2f%%',
        (v_speed_count::NUMERIC / NULLIF(v_record_count, 0) * 100);
END;
$$ LANGUAGE plpgsql;
