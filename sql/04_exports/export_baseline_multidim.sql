-- =====================================================================
-- Export Multidimensional Baseline Data to JSON (v0.7.0)
-- =====================================================================
-- Purpose: Export Gantry/Section/Route/Demonstration/Network data for frontend
-- Version: v0.7.0
-- Created: 2025-10-05
-- Output: JSON files for web/monitoring/ pages
-- =====================================================================

\echo '==================== Exporting Multidimensional Baseline Data ===================='

-- Set output format
\pset format unaligned
\pset fieldsep ','
\pset tuples_only on

-- =====================================================================
-- 1. Export Gantry Layer Data
-- =====================================================================

\echo ''
\echo '[1/7] Exporting Gantry layer data...'

\o output/data/gantry_baseline.json
SELECT json_build_object(
    'metadata', json_build_object(
        'export_time', CURRENT_TIMESTAMP,
        'total_gantries', COUNT(DISTINCT gantry_id),
        'total_batches', COUNT(DISTINCT baseline_batch_id),
        'data_version', 'v0.7.0'
    ),
    'data', json_agg(
        json_build_object(
            'gantry_id', gantry_id,
            'batch_id', baseline_batch_id,
            'pattern_type', pattern_type,
            'hour', hour,
            'mean_flow', ROUND((mean_flow * 12)::numeric, 2),  -- 5分钟流量 × 12 = 小时流量
            'p85_flow', ROUND((p85_flow * 12)::numeric, 2),
            'avg_speed', avg_speed,
            'truck_ratio', truck_ratio
        ) ORDER BY baseline_batch_id, gantry_id, pattern_type, hour
    )
)
FROM highway.baseline_gantry_hourly;

\o

\echo '  ✓ Exported: output/data/gantry_baseline.json'

-- =====================================================================
-- 2. Export Section Layer Data
-- =====================================================================

\echo ''
\echo '[2/7] Exporting Section layer data...'

\o output/data/section_baseline.json
SELECT json_build_object(
    'metadata', json_build_object(
        'export_time', CURRENT_TIMESTAMP,
        'total_sections', COUNT(DISTINCT section_id),
        'total_batches', COUNT(DISTINCT baseline_batch_id)
    ),
    'data', json_agg(
        json_build_object(
            'section_id', section_id,
            'route_code', route_code,
            'batch_id', baseline_batch_id,
            'pattern_type', pattern_type,
            'hour', hour,
            'mean_flow', ROUND((mean_flow * 12)::numeric, 2),  -- 5分钟流量 × 12 = 小时流量
            'mean_speed', mean_speed,
            'truck_ratio', truck_ratio,
            'sample_count', sample_count
        ) ORDER BY baseline_batch_id, section_id, pattern_type, hour
    )
)
FROM highway.baseline_section_hourly;

\o

\echo '  ✓ Exported: output/data/section_baseline.json'

-- =====================================================================
-- 3. Export Route Layer Data
-- =====================================================================

\echo ''
\echo '[3/7] Exporting Route layer data...'

\o output/data/route_baseline.json
SELECT json_build_object(
    'metadata', json_build_object(
        'export_time', CURRENT_TIMESTAMP,
        'total_routes', COUNT(DISTINCT route_code),
        'total_batches', COUNT(DISTINCT baseline_batch_id)
    ),
    'data', json_agg(
        json_build_object(
            'route_code', route_code,
            'batch_id', baseline_batch_id,
            'pattern_type', pattern_type,
            'hour', hour,
            'mean_flow', ROUND((mean_flow * 12)::numeric, 2),  -- 5分钟流量 × 12 = 小时流量
            'mean_speed', mean_speed,
            'truck_ratio', truck_ratio,
            'gantry_count', gantry_count,
            'sample_count', sample_count
        ) ORDER BY baseline_batch_id, route_code, pattern_type, hour
    )
)
FROM highway.baseline_route_hourly;

\o

\echo '  ✓ Exported: output/data/route_baseline.json'

-- =====================================================================
-- 4. Export Demonstration Layer Data
-- =====================================================================

\echo ''
\echo '[4/7] Exporting Demonstration layer data...'

\o output/data/demonstration_baseline.json
SELECT json_build_object(
    'metadata', json_build_object(
        'export_time', CURRENT_TIMESTAMP,
        'total_demonstrations', COUNT(DISTINCT demonstration_id),
        'total_batches', COUNT(DISTINCT baseline_batch_id)
    ),
    'data', json_agg(
        json_build_object(
            'demonstration_id', demonstration_id,
            'demonstration_name', demonstration_name,
            'route_code', route_code,
            'batch_id', baseline_batch_id,
            'pattern_type', pattern_type,
            'hour', hour,
            'mean_flow', ROUND((mean_flow * 12)::numeric, 2),  -- 5分钟流量 × 12 = 小时流量
            'mean_speed', mean_speed,
            'truck_ratio', truck_ratio,
            'gantry_count', gantry_count
        ) ORDER BY baseline_batch_id, demonstration_id, pattern_type, hour
    )
)
FROM highway.baseline_demonstration_hourly;

\o

\echo '  ✓ Exported: output/data/demonstration_baseline.json'

-- =====================================================================
-- 5. Export Network Layer Summary
-- =====================================================================

\echo ''
\echo '[5/7] Exporting Network layer summary...'

\o output/data/network_summary.json
SELECT json_build_object(
    'metadata', json_build_object(
        'export_time', CURRENT_TIMESTAMP,
        'total_batches', COUNT(DISTINCT baseline_batch_id)
    ),
    'data', json_agg(
        json_build_object(
            'batch_id', baseline_batch_id,
            'network_id', network_id,
            'pattern_type', pattern_type,
            'hour', hour,
            'mean_flow', mean_flow,
            'avg_speed', avg_speed,
            'truck_ratio', truck_ratio
        ) ORDER BY baseline_batch_id, network_id, pattern_type, hour
    )
)
FROM highway.baseline_network_hourly;

\o

\echo '  ✓ Exported: output/data/network_summary.json'

-- =====================================================================
-- 6. Export Batch Metadata
-- =====================================================================

\echo ''
\echo '[6/7] Exporting Batch metadata...'

\o output/data/batch_metadata.json
SELECT json_build_object(
    'metadata', json_build_object(
        'export_time', CURRENT_TIMESTAMP,
        'total_batches', COUNT(*)
    ),
    'batches', json_agg(
        json_build_object(
            'batch_id', baseline_batch_id,
            'start_time', baseline_start_time,
            'end_time', baseline_end_time,
            'gantry_records', gantry_records,
            'process_status', highway_process_status,
            'data_quality_score', data_quality_score
        ) ORDER BY baseline_batch_id
    )
)
FROM highway.baseline_metadata;

\o

\echo '  ✓ Exported: output/data/batch_metadata.json'

-- =====================================================================
-- 7. Export Dimension Info (Gantry/Section/Route mapping)
-- =====================================================================

\echo ''
\echo '[7/7] Exporting Dimension info...'

\o output/data/dimension_info.json
SELECT json_build_object(
    'gantries', (
        SELECT json_agg(
            json_build_object(
                'gantry_id', gantry_id,
                'gantry_name', gantry_name,
                'route_code', route_code,
                'section_code', section_code,
                'demonstration_id', demonstration_id,
                'lng', lng_84,
                'lat', lat_84
            )
        )
        FROM dim.point_gantry
        WHERE section_code IS NOT NULL
    ),
    'sections', (
        SELECT json_agg(section_info)
        FROM (
            SELECT DISTINCT section_code, route_code, section_name
            FROM dim.point_gantry
            WHERE section_code IS NOT NULL
        ) s,
        LATERAL (
            SELECT json_build_object(
                'section_id', s.section_code,
                'route_code', s.route_code,
                'section_name', s.section_name
            ) AS section_info
        ) si
    ),
    'routes', (
        SELECT json_agg(json_build_object(
            'route_code', route_code
        ))
        FROM dim.dim_route_codes
    ),
    'demonstrations', (
        SELECT json_agg(demo_info)
        FROM (
            SELECT DISTINCT demonstration_id, demonstration_route_name, demonstration_route_code
            FROM dim.point_gantry
            WHERE demonstration_id IS NOT NULL
        ) d,
        LATERAL (
            SELECT json_build_object(
                'demonstration_id', d.demonstration_id,
                'demonstration_name', d.demonstration_route_name,
                'route_code', d.demonstration_route_code
            ) AS demo_info
        ) di
    )
);

\o

\echo '  ✓ Exported: output/data/dimension_info.json'

-- Reset output
\pset format aligned
\pset fieldsep '|'
\pset tuples_only off

\echo ''
\echo '==================== Export Complete ===================='
\echo ''
\echo 'Generated files:'
\echo '  1. output/data/gantry_baseline.json'
\echo '  2. output/data/section_baseline.json'
\echo '  3. output/data/route_baseline.json'
\echo '  4. output/data/demonstration_baseline.json'
\echo '  5. output/data/network_summary.json'
\echo '  6. output/data/batch_metadata.json'
\echo '  7. output/data/dimension_info.json'
\echo ''
\echo 'Next steps:'
\echo '  1. Copy JSON files to web/monitoring/data/'
\echo '  2. Update frontend pages to consume these APIs'
\echo ''
