-- =============================================================================
-- Phase 3A: 批量处理函数 - 全4层相邻批次对比
-- =============================================================================
-- 文件: sql/01_schema/14_create_batch_processing_functions.sql
-- 版本: v1.0
-- 创建日期: 2025-10-03
-- 说明: 创建便捷的批量处理函数，一键计算所有相邻批次的全4层对比
-- =============================================================================

\echo '==================== Phase 3A: Creating Batch Processing Functions ===================='

-- -----------------------------------------------------------------------------
-- 函数1: calculate_single_batch_pair_all_layers()
-- 用途: 对单个批次对执行全4层对比和异常汇总
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_single_batch_pair_all_layers(
    p_current_batch VARCHAR,
    p_baseline_batch VARCHAR
)
RETURNS TABLE (
    layer VARCHAR,
    comparison_result TEXT,
    anomaly_result TEXT,
    status TEXT
) AS $$
DECLARE
    v_comp_result TEXT;
    v_anom_result TEXT;
BEGIN
    -- Edge层
    BEGIN
        SELECT highway.calculate_batch_comparison_edge(p_current_batch, p_baseline_batch) INTO v_comp_result;
        SELECT highway.calculate_anomaly_summary_edge(p_current_batch, p_baseline_batch) INTO v_anom_result;
        RETURN QUERY SELECT 'edge'::VARCHAR, v_comp_result, v_anom_result, 'SUCCESS'::TEXT;
    EXCEPTION WHEN OTHERS THEN
        RETURN QUERY SELECT 'edge'::VARCHAR, NULL::TEXT, NULL::TEXT, ('ERROR: ' || SQLERRM)::TEXT;
    END;

    -- Node层
    BEGIN
        SELECT highway.calculate_batch_comparison_node(p_current_batch, p_baseline_batch) INTO v_comp_result;
        SELECT highway.calculate_anomaly_summary_node(p_current_batch, p_baseline_batch) INTO v_anom_result;
        RETURN QUERY SELECT 'node'::VARCHAR, v_comp_result, v_anom_result, 'SUCCESS'::TEXT;
    EXCEPTION WHEN OTHERS THEN
        RETURN QUERY SELECT 'node'::VARCHAR, NULL::TEXT, NULL::TEXT, ('ERROR: ' || SQLERRM)::TEXT;
    END;

    -- Facility层
    BEGIN
        SELECT highway.calculate_batch_comparison_facility(p_current_batch, p_baseline_batch) INTO v_comp_result;
        SELECT highway.calculate_anomaly_summary_facility(p_current_batch, p_baseline_batch) INTO v_anom_result;
        RETURN QUERY SELECT 'facility'::VARCHAR, v_comp_result, v_anom_result, 'SUCCESS'::TEXT;
    EXCEPTION WHEN OTHERS THEN
        RETURN QUERY SELECT 'facility'::VARCHAR, NULL::TEXT, NULL::TEXT, ('ERROR: ' || SQLERRM)::TEXT;
    END;

    -- Network层
    BEGIN
        SELECT highway.calculate_batch_comparison_network(p_current_batch, p_baseline_batch) INTO v_comp_result;
        SELECT highway.calculate_anomaly_summary_network(p_current_batch, p_baseline_batch) INTO v_anom_result;
        RETURN QUERY SELECT 'network'::VARCHAR, v_comp_result, v_anom_result, 'SUCCESS'::TEXT;
    EXCEPTION WHEN OTHERS THEN
        RETURN QUERY SELECT 'network'::VARCHAR, NULL::TEXT, NULL::TEXT, ('ERROR: ' || SQLERRM)::TEXT;
    END;

    RETURN;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_single_batch_pair_all_layers IS 'Phase 3A: 对单个批次对执行全4层对比和异常汇总';

\echo '  ✓ Function created: calculate_single_batch_pair_all_layers()'

-- -----------------------------------------------------------------------------
-- 函数2: calculate_all_batch_pairs_all_layers()
-- 用途: 自动对比所有相邻批次，全4层处理
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_all_batch_pairs_all_layers()
RETURNS TABLE (
    batch_pair TEXT,
    current_batch VARCHAR,
    baseline_batch VARCHAR,
    layer VARCHAR,
    comparison_records INTEGER,
    anomaly_units INTEGER,
    status TEXT,
    execution_time_sec NUMERIC
) AS $$
DECLARE
    v_batch_pair RECORD;
    v_layer_result RECORD;
    v_start_time TIMESTAMP;
    v_comp_count INTEGER;
    v_anom_count INTEGER;
BEGIN
    RAISE NOTICE '=== Starting batch processing for all adjacent batch pairs ===';

    -- 遍历所有相邻批次对
    FOR v_batch_pair IN
        SELECT
            baseline_batch_id as current_batch,
            LAG(baseline_batch_id) OVER (ORDER BY baseline_batch_id) as baseline_batch
        FROM (
            SELECT DISTINCT baseline_batch_id
            FROM highway.baseline_metadata
            ORDER BY baseline_batch_id
        ) batches
    LOOP
        IF v_batch_pair.baseline_batch IS NOT NULL THEN
            RAISE NOTICE 'Processing batch pair: % vs %', v_batch_pair.current_batch, v_batch_pair.baseline_batch;
            v_start_time := clock_timestamp();

            -- 处理全4层
            FOR v_layer_result IN
                SELECT * FROM highway.calculate_single_batch_pair_all_layers(
                    v_batch_pair.current_batch,
                    v_batch_pair.baseline_batch
                )
            LOOP
                -- 统计结果记录数
                IF v_layer_result.status = 'SUCCESS' THEN
                    -- 批次对比记录数
                    SELECT COUNT(*) INTO v_comp_count
                    FROM highway.batch_comparison
                    WHERE current_batch_id = v_batch_pair.current_batch
                      AND baseline_batch_id = v_batch_pair.baseline_batch
                      AND unit_type = v_layer_result.layer;

                    -- 异常单元数
                    SELECT COUNT(*) INTO v_anom_count
                    FROM highway.anomaly_summary
                    WHERE batch_id = v_batch_pair.current_batch
                      AND unit_type = v_layer_result.layer;

                    RETURN QUERY SELECT
                        (v_batch_pair.current_batch || ' vs ' || v_batch_pair.baseline_batch)::TEXT,
                        v_batch_pair.current_batch,
                        v_batch_pair.baseline_batch,
                        v_layer_result.layer,
                        v_comp_count,
                        v_anom_count,
                        v_layer_result.status,
                        EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::NUMERIC;
                ELSE
                    RETURN QUERY SELECT
                        (v_batch_pair.current_batch || ' vs ' || v_batch_pair.baseline_batch)::TEXT,
                        v_batch_pair.current_batch,
                        v_batch_pair.baseline_batch,
                        v_layer_result.layer,
                        NULL::INTEGER,
                        NULL::INTEGER,
                        v_layer_result.status,
                        EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::NUMERIC;
                END IF;
            END LOOP;

            RAISE NOTICE 'Batch pair completed in % seconds', EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER;
        END IF;
    END LOOP;

    RAISE NOTICE '=== Batch processing completed ===';
    RETURN;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_all_batch_pairs_all_layers IS 'Phase 3A: 自动对比所有相邻批次，全4层处理';

\echo '  ✓ Function created: calculate_all_batch_pairs_all_layers()'

\echo ''
\echo '==================== Batch Processing Functions Created ===================='
\echo ''
\echo 'Usage:'
\echo '  -- Process single batch pair (all 4 layers):'
\echo '  SELECT * FROM highway.calculate_single_batch_pair_all_layers(''20250616_20250713'', ''20250609_20250706'');'
\echo ''
\echo '  -- Process all adjacent batch pairs (all 4 layers):'
\echo '  SELECT * FROM highway.calculate_all_batch_pairs_all_layers();'
\echo ''
