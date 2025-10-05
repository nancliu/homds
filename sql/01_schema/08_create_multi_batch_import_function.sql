-- =====================================================================
-- Highway Schema: 多批次基准数据导入主函数
-- =====================================================================
-- 用途：支持导入多个历史批次，建立趋势对比能力
-- 版本：v0.6.0
-- 创建日期：2025-10-03
-- =====================================================================

-- =====================================================================
-- 函数：import_baseline_batch_complete
-- 作用：完整导入一个批次的所有基准数据
-- 包括：Gantry → Edge → Node → Facility → Network → Tollsquare → OD
-- =====================================================================

CREATE OR REPLACE FUNCTION highway.import_baseline_batch_complete(
    p_source_batch_id VARCHAR,
    p_target_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_target_batch_id VARCHAR(50);
    v_gantry_count INT := 0;
    v_tollsquare_entry_count INT := 0;
    v_tollsquare_exit_count INT := 0;
    v_od_count INT := 0;
    v_result TEXT;
    v_error_msg TEXT;
    v_start_time TIMESTAMP;
BEGIN
    v_start_time := CLOCK_TIMESTAMP();
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Starting complete baseline import for batch: %', p_source_batch_id;
    RAISE NOTICE '========================================';

    -- 确定目标批次ID
    IF p_target_batch_id IS NULL THEN
        v_target_batch_id := p_source_batch_id;
    ELSE
        v_target_batch_id := p_target_batch_id;
    END IF;

    -- Step 1: 导入门架基准数据
    RAISE NOTICE '';
    RAISE NOTICE '[1/5] Importing Gantry baseline from baseline schema...';
    BEGIN
        DELETE FROM highway.baseline_gantry_hourly
        WHERE baseline_batch_id = v_target_batch_id;

        INSERT INTO highway.baseline_gantry_hourly (
            gantry_id, pattern_type, hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            estimated_capacity, sample_count,
            baseline_batch_id, created_at
        )
        SELECT
            gantry_id,
            pattern_type,
            hour,
            mean AS mean_flow,
            median AS median_flow,
            p75 AS p75_flow,
            p85 AS p85_flow,
            ROUND(p85 * 1.15, 2) AS p95_flow,  -- P95估算
            stddev AS stddev_flow,
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            ROUND(p85 * 1.15 / 0.85, 2) AS estimated_capacity,  -- 容量估算
            data_points_count AS sample_count,
            v_target_batch_id,
            CURRENT_TIMESTAMP
        FROM baseline.baseflow_pattern_gantry
        WHERE batch_id = p_source_batch_id;

        GET DIAGNOSTICS v_gantry_count = ROW_COUNT;
        RAISE NOTICE '  ✓ Gantry baseline imported: % records', v_gantry_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING '  ✗ Error importing gantry baseline: %', v_error_msg;
        RETURN 'ERROR: Gantry import failed - ' || v_error_msg;
    END;

    -- Step 2: 导入收费广场数据
    RAISE NOTICE '';
    RAISE NOTICE '[2/5] Importing Tollsquare baseline...';
    BEGIN
        SELECT highway.import_tollsquare_baseline(p_source_batch_id, v_target_batch_id)
        INTO v_result;

        RAISE NOTICE '  %', v_result;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING '  ✗ Error importing tollsquare: %', v_error_msg;
    END;

    -- Step 3: 导入OD数据
    RAISE NOTICE '';
    RAISE NOTICE '[3/5] Importing OD baseline (Top-2400)...';
    BEGIN
        SELECT highway.import_od_baseline_optimized(p_source_batch_id, v_target_batch_id, 2400)
        INTO v_result;

        RAISE NOTICE '  %', v_result;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING '  ✗ Error importing OD: %', v_error_msg;
    END;

    -- Step 4: 执行四尺度聚合
    RAISE NOTICE '';
    RAISE NOTICE '[4/5] Executing four-scale aggregation...';
    BEGIN
        -- Edge层
        RAISE NOTICE '  Aggregating Edge layer...';
        SELECT highway.aggregate_edge_baseline(v_target_batch_id) INTO v_result;
        RAISE NOTICE '    %', v_result;

        -- Node层
        RAISE NOTICE '  Aggregating Node layer...';
        SELECT highway.aggregate_node_baseline(v_target_batch_id) INTO v_result;
        RAISE NOTICE '    %', v_result;

        -- Facility层 v2
        RAISE NOTICE '  Aggregating Facility layer...';
        SELECT highway.aggregate_facility_baseline_v2(v_target_batch_id) INTO v_result;
        RAISE NOTICE '    %', v_result;

        -- Network层
        RAISE NOTICE '  Aggregating Network layer...';
        SELECT highway.aggregate_network_baseline(v_target_batch_id) INTO v_result;
        RAISE NOTICE '    %', v_result;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING '  ✗ Error in four-scale aggregation: %', v_error_msg;
        RETURN 'ERROR: Aggregation failed - ' || v_error_msg;
    END;

    -- Step 5: 补充holiday_free模式
    RAISE NOTICE '';
    RAISE NOTICE '[5/5] Supplementing holiday_free pattern...';
    BEGIN
        SELECT highway.supplement_holiday_free_baseline(v_target_batch_id) INTO v_result;
        RAISE NOTICE '  %', v_result;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING '  ✗ Error supplementing holiday_free: %', v_error_msg;
    END;

    -- Step 6: 创建或更新元数据
    RAISE NOTICE '';
    RAISE NOTICE 'Updating metadata...';

    -- 检查元数据是否存在
    IF EXISTS (SELECT 1 FROM highway.baseline_metadata WHERE baseline_batch_id = v_target_batch_id) THEN
        -- 更新现有记录
        UPDATE highway.baseline_metadata
        SET highway_process_status = 'completed',
            highway_process_time = CURRENT_TIMESTAMP,
            notes = COALESCE(notes || ' ', '') ||
                    FORMAT('Batch imported at %s (source: %s).',
                           TO_CHAR(CURRENT_TIMESTAMP, 'YYYY-MM-DD HH24:MI:SS'),
                           p_source_batch_id),
            updated_at = CURRENT_TIMESTAMP
        WHERE baseline_batch_id = v_target_batch_id;
    ELSE
        -- 插入新记录
        INSERT INTO highway.baseline_metadata (
            baseline_batch_id,
            highway_process_status,
            highway_process_time,
            notes
        ) VALUES (
            v_target_batch_id,
            'completed',
            CURRENT_TIMESTAMP,
            FORMAT('Batch imported from baseline.%s', p_source_batch_id)
        );
    END IF;

    -- 返回结果
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Batch import completed successfully!';
    RAISE NOTICE '  Batch ID: %', v_target_batch_id;
    RAISE NOTICE '  Duration: % seconds', EXTRACT(EPOCH FROM (CLOCK_TIMESTAMP() - v_start_time))::INT;
    RAISE NOTICE '========================================';

    RETURN FORMAT(
        'SUCCESS: Batch %s imported successfully (duration: %s seconds)',
        v_target_batch_id,
        EXTRACT(EPOCH FROM (CLOCK_TIMESTAMP() - v_start_time))::INT
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in import_baseline_batch_complete: %', v_error_msg;
    RETURN 'ERROR: Batch import failed - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.import_baseline_batch_complete(VARCHAR, VARCHAR) IS
'完整导入一个批次的所有基准数据（Gantry + Tollsquare + OD + 四尺度聚合 + holiday_free补充）';

-- =====================================================================
-- 完成提示
-- =====================================================================

DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE '多批次导入函数创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建函数：';
    RAISE NOTICE '  highway.import_baseline_batch_complete(source_batch, target_batch)';
    RAISE NOTICE '';
    RAISE NOTICE '用法示例：';
    RAISE NOTICE '  -- 导入单个批次';
    RAISE NOTICE '  SELECT highway.import_baseline_batch_complete(''20250609_20250706'');';
    RAISE NOTICE '';
    RAISE NOTICE '  -- 导入多个批次（依次执行）';
    RAISE NOTICE '  SELECT highway.import_baseline_batch_complete(''20250714_20250720'');';
    RAISE NOTICE '  SELECT highway.import_baseline_batch_complete(''20250721_20250727'');';
    RAISE NOTICE '  SELECT highway.import_baseline_batch_complete(''20250728_20250803'');';
    RAISE NOTICE '========================================';
END $$;
