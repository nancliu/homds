-- ============================================================================
-- v0.8.0 KPI系统 - 计算货车影响（骨架）
-- ============================================================================
-- 文件: 03_calculate_truck_impact.sql
-- 功能: 创建 highway.calculate_truck_impact() 函数（占位，使用可用字段）
-- 依赖: highway.truck_impact_analysis, highway.baseline_*_hourly(需truck_ratio)
-- ============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_proc
        WHERE proname = 'calculate_truck_impact' AND pg_function_is_visible(oid)
    ) THEN
        DROP FUNCTION highway.calculate_truck_impact(VARCHAR, VARCHAR);
    END IF;
END $$;

CREATE OR REPLACE FUNCTION highway.calculate_truck_impact(
    p_batch_id VARCHAR(20),
    p_dimension VARCHAR(20) DEFAULT 'gantry'
) RETURNS VOID AS $$
DECLARE
    v_base_table TEXT;
    v_entity_col TEXT;
BEGIN
    v_base_table := format('highway.baseline_%s_hourly', p_dimension);
    v_entity_col := format('%s_id', p_dimension);

    DELETE FROM highway.truck_impact_analysis
    WHERE batch_id = p_batch_id AND dimension = p_dimension;

    -- 若 truck_ratio 不存在，将产生NULL，后续可由数据接入后完善
    EXECUTE format('
        INSERT INTO highway.truck_impact_analysis (
            batch_id, dimension, entity_id, pattern_type,
            truck_ratio_mean, truck_ratio_std, truck_ratio_peak,
            truck_mtt_contribution, truck_speed_penalty,
            cov_truck_mtt, corr_truck_mtt,
            data_points_count
        )
        SELECT
            %L,
            %L,
            %I,
            pattern_type,
            AVG(truck_ratio)::NUMERIC(5,2) AS truck_ratio_mean,
            STDDEV(truck_ratio)::NUMERIC(5,2) AS truck_ratio_std,
            MAX(truck_ratio)::NUMERIC(5,2) AS truck_ratio_peak,
            NULL::NUMERIC AS truck_mtt_contribution,
            NULL::NUMERIC AS truck_speed_penalty,
            NULL::NUMERIC AS cov_truck_mtt,
            NULL::NUMERIC AS corr_truck_mtt,
            COUNT(*) AS data_points_count
        FROM %I
        WHERE batch_id = %L
        GROUP BY %I, pattern_type
    ', p_batch_id, p_dimension, v_entity_col, v_base_table, p_batch_id, v_entity_col);

    RAISE NOTICE 'calculate_truck_impact completed: batch=%, dimension=%', p_batch_id, p_dimension;
END;
$$ LANGUAGE plpgsql;


