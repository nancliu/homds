-- =====================================================================
-- Highway Schema: Phase 2A 完整四尺度聚合主执行函数
-- =====================================================================
-- 用途：一键执行完整的四尺度聚合流程
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- Phase：2A - 完整多尺度聚合
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 完整四尺度聚合主执行函数
-- =====================================================================

CREATE OR REPLACE FUNCTION highway.execute_phase2a_four_scale_aggregation(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_result TEXT;
    v_error_msg TEXT;
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Starting Phase 2A: 完整四尺度聚合流程';
    RAISE NOTICE 'Architecture: Gantry → Edge → Node → Facility → Network';
    RAISE NOTICE '========================================';

    -- Step 1: 确定批次ID
    IF p_batch_id IS NULL THEN
        SELECT baseline_batch_id INTO v_batch_id
        FROM highway.baseline_metadata
        WHERE highway_process_status = 'completed'
        ORDER BY highway_process_time DESC
        LIMIT 1;

        IF v_batch_id IS NULL THEN
            RETURN 'ERROR: No completed baseline batch found';
        END IF;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    RAISE NOTICE 'Using batch: %', v_batch_id;

    -- Step 2: Edge层聚合（门架 → Edge）
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Step 1/6: Edge层聚合（门架 → Edge）';
    RAISE NOTICE 'Mapping: 桩号优先 + 经纬度补充（<100m）';
    RAISE NOTICE '========================================';

    SELECT highway.aggregate_edge_baseline(v_batch_id) INTO v_result;
    RAISE NOTICE '%', v_result;

    IF v_result LIKE 'ERROR:%' THEN
        RETURN v_result;
    END IF;

    -- Step 3: Node层聚合（Edge → Node）
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Step 2/6: Node层聚合（Edge → Node）';
    RAISE NOTICE 'Aggregation: 基于 multiscale_node_units.connected_edge_ids';
    RAISE NOTICE '========================================';

    SELECT highway.aggregate_node_baseline(v_batch_id) INTO v_result;
    RAISE NOTICE '%', v_result;

    IF v_result LIKE 'ERROR:%' THEN
        RETURN v_result;
    END IF;

    -- Step 4: Facility层聚合（Node + Tollsquare → Facility）
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Step 3/6: Facility层聚合（Node + Tollsquare → Facility）';
    RAISE NOTICE 'Strategy: Tollsquare for toll_station, Node for others';
    RAISE NOTICE '========================================';

    SELECT highway.aggregate_facility_baseline_v2(v_batch_id) INTO v_result;
    RAISE NOTICE '%', v_result;

    IF v_result LIKE 'ERROR:%' THEN
        RETURN v_result;
    END IF;

    -- Step 5: Network层聚合（Facility → Network）
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Step 4/6: Network层聚合（Facility → Network）';
    RAISE NOTICE 'Aggregation: 基于 multiscale_network_units.facility_ids';
    RAISE NOTICE '========================================';

    SELECT highway.aggregate_network_baseline(v_batch_id) INTO v_result;
    RAISE NOTICE '%', v_result;

    IF v_result LIKE 'ERROR:%' THEN
        RETURN v_result;
    END IF;

    -- Step 6: 补充 holiday_free 模式（全四层）
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Step 5/6: 补充 holiday_free 模式';
    RAISE NOTICE 'Strategy: 使用 workday 数据作为初始值';
    RAISE NOTICE '========================================';

    SELECT highway.supplement_holiday_free_baseline(v_batch_id) INTO v_result;
    RAISE NOTICE '%', v_result;

    IF v_result LIKE 'ERROR:%' THEN
        RETURN v_result;
    END IF;

    -- Step 7: 更新元数据状态
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Step 6/6: 更新元数据和质量评分';
    RAISE NOTICE '========================================';

    UPDATE highway.baseline_metadata
    SET notes = COALESCE(notes || ' ', '') ||
                'Phase 2A: 完整四尺度聚合完成（Edge→Node→Facility→Network + holiday_free）。',
        data_quality_score = CASE
            -- 四尺度完整性评分
            WHEN edge_records >= 5000
                 AND node_records >= 2000
                 AND facility_records >= 10000
                 AND network_records >= 500
            THEN 98.0
            WHEN edge_records >= 2000
                 AND node_records >= 1000
                 AND facility_records >= 5000
                 AND network_records >= 300
            THEN 92.0
            WHEN facility_records >= 5000 AND network_records >= 300 THEN 85.0
            ELSE 75.0
        END,
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    RAISE NOTICE '========================================';
    RAISE NOTICE 'Phase 2A 完整四尺度聚合完成！';
    RAISE NOTICE '========================================';

    -- 返回详细汇总信息
    RETURN FORMAT(
        'SUCCESS: Phase 2A (Four-Scale) completed for batch %s.%s' ||
        'Edge records: %s, Node records: %s, Facility records: %s, Network records: %s%s' ||
        'Quality score: %s%s' ||
        'Check highway.v_baseline_summary for details.',
        v_batch_id,
        E'\n',
        (SELECT edge_records FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id),
        (SELECT node_records FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id),
        (SELECT facility_records FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id),
        (SELECT network_records FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id),
        E'\n',
        (SELECT data_quality_score FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id),
        E'\n'
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in execute_phase2a_four_scale_aggregation: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.execute_phase2a_four_scale_aggregation(VARCHAR) IS
'Phase 2A: 完整四尺度聚合主执行函数（Edge→Node→Facility→Network + holiday_free）';

-- =====================================================================
-- 完成提示
-- =====================================================================
DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Phase 2A 完整四尺度主执行函数已创建！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '执行命令：';
    RAISE NOTICE '  SELECT highway.execute_phase2a_four_scale_aggregation();';
    RAISE NOTICE '';
    RAISE NOTICE '聚合链路：';
    RAISE NOTICE '  1. Gantry (228) → Edge (~20K)';
    RAISE NOTICE '  2. Edge → Node (~9.5K)';
    RAISE NOTICE '  3. Node + Tollsquare → Facility (271)';
    RAISE NOTICE '  4. Facility → Network (8)';
    RAISE NOTICE '  5. 补充 holiday_free 模式（全四层）';
    RAISE NOTICE '';
    RAISE NOTICE '验证命令：';
    RAISE NOTICE '  -- 查看总体汇总';
    RAISE NOTICE '  SELECT * FROM highway.baseline_metadata;';
    RAISE NOTICE '';
    RAISE NOTICE '  -- 查看各层记录数';
    RAISE NOTICE '  SELECT ';
    RAISE NOTICE '    ''Edge'' as layer, COUNT(*) as records, ';
    RAISE NOTICE '    COUNT(DISTINCT edge_id) as units ';
    RAISE NOTICE '  FROM highway.baseline_edge_hourly';
    RAISE NOTICE '  UNION ALL';
    RAISE NOTICE '  SELECT ''Node'', COUNT(*), COUNT(DISTINCT unit_id) ';
    RAISE NOTICE '  FROM highway.baseline_node_hourly';
    RAISE NOTICE '  UNION ALL';
    RAISE NOTICE '  SELECT ''Facility'', COUNT(*), COUNT(DISTINCT facility_id) ';
    RAISE NOTICE '  FROM highway.baseline_facility_hourly';
    RAISE NOTICE '  UNION ALL';
    RAISE NOTICE '  SELECT ''Network'', COUNT(*), COUNT(DISTINCT network_id) ';
    RAISE NOTICE '  FROM highway.baseline_network_hourly;';
    RAISE NOTICE '========================================';
END $$;
