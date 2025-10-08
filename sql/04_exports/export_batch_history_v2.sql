-- ==========================================
-- 批次历程数据导出 v2.0
-- ==========================================
-- 功能：导出4类数据的批次质量分析结果为JSON格式
-- 输出：output/data/batch_history.json
-- 日期：2025-10-06
-- ==========================================

\echo '导出批次历程数据 v2.0...'

\t
\o 'output/data/batch_history.json'

SELECT jsonb_pretty(
    jsonb_build_object(
        'metadata', jsonb_build_object(
            'version', '2.0',
            'generated_at', CURRENT_TIMESTAMP,
            'data_types', jsonb_build_array('gantry', 'tollsquare_on', 'tollsquare_off', 'od'),
            'batch_count', (SELECT COUNT(*) FROM highway.batch_quality_summary)
        ),

        'summary', jsonb_build_object(
            'total_batches', (SELECT COUNT(*) FROM highway.batch_quality_summary),
            'avg_gantry_quality', (SELECT ROUND(AVG(gantry_quality_score), 2) FROM highway.batch_quality_summary),
            'avg_tollsquare_on_quality', (SELECT ROUND(AVG(tollsquare_on_quality_score), 2) FROM highway.batch_quality_summary),
            'avg_tollsquare_off_quality', (SELECT ROUND(AVG(tollsquare_off_quality_score), 2) FROM highway.batch_quality_summary),
            'avg_od_quality', (SELECT ROUND(AVG(od_quality_score), 2) FROM highway.batch_quality_summary WHERE od_quality_score IS NOT NULL),
            'avg_overall_quality', (SELECT ROUND(AVG(overall_quality_score), 2) FROM highway.batch_quality_summary WHERE overall_quality_score IS NOT NULL),
            'duplicate_batches', (SELECT COUNT(*) FROM highway.batch_quality_summary WHERE is_duplicate_of_previous = TRUE)
        ),

        'batches', (
            SELECT jsonb_agg(
                jsonb_build_object(
                    'batch_id', batch_id,
                    'gantry', jsonb_build_object(
                        'dwd_count', dwd_gantry_count,
                        'baseline_count', baseline_gantry_count,
                        'avg_speed', dwd_avg_speed,
                        'speed_coverage', dwd_speed_coverage_pct,
                        'quality_score', gantry_quality_score
                    ),
                    'tollsquare_on', jsonb_build_object(
                        'dwd_count', tollsquare_on_dwd_count,
                        'baseline_count', tollsquare_on_baseline_count,
                        'quality_score', tollsquare_on_quality_score
                    ),
                    'tollsquare_off', jsonb_build_object(
                        'dwd_count', tollsquare_off_dwd_count,
                        'baseline_count', tollsquare_off_baseline_count,
                        'quality_score', tollsquare_off_quality_score
                    ),
                    'od', jsonb_build_object(
                        'dwd_records', dwd_od_pair_count,
                        'baseline_od_pairs', baseline_od_pair_count,
                        'quality_score', od_quality_score
                    ),
                    'overall_quality_score', overall_quality_score,
                    'is_duplicate', is_duplicate_of_previous
                ) ORDER BY batch_id
            )
            FROM highway.batch_quality_summary
        ),

        'gantry_details', (
            SELECT jsonb_agg(
                jsonb_build_object(
                    'batch_id', batch_id,
                    'dwd_records', dwd_records,
                    'dwd_gantry_count', dwd_gantry_count,
                    'dwd_avg_flow', dwd_avg_flow,
                    'dwd_truck_ratio', dwd_truck_ratio,
                    'dwd_avg_speed', dwd_avg_speed,
                    'baseline_records', baseline_records,
                    'baseline_gantry_count', baseline_gantry_count,
                    'baseline_avg_median', baseline_avg_median,
                    'baseline_avg_p85', baseline_avg_p85
                ) ORDER BY batch_id
            )
            FROM highway.batch_analysis_gantry
        ),

        'tollsquare_on_details', (
            SELECT jsonb_agg(
                jsonb_build_object(
                    'batch_id', batch_id,
                    'dwd_records', dwd_records,
                    'dwd_square_count', dwd_square_count,
                    'dwd_avg_flow', dwd_avg_flow,
                    'baseline_records', baseline_records,
                    'baseline_square_count', baseline_square_count,
                    'baseline_avg_median', baseline_avg_median,
                    'baseline_avg_p85', baseline_avg_p85
                ) ORDER BY batch_id
            )
            FROM highway.batch_analysis_tollsquare_on
        ),

        'tollsquare_off_details', (
            SELECT jsonb_agg(
                jsonb_build_object(
                    'batch_id', batch_id,
                    'dwd_records', dwd_records,
                    'dwd_square_count', dwd_square_count,
                    'dwd_avg_flow', dwd_avg_flow,
                    'baseline_records', baseline_records,
                    'baseline_square_count', baseline_square_count,
                    'baseline_avg_median', baseline_avg_median,
                    'baseline_avg_p85', baseline_avg_p85
                ) ORDER BY batch_id
            )
            FROM highway.batch_analysis_tollsquare_off
        ),

        'od_details', (
            SELECT jsonb_agg(
                jsonb_build_object(
                    'batch_id', batch_id,
                    'dwd_records', dwd_records,
                    'baseline_records', baseline_records,
                    'baseline_od_pair_count', baseline_od_pair_count,
                    'baseline_avg_median', baseline_avg_median,
                    'baseline_avg_travel_time', baseline_avg_travel_time
                ) ORDER BY batch_id
            )
            FROM highway.batch_analysis_od
        )
    )
);

\o
\t

\echo '✓ 批次历程数据已导出到 output/data/batch_history.json'
