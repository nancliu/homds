-- =============================================================
-- v0.8.0 货车影响分析（基于Phase0 baseline字段）
-- 维度支持：
--  - od: 计算货车比例与行程时间的贡献度/相关（mtt层面）
--  - gantry/tollsquare_entry/tollsquare_exit: 仅统计货车比例（无时间类KPI，贡献度置NULL）
-- 说明：baseline表中 truck_ratio 为比例（0~1），此处统计时输出为百分比（0~100）。
-- =============================================================

CREATE OR REPLACE FUNCTION highway.calculate_truck_impact(
    p_batch_id VARCHAR(20),
    p_dimension VARCHAR(20)
) RETURNS VOID AS $$
DECLARE
    v_base_table TEXT;
    v_entity_expr TEXT;
    v_time_expr TEXT;
    v_where_clause TEXT;
    v_batch_col TEXT;
BEGIN
    IF p_dimension = 'od' THEN
        v_base_table := 'baseline.baseflow_pattern_od';
        v_entity_expr := 'origin_id || ''->'' || destination_id';
        v_time_expr := 'avg_travel_time';
        v_batch_col := 'batch_id';
    ELSIF p_dimension = 'gantry' THEN
        v_base_table := 'baseline.baseflow_pattern_gantry';
        v_entity_expr := 'gantry_id';
        v_time_expr := 'NULL';
        v_batch_col := 'batch_id';
    ELSIF p_dimension = 'tollsquare_on' THEN
        v_base_table := 'baseline.baseflow_pattern_tollsquare_on';
        v_entity_expr := 'square_code';
        v_time_expr := 'NULL';
        v_batch_col := 'batch_id';
    ELSIF p_dimension = 'tollsquare_off' THEN
        v_base_table := 'baseline.baseflow_pattern_tollsquare_off';
        v_entity_expr := 'square_code';
        v_time_expr := 'NULL';
        v_batch_col := 'batch_id';
    ELSE
        RAISE EXCEPTION 'Unsupported dimension: %', p_dimension;
    END IF;

    -- 构建批次条件
    v_where_clause := format('%I = %L', v_batch_col, p_batch_id);

    -- 清理当前批次该维度旧结果
    DELETE FROM highway.truck_impact_analysis
    WHERE batch_id = p_batch_id AND dimension = p_dimension;

    -- 动态统计
    EXECUTE format('
        INSERT INTO highway.truck_impact_analysis (
            batch_id, dimension, entity_id, pattern_type,
            truck_ratio_mean, truck_ratio_std, truck_ratio_peak,
            truck_mtt_contribution, truck_speed_penalty, cov_truck_mtt, corr_truck_mtt
        )
        SELECT
            %1$L AS batch_id,
            %2$L AS dimension,
            %3$s AS entity_id,
            pattern_type,
            AVG(COALESCE(truck_ratio,0)) * 100.0 AS truck_ratio_mean,
            STDDEV_POP(COALESCE(truck_ratio,0)) * 100.0 AS truck_ratio_std,
            MAX(COALESCE(truck_ratio,0)) * 100.0 AS truck_ratio_peak,
            -- 仅OD计算贡献度/相关；其它维度置NULL
            CASE WHEN %2$L = ''od'' THEN 
                COVAR_POP(COALESCE(truck_ratio,0), %4$s) / NULLIF(VAR_POP(%4$s),0) * 100.0
            ELSE NULL END AS truck_mtt_contribution,
            NULL::NUMERIC AS truck_speed_penalty,
            CASE WHEN %2$L = ''od'' THEN COVAR_POP(COALESCE(truck_ratio,0), %4$s) ELSE NULL END AS cov_truck_mtt,
            CASE WHEN %2$L = ''od'' THEN CORR(COALESCE(truck_ratio,0), %4$s) ELSE NULL END AS corr_truck_mtt
        FROM %5$s
        WHERE %6$s
        GROUP BY %3$s, pattern_type
    ', p_batch_id, p_dimension, v_entity_expr, v_time_expr, v_base_table, v_where_clause);

    RAISE NOTICE 'Truck impact calculated: batch=%, dimension=%', p_batch_id, p_dimension;
END;
$$ LANGUAGE plpgsql;


