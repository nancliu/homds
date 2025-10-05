-- =============================================================================
-- Phase 3A: 导出趋势可视化数据为JSON
-- =============================================================================
-- 文件: sql/04_exports/export_phase3_trend_data.sql
-- 版本: v1.0
-- 创建日期: 2025-10-03
-- 说明: 导出baseline数据供前端可视化使用
-- =============================================================================

\echo '==================== Exporting Phase 3A Trend Data ===================='

-- 设置输出格式
\t on
\a

-- 导出Network层数据
\echo ''
\echo 'Exporting Network layer data...'
\o 'd:/projects/homds/output/reports/data_network_trend.js'

SELECT 'const networkTrendData = ' ||
    json_agg(
        json_build_object(
            'baseline_batch_id', baseline_batch_id,
            'network_id', network_id,
            'pattern_type', pattern_type,
            'hour', hour,
            'mean_flow', ROUND(mean_flow::NUMERIC, 2),
            'median_flow', ROUND(median_flow::NUMERIC, 2),
            'p85_flow', ROUND(p85_flow::NUMERIC, 2),
            'p95_flow', ROUND(p95_flow::NUMERIC, 2)
        )
        ORDER BY baseline_batch_id, network_id, pattern_type, hour
    )::TEXT || ';'
FROM highway.baseline_network_hourly;

\o

\echo '✓ Network data exported to data_network_trend.js'

-- 导出Facility层数据（前20个单元）
\echo ''
\echo 'Exporting Facility layer data (top 20 units)...'
\o 'd:/projects/homds/output/reports/data_facility_trend.js'

WITH top_facilities AS (
    SELECT DISTINCT facility_id
    FROM highway.baseline_facility_hourly
    ORDER BY facility_id
    LIMIT 20
)
SELECT 'const facilityTrendData = ' ||
    json_agg(
        json_build_object(
            'baseline_batch_id', baseline_batch_id,
            'facility_id', facility_id,
            'pattern_type', pattern_type,
            'hour', hour,
            'mean_flow', ROUND(mean_flow::NUMERIC, 2),
            'median_flow', ROUND(median_flow::NUMERIC, 2),
            'p85_flow', ROUND(p85_flow::NUMERIC, 2),
            'p95_flow', ROUND(p95_flow::NUMERIC, 2)
        )
        ORDER BY baseline_batch_id, facility_id, pattern_type, hour
    )::TEXT || ';'
FROM highway.baseline_facility_hourly
WHERE facility_id IN (SELECT facility_id FROM top_facilities);

\o

\echo '✓ Facility data exported to data_facility_trend.js'

-- 导出单元列表（包含所有4个层级）
\echo ''
\echo 'Exporting unit lists (all 4 spatial levels)...'
\o 'd:/projects/homds/output/reports/data_unit_lists.js'

SELECT 'const unitLists = {' || E'\n' ||
    '  network: ' || (
        SELECT json_agg(json_build_object('id', network_id, 'name', network_id))::TEXT
        FROM (SELECT DISTINCT network_id FROM highway.baseline_network_hourly ORDER BY network_id) t
    ) || ',' || E'\n' ||
    '  facility: ' || (
        SELECT json_agg(json_build_object('id', facility_id, 'name', facility_id))::TEXT
        FROM (SELECT DISTINCT facility_id FROM highway.baseline_facility_hourly ORDER BY facility_id LIMIT 50) t
    ) || ',' || E'\n' ||
    '  node: ' || (
        SELECT json_agg(json_build_object('id', unit_id, 'name', unit_id))::TEXT
        FROM (SELECT DISTINCT unit_id FROM highway.baseline_node_hourly ORDER BY unit_id LIMIT 50) t
    ) || ',' || E'\n' ||
    '  edge: ' || (
        SELECT json_agg(json_build_object('id', edge_id, 'name', edge_id))::TEXT
        FROM (SELECT DISTINCT edge_id FROM highway.baseline_edge_hourly ORDER BY edge_id LIMIT 50) t
    ) || E'\n' ||
    '};' || E'\n\n' ||
    '// 单元数量统计' || E'\n' ||
    'const unitCounts = {' || E'\n' ||
    '  network: ' || (SELECT COUNT(DISTINCT network_id) FROM highway.baseline_network_hourly) || ',' || E'\n' ||
    '  facility: ' || (SELECT COUNT(DISTINCT facility_id) FROM highway.baseline_facility_hourly) || ',' || E'\n' ||
    '  node: ' || (SELECT COUNT(DISTINCT unit_id) FROM highway.baseline_node_hourly) || ',' || E'\n' ||
    '  edge: ' || (SELECT COUNT(DISTINCT edge_id) FROM highway.baseline_edge_hourly) || E'\n' ||
    '};';

\o

\echo '✓ Unit lists exported to data_unit_lists.js'

\echo ''
\echo '==================== Export Complete ===================='
\echo ''
\echo 'Generated files:'
\echo '  - data_network_trend.js'
\echo '  - data_facility_trend.js'
\echo '  - data_unit_lists.js'
\echo ''
\echo 'Include these files in HTML with:'
\echo '  <script src="data_network_trend.js"></script>'
\echo '  <script src="data_facility_trend.js"></script>'
\echo '  <script src="data_unit_lists.js"></script>'
\echo ''
