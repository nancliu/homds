-- =====================================================================
-- Speed Percentile KPI Backfill Script (T022)
-- =====================================================================
-- Purpose: Backfill speed_p50 and speed_p85 for all 16 historical batches
-- Feature: 006-speed-percentile-kpi (User Story 2)
-- Expected Duration: ~2 hours (16 batches × ~7.5 min/batch)
-- Target: highway.batch_kpi_summary table, dimension='gantry'
-- =====================================================================

DO $$
DECLARE
    batch_rec RECORD;
    batch_count INTEGER := 0;
    success_count INTEGER := 0;
    error_count INTEGER := 0;
    start_time TIMESTAMP;
    end_time TIMESTAMP;
    duration NUMERIC;
    total_start_time TIMESTAMP;
    total_records_updated BIGINT := 0;
    updated_count BIGINT;
    total_gantry_records BIGINT;
    records_with_p50 BIGINT;
    records_with_p85 BIGINT;
    coverage_rate NUMERIC;
BEGIN
    total_start_time := clock_timestamp();

    RAISE NOTICE '=============================================================';
    RAISE NOTICE 'Speed Percentile KPI Backfill Started';
    RAISE NOTICE 'Target: highway.batch_kpi_summary (dimension=gantry)';
    RAISE NOTICE 'Start Time: %', total_start_time;
    RAISE NOTICE '=============================================================';
    RAISE NOTICE '';

    -- Loop through all distinct batch_ids for gantry dimension
    FOR batch_rec IN
        SELECT DISTINCT batch_id
        FROM highway.batch_kpi_summary
        WHERE dimension = 'gantry'
        ORDER BY batch_id
    LOOP
        batch_count := batch_count + 1;
        start_time := clock_timestamp();

        RAISE NOTICE '[%/16] Processing batch: %', batch_count, batch_rec.batch_id;

        BEGIN
            -- Call the updated calculate_batch_kpi function
            PERFORM highway.calculate_batch_kpi(batch_rec.batch_id, 'gantry');

            end_time := clock_timestamp();
            duration := EXTRACT(EPOCH FROM (end_time - start_time));
            success_count := success_count + 1;

            -- Count how many records were updated with speed percentiles
            SELECT COUNT(*) INTO updated_count
            FROM highway.batch_kpi_summary
            WHERE batch_id = batch_rec.batch_id
              AND dimension = 'gantry'
              AND speed_p50 IS NOT NULL;

            total_records_updated := total_records_updated + updated_count;

            RAISE NOTICE '   Success in % seconds (% records with speed_p50)',
                ROUND(duration, 2), updated_count;

        EXCEPTION WHEN OTHERS THEN
            error_count := error_count + 1;
            RAISE WARNING '   Failed to process batch %: %', batch_rec.batch_id, SQLERRM;
            -- Continue with next batch even if this one fails
        END;

        RAISE NOTICE '';
    END LOOP;

    -- Final summary
    end_time := clock_timestamp();
    duration := EXTRACT(EPOCH FROM (end_time - total_start_time)) / 60; -- minutes

    RAISE NOTICE '=============================================================';
    RAISE NOTICE 'Backfill Completed';
    RAISE NOTICE '=============================================================';
    RAISE NOTICE 'Total batches processed: %', batch_count;
    RAISE NOTICE 'Successful: %', success_count;
    RAISE NOTICE 'Failed: %', error_count;
    RAISE NOTICE 'Total records updated: %', total_records_updated;
    RAISE NOTICE 'Total duration: % minutes', ROUND(duration, 2);
    RAISE NOTICE 'Average time per batch: % minutes',
        ROUND(CASE WHEN success_count > 0 THEN duration / success_count ELSE 0 END, 2);
    RAISE NOTICE 'End Time: %', end_time;
    RAISE NOTICE '=============================================================';

    -- Validation check
    RAISE NOTICE '';
    RAISE NOTICE 'Running validation checks...';

    SELECT
        COUNT(*),
        COUNT(speed_p50),
        COUNT(speed_p85)
    INTO
        total_gantry_records,
        records_with_p50,
        records_with_p85
    FROM highway.batch_kpi_summary
    WHERE dimension = 'gantry';

    coverage_rate := (records_with_p50::NUMERIC / NULLIF(total_gantry_records, 0)) * 100;

    RAISE NOTICE 'Validation Results:';
    RAISE NOTICE '  Total gantry records: %', total_gantry_records;
    RAISE NOTICE '  Records with speed_p50: %', records_with_p50;
    RAISE NOTICE '  Coverage rate: %', ROUND(coverage_rate, 2);
    RAISE NOTICE '  Records with speed_p85: %', records_with_p85;

    IF coverage_rate >= 95 THEN
        RAISE NOTICE '  Coverage rate meets target (>= 95 percent)';
    ELSE
        RAISE WARNING '  Coverage rate below target: % < 95 percent', ROUND(coverage_rate, 2);
    END IF;

END $$;

-- =====================================================================
-- Post-Backfill Validation Queries
-- =====================================================================

-- Show backfill results by batch
SELECT
    batch_id,
    COUNT(*) AS total_records,
    COUNT(speed_p50) AS records_with_p50,
    COUNT(speed_p85) AS records_with_p85,
    ROUND(COUNT(speed_p50)::NUMERIC / COUNT(*) * 100, 2) AS p50_coverage_pct,
    ROUND(AVG(speed_p50), 2) AS avg_speed_p50,
    ROUND(AVG(speed_p85), 2) AS avg_speed_p85
FROM highway.batch_kpi_summary
WHERE dimension = 'gantry'
GROUP BY batch_id
ORDER BY batch_id DESC;
