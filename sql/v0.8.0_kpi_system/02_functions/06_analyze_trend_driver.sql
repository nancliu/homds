-- ============================================================================
-- v0.8.0 KPI系统 - 趋势驱动因素分析（骨架）
-- ============================================================================
-- 文件: 06_analyze_trend_driver.sql
-- 功能: 创建 highway.analyze_trend_driver()（返回候选驱动因素Top N，占位）
-- 依赖: highway.truck_impact_analysis, highway.batch_kpi_summary, highway.historical_baseline
-- ============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_proc
        WHERE proname = 'analyze_trend_driver' AND pg_function_is_visible(oid)
    ) THEN
        DROP FUNCTION highway.analyze_trend_driver(VARCHAR, VARCHAR, VARCHAR);
    END IF;
END $$;

CREATE OR REPLACE FUNCTION highway.analyze_trend_driver(
    p_batch_id VARCHAR(20),
    p_entity_id VARCHAR(50),
    p_kpi_name VARCHAR(50)
) RETURNS TABLE (
    driver_factor VARCHAR(100),
    contribution_pct NUMERIC(5,2),
    evidence TEXT
) AS $$
BEGIN
    RETURN QUERY
    (
        SELECT 'truck_ratio_increase'::VARCHAR,
               tia.truck_ratio_mean::NUMERIC(5,2),
               format('货车比例≈%.1f%%', tia.truck_ratio_mean)
        FROM highway.truck_impact_analysis tia
        WHERE tia.batch_id = p_batch_id AND tia.entity_id = p_entity_id
        ORDER BY tia.truck_ratio_mean DESC NULLS LAST
        LIMIT 1
    )
    UNION ALL
    (
        SELECT 'flow_surge'::VARCHAR,
               GREATEST(((bks.flow_mean - hb.flow_baseline_mean) / NULLIF(hb.flow_baseline_mean,0)) * 100, 0)::NUMERIC(5,2),
               format('流量变化=%.1f%% (%.0f→%.0f)',
                      ((bks.flow_mean - hb.flow_baseline_mean) / NULLIF(hb.flow_baseline_mean,0)) * 100,
                      hb.flow_baseline_mean, bks.flow_mean)
        FROM highway.batch_kpi_summary bks
        JOIN highway.historical_baseline hb USING (dimension, entity_id, pattern_type)
        WHERE bks.batch_id = p_batch_id AND bks.entity_id = p_entity_id
        ORDER BY 1 DESC NULLS LAST
        LIMIT 1
    );
END;
$$ LANGUAGE plpgsql;


