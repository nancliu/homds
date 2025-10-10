-- =============================================================
-- v0.8.0 KPI系统 - 首页总览轻量聚合视图
-- 说明：基于 highway.batch_kpi_summary，按 batch_id × dimension × pattern_type
--       对实体层做全局聚合（以均值为主，计数/合计作为辅助），用于首页入口。
--       指标遵循维度适用性：
--         - gantry：时间类NULL；速度/拥堵/流量/能力类参与聚合
--         - tollsquare_on/off：仅流量与能力类参与聚合
--         - od：时间与流量/能力类参与聚合；速度/拥堵类为NULL
--
-- 注意：该视图只读，不修改源表；不包含任何删除/截断操作。
-- =============================================================

CREATE OR REPLACE VIEW highway.v_kpi_overview_aggregate AS
SELECT
    b.batch_id,
    b.dimension,
    b.pattern_type,

    -- 基础计数/覆盖
    COUNT(*) AS entity_count,
    AVG(b.data_completeness) AS data_completeness,

    -- 时间类（仅 OD 有意义）
    CASE WHEN b.dimension = 'od' THEN AVG(b.mtt_mean) END AS mtt_mean,
    CASE WHEN b.dimension = 'od' THEN AVG(b.tt50) END AS tt50,
    CASE WHEN b.dimension = 'od' THEN AVG(b.tt85) END AS tt85,
    CASE WHEN b.dimension = 'od' THEN AVG(b.tt95) END AS tt95,

    -- 速度类（仅门架 gantry 有意义）
    CASE WHEN b.dimension = 'gantry' THEN AVG(b.speed_mean) END AS speed_mean,
    CASE WHEN b.dimension = 'gantry' THEN AVG(b.free_flow_speed) END AS free_flow_speed,
    CASE WHEN b.dimension = 'gantry' THEN AVG(b.speed_std) END AS speed_std,

    -- 流量类（全维度）
    AVG(b.flow_mean) AS flow_mean,
    AVG(b.flow_p85) AS flow_p85,
    AVG(b.flow_p95) AS flow_p95,

    -- 通行能力/拥堵
    AVG(b.estimated_capacity) AS estimated_capacity,
    AVG(b.capacity_utilization) AS capacity_utilization,
    CASE WHEN b.dimension = 'gantry' THEN AVG(COALESCE(b.congestion_hours, 0)) END AS congestion_hours,

    -- 衍生指标（按适用性）
    CASE WHEN b.dimension = 'gantry' THEN AVG(b.speed_volatility_index) END AS speed_volatility_index,
    AVG(b.capacity_redundancy) AS capacity_redundancy,
    AVG(b.peak_dispersion) AS peak_dispersion,

    -- 质量/样本
    AVG(b.speed_coverage_pct) AS speed_coverage_pct,
    SUM(COALESCE(b.sample_count, 0)) AS total_sample_count,
    SUM(COALESCE(b.throughput_total, 0)) AS throughput_total
FROM highway.batch_kpi_summary b
GROUP BY b.batch_id, b.dimension, b.pattern_type;

COMMENT ON VIEW highway.v_kpi_overview_aggregate IS '首页总览轻量聚合视图：基于 batch_kpi_summary 按批次×维度×模式做全局汇总，字段按维度适用性输出';

-- 最新批次便捷视图：每个 dimension × pattern_type 选择最大 batch_id 的聚合
CREATE OR REPLACE VIEW highway.v_kpi_overview_latest AS
WITH latest AS (
    SELECT dimension, pattern_type, MAX(batch_id) AS batch_id
    FROM highway.batch_kpi_summary
    GROUP BY dimension, pattern_type
)
SELECT v.*
FROM highway.v_kpi_overview_aggregate v
JOIN latest l
  ON v.dimension = l.dimension
 AND v.pattern_type = l.pattern_type
 AND v.batch_id = l.batch_id;

COMMENT ON VIEW highway.v_kpi_overview_latest IS '首页总览轻量聚合（最新批次）：按维度×模式选择最大batch_id的全局汇总';


