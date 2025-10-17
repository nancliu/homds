-- ============================================================================
-- File: 10_alter_batch_kpi_summary_speed_percentiles.sql
-- Purpose: Add speed percentile columns (P50/P85) to batch_kpi_summary table
-- Feature: Speed Percentile KPI Enhancement (v0.8.1)
-- Date: 2025-10-17
-- ============================================================================

-- Task: T004 + T005 (Foundational Phase)
-- Extends highway.batch_kpi_summary with speed_p50 and speed_p85 columns
-- for gantry dimension speed distribution analysis

-- ============================================================================
-- IMPORTANT ARCHITECTURAL NOTE:
-- historical_baseline table does NOT require speed_p50/speed_p85 columns.
-- Speed percentiles are batch-level descriptive statistics stored in
-- batch_kpi_summary. Trend charts use existing speed_baseline_mean reference.
-- See: data-model.md Section 1.3 for detailed explanation.
-- ============================================================================

BEGIN;

-- Task T004: Extend batch_kpi_summary with speed percentile columns
ALTER TABLE highway.batch_kpi_summary
ADD COLUMN IF NOT EXISTS speed_p50 NUMERIC(6,2) DEFAULT NULL,
ADD COLUMN IF NOT EXISTS speed_p85 NUMERIC(6,2) DEFAULT NULL;

-- Add column comments
COMMENT ON COLUMN highway.batch_kpi_summary.speed_p50 IS 'Median speed (P50 percentile) in km/h - gantry dimension only, NULL if coverage < 50%';
COMMENT ON COLUMN highway.batch_kpi_summary.speed_p85 IS '85th percentile speed (P85) in km/h - gantry dimension only, NULL if coverage < 50%';

-- Verification query
DO $$
DECLARE
    v_p50_exists BOOLEAN;
    v_p85_exists BOOLEAN;
BEGIN
    -- Check if columns exist
    SELECT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'highway'
          AND table_name = 'batch_kpi_summary'
          AND column_name = 'speed_p50'
    ) INTO v_p50_exists;

    SELECT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'highway'
          AND table_name = 'batch_kpi_summary'
          AND column_name = 'speed_p85'
    ) INTO v_p85_exists;

    IF v_p50_exists AND v_p85_exists THEN
        RAISE NOTICE 'SUCCESS: speed_p50 and speed_p85 columns added to highway.batch_kpi_summary';
    ELSE
        RAISE EXCEPTION 'FAILURE: Columns not added. p50_exists=%, p85_exists=%', v_p50_exists, v_p85_exists;
    END IF;
END$$;

COMMIT;

-- ============================================================================
-- Post-Execution Validation (T006)
-- ============================================================================

-- Query to verify column properties
SELECT
    column_name,
    data_type,
    numeric_precision,
    numeric_scale,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'highway'
  AND table_name = 'batch_kpi_summary'
  AND column_name IN ('speed_p50', 'speed_p85')
ORDER BY column_name;

-- Expected output:
-- column_name | data_type | numeric_precision | numeric_scale | is_nullable | column_default
-- ------------+-----------+-------------------+---------------+-------------+----------------
-- speed_p50   | numeric   | 6                 | 2             | YES         | NULL
-- speed_p85   | numeric   | 6                 | 2             | YES         | NULL

-- ============================================================================
-- Notes:
-- - DEFAULT NULL ensures backward compatibility with existing records
-- - No NOT NULL constraint allows flexibility for data quality scenarios
-- - No CHECK constraint added (validation performed at application layer)
-- - No index required (not in WHERE clauses, existing PK index sufficient)
-- ============================================================================
