-- =============================================================================
-- Phase 3A: 导出趋势可视化数据为JSON (完整版 v2.0)
-- =============================================================================
-- 文件: sql/04_exports/export_phase3_trend_data_v2.sql
-- 版本: v2.0
-- 创建日期: 2025-10-04
-- 说明: 导出4层级完整趋势数据 + 节点类型 + 路段路线信息
-- =============================================================================

\echo '==================== Exporting Phase 3A Trend Data (Full 4 Levels) ===================='

-- 设置输出格式
\t on
\a

-- ============================================================================
-- 1. 导出Network层数据 (5个单元, 全部14批次)
-- ============================================================================
\echo ''
\echo '[1/6] Exporting Network layer trend data...'
\o 'd:/projects/homds/web/monitoring/data_network_trend.js'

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

\echo '✓ Network data exported (all 5 units, 14 batches)'

-- ============================================================================
-- 2. 导出Facility层数据 (前30个单元, 全部14批次)
-- ============================================================================
\echo ''
\echo '[2/6] Exporting Facility layer trend data (top 30 units, all 14 batches)...'
\o 'd:/projects/homds/web/monitoring/data_facility_trend.js'

WITH top_facilities AS (
    SELECT DISTINCT facility_id
    FROM highway.baseline_facility_hourly
    ORDER BY facility_id
    LIMIT 30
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

\echo '✓ Facility data exported (30 units, all 14 batches)'

-- ============================================================================
-- 3. 导出Node层数据 (特定类型前20个单元, 全部14批次)
-- ============================================================================
\echo ''
\echo '[3/6] Exporting Node layer trend data (filtered by type, all 14 batches)...'
\o 'd:/projects/homds/web/monitoring/data_node_trend.js'

WITH max_batch_count AS (
    -- 获取最大批次数
    SELECT COUNT(DISTINCT baseline_batch_id) AS max_batches
    FROM highway.baseline_node_hourly
),
nodes_in_all_batches AS (
    -- 选择在所有批次中都存在的节点
    SELECT unit_id, node_type
    FROM (
        SELECT unit_id, node_type, COUNT(DISTINCT baseline_batch_id) AS batch_count
        FROM highway.baseline_node_hourly
        WHERE node_type IN ('lane_increase', 'lane_decrease', 'diverging', 'merging', 'entrance', 'exit')
        GROUP BY unit_id, node_type
    ) t, max_batch_count
    WHERE batch_count = max_batches
),
filtered_nodes AS (
    SELECT unit_id, node_type,
           CASE node_type
               WHEN 'lane_increase' THEN 1
               WHEN 'lane_decrease' THEN 2
               WHEN 'diverging' THEN 3
               WHEN 'merging' THEN 4
               WHEN 'entrance' THEN 5
               WHEN 'exit' THEN 6
           END AS type_order
    FROM nodes_in_all_batches
    ORDER BY type_order, unit_id
    LIMIT 20
)
SELECT 'const nodeTrendData = ' ||
    json_agg(
        json_build_object(
            'baseline_batch_id', baseline_batch_id,
            'unit_id', unit_id,
            'node_type', node_type,
            'pattern_type', pattern_type,
            'hour', hour,
            'mean_flow', ROUND(mean_flow::NUMERIC, 2),
            'median_flow', ROUND(median_flow::NUMERIC, 2),
            'p85_flow', ROUND(p85_flow::NUMERIC, 2),
            'p95_flow', ROUND(p95_flow::NUMERIC, 2)
        )
        ORDER BY baseline_batch_id, unit_id, pattern_type, hour
    )::TEXT || ';'
FROM highway.baseline_node_hourly
WHERE unit_id IN (SELECT unit_id FROM filtered_nodes);

\o

\echo '✓ Node data exported (20 units filtered by type, all 14 batches)'

-- ============================================================================
-- 4. 导出Edge层数据 (每条路线前5个单元, 全部14批次)
-- ============================================================================
\echo ''
\echo '[4/6] Exporting Edge layer trend data (grouped by route, all 14 batches)...'
\o 'd:/projects/homds/web/monitoring/data_edge_trend.js'

WITH max_batch_count AS (
    -- 获取最大批次数
    SELECT COUNT(DISTINCT baseline_batch_id) AS max_batches
    FROM highway.baseline_edge_hourly
),
edges_in_all_batches AS (
    -- 选择在所有批次中都存在的路段
    SELECT edge_id, route_code
    FROM (
        SELECT edge_id, route_code, COUNT(DISTINCT baseline_batch_id) AS batch_count
        FROM highway.baseline_edge_hourly
        GROUP BY edge_id, route_code
    ) t, max_batch_count
    WHERE batch_count = max_batches
),
top_edges_per_route AS (
    SELECT edge_id, route_code,
           ROW_NUMBER() OVER (PARTITION BY route_code ORDER BY edge_id) AS rn
    FROM edges_in_all_batches
)
SELECT 'const edgeTrendData = ' ||
    json_agg(
        json_build_object(
            'baseline_batch_id', baseline_batch_id,
            'edge_id', edge_id,
            'route_code', route_code,
            'pattern_type', pattern_type,
            'hour', hour,
            'mean_flow', ROUND(mean_flow::NUMERIC, 2),
            'median_flow', ROUND(median_flow::NUMERIC, 2),
            'p85_flow', ROUND(p85_flow::NUMERIC, 2),
            'p95_flow', ROUND(p95_flow::NUMERIC, 2)
        )
        ORDER BY baseline_batch_id, route_code, edge_id, pattern_type, hour
    )::TEXT || ';'
FROM highway.baseline_edge_hourly
WHERE edge_id IN (
    SELECT edge_id FROM top_edges_per_route WHERE rn <= 5
);

\o

\echo '✓ Edge data exported (5 units per route, all 14 batches)'

-- ============================================================================
-- 5. 导出单元列表 (包含节点类型和路段路线信息)
-- ============================================================================
\echo ''
\echo '[5/6] Exporting unit lists with metadata...'
\o 'd:/projects/homds/web/monitoring/data_unit_lists.js'

SELECT 'const unitLists = {' || E'\n' ||
    '  network: ' || (
        SELECT json_agg(json_build_object('id', network_id, 'name', network_id))::TEXT
        FROM (SELECT DISTINCT network_id FROM highway.baseline_network_hourly ORDER BY network_id) t
    ) || ',' || E'\n' ||
    '  facility: ' || (
        SELECT json_agg(json_build_object('id', facility_id, 'name', facility_id))::TEXT
        FROM (
            SELECT DISTINCT facility_id
            FROM highway.baseline_facility_hourly
            ORDER BY facility_id
            LIMIT 50
        ) t
    ) || ',' || E'\n' ||
    '  node: ' || (
        SELECT json_agg(
            json_build_object(
                'id', unit_id,
                'name', unit_id,
                'type', node_type,
                'typeLabel', CASE node_type
                    WHEN 'lane_increase' THEN '车道增多'
                    WHEN 'lane_decrease' THEN '车道减少'
                    WHEN 'diverging' THEN '分流'
                    WHEN 'merging' THEN '合流'
                    WHEN 'entrance' THEN '入口'
                    WHEN 'exit' THEN '出口'
                    ELSE node_type
                END
            )
        )::TEXT
        FROM (
            SELECT unit_id, node_type,
                   CASE node_type
                       WHEN 'lane_increase' THEN 1
                       WHEN 'lane_decrease' THEN 2
                       WHEN 'diverging' THEN 3
                       WHEN 'merging' THEN 4
                       WHEN 'entrance' THEN 5
                       WHEN 'exit' THEN 6
                   END AS type_order
            FROM (
                -- 只选择在所有批次中都存在的节点
                WITH max_batch_count AS (
                    SELECT COUNT(DISTINCT baseline_batch_id) AS max_batches
                    FROM highway.baseline_node_hourly
                )
                SELECT unit_id, node_type
                FROM (
                    SELECT unit_id, node_type, COUNT(DISTINCT baseline_batch_id) AS batch_count
                    FROM highway.baseline_node_hourly
                    WHERE node_type IN ('lane_increase', 'lane_decrease', 'diverging', 'merging', 'entrance', 'exit')
                    GROUP BY unit_id, node_type
                ) t1, max_batch_count
                WHERE batch_count = max_batches
            ) t2
            ORDER BY type_order, unit_id
            LIMIT 100
        ) t
    ) || ',' || E'\n' ||
    '  edge: ' || (
        SELECT json_agg(
            json_build_object(
                'id', edge_id,
                'name', edge_id,
                'route', route_code,
                'routeLabel', route_code
            )
        )::TEXT
        FROM (
            WITH max_batch_count AS (
                SELECT COUNT(DISTINCT baseline_batch_id) AS max_batches
                FROM highway.baseline_edge_hourly
            ),
            edges_in_all_batches AS (
                -- 只选择在所有批次中都存在的路段
                SELECT edge_id, route_code
                FROM (
                    SELECT edge_id, route_code, COUNT(DISTINCT baseline_batch_id) AS batch_count
                    FROM highway.baseline_edge_hourly
                    GROUP BY edge_id, route_code
                ) t, max_batch_count
                WHERE batch_count = max_batches
            ),
            top_edges_per_route AS (
                SELECT edge_id, route_code,
                       ROW_NUMBER() OVER (PARTITION BY route_code ORDER BY edge_id) AS rn
                FROM edges_in_all_batches
            )
            SELECT edge_id, route_code
            FROM top_edges_per_route
            WHERE rn <= 20
            ORDER BY route_code, edge_id
        ) t
    ) || E'\n' ||
    '};' || E'\n\n' ||
    '// 单元数量统计' || E'\n' ||
    'const unitCounts = {' || E'\n' ||
    '  network: ' || (SELECT COUNT(DISTINCT network_id) FROM highway.baseline_network_hourly) || ',' || E'\n' ||
    '  facility: ' || (
        SELECT COUNT(DISTINCT facility_id)
        FROM highway.baseline_facility_hourly
    ) || ',' || E'\n' ||
    '  node: ' || (
        WITH max_batch_count AS (
            SELECT COUNT(DISTINCT baseline_batch_id) AS max_batches
            FROM highway.baseline_node_hourly
        )
        SELECT COUNT(DISTINCT unit_id)
        FROM (
            SELECT unit_id, COUNT(DISTINCT baseline_batch_id) AS batch_count
            FROM highway.baseline_node_hourly
            WHERE node_type IN ('lane_increase', 'lane_decrease', 'diverging', 'merging', 'entrance', 'exit')
            GROUP BY unit_id
        ) t, max_batch_count
        WHERE batch_count = max_batches
    ) || ',' || E'\n' ||
    '  edge: ' || (
        WITH max_batch_count AS (
            SELECT COUNT(DISTINCT baseline_batch_id) AS max_batches
            FROM highway.baseline_edge_hourly
        )
        SELECT COUNT(DISTINCT edge_id)
        FROM (
            SELECT edge_id, COUNT(DISTINCT baseline_batch_id) AS batch_count
            FROM highway.baseline_edge_hourly
            GROUP BY edge_id
        ) t, max_batch_count
        WHERE batch_count = max_batches
    ) || E'\n' ||
    '};' || E'\n\n' ||
    '// 节点类型统计' || E'\n' ||
    'const nodeTypeStats = ' || (
        SELECT json_object_agg(
            node_type,
            json_build_object(
                'count', cnt,
                'label', CASE node_type
                    WHEN 'lane_increase' THEN '车道增多'
                    WHEN 'lane_decrease' THEN '车道减少'
                    WHEN 'diverging' THEN '分流'
                    WHEN 'merging' THEN '合流'
                    WHEN 'entrance' THEN '入口'
                    WHEN 'exit' THEN '出口'
                    ELSE node_type
                END
            )
        )::TEXT
        FROM (
            WITH max_batch_count AS (
                SELECT COUNT(DISTINCT baseline_batch_id) AS max_batches
                FROM highway.baseline_node_hourly
            )
            SELECT node_type, COUNT(DISTINCT unit_id) AS cnt
            FROM (
                SELECT unit_id, node_type, COUNT(DISTINCT baseline_batch_id) AS batch_count
                FROM highway.baseline_node_hourly
                WHERE node_type IN ('lane_increase', 'lane_decrease', 'diverging', 'merging', 'entrance', 'exit')
                GROUP BY unit_id, node_type
            ) t, max_batch_count
            WHERE batch_count = max_batches
            GROUP BY node_type
        ) t
    ) || ';' || E'\n\n' ||
    '// 路段路线统计' || E'\n' ||
    'const edgeRouteStats = ' || (
        SELECT json_object_agg(
            route_code,
            json_build_object(
                'count', cnt,
                'label', route_code
            )
        )::TEXT
        FROM (
            WITH max_batch_count AS (
                SELECT COUNT(DISTINCT baseline_batch_id) AS max_batches
                FROM highway.baseline_edge_hourly
            )
            SELECT route_code, COUNT(DISTINCT edge_id) AS cnt
            FROM (
                SELECT edge_id, route_code, COUNT(DISTINCT baseline_batch_id) AS batch_count
                FROM highway.baseline_edge_hourly
                GROUP BY edge_id, route_code
            ) t, max_batch_count
            WHERE batch_count = max_batches
            GROUP BY route_code
        ) t
    ) || ';';

\o

\echo '✓ Unit lists exported with type and route metadata'

-- ============================================================================
-- 6. 导出可用批次列表 (不同层级可用批次不同)
-- ============================================================================
\echo ''
\echo '[6/6] Exporting available batches per layer...'
\o 'd:/projects/homds/web/monitoring/data_batch_lists.js'

SELECT 'const availableBatches = {' || E'\n' ||
    '  network: ' || (
        SELECT json_agg(baseline_batch_id ORDER BY baseline_batch_id)::TEXT
        FROM (SELECT DISTINCT baseline_batch_id FROM highway.baseline_network_hourly) t
    ) || ',' || E'\n' ||
    '  facility: ' || (
        SELECT json_agg(baseline_batch_id ORDER BY baseline_batch_id)::TEXT
        FROM (
            SELECT DISTINCT baseline_batch_id
            FROM highway.baseline_facility_hourly
        ) t
    ) || ',' || E'\n' ||
    '  node: ' || (
        SELECT json_agg(baseline_batch_id ORDER BY baseline_batch_id)::TEXT
        FROM (
            SELECT DISTINCT baseline_batch_id
            FROM highway.baseline_node_hourly
        ) t
    ) || ',' || E'\n' ||
    '  edge: ' || (
        SELECT json_agg(baseline_batch_id ORDER BY baseline_batch_id)::TEXT
        FROM (
            SELECT DISTINCT baseline_batch_id
            FROM highway.baseline_edge_hourly
        ) t
    ) || E'\n' ||
    '};';

\o

\echo '✓ Available batches per layer exported'

\echo ''
\echo '==================== Export Complete ===================='
\echo ''
\echo 'Generated files:'
\echo '  - data_network_trend.js    (5 units, 14 batches)'
\echo '  - data_facility_trend.js   (30 units, 14 batches)'
\echo '  - data_node_trend.js       (20 units, 14 batches, filtered by type)'
\echo '  - data_edge_trend.js       (25 units, 14 batches, grouped by route)'
\echo '  - data_unit_lists.js       (with node type & edge route metadata)'
\echo '  - data_batch_lists.js      (14 batches per layer)'
\echo ''
\echo 'Include these files in HTML with:'
\echo '  <script src="data_network_trend.js"></script>'
\echo '  <script src="data_facility_trend.js"></script>'
\echo '  <script src="data_node_trend.js"></script>'
\echo '  <script src="data_edge_trend.js"></script>'
\echo '  <script src="data_unit_lists.js"></script>'
\echo '  <script src="data_batch_lists.js"></script>'
\echo ''
