-- ================================================================
-- Baseline Coverage Verification Script
-- ================================================================
-- Purpose: Verify baseline data coverage for KPI Baseline Correction System (v0.8.1)
-- Created: 2025-10-16
-- Feature: 005-docs-04-kpi
--
-- Usage:
--   psql -P pager=off -f sql/maintenance/verify_baseline_coverage.sql
--
-- Expected Output:
--   - Baseline coverage by dimension (target: ≥95%)
--   - Baseline type distribution (historical vs ideal vs no-baseline)
--   - Data availability flags
--   - Batch count statistics
-- ================================================================

\set ON_ERROR_STOP on

\echo ''
\echo '================================================================'
\echo 'Baseline Coverage Verification Report'
\echo 'Feature: KPI Baseline Correction System (v0.8.1)'
\echo 'Generated:' `date`
\echo '================================================================'
\echo ''

-- =================================================================
-- 1. Historical Baseline Coverage (highway.historical_baseline)
-- =================================================================

\echo ''
\echo '1. Historical Baseline Table Coverage'
\echo '--------------------------------------'

SELECT
    dimension,
    COUNT(DISTINCT entity_id) AS total_entities,
    COUNT(DISTINCT CASE WHEN flow_baseline_mean IS NOT NULL THEN entity_id END) AS entities_with_flow_baseline,
    COUNT(DISTINCT CASE WHEN speed_baseline_mean IS NOT NULL THEN entity_id END) AS entities_with_speed_baseline,
    COUNT(DISTINCT CASE WHEN mtt_baseline_mean IS NOT NULL THEN entity_id END) AS entities_with_mtt_baseline,
    ROUND(100.0 * COUNT(DISTINCT CASE WHEN flow_baseline_mean IS NOT NULL THEN entity_id END) / NULLIF(COUNT(DISTINCT entity_id), 0), 2) AS flow_coverage_pct,
    AVG(baseline_batch_count) AS avg_batch_count,
    MIN(baseline_batch_count) AS min_batch_count,
    MAX(baseline_batch_count) AS max_batch_count
FROM highway.historical_baseline
GROUP BY dimension
ORDER BY dimension;

\echo ''
\echo '📊 Coverage Target: ≥95% for all dimensions'
\echo ''

-- =================================================================
-- 2. Baseline Type Distribution
-- =================================================================

\echo ''
\echo '2. Baseline Strategy Distribution'
\echo '-----------------------------------'

WITH baseline_types AS (
    SELECT
        'historical_mean' AS baseline_type,
        'Historical Average' AS type_name,
        ARRAY['flow_mean', 'flow_p50', 'flow_p85', 'flow_p95', 'speed_mean',
              'speed_std', 'speed_volatility_index', 'mtt_mean', 'mtt_std',
              'tt50', 'tt85', 'tt95', 'congestion_hours'] AS kpi_list
    UNION ALL
    SELECT
        'ideal_value' AS baseline_type,
        'Ideal Value (HCM)' AS type_name,
        ARRAY['capacity_utilization', 'vc_ratio', 'free_flow_speed'] AS kpi_list
    UNION ALL
    SELECT
        'no_baseline' AS baseline_type,
        'No Baseline (Absolute Measurement)' AS type_name,
        ARRAY['distance_km'] AS kpi_list
)
SELECT
    type_name AS "Baseline Strategy",
    array_length(kpi_list, 1) AS "KPI Count",
    array_to_string(kpi_list, ', ') AS "KPI Names"
FROM baseline_types
ORDER BY baseline_type;

\echo ''
\echo '✅ Total: 17 KPIs across 3 strategies'
\echo ''

-- =================================================================
-- 3. KPI-Dimension Compatibility Matrix Verification
-- =================================================================

\echo ''
\echo '3. KPI-Dimension Compatibility Check'
\echo '-------------------------------------'

WITH kpi_compatibility AS (
    SELECT UNNEST(ARRAY['flow_mean', 'flow_p85', 'flow_p95', 'speed_mean', 'capacity_utilization', 'congestion_hours']) AS kpi_name, 'gantry' AS dimension
    UNION ALL
    SELECT UNNEST(ARRAY['flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization']) AS kpi_name, 'tollsquare_on' AS dimension
    UNION ALL
    SELECT UNNEST(ARRAY['flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization']) AS kpi_name, 'tollsquare_off' AS dimension
    UNION ALL
    SELECT UNNEST(ARRAY['mtt_mean', 'tt50', 'tt85', 'tt95', 'flow_mean', 'capacity_utilization']) AS kpi_name, 'od' AS dimension
)
SELECT
    dimension AS "Dimension",
    COUNT(DISTINCT kpi_name) AS "Compatible KPI Count",
    string_agg(DISTINCT kpi_name, ', ' ORDER BY kpi_name) AS "Supported KPIs"
FROM kpi_compatibility
GROUP BY dimension
ORDER BY dimension;

\echo ''
\echo '📝 Note: Invalid combinations (e.g., mtt_mean + gantry) are blocked by validator'
\echo ''

-- =================================================================
-- 4. Batch Count Distribution (Temporary Baseline Detection)
-- =================================================================

\echo ''
\echo '4. Batch Count Distribution'
\echo '-------------------------------------------'

SELECT
    dimension,
    CASE
        WHEN baseline_batch_count >= 10 THEN '10+ batches (Stable)'
        WHEN baseline_batch_count >= 3 THEN '3-9 batches (Valid)'
        ELSE '1-2 batches (Temporary)'
    END AS batch_range,
    COUNT(*) AS entity_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY dimension), 2) AS pct_of_dimension
FROM highway.historical_baseline
WHERE flow_baseline_mean IS NOT NULL OR speed_baseline_mean IS NOT NULL OR mtt_baseline_mean IS NOT NULL
GROUP BY dimension, batch_range
ORDER BY dimension, MIN(baseline_batch_count);

\echo ''
\echo '⚠️ Temporary baselines (1-2 batches) should be <5% of entities'
\echo ''

-- =================================================================
-- 5. Data Availability Flags
-- =================================================================

\echo ''
\echo '5. Data Availability Status'
\echo '----------------------------'

SELECT
    dimension,
    COUNT(*) AS total_records,
    COUNT(CASE WHEN flow_baseline_mean IS NOT NULL THEN 1 END) AS records_with_flow_data,
    COUNT(CASE WHEN speed_baseline_mean IS NOT NULL THEN 1 END) AS records_with_speed_data,
    COUNT(CASE WHEN mtt_baseline_mean IS NOT NULL THEN 1 END) AS records_with_mtt_data,
    ROUND(100.0 * COUNT(CASE WHEN flow_baseline_mean IS NOT NULL THEN 1 END) / COUNT(*), 2) AS flow_data_available_pct
FROM highway.historical_baseline
GROUP BY dimension
ORDER BY dimension;

\echo ''
\echo '✅ Target: data_available_pct ≥95% for operational dimensions'
\echo ''

-- =================================================================
-- 6. NULL Handling Verification
-- =================================================================

\echo ''
\echo '6. NULL Baseline Handling Check'
\echo '--------------------------------'

\echo 'Checking for zero-baseline bugs (should be NULL, not 0)...'
\echo ''

SELECT
    dimension,
    COUNT(*) FILTER (WHERE flow_baseline_mean = 0 AND flow_baseline_std = 0) AS suspicious_flow_zero_baselines,
    COUNT(*) FILTER (WHERE speed_baseline_mean = 0 AND speed_baseline_std = 0) AS suspicious_speed_zero_baselines,
    COUNT(*) FILTER (WHERE mtt_baseline_mean = 0 AND mtt_baseline_std = 0) AS suspicious_mtt_zero_baselines,
    COUNT(*) FILTER (WHERE flow_baseline_mean IS NULL) AS proper_flow_null_baselines,
    COUNT(*) AS total_records
FROM highway.historical_baseline
GROUP BY dimension;

\echo ''
\echo '✅ Expected: suspicious_*_zero_baselines = 0 (all missing data should be NULL)'
\echo ''

-- =================================================================
-- 7. Baseline Statistics Summary
-- =================================================================

\echo ''
\echo '7. Baseline Value Statistics (Flow)'
\echo '-------------------------------------'

SELECT
    dimension,
    AVG(flow_baseline_mean) AS avg_flow_baseline,
    STDDEV(flow_baseline_mean) AS stddev_flow_baseline,
    MIN(flow_baseline_mean) AS min_flow_baseline,
    MAX(flow_baseline_mean) AS max_flow_baseline,
    COUNT(*) FILTER (WHERE flow_baseline_std > 0) AS records_with_flow_stddev
FROM highway.historical_baseline
WHERE flow_baseline_mean IS NOT NULL
GROUP BY dimension
ORDER BY dimension;

\echo ''
\echo '8. Baseline Value Statistics (Speed - Gantry only)'
\echo '----------------------------------------------------'

SELECT
    dimension,
    AVG(speed_baseline_mean) AS avg_speed_baseline,
    STDDEV(speed_baseline_mean) AS stddev_speed_baseline,
    MIN(speed_baseline_mean) AS min_speed_baseline,
    MAX(speed_baseline_mean) AS max_speed_baseline,
    COUNT(*) FILTER (WHERE speed_baseline_std > 0) AS records_with_speed_stddev
FROM highway.historical_baseline
WHERE speed_baseline_mean IS NOT NULL
GROUP BY dimension
ORDER BY dimension;

\echo ''
\echo '9. Baseline Value Statistics (MTT - OD only)'
\echo '----------------------------------------------'

SELECT
    dimension,
    AVG(mtt_baseline_mean) AS avg_mtt_baseline,
    STDDEV(mtt_baseline_mean) AS stddev_mtt_baseline,
    MIN(mtt_baseline_mean) AS min_mtt_baseline,
    MAX(mtt_baseline_mean) AS max_mtt_baseline,
    COUNT(*) FILTER (WHERE mtt_baseline_std > 0) AS records_with_mtt_stddev
FROM highway.historical_baseline
WHERE mtt_baseline_mean IS NOT NULL
GROUP BY dimension
ORDER BY dimension;

\echo ''
\echo '📊 Note: Values should be within reasonable KPI ranges'
\echo '       - Flow: 0-10000 veh/h'
\echo '       - Speed: 10-150 km/h'
\echo '       - Time: 0.1-1440 minutes'
\echo ''

-- =================================================================
-- Summary Report
-- =================================================================

\echo ''
\echo '================================================================'
\echo 'Summary'
\echo '================================================================'
\echo ''
\echo 'Verification Checklist:'
\echo '  □ Baseline coverage ≥95% for all dimensions'
\echo '  □ 17 KPIs correctly mapped to 3 baseline strategies'
\echo '  □ KPI-dimension compatibility matrix validated'
\echo '  □ Temporary baselines <5% of entities'
\echo '  □ data_available flags correctly set'
\echo '  □ Zero-baseline bugs eliminated (NULL instead of 0)'
\echo '  □ Baseline statistics within reasonable ranges'
\echo ''
\echo 'Next Steps:'
\echo '  1. Review coverage percentages above'
\echo '  2. Investigate any dimensions with <95% coverage'
\echo '  3. Check for excessive temporary baselines'
\echo '  4. Validate baseline value ranges match KPI types'
\echo ''
\echo 'For detailed analysis, query highway.historical_baseline directly:'
\echo '  SELECT * FROM highway.historical_baseline WHERE dimension = ''gantry'' LIMIT 10;'
\echo ''
\echo '================================================================'
\echo 'Verification Complete'
\echo '================================================================'
\echo ''
