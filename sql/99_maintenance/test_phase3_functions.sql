-- =============================================================================
-- Phase 3A: 核心函数单元测试
-- =============================================================================
-- 文件: sql/99_maintenance/test_phase3_functions.sql
-- 版本: v1.0
-- 创建日期: 2025-10-03
-- 说明: 测试Phase 3A核心函数的正确性
-- =============================================================================

\echo '==================== Phase 3A: Function Unit Tests ===================='
\echo ''
\echo 'Running unit tests for Phase 3A batch comparison and anomaly detection functions'
\echo ''

-- -----------------------------------------------------------------------------
-- Test 1: 单层批次对比函数测试
-- -----------------------------------------------------------------------------

\echo '=== Test 1: Single Layer Batch Comparison ==='
\echo ''

-- 测试Network层（数据量最小，快速验证）
\echo 'Test 1.1: Network layer batch comparison'
SELECT highway.calculate_batch_comparison_network('20250616_20250713', '20250609_20250706');

-- 验证记录数
\echo ''
\echo 'Verification: Record count should be 360 (5 units × 3 patterns × 24 hours)'
SELECT COUNT(*) as record_count,
       COUNT(DISTINCT unit_id) as unit_count,
       COUNT(DISTINCT pattern_type) as pattern_count
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
  AND baseline_batch_id = '20250609_20250706'
  AND unit_type = 'network';

-- 验证分类分布
\echo ''
\echo 'Verification: Category distribution'
SELECT change_category, COUNT(*) as count, is_significant
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
  AND baseline_batch_id = '20250609_20250706'
  AND unit_type = 'network'
GROUP BY change_category, is_significant
ORDER BY change_category;

-- 验证Z-score范围
\echo ''
\echo 'Verification: Z-score range (should be within [-10, 10])'
SELECT
    MIN(z_score) as min_z,
    MAX(z_score) as max_z,
    AVG(z_score) as avg_z,
    COUNT(*) FILTER (WHERE z_score IS NULL) as null_count,
    COUNT(*) FILTER (WHERE ABS(z_score) > 10) as extreme_count
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
  AND baseline_batch_id = '20250609_20250706'
  AND unit_type = 'network';

\echo ''
\echo '✓ Test 1 completed'
\echo ''

-- -----------------------------------------------------------------------------
-- Test 2: 异常汇总函数测试
-- -----------------------------------------------------------------------------

\echo '=== Test 2: Anomaly Summary Function ==='
\echo ''

-- 测试Network层异常汇总
\echo 'Test 2.1: Network layer anomaly summary'
SELECT highway.calculate_anomaly_summary_network('20250616_20250713', '20250609_20250706');

-- 验证汇总记录数
\echo ''
\echo 'Verification: Summary count should be 15 (5 units × 3 patterns)'
SELECT COUNT(*) as summary_count,
       COUNT(DISTINCT unit_id) as unit_count,
       COUNT(DISTINCT pattern_type) as pattern_count
FROM highway.anomaly_summary
WHERE batch_id = '20250616_20250713'
  AND unit_type = 'network';

-- 验证异常等级分布
\echo ''
\echo 'Verification: Anomaly level distribution'
SELECT anomaly_level, COUNT(*) as count
FROM highway.anomaly_summary
WHERE batch_id = '20250616_20250713'
  AND unit_type = 'network'
GROUP BY anomaly_level
ORDER BY anomaly_level;

-- 验证时段统计合理性
\echo ''
\echo 'Verification: Hour counts (total should be 24)'
SELECT
    MIN(total_hours) as min_hours,
    MAX(total_hours) as max_hours,
    AVG(total_hours) as avg_hours,
    COUNT(*) FILTER (WHERE total_hours != 24) as invalid_count
FROM highway.anomaly_summary
WHERE batch_id = '20250616_20250713'
  AND unit_type = 'network';

\echo ''
\echo '✓ Test 2 completed'
\echo ''

-- -----------------------------------------------------------------------------
-- Test 3: 全4层单批次对处理测试
-- -----------------------------------------------------------------------------

\echo '=== Test 3: All Layers Single Batch Pair ==='
\echo ''

-- 选择一个测试批次对（使用数据量适中的批次）
\echo 'Test 3.1: Processing batch pair 20250714_20250720 vs 20250616_20250713'
SELECT * FROM highway.calculate_single_batch_pair_all_layers(
    '20250714_20250720',
    '20250616_20250713'
);

-- 验证全4层记录数
\echo ''
\echo 'Verification: All 4 layers processed'
SELECT
    unit_type,
    COUNT(*) as record_count,
    COUNT(DISTINCT unit_id) as unit_count
FROM highway.batch_comparison
WHERE current_batch_id = '20250714_20250720'
  AND baseline_batch_id = '20250616_20250713'
GROUP BY unit_type
ORDER BY unit_type;

-- 验证全4层异常汇总
\echo ''
\echo 'Verification: All 4 layers anomaly summary'
SELECT
    unit_type,
    COUNT(*) as summary_count,
    SUM(CASE WHEN anomaly_level >= 2 THEN 1 ELSE 0 END) as moderate_severe
FROM highway.anomaly_summary
WHERE batch_id = '20250714_20250720'
GROUP BY unit_type
ORDER BY unit_type;

\echo ''
\echo '✓ Test 3 completed'
\echo ''

-- -----------------------------------------------------------------------------
-- Test 4: 数据一致性测试
-- -----------------------------------------------------------------------------

\echo '=== Test 4: Data Consistency Tests ==='
\echo ''

-- 测试4.1: 验证batch_comparison和anomaly_summary的记录对应关系
\echo 'Test 4.1: Verify batch_comparison and anomaly_summary alignment'
WITH comparison_stats AS (
    SELECT
        current_batch_id,
        unit_type,
        unit_id,
        pattern_type,
        COUNT(*) as comparison_hours
    FROM highway.batch_comparison
    WHERE current_batch_id = '20250616_20250713'
    GROUP BY current_batch_id, unit_type, unit_id, pattern_type
),
summary_stats AS (
    SELECT
        batch_id,
        unit_type,
        unit_id,
        pattern_type,
        total_hours
    FROM highway.anomaly_summary
    WHERE batch_id = '20250616_20250713'
)
SELECT
    c.unit_type,
    COUNT(*) as total_units,
    COUNT(*) FILTER (WHERE c.comparison_hours = s.total_hours) as aligned_units,
    COUNT(*) FILTER (WHERE c.comparison_hours != s.total_hours) as misaligned_units
FROM comparison_stats c
LEFT JOIN summary_stats s
    ON c.current_batch_id = s.batch_id
    AND c.unit_type = s.unit_type
    AND c.unit_id = s.unit_id
    AND c.pattern_type = s.pattern_type
GROUP BY c.unit_type
ORDER BY c.unit_type;

\echo ''
\echo 'Expected: misaligned_units = 0 for all layers'
\echo ''

-- 测试4.2: 验证没有重复记录
\echo 'Test 4.2: Verify no duplicate records in batch_comparison'
SELECT
    unit_type,
    COUNT(*) as total_records,
    COUNT(DISTINCT (current_batch_id, baseline_batch_id, unit_id, pattern_type, hour)) as unique_combinations,
    COUNT(*) - COUNT(DISTINCT (current_batch_id, baseline_batch_id, unit_id, pattern_type, hour)) as duplicates
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
GROUP BY unit_type
ORDER BY unit_type;

\echo ''
\echo 'Expected: duplicates = 0 for all layers'
\echo ''

-- 测试4.3: 验证flow值非负
\echo 'Test 4.3: Verify non-negative flow values'
SELECT
    unit_type,
    COUNT(*) FILTER (WHERE current_mean_flow < 0) as negative_current,
    COUNT(*) FILTER (WHERE baseline_mean_flow < 0) as negative_baseline,
    COUNT(*) FILTER (WHERE current_mean_flow IS NULL) as null_current,
    COUNT(*) FILTER (WHERE baseline_mean_flow IS NULL) as null_baseline
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
GROUP BY unit_type
ORDER BY unit_type;

\echo ''
\echo 'Expected: negative_current = 0, negative_baseline = 0 for all layers'
\echo ''

\echo '✓ Test 4 completed'
\echo ''

-- -----------------------------------------------------------------------------
-- Test 5: 边界条件测试
-- -----------------------------------------------------------------------------

\echo '=== Test 5: Edge Case Tests ==='
\echo ''

-- 测试5.1: 零基准值处理
\echo 'Test 5.1: Zero baseline flow handling'
SELECT
    unit_type,
    COUNT(*) FILTER (WHERE baseline_mean_flow = 0) as zero_baseline_count,
    COUNT(*) FILTER (WHERE baseline_mean_flow = 0 AND flow_change_pct IS NOT NULL) as zero_baseline_with_pct,
    COUNT(*) FILTER (WHERE baseline_mean_flow = 0 AND flow_change_pct IS NULL) as zero_baseline_null_pct
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
GROUP BY unit_type
ORDER BY unit_type;

\echo ''
\echo 'Expected: When baseline = 0, flow_change_pct should be NULL'
\echo ''

-- 测试5.2: NULL Z-score分类降级
\echo 'Test 5.2: NULL Z-score fallback to percentage-based classification'
SELECT
    unit_type,
    COUNT(*) FILTER (WHERE z_score IS NULL) as null_z_count,
    COUNT(*) FILTER (WHERE z_score IS NULL AND change_category = 'normal') as null_z_normal,
    COUNT(*) FILTER (WHERE z_score IS NULL AND change_category IN ('high', 'very_high')) as null_z_high,
    COUNT(*) FILTER (WHERE z_score IS NULL AND change_category IN ('low', 'very_low')) as null_z_low
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
GROUP BY unit_type
ORDER BY unit_type;

\echo ''
\echo 'Expected: NULL Z-score records should still have valid change_category'
\echo ''

-- 测试5.3: 显著性判定逻辑
\echo 'Test 5.3: Significance determination logic'
SELECT
    unit_type,
    is_significant,
    COUNT(*) as count,
    ROUND(AVG(ABS(flow_change_pct))::NUMERIC, 2) as avg_abs_change_pct,
    ROUND(AVG(ABS(z_score))::NUMERIC, 2) as avg_abs_z_score
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
GROUP BY unit_type, is_significant
ORDER BY unit_type, is_significant;

\echo ''
\echo 'Expected: significant=true should have higher avg_abs_change_pct and avg_abs_z_score'
\echo ''

\echo '✓ Test 5 completed'
\echo ''

-- -----------------------------------------------------------------------------
-- Test 6: 性能测试
-- -----------------------------------------------------------------------------

\echo '=== Test 6: Performance Tests ==='
\echo ''

-- 测试6.1: 单层处理时间
\echo 'Test 6.1: Single layer processing time'
\timing on

SELECT highway.calculate_batch_comparison_edge('20250721_20250727', '20250714_20250720');
SELECT highway.calculate_anomaly_summary_edge('20250721_20250727', '20250714_20250720');

\timing off

\echo ''
\echo 'Expected: Edge layer processing < 3 seconds'
\echo ''

-- 测试6.2: 查询性能
\echo 'Test 6.2: Query performance test'
\timing on

SELECT
    unit_id,
    pattern_type,
    hour,
    flow_change_pct,
    z_score,
    change_category
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
  AND unit_type = 'edge'
  AND change_category IN ('high', 'very_high')
ORDER BY ABS(flow_change_pct) DESC
LIMIT 100;

\timing off

\echo ''
\echo 'Expected: Query time < 1 second'
\echo ''

\echo '✓ Test 6 completed'
\echo ''

-- -----------------------------------------------------------------------------
-- 测试总结
-- -----------------------------------------------------------------------------

\echo ''
\echo '==================== Test Summary ===================='
\echo ''
\echo 'All unit tests completed. Review results above for any failures.'
\echo ''
\echo 'Key validation points:'
\echo '  ✓ Test 1: Single layer functions work correctly'
\echo '  ✓ Test 2: Anomaly summary generation works correctly'
\echo '  ✓ Test 3: All 4 layers process successfully'
\echo '  ✓ Test 4: Data consistency maintained'
\echo '  ✓ Test 5: Edge cases handled properly'
\echo '  ✓ Test 6: Performance meets requirements'
\echo ''
\echo 'Next steps:'
\echo '  1. Review any warnings or unexpected values above'
\echo '  2. If all tests pass, proceed to Day 5 (batch processing)'
\echo '  3. If tests fail, debug and re-run specific tests'
\echo ''
\echo '==================== End of Tests ===================='
\echo ''
