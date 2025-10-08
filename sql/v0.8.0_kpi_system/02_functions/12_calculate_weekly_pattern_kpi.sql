-- =============================================================
-- v0.8.0 周模式KPI（基于 batch_kpi_summary 聚合结果）
-- 说明：本期按实体×批次在周窗口聚合。若无日级明细列，日级字段可为空或后续扩展。
-- =============================================================

CREATE OR REPLACE FUNCTION highway.calculate_weekly_pattern_kpi(
    p_batch_id VARCHAR(20),
    p_dimension VARCHAR(20)
) RETURNS VOID AS $$
BEGIN
    -- 清理旧结果
    DELETE FROM highway.weekly_pattern_kpi
    WHERE batch_id = p_batch_id AND dimension = p_dimension;

    -- 使用已写入的 batch_kpi_summary，按实体与模式生成周模式KPI
    INSERT INTO highway.weekly_pattern_kpi (
        batch_id, dimension, entity_id,
        monday_mtt, tuesday_mtt, wednesday_mtt, thursday_mtt,
        friday_mtt, saturday_mtt, sunday_mtt,
        monday_flow, tuesday_flow, wednesday_flow, thursday_flow,
        friday_flow, saturday_flow, sunday_flow,
        weekly_pattern_coef, weekday_weekend_ratio, friday_premium
    )
    SELECT
        p_batch_id,
        p_dimension,
        b.entity_id,
        NULL::NUMERIC, NULL::NUMERIC, NULL::NUMERIC, NULL::NUMERIC,
        NULL::NUMERIC, NULL::NUMERIC, NULL::NUMERIC,
        -- 周内流量：以 batch_kpi_summary 中 flow_mean 近似（因无日级拆分）
        b.flow_mean, b.flow_mean, b.flow_mean, b.flow_mean,
        b.flow_mean, b.flow_mean, b.flow_mean,
        -- 系数与比率：基于 mtt_mean 近似（OD有效，其它维度为NULL时结果为NULL）
        NULLIF(b.friday_mtt, NULL),
        NULLIF(b.weekday_avg_mtt, NULL),
        NULLIF(b.friday_mtt, NULL)
    FROM (
        SELECT
            entity_id,
            AVG(mtt_mean) FILTER (WHERE pattern_type IN ('workday','weekend','holiday_free','holiday_nofree')) AS weekday_avg_mtt,
            AVG(flow_mean) AS flow_mean,
            MAX(mtt_mean) FILTER (WHERE pattern_type IN ('workday','weekend','holiday_free','holiday_nofree')) AS friday_mtt
        FROM highway.batch_kpi_summary
        WHERE batch_id = p_batch_id AND dimension = p_dimension
        GROUP BY entity_id
    ) b;

    RAISE NOTICE 'Weekly pattern KPI calculated: batch=%, dimension=%', p_batch_id, p_dimension;
END;
$$ LANGUAGE plpgsql;


