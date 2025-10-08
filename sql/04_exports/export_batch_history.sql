-- ==========================================
-- 导出批次历程数据到JSON
-- ==========================================
-- 功能：导出批次分析结果供前端展示
-- 输出：output/data/batch_history.json
-- ==========================================

\t
\o 'output/data/batch_history.json'

SELECT jsonb_pretty(
    jsonb_build_object(
        'metadata', jsonb_build_object(
            'generated_at', CURRENT_TIMESTAMP,
            'total_batches', (SELECT COUNT(*) FROM highway.batch_baseline_overview),
            'data_source', 'dwd.dwd_flow_gantry + baseline.baseflow_pattern_gantry',
            'version', 'v0.7.0'
        ),
        'batches', (
            SELECT jsonb_agg(
                jsonb_build_object(
                    'batch_id', bbo.batch_id,
                    'batch_seq', bbo.batch_seq,

                    -- 基本信息
                    'basic', jsonb_build_object(
                        'gantry_count', bbo.gantry_count,
                        'total_records', bbo.total_records,
                        'pattern_count', bbo.pattern_count,
                        'earliest_time', bbo.earliest_time,
                        'latest_time', bbo.latest_time
                    ),

                    -- 流量统计
                    'flow', jsonb_build_object(
                        'total_mean_flow', ROUND(bbo.total_mean_flow, 2),
                        'avg_mean_flow', ROUND(bbo.avg_mean_flow, 2),
                        'avg_median_flow', ROUND(bbo.avg_median_flow, 2),
                        'avg_p85_flow', ROUND(bbo.avg_p85_flow, 2)
                    ),

                    -- 车型分布
                    'vehicle', jsonb_build_object(
                        'total_passenger', ROUND(bbo.total_passenger, 2),
                        'total_truck', ROUND(bbo.total_truck, 2),
                        'total_special', ROUND(bbo.total_special, 2),
                        'avg_truck_ratio', ROUND(bbo.avg_truck_ratio::numeric, 4)
                    ),

                    -- 质量指标
                    'quality', jsonb_build_object(
                        'zero_mean_records', bbo.zero_mean_records,
                        'zero_stddev_records', bbo.zero_stddev_records,
                        'low_sample_records', bbo.low_sample_records,
                        'zero_mean_pct', bbo.zero_mean_pct,
                        'low_sample_pct', bbo.low_sample_pct
                    ),

                    -- 趋势分析
                    'trend', jsonb_build_object(
                        'prev_flow', ROUND(bt.prev_flow, 2),
                        'flow_change_pct', bt.flow_change_pct,
                        'prev_truck_ratio', ROUND(bt.prev_truck_ratio::numeric, 4),
                        'truck_ratio_change_pct', bt.truck_ratio_change_pct,
                        'flow_ma3', ROUND(bt.flow_ma3, 2),
                        'truck_ratio_ma3', ROUND(bt.truck_ratio_ma3::numeric, 4),
                        'flow_volatility_level', bt.flow_volatility_level
                    ),

                    -- 质量评分
                    'score', jsonb_build_object(
                        'completeness_score', bqs.completeness_score,
                        'quality_score', bqs.quality_score,
                        'stability_score', bqs.stability_score,
                        'total_score', bqs.total_score,
                        'quality_grade', bqs.quality_grade
                    ),

                    -- DWD对比
                    'dwd_comparison', jsonb_build_object(
                        'dwd_gantry_count', bcdb.dwd_gantry_count,
                        'dwd_records', bcdb.dwd_records,
                        'dwd_baseline_ratio', bcdb.dwd_baseline_ratio,
                        'ratio_status', bcdb.ratio_status,
                        'dwd_avg_flow', bcdb.dwd_avg_flow,
                        'flow_diff_pct', bcdb.flow_diff_pct,
                        'dwd_truck_ratio', bcdb.dwd_truck_ratio,
                        'truck_ratio_diff_pct', bcdb.truck_ratio_diff_pct
                    )
                )
                ORDER BY bbo.batch_seq
            )
            FROM highway.batch_baseline_overview bbo
            LEFT JOIN highway.batch_trends bt ON bbo.batch_id = bt.batch_id
            LEFT JOIN highway.batch_quality_score bqs ON bbo.batch_id = bqs.batch_id
            LEFT JOIN highway.batch_comparison_dwd_baseline bcdb ON bbo.batch_id = bcdb.batch_id
        ),

        -- 汇总统计
        'summary', jsonb_build_object(
            'total_batches', (SELECT COUNT(*) FROM highway.batch_baseline_overview),
            'avg_gantry_count', (SELECT ROUND(AVG(gantry_count), 0) FROM highway.batch_baseline_overview),
            'avg_quality_score', (SELECT ROUND(AVG(total_score), 2) FROM highway.batch_quality_score),
            'excellent_batches', (SELECT COUNT(*) FROM highway.batch_quality_score WHERE quality_grade = 'excellent'),
            'good_batches', (SELECT COUNT(*) FROM highway.batch_quality_score WHERE quality_grade = 'good'),
            'fair_batches', (SELECT COUNT(*) FROM highway.batch_quality_score WHERE quality_grade = 'fair'),
            'poor_batches', (SELECT COUNT(*) FROM highway.batch_quality_score WHERE quality_grade = 'poor')
        )
    )
);

\o
\t

\echo '✓ Batch history data exported to: output/data/batch_history.json'
