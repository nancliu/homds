-- Export all batches with complete data for v0.7.0 advanced analysis
-- Includes: batch comparison, trend analysis, aggregated metrics

\timing
\o output/data/all_batches_complete.json

SELECT json_build_object(
    'metadata', json_build_object(
        'export_time', CURRENT_TIMESTAMP,
        'export_version', 'v0.7.0_complete',
        'total_batches', (SELECT COUNT(DISTINCT baseline_batch_id) FROM highway.baseline_gantry_hourly),
        'total_gantries', (SELECT COUNT(DISTINCT gantry_id) FROM highway.baseline_gantry_hourly),
        'dimensions', json_build_array('gantry', 'section', 'route', 'demonstration')
    ),

    -- Batch metadata with statistics
    'batches', (
        SELECT json_agg(batch_info)
        FROM (
            SELECT
                baseline_batch_id as batch_id,
                COUNT(DISTINCT gantry_id) as gantry_count,
                COUNT(*) as total_records,
                ROUND(AVG(mean_flow), 2) as avg_flow,
                ROUND(AVG(truck_ratio), 4) as avg_truck_ratio
            FROM highway.baseline_gantry_hourly
            GROUP BY baseline_batch_id
            ORDER BY baseline_batch_id
        ) batch_info
    ),

    -- Gantry dimension - all batches
    'gantry', (
        SELECT json_agg(gantry_data)
        FROM (
            SELECT
                g.gantry_id,
                g.baseline_batch_id as batch_id,
                g.pattern_type,
                g.hour,
                ROUND(g.mean_flow, 2) as mean_flow,
                ROUND(g.median_flow, 2) as median_flow,
                ROUND(g.p85_flow, 2) as p85_flow,
                ROUND(g.p95_flow, 2) as p95_flow,
                ROUND(g.truck_ratio, 4) as truck_ratio,
                COALESCE(ROUND(g.avg_speed, 2), 0) as avg_speed,
                g.sample_count
            FROM highway.baseline_gantry_hourly g
            ORDER BY g.baseline_batch_id, g.gantry_id, g.pattern_type, g.hour
        ) gantry_data
    ),

    -- Section dimension - all batches
    'section', (
        SELECT json_agg(section_data)
        FROM (
            SELECT
                s.section_id,
                s.route_code,
                s.baseline_batch_id as batch_id,
                s.pattern_type,
                s.hour,
                ROUND(s.mean_flow, 2) as mean_flow,
                ROUND(s.median_flow, 2) as median_flow,
                ROUND(s.p85_flow, 2) as p85_flow,
                ROUND(s.truck_ratio, 4) as truck_ratio,
                s.gantry_count
            FROM highway.baseline_section_hourly s
            ORDER BY s.baseline_batch_id, s.section_id, s.pattern_type, s.hour
        ) section_data
    ),

    -- Route dimension - all batches
    'route', (
        SELECT json_agg(route_data)
        FROM (
            SELECT
                r.route_code,
                r.baseline_batch_id as batch_id,
                r.pattern_type,
                r.hour,
                ROUND(r.mean_flow, 2) as mean_flow,
                ROUND(r.median_flow, 2) as median_flow,
                ROUND(r.p85_flow, 2) as p85_flow,
                ROUND(r.truck_ratio, 4) as truck_ratio,
                r.gantry_count
            FROM highway.baseline_route_hourly r
            ORDER BY r.baseline_batch_id, r.route_code, r.pattern_type, r.hour
        ) route_data
    ),

    -- Demonstration dimension - all batches
    'demonstration', (
        SELECT json_agg(demo_data)
        FROM (
            SELECT
                d.demonstration_id,
                d.baseline_batch_id as batch_id,
                d.pattern_type,
                d.hour,
                ROUND(d.mean_flow, 2) as mean_flow,
                ROUND(d.median_flow, 2) as median_flow,
                ROUND(d.p85_flow, 2) as p85_flow,
                ROUND(d.truck_ratio, 4) as truck_ratio,
                d.gantry_count
            FROM highway.baseline_demonstration_hourly d
            ORDER BY d.baseline_batch_id, d.demonstration_id, d.pattern_type, d.hour
        ) demo_data
    ),

    -- Aggregated metrics across batches (for multi-batch analysis)
    'aggregated_metrics', json_build_object(
        'gantry', (
            SELECT json_agg(agg)
            FROM (
                SELECT
                    gantry_id,
                    pattern_type,
                    hour,
                    COUNT(DISTINCT baseline_batch_id) as batch_count,
                    ROUND(AVG(mean_flow), 2) as avg_mean_flow,
                    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY mean_flow), 2) as median_mean_flow,
                    ROUND(PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY mean_flow), 2) as p85_mean_flow,
                    ROUND(STDDEV(mean_flow), 2) as stddev_mean_flow,
                    ROUND(AVG(truck_ratio), 4) as avg_truck_ratio
                FROM highway.baseline_gantry_hourly
                GROUP BY gantry_id, pattern_type, hour
                HAVING COUNT(DISTINCT baseline_batch_id) >= 3  -- At least 3 batches
            ) agg
        ),
        'section', (
            SELECT json_agg(agg)
            FROM (
                SELECT
                    section_id,
                    route_code,
                    pattern_type,
                    hour,
                    COUNT(DISTINCT baseline_batch_id) as batch_count,
                    ROUND(AVG(mean_flow), 2) as avg_mean_flow,
                    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY mean_flow), 2) as median_mean_flow,
                    ROUND(AVG(truck_ratio), 4) as avg_truck_ratio
                FROM highway.baseline_section_hourly
                GROUP BY section_id, route_code, pattern_type, hour
                HAVING COUNT(DISTINCT baseline_batch_id) >= 3
            ) agg
        ),
        'route', (
            SELECT json_agg(agg)
            FROM (
                SELECT
                    route_code,
                    pattern_type,
                    hour,
                    COUNT(DISTINCT baseline_batch_id) as batch_count,
                    ROUND(AVG(mean_flow), 2) as avg_mean_flow,
                    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY mean_flow), 2) as median_mean_flow,
                    ROUND(AVG(truck_ratio), 4) as avg_truck_ratio
                FROM highway.baseline_route_hourly
                GROUP BY route_code, pattern_type, hour
                HAVING COUNT(DISTINCT baseline_batch_id) >= 3
            ) agg
        )
    )
) as complete_data;

\o
\echo 'All batches data exported to output/data/all_batches_complete.json'
