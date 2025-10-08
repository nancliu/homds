-- =====================================================================
-- Highway Schema: 收费广场基准导入函数
-- =====================================================================
-- 用途：Phase 2B 从baseline schema导入收费广场进出口基准数据
-- 版本：v0.6.0
-- 创建日期：2025-10-03
-- 参考文档：docs/03-开发方案/数据源整合方案-v0.6.0.md Phase 2B
-- =====================================================================

-- =====================================================================
-- 函数：import_tollsquare_baseline
-- 作用：从baseline schema导入收费广场进出口基准数据
-- 策略：
--   1. 导入 baseline.baseflow_pattern_tollsquare_on (入口)
--   2. 导入 baseline.baseflow_pattern_tollsquare_off (出口)
--   3. 模式映射：holiday_nofree → 保留，后续补充 holiday_free
--   4. 添加 P95 指标（估算 = P85 * 1.15）
-- =====================================================================

CREATE OR REPLACE FUNCTION highway.import_tollsquare_baseline(
    p_source_batch_id VARCHAR DEFAULT NULL,
    p_target_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_source_batch_id VARCHAR(50);
    v_target_batch_id VARCHAR(50);
    v_entry_inserted INT := 0;
    v_exit_inserted INT := 0;
    v_error_msg TEXT;
BEGIN
    RAISE NOTICE 'Starting tollsquare baseline import (Entry + Exit)...';

    -- Step 1: 确定源批次ID（baseline schema）
    IF p_source_batch_id IS NULL THEN
        SELECT batch_id INTO v_source_batch_id
        FROM baseline.baseflow_pattern_tollsquare_on
        ORDER BY batch_id DESC
        LIMIT 1;

        IF v_source_batch_id IS NULL THEN
            RETURN 'ERROR: No tollsquare baseline data found in baseline schema';
        END IF;
    ELSE
        v_source_batch_id := p_source_batch_id;
    END IF;

    RAISE NOTICE 'Source batch (baseline): %', v_source_batch_id;

    -- Step 2: 确定目标批次ID（highway schema）
    IF p_target_batch_id IS NULL THEN
        -- 使用与baseline_gantry_hourly相同的批次ID
        SELECT baseline_batch_id INTO v_target_batch_id
        FROM highway.baseline_metadata
        WHERE highway_process_status = 'completed'
        ORDER BY highway_process_time DESC
        LIMIT 1;

        IF v_target_batch_id IS NULL THEN
            v_target_batch_id := v_source_batch_id;  -- 回退到源批次ID
        END IF;
    ELSE
        v_target_batch_id := p_target_batch_id;
    END IF;

    RAISE NOTICE 'Target batch (highway): %', v_target_batch_id;

    -- Step 3: 删除该批次的旧数据
    DELETE FROM highway.baseline_tollsquare_entry_hourly
    WHERE baseline_batch_id = v_target_batch_id;

    DELETE FROM highway.baseline_tollsquare_exit_hourly
    WHERE baseline_batch_id = v_target_batch_id;

    -- Step 4: 导入入口数据
    RAISE NOTICE 'Importing entry (ON) baseline data...';
    BEGIN
        INSERT INTO highway.baseline_tollsquare_entry_hourly (
            square_code,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p75_flow,
            p85_flow,
            p95_flow,
            stddev_flow,
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            sample_count,
            baseline_batch_id,
            created_at
        )
        SELECT
            square_code,
            pattern_type,
            hour,
            mean AS mean_flow,
            median AS median_flow,
            p75 AS p75_flow,
            p85 AS p85_flow,
            -- 估算P95：P85 * 1.15（假设右偏分布）
            ROUND(p85 * 1.15, 2) AS p95_flow,
            stddev AS stddev_flow,
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            data_points_count AS sample_count,
            v_target_batch_id AS baseline_batch_id,
            CURRENT_TIMESTAMP
        FROM baseline.baseflow_pattern_tollsquare_on
        WHERE batch_id = v_source_batch_id;

        GET DIAGNOSTICS v_entry_inserted = ROW_COUNT;
        RAISE NOTICE '  Entry baseline imported: % records', v_entry_inserted;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error importing entry baseline: %', v_error_msg;
        RETURN 'ERROR: Entry import failed - ' || v_error_msg;
    END;

    -- Step 5: 导入出口数据
    RAISE NOTICE 'Importing exit (OFF) baseline data...';
    BEGIN
        INSERT INTO highway.baseline_tollsquare_exit_hourly (
            square_code,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p75_flow,
            p85_flow,
            p95_flow,
            stddev_flow,
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            sample_count,
            baseline_batch_id,
            created_at
        )
        SELECT
            square_code,
            pattern_type,
            hour,
            mean AS mean_flow,
            median AS median_flow,
            p75 AS p75_flow,
            p85 AS p85_flow,
            -- 估算P95：P85 * 1.15
            ROUND(p85 * 1.15, 2) AS p95_flow,
            stddev AS stddev_flow,
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            data_points_count AS sample_count,
            v_target_batch_id AS baseline_batch_id,
            CURRENT_TIMESTAMP
        FROM baseline.baseflow_pattern_tollsquare_off
        WHERE batch_id = v_source_batch_id;

        GET DIAGNOSTICS v_exit_inserted = ROW_COUNT;
        RAISE NOTICE '  Exit baseline imported: % records', v_exit_inserted;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error importing exit baseline: %', v_error_msg;
        RETURN 'ERROR: Exit import failed - ' || v_error_msg;
    END;

    -- Step 6: 补充 holiday_free 模式（使用 workday 数据）
    RAISE NOTICE 'Supplementing holiday_free pattern...';
    DECLARE
        v_entry_holiday_free INT := 0;
        v_exit_holiday_free INT := 0;
    BEGIN
        -- 入口 holiday_free
        INSERT INTO highway.baseline_tollsquare_entry_hourly (
            square_code, pattern_type, hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            sample_count, baseline_batch_id, created_at
        )
        SELECT
            square_code,
            'holiday_free' AS pattern_type,
            hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            0 AS sample_count,  -- 标记为补充数据
            baseline_batch_id,
            CURRENT_TIMESTAMP
        FROM highway.baseline_tollsquare_entry_hourly
        WHERE baseline_batch_id = v_target_batch_id
          AND pattern_type = 'workday'
          AND NOT EXISTS (
              SELECT 1 FROM highway.baseline_tollsquare_entry_hourly hf
              WHERE hf.square_code = baseline_tollsquare_entry_hourly.square_code
                AND hf.pattern_type = 'holiday_free'
                AND hf.hour = baseline_tollsquare_entry_hourly.hour
                AND hf.baseline_batch_id = v_target_batch_id
          );

        GET DIAGNOSTICS v_entry_holiday_free = ROW_COUNT;

        -- 出口 holiday_free
        INSERT INTO highway.baseline_tollsquare_exit_hourly (
            square_code, pattern_type, hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            sample_count, baseline_batch_id, created_at
        )
        SELECT
            square_code,
            'holiday_free' AS pattern_type,
            hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            0 AS sample_count,  -- 标记为补充数据
            baseline_batch_id,
            CURRENT_TIMESTAMP
        FROM highway.baseline_tollsquare_exit_hourly
        WHERE baseline_batch_id = v_target_batch_id
          AND pattern_type = 'workday'
          AND NOT EXISTS (
              SELECT 1 FROM highway.baseline_tollsquare_exit_hourly hf
              WHERE hf.square_code = baseline_tollsquare_exit_hourly.square_code
                AND hf.pattern_type = 'holiday_free'
                AND hf.hour = baseline_tollsquare_exit_hourly.hour
                AND hf.baseline_batch_id = v_target_batch_id
          );

        GET DIAGNOSTICS v_exit_holiday_free = ROW_COUNT;

        RAISE NOTICE '  Entry holiday_free supplemented: % records', v_entry_holiday_free;
        RAISE NOTICE '  Exit holiday_free supplemented: % records', v_exit_holiday_free;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error supplementing holiday_free: %', v_error_msg;
    END;

    -- Step 7: 更新元数据
    UPDATE highway.baseline_metadata
    SET tollsquare_entry_count = v_entry_inserted,
        tollsquare_exit_count = v_exit_inserted,
        notes = COALESCE(notes || ' ', '') ||
                FORMAT('Phase 2B: Tollsquare baseline imported (Entry: %s, Exit: %s).',
                       v_entry_inserted, v_exit_inserted),
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_target_batch_id;

    -- 如果元数据不存在，插入新记录
    IF NOT FOUND THEN
        INSERT INTO highway.baseline_metadata (
            baseline_batch_id,
            tollsquare_entry_count,
            tollsquare_exit_count,
            highway_process_status,
            notes
        ) VALUES (
            v_target_batch_id,
            v_entry_inserted,
            v_exit_inserted,
            'phase2b_completed',
            FORMAT('Phase 2B: Tollsquare baseline imported (Entry: %s, Exit: %s).',
                   v_entry_inserted, v_exit_inserted)
        );
    END IF;

    RETURN FORMAT(
        'SUCCESS: Tollsquare baseline imported for batch %s. Entry: %s, Exit: %s',
        v_target_batch_id, v_entry_inserted, v_exit_inserted
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in import_tollsquare_baseline: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.import_tollsquare_baseline(VARCHAR, VARCHAR) IS
'Phase 2B: 从baseline schema导入收费广场进出口基准数据，并补充holiday_free模式';

-- =====================================================================
-- 完成提示
-- =====================================================================

DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Phase 2B 收费广场导入函数创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建函数：';
    RAISE NOTICE '  highway.import_tollsquare_baseline(source_batch, target_batch)';
    RAISE NOTICE '  - 导入收费广场入口/出口基准数据';
    RAISE NOTICE '  - 自动补充 holiday_free 模式';
    RAISE NOTICE '  - 更新元数据表';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  执行: SELECT highway.import_tollsquare_baseline();';
    RAISE NOTICE '  查看: SELECT * FROM highway.baseline_tollsquare_entry_hourly LIMIT 10;';
    RAISE NOTICE '========================================';
END $$;
