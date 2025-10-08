-- ============================================================================
-- v0.8.0 KPI系统 - 驱动因素归因函数
-- 文件: 23_analyze_trend_driver.sql
-- 说明: 针对单实体和KPI，输出可能的驱动因素TOP3（示例版）
-- 依赖: highway.batch_kpi_summary, highway.historical_baseline, highway.truck_impact_analysis
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.analyze_trend_driver(
    p_batch_id VARCHAR(20),
    p_dimension VARCHAR(20),
    p_entity_id VARCHAR(50),
    p_kpi_name VARCHAR(50)
) RETURNS TABLE (
    driver_factor VARCHAR(100),
    contribution_pct NUMERIC(5,2),
    evidence TEXT
) AS $$
BEGIN
    RETURN QUERY
    WITH driver_candidates AS (
        -- 货车因素
        SELECT
            'truck_ratio_increase' AS factor,
            tia.truck_mtt_contribution AS contribution,
            format('货车比例上升，贡献度=%.1f%% (均值=%.1f%%)', tia.truck_mtt_contribution, tia.truck_ratio_mean) AS evidence
        FROM highway.truck_impact_analysis tia
        WHERE tia.batch_id = p_batch_id
          AND tia.dimension = p_dimension
          AND tia.entity_id = p_entity_id
          AND tia.truck_mtt_contribution > 30

        UNION ALL

        -- 流量因素
        SELECT
            'flow_surge' AS factor,
            GREATEST(((bks.flow_mean - hb.flow_baseline_mean) / NULLIF(hb.flow_baseline_mean, 0)) * 100, 0) AS contribution,
            format('流量增长%.1f%% (%.0f→%.0f veh/h)',
                   ((bks.flow_mean - hb.flow_baseline_mean) / NULLIF(hb.flow_baseline_mean, 0)) * 100,
                   hb.flow_baseline_mean, bks.flow_mean) AS evidence
        FROM highway.batch_kpi_summary bks
        JOIN highway.historical_baseline hb USING (dimension, entity_id, pattern_type)
        WHERE bks.batch_id = p_batch_id
          AND bks.dimension = p_dimension
          AND bks.entity_id = p_entity_id
          AND bks.flow_mean > hb.flow_baseline_mean * 1.15
    )
    SELECT factor, contribution, evidence
    FROM driver_candidates
    ORDER BY contribution DESC NULLS LAST
    LIMIT 3;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.analyze_trend_driver(VARCHAR, VARCHAR, VARCHAR, VARCHAR) IS
'v0.8.0: 异常项驱动因素TOP3（货车/流量示例逻辑）';


