-- =============================================================================
-- Phase 3A: 批次对比与异常检测系统 - 视图创建
-- =============================================================================
-- 文件: sql/01_schema/12_create_phase3_views.sql
-- 版本: v1.0
-- 创建日期: 2025-10-03
-- 说明: 创建4个核心视图用于数据查询和分析
-- =============================================================================

\echo '==================== Phase 3A: Creating Views ===================='

-- -----------------------------------------------------------------------------
-- 视图1: v_multibatch_trend（多批次趋势）
-- 用途: 聚合所有批次，提供每个单元的历史趋势统计
-- -----------------------------------------------------------------------------

DROP VIEW IF EXISTS highway.v_multibatch_trend CASCADE;

CREATE OR REPLACE VIEW highway.v_multibatch_trend AS
SELECT
    unit_type,
    unit_id,
    pattern_type,
    hour,

    -- 聚合所有批次
    COUNT(DISTINCT baseline_batch_id) as batch_count,
    AVG(mean_flow) as avg_mean_flow,
    STDDEV(mean_flow) as stddev_mean_flow,
    MIN(mean_flow) as min_mean_flow,
    MAX(mean_flow) as max_mean_flow,

    -- Median趋势（P50）
    AVG(median_flow) as avg_median_flow,
    MIN(median_flow) as min_median_flow,
    MAX(median_flow) as max_median_flow,

    -- P85/P95趋势
    AVG(p85_flow) as avg_p85_flow,
    AVG(p95_flow) as avg_p95_flow,

    -- 简化趋势（最新 vs 最早）
    (MAX(mean_flow) - MIN(mean_flow)) / NULLIF(MIN(mean_flow), 0) * 100 as trend_pct,

    -- 变异系数（CV）
    STDDEV(mean_flow) / NULLIF(AVG(mean_flow), 0) as coefficient_variation

FROM (
    -- 4个主层级
    SELECT 'edge' as unit_type, edge_id as unit_id, baseline_batch_id, pattern_type, hour,
           mean_flow, median_flow, p85_flow, p95_flow
    FROM highway.baseline_edge_hourly

    UNION ALL

    SELECT 'node' as unit_type, unit_id, baseline_batch_id, pattern_type, hour,
           mean_flow, median_flow, p85_flow, p95_flow
    FROM highway.baseline_node_hourly

    UNION ALL

    SELECT 'facility' as unit_type, facility_id as unit_id, baseline_batch_id, pattern_type, hour,
           mean_flow, median_flow, p85_flow, p95_flow
    FROM highway.baseline_facility_hourly

    UNION ALL

    SELECT 'network' as unit_type, network_id as unit_id, baseline_batch_id, pattern_type, hour,
           mean_flow, median_flow, p85_flow, p95_flow
    FROM highway.baseline_network_hourly

    -- 可选：包含门架级详细数据（如需要，取消注释）
    -- UNION ALL
    -- SELECT 'gantry' as unit_type, gantry_id as unit_id, baseline_batch_id, pattern_type, hour,
    --        mean_flow, median_flow, p85_flow, p95_flow
    -- FROM highway.baseline_gantry_hourly
) all_baselines
GROUP BY unit_type, unit_id, pattern_type, hour;

COMMENT ON VIEW highway.v_multibatch_trend IS 'Phase 3A: 多批次趋势统计，用于识别长期增长/下降趋势';

\echo '  ✓ View created: highway.v_multibatch_trend'

-- -----------------------------------------------------------------------------
-- 视图2: v_batch_comparison_summary（批次对比摘要）
-- 用途: 汇总批次间对比的整体情况
-- -----------------------------------------------------------------------------

DROP VIEW IF EXISTS highway.v_batch_comparison_summary CASCADE;

CREATE OR REPLACE VIEW highway.v_batch_comparison_summary AS
SELECT
    current_batch_id,
    baseline_batch_id,
    unit_type,

    -- 整体统计
    COUNT(*) as total_comparisons,
    COUNT(*) FILTER (WHERE is_significant) as significant_count,
    ROUND(COUNT(*) FILTER (WHERE is_significant)::NUMERIC / COUNT(*) * 100, 2) as significant_pct,

    -- 变化方向统计
    COUNT(*) FILTER (WHERE change_category = 'very_high') as very_high_count,
    COUNT(*) FILTER (WHERE change_category = 'high') as high_count,
    COUNT(*) FILTER (WHERE change_category = 'normal') as normal_count,
    COUNT(*) FILTER (WHERE change_category = 'low') as low_count,
    COUNT(*) FILTER (WHERE change_category = 'very_low') as very_low_count,

    -- 平均变化
    ROUND(AVG(flow_change_pct)::NUMERIC, 2) as avg_change_pct,
    ROUND(MAX(flow_change_pct)::NUMERIC, 2) as max_increase_pct,
    ROUND(MIN(flow_change_pct)::NUMERIC, 2) as max_decrease_pct,
    ROUND(AVG(ABS(flow_change_pct))::NUMERIC, 2) as avg_abs_change_pct

FROM highway.batch_comparison
GROUP BY current_batch_id, baseline_batch_id, unit_type;

COMMENT ON VIEW highway.v_batch_comparison_summary IS 'Phase 3A: 批次对比摘要，汇总显著变化统计';

\echo '  ✓ View created: highway.v_batch_comparison_summary'

-- -----------------------------------------------------------------------------
-- 视图3: v_anomaly_hotspots（异常热点）
-- 用途: 识别需要关注的异常单元
-- -----------------------------------------------------------------------------

DROP VIEW IF EXISTS highway.v_anomaly_hotspots CASCADE;

CREATE OR REPLACE VIEW highway.v_anomaly_hotspots AS
SELECT
    batch_id,
    unit_type,
    unit_id,
    pattern_type,
    anomaly_level,
    severe_anomaly_hours,
    high_anomaly_hours,
    low_anomaly_hours,
    max_z_score,
    min_z_score,
    max_positive_deviation_pct,
    max_negative_deviation_pct,

    -- 异常评分（用于排序）
    (severe_anomaly_hours * 10 + high_anomaly_hours * 5 + low_anomaly_hours * 2) as anomaly_score,

    -- 异常占比
    ROUND((severe_anomaly_hours + high_anomaly_hours + low_anomaly_hours)::NUMERIC / NULLIF(total_hours, 0) * 100, 2) as anomaly_pct

FROM highway.anomaly_summary
WHERE anomaly_level >= 1  -- 排除完全正常的单元
ORDER BY anomaly_score DESC, anomaly_level DESC;

COMMENT ON VIEW highway.v_anomaly_hotspots IS 'Phase 3A: 异常热点排名，识别需关注的问题单元';

\echo '  ✓ View created: highway.v_anomaly_hotspots'

-- -----------------------------------------------------------------------------
-- 视图4: v_batch_metadata（批次元数据）
-- 用途: 提供批次基本信息和质量评估
-- -----------------------------------------------------------------------------

DROP VIEW IF EXISTS highway.v_batch_metadata CASCADE;

CREATE OR REPLACE VIEW highway.v_batch_metadata AS
WITH batch_stats AS (
    SELECT
        'edge' as unit_type,
        baseline_batch_id,
        COUNT(*) as record_count,
        COUNT(DISTINCT edge_id) as unit_count,
        AVG(mean_flow) as avg_flow,  -- 使用mean_flow作为数据质量参考
        MIN(created_at) as first_record_time,
        MAX(created_at) as last_record_time
    FROM highway.baseline_edge_hourly
    GROUP BY baseline_batch_id

    UNION ALL

    SELECT
        'node' as unit_type,
        baseline_batch_id,
        COUNT(*) as record_count,
        COUNT(DISTINCT unit_id) as unit_count,
        AVG(mean_flow) as avg_flow,
        MIN(created_at) as first_record_time,
        MAX(created_at) as last_record_time
    FROM highway.baseline_node_hourly
    GROUP BY baseline_batch_id

    UNION ALL

    SELECT
        'facility' as unit_type,
        baseline_batch_id,
        COUNT(*) as record_count,
        COUNT(DISTINCT facility_id) as unit_count,
        AVG(mean_flow) as avg_flow,
        MIN(created_at) as first_record_time,
        MAX(created_at) as last_record_time
    FROM highway.baseline_facility_hourly
    GROUP BY baseline_batch_id

    UNION ALL

    SELECT
        'network' as unit_type,
        baseline_batch_id,
        COUNT(*) as record_count,
        COUNT(DISTINCT network_id) as unit_count,
        AVG(mean_flow) as avg_flow,
        MIN(created_at) as first_record_time,
        MAX(created_at) as last_record_time
    FROM highway.baseline_network_hourly
    GROUP BY baseline_batch_id
)
SELECT
    baseline_batch_id,
    MIN(first_record_time) as first_record_time,
    MAX(last_record_time) as last_record_time,

    -- 数据覆盖统计
    SUM(record_count) as total_records,
    SUM(CASE WHEN unit_type = 'edge' THEN unit_count ELSE 0 END) as edge_count,
    SUM(CASE WHEN unit_type = 'node' THEN unit_count ELSE 0 END) as node_count,
    SUM(CASE WHEN unit_type = 'facility' THEN unit_count ELSE 0 END) as facility_count,
    SUM(CASE WHEN unit_type = 'network' THEN unit_count ELSE 0 END) as network_count,

    -- 数据质量
    ROUND(AVG(avg_flow)::NUMERIC, 2) as avg_flow_all_layers,

    -- 质量评分（基于Edge数量和平均流量）
    CASE
        WHEN SUM(CASE WHEN unit_type = 'edge' THEN unit_count ELSE 0 END) >= 400
             AND AVG(avg_flow) > 80 THEN 'High'
        WHEN SUM(CASE WHEN unit_type = 'edge' THEN unit_count ELSE 0 END) >= 350
             AND AVG(avg_flow) > 50 THEN 'Medium'
        ELSE 'Low'
    END as quality_rating

FROM batch_stats
GROUP BY baseline_batch_id;

COMMENT ON VIEW highway.v_batch_metadata IS 'Phase 3A: 批次元数据，提供数据质量评估';

\echo '  ✓ View created: highway.v_batch_metadata'

-- -----------------------------------------------------------------------------
-- 验证视图创建
-- -----------------------------------------------------------------------------

\echo ''
\echo '==================== Verification ===================='

-- 列出所有视图
SELECT
    schemaname,
    viewname,
    viewowner
FROM pg_views
WHERE schemaname = 'highway'
  AND viewname LIKE 'v_%'
ORDER BY viewname;

-- 测试视图查询（样本数据）
\echo ''
\echo '==================== Sample Queries ===================='

-- 测试 v_batch_metadata
\echo ''
\echo 'Sample: v_batch_metadata (latest 5 batches)'
SELECT
    baseline_batch_id,
    total_records,
    edge_count,
    facility_count,
    quality_rating
FROM highway.v_batch_metadata
ORDER BY baseline_batch_id DESC
LIMIT 5;

\echo ''
\echo '==================== Phase 3A Views Created Successfully ===================='
\echo ''
\echo 'Next steps:'
\echo '  1. Run: psql -P pager=off -f sql/01_schema/13_create_phase3_functions.sql'
\echo ''
