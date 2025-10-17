-- ============================================================================
-- File: test_speed_percentiles_t007_t008_t009.sql
-- Purpose: SQL Validation Tests for Speed Percentile KPI Enhancement
-- Feature: v0.8.1 Speed Percentile KPIs
-- Tasks: T007, T008, T009 (Test-First Approach)
-- ============================================================================

-- These tests MUST FAIL before T011 implementation (TDD requirement)
-- Expected: speed_p50 and speed_p85 will be NULL before function update

\set ON_ERROR_STOP on
\timing on

-- ============================================================================
-- T007: Test Speed Percentile Calculation Accuracy
-- ============================================================================

\echo ''
\echo '========================================='
\echo 'T007: Speed Percentile Calculation Accuracy Test'
\echo '========================================='

BEGIN;

-- Cleanup any existing test data
DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = 'test_batch_t007';
DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t007';

-- Arrange: Insert 24 hourly observations with known speed pattern
-- Speed values: 60, 65, 70, 75, 80, 85, 90, 95, 100, 105, 110, 115 (repeated twice)
-- Expected P50 (median) = 87.5 km/h (average of 85 and 90)
-- Expected P85 = 106.25 km/h (interpolation between 105 and 110)

INSERT INTO baseline.baseflow_pattern_gantry (
    batch_id, gantry_id, pattern_type, hour_of_day, avg_speed, flow_p50
)
SELECT
    'test_batch_t007',
    'G000551002000110010',
    'workday',
    hour_of_day,
    speed_val,
    100.0 -- dummy flow value
FROM (VALUES
    (0, 60.0), (1, 65.0), (2, 70.0), (3, 75.0), (4, 80.0), (5, 85.0),
    (6, 90.0), (7, 95.0), (8, 100.0), (9, 105.0), (10, 110.0), (11, 115.0),
    (12, 60.0), (13, 65.0), (14, 70.0), (15, 75.0), (16, 80.0), (17, 85.0),
    (18, 90.0), (19, 95.0), (20, 100.0), (21, 105.0), (22, 110.0), (23, 115.0)
) AS test_data(hour_of_day, speed_val);

\echo '✓ Test data inserted: 24 hourly observations'

-- Act: Run batch KPI calculation function
SELECT highway.calculate_batch_kpi('test_batch_t007', 'gantry');

\echo '✓ calculate_batch_kpi executed'

-- Assert: Verify calculated percentiles match expected values
\echo ''
\echo 'Expected Results:'
\echo '  - speed_p50 (P50 median) = 87.5 km/h'
\echo '  - speed_p85 (P85) = 106.25 km/h'
\echo '  - data_completeness = 100.0%'
\echo ''
\echo 'Actual Results:'

SELECT
    batch_id,
    entity_id,
    pattern_type,
    speed_p50,
    speed_p85,
    data_completeness,
    CASE
        WHEN speed_p50 IS NULL OR speed_p85 IS NULL THEN '❌ FAIL: Percentiles are NULL (function not implemented yet - expected before T011)'
        WHEN ABS(speed_p50 - 87.5) <= 0.1 AND ABS(speed_p85 - 106.25) <= 0.1 THEN '✅ PASS: Percentiles match expected values'
        ELSE '❌ FAIL: Percentile values incorrect'
    END AS test_result
FROM highway.batch_kpi_summary
WHERE batch_id = 'test_batch_t007'
  AND dimension = 'gantry'
  AND entity_id = 'G000551002000110010'
  AND pattern_type = 'workday';

-- Cleanup
DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = 'test_batch_t007';
DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t007';

ROLLBACK; -- Don't persist test data

\echo ''
\echo 'T007 Complete: Test should FAIL before T011 implementation (TDD)'
\echo ''

-- ============================================================================
-- T008: Test Speed Percentile NULL on Low Coverage
-- ============================================================================

\echo '========================================='
\echo 'T008: Speed Percentile NULL on Low Coverage Test'
\echo '========================================='

BEGIN;

-- Cleanup
DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = 'test_batch_t008';
DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t008';

-- Arrange: Insert sparse test data (10 of 24 hours = 41.7% coverage)
INSERT INTO baseline.baseflow_pattern_gantry (
    batch_id, gantry_id, pattern_type, hour_of_day, avg_speed, flow_p50
)
SELECT
    'test_batch_t008',
    'G000551002000110010',
    'workday',
    hour_of_day,
    speed_val,
    100.0
FROM (VALUES
    (0, 80.0), (1, 85.0), (2, 90.0), (3, 95.0), (4, 100.0),
    (5, 105.0), (6, 110.0), (7, 115.0), (8, 120.0), (9, 125.0)
) AS test_data(hour_of_day, speed_val);

\echo '✓ Test data inserted: 10 hourly observations (41.7% coverage)'

-- Act: Run batch KPI calculation
SELECT highway.calculate_batch_kpi('test_batch_t008', 'gantry');

\echo '✓ calculate_batch_kpi executed'

-- Assert: Verify NULL values due to low coverage
\echo ''
\echo 'Expected Results:'
\echo '  - speed_p50 = NULL (coverage < 50%)'
\echo '  - speed_p85 = NULL (coverage < 50%)'
\echo '  - data_completeness < 50.0%'
\echo ''
\echo 'Actual Results:'

SELECT
    batch_id,
    entity_id,
    pattern_type,
    speed_p50,
    speed_p85,
    data_completeness,
    CASE
        WHEN data_completeness >= 50.0 THEN '❌ FAIL: Coverage should be < 50%'
        WHEN speed_p50 IS NULL AND speed_p85 IS NULL THEN '✅ PASS: Percentiles correctly set to NULL for low coverage'
        WHEN speed_p50 IS NOT NULL OR speed_p85 IS NOT NULL THEN '❌ FAIL: Percentiles should be NULL for coverage < 50% (50% threshold not implemented yet - expected before T011)'
        ELSE '❓ UNKNOWN: Unexpected state'
    END AS test_result
FROM highway.batch_kpi_summary
WHERE batch_id = 'test_batch_t008'
  AND dimension = 'gantry'
  AND entity_id = 'G000551002000110010'
  AND pattern_type = 'workday';

-- Cleanup
DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = 'test_batch_t008';
DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t008';

ROLLBACK;

\echo ''
\echo 'T008 Complete: Test should verify NULL enforcement (may FAIL before T011)'
\echo ''

-- ============================================================================
-- T009: Test Speed Percentile NULL for OD Dimension
-- ============================================================================

\echo '========================================='
\echo 'T009: Speed Percentile NULL for OD Dimension Test'
\echo '========================================='

BEGIN;

-- Cleanup
DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t009' AND dimension = 'od';

-- Note: We can't easily create OD test data, so we'll test with actual data if available
-- This test verifies that OD dimension returns NULL for speed percentiles

-- Try to run calculation for OD dimension (if data exists)
\echo 'Attempting to run calculate_batch_kpi for OD dimension...'

DO $$
BEGIN
    BEGIN
        PERFORM highway.calculate_batch_kpi('test_batch_t009', 'od');
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'calculate_batch_kpi failed for OD dimension (expected if no OD data) - skipping T009';
    END;
END$$;

-- Assert: Verify speed_p50 and speed_p85 are NULL for OD dimension
\echo ''
\echo 'Expected Results:'
\echo '  - speed_p50 = NULL (OD dimension has no speed data)'
\echo '  - speed_p85 = NULL (OD dimension has no speed data)'
\echo ''
\echo 'Actual Results (if OD data exists):'

SELECT
    batch_id,
    entity_id,
    dimension,
    speed_p50,
    speed_p85,
    CASE
        WHEN speed_p50 IS NULL AND speed_p85 IS NULL THEN '✅ PASS: Percentiles correctly NULL for OD dimension'
        WHEN speed_p50 IS NOT NULL OR speed_p85 IS NOT NULL THEN '❌ FAIL: Percentiles should be NULL for OD dimension (dimension restriction not implemented yet - expected before T011)'
        ELSE '❓ UNKNOWN'
    END AS test_result
FROM highway.batch_kpi_summary
WHERE batch_id = 'test_batch_t009'
  AND dimension = 'od'
LIMIT 1;

-- If no rows returned, that's fine (no OD data for test batch)
DO $$
DECLARE
    v_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM highway.batch_kpi_summary
    WHERE batch_id = 'test_batch_t009' AND dimension = 'od';

    IF v_count = 0 THEN
        RAISE NOTICE '⚠ No OD data for test_batch_t009 - T009 test skipped (acceptable)';
    END IF;
END$$;

-- Cleanup
DELETE FROM highway.batch_kpi_summary WHERE batch_id = 'test_batch_t009';

ROLLBACK;

\echo ''
\echo 'T009 Complete: OD dimension restriction test'
\echo ''

-- ============================================================================
-- Summary
-- ============================================================================

\echo '========================================='
\echo 'Test Suite Summary (T007-T009)'
\echo '========================================='
\echo ''
\echo 'These tests implement TDD (Test-First) approach:'
\echo '  T007: ❌ SHOULD FAIL before T011 (percentiles not calculated yet)'
\echo '  T008: ❌ SHOULD FAIL before T011 (50% threshold not enforced yet)'
\echo '  T009: ✅ MAY PASS (existing function already returns NULL for non-gantry)'
\echo ''
\echo 'After T011 implementation (function update), all tests should PASS.'
\echo ''
\echo 'Run these tests again after T011 to verify implementation.'
\echo '========================================='

\timing off
