-- =============================================
-- Phase 2C: OD Baseline Import Function
-- =============================================
-- Purpose: Import OD (Origin-Destination) baseline data from baseline schema
-- Author: HOMDS v0.6.0
-- Date: 2025-10-03
--
-- Data Source: baseline.baseflow_pattern_od
-- Target: highway.baseline_od_hourly
--
-- Features:
-- - Imports workday and weekend patterns
-- - Supplements holiday_free from workday data
-- - Adds P95 estimation (P85 × 1.15)
-- - Supports batch ID mapping (source batch may differ from target)
-- - Filters to manageable OD pairs (configurable limit)
-- =============================================

CREATE OR REPLACE FUNCTION highway.import_od_baseline(
    p_source_batch_id VARCHAR,
    p_target_batch_id VARCHAR DEFAULT NULL,
    p_max_od_pairs INTEGER DEFAULT 2400  -- Limit to top N OD pairs per pattern
)
RETURNS TEXT
LANGUAGE plpgsql
AS $$
DECLARE
    v_target_batch_id VARCHAR;
    v_inserted_count INTEGER := 0;
    v_workday_count INTEGER := 0;
    v_weekend_count INTEGER := 0;
    v_holiday_free_count INTEGER := 0;
    v_start_time TIMESTAMP;
    v_duration NUMERIC;
BEGIN
    v_start_time := clock_timestamp();
    v_target_batch_id := COALESCE(p_target_batch_id, p_source_batch_id);

    RAISE NOTICE '========================================';
    RAISE NOTICE 'Starting OD baseline import...';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Source batch (baseline): %', p_source_batch_id;
    RAISE NOTICE 'Target batch (highway): %', v_target_batch_id;
    RAISE NOTICE 'Max OD pairs per pattern: %', p_max_od_pairs;
    RAISE NOTICE '';

    -- =============================================
    -- Step 1: Import workday pattern (Top N OD pairs)
    -- =============================================
    RAISE NOTICE '[1/3] Importing workday pattern (Top-% OD pairs)...', p_max_od_pairs;

    WITH daily_flows AS (
        -- Calculate daily total flow for each OD pair
        SELECT
            origin_id,
            destination_id,
            SUM(mean) as daily_total_flow
        FROM baseline.baseflow_pattern_od
        WHERE batch_id = p_source_batch_id
            AND pattern_type = 'workday'
        GROUP BY origin_id, destination_id
    ),
    top_od_pairs AS (
        -- Rank OD pairs by daily flow and select top N
        SELECT
            origin_id,
            destination_id,
            daily_total_flow,
            ROW_NUMBER() OVER (ORDER BY daily_total_flow DESC) as od_rank
        FROM daily_flows
    ),
    top_limited AS (
        SELECT origin_id, destination_id, od_rank
        FROM top_od_pairs
        WHERE od_rank <= p_max_od_pairs
    )
    INSERT INTO highway.baseline_od_hourly (
        origin_id,
        destination_id,
        od_type_combination,
        pattern_type,
        hour,
        origin_type,
        destination_type,
        mean_flow,
        median_flow,
        p75_flow,
        p85_flow,
        p95_flow,
        stddev_flow,
        avg_travel_time,
        passenger_small,
        passenger_large,
        truck_small,
        truck_large,
        special_small,
        special_large,
        truck_ratio,
        od_rank,
        avg_flow_rank,
        sample_count,
        baseline_batch_id,
        created_at,
        updated_at
    )
    SELECT
        src.origin_id,
        src.destination_id,
        src.od_type_combination,
        src.pattern_type,
        src.hour,
        src.origin_type,
        src.destination_type,
        src.mean,
        src.median,
        src.p75,
        src.p85,
        ROUND(src.p85 * 1.15, 2) as p95_flow,  -- Estimate P95
        src.stddev,
        src.avg_travel_time,
        src.passenger_small,
        src.passenger_large,
        src.truck_small,
        src.truck_large,
        src.special_small,
        src.special_large,
        src.truck_ratio,
        t.od_rank,
        src.mean as avg_flow_rank,
        src.data_points_count,
        v_target_batch_id,
        CURRENT_TIMESTAMP,
        CURRENT_TIMESTAMP
    FROM baseline.baseflow_pattern_od src
    INNER JOIN top_limited t
        ON src.origin_id = t.origin_id
        AND src.destination_id = t.destination_id
    WHERE src.batch_id = p_source_batch_id
        AND src.pattern_type = 'workday';

    GET DIAGNOSTICS v_workday_count = ROW_COUNT;
    RAISE NOTICE '  Workday baseline imported: % records', v_workday_count;

    -- =============================================
    -- Step 2: Import weekend pattern (Top N OD pairs)
    -- =============================================
    RAISE NOTICE '[2/3] Importing weekend pattern (Top-% OD pairs)...', p_max_od_pairs;

    WITH daily_flows AS (
        SELECT
            origin_id,
            destination_id,
            SUM(mean) as daily_total_flow
        FROM baseline.baseflow_pattern_od
        WHERE batch_id = p_source_batch_id
            AND pattern_type = 'weekend'
        GROUP BY origin_id, destination_id
    ),
    top_od_pairs AS (
        SELECT
            origin_id,
            destination_id,
            daily_total_flow,
            ROW_NUMBER() OVER (ORDER BY daily_total_flow DESC) as od_rank
        FROM daily_flows
    ),
    top_limited AS (
        SELECT origin_id, destination_id, od_rank
        FROM top_od_pairs
        WHERE od_rank <= p_max_od_pairs
    )
    INSERT INTO highway.baseline_od_hourly (
        origin_id,
        destination_id,
        od_type_combination,
        pattern_type,
        hour,
        origin_type,
        destination_type,
        mean_flow,
        median_flow,
        p75_flow,
        p85_flow,
        p95_flow,
        stddev_flow,
        avg_travel_time,
        passenger_small,
        passenger_large,
        truck_small,
        truck_large,
        special_small,
        special_large,
        truck_ratio,
        od_rank,
        avg_flow_rank,
        sample_count,
        baseline_batch_id,
        created_at,
        updated_at
    )
    SELECT
        src.origin_id,
        src.destination_id,
        src.od_type_combination,
        src.pattern_type,
        src.hour,
        src.origin_type,
        src.destination_type,
        src.mean,
        src.median,
        src.p75,
        src.p85,
        ROUND(src.p85 * 1.15, 2) as p95_flow,
        src.stddev,
        src.avg_travel_time,
        src.passenger_small,
        src.passenger_large,
        src.truck_small,
        src.truck_large,
        src.special_small,
        src.special_large,
        src.truck_ratio,
        t.od_rank,
        src.mean as avg_flow_rank,
        src.data_points_count,
        v_target_batch_id,
        CURRENT_TIMESTAMP,
        CURRENT_TIMESTAMP
    FROM baseline.baseflow_pattern_od src
    INNER JOIN top_limited t
        ON src.origin_id = t.origin_id
        AND src.destination_id = t.destination_id
    WHERE src.batch_id = p_source_batch_id
        AND src.pattern_type = 'weekend';

    GET DIAGNOSTICS v_weekend_count = ROW_COUNT;
    RAISE NOTICE '  Weekend baseline imported: % records', v_weekend_count;

    -- =============================================
    -- Step 3: Supplement holiday_free pattern
    -- =============================================
    RAISE NOTICE '[3/3] Supplementing holiday_free pattern...';

    INSERT INTO highway.baseline_od_hourly (
        origin_id,
        destination_id,
        od_type_combination,
        pattern_type,
        hour,
        origin_type,
        destination_type,
        mean_flow,
        median_flow,
        p75_flow,
        p85_flow,
        p95_flow,
        stddev_flow,
        avg_travel_time,
        passenger_small,
        passenger_large,
        truck_small,
        truck_large,
        special_small,
        special_large,
        truck_ratio,
        od_rank,
        avg_flow_rank,
        sample_count,
        baseline_batch_id,
        created_at,
        updated_at
    )
    SELECT
        origin_id,
        destination_id,
        od_type_combination,
        'holiday_free' as pattern_type,
        hour,
        origin_type,
        destination_type,
        mean_flow,
        median_flow,
        p75_flow,
        p85_flow,
        p95_flow,
        stddev_flow,
        avg_travel_time,
        passenger_small,
        passenger_large,
        truck_small,
        truck_large,
        special_small,
        special_large,
        truck_ratio,
        od_rank,
        avg_flow_rank,
        0 as sample_count,  -- Mark as supplemented
        baseline_batch_id,
        CURRENT_TIMESTAMP,
        CURRENT_TIMESTAMP
    FROM highway.baseline_od_hourly
    WHERE pattern_type = 'workday'
        AND baseline_batch_id = v_target_batch_id
        AND NOT EXISTS (
            SELECT 1 FROM highway.baseline_od_hourly t
            WHERE t.origin_id = baseline_od_hourly.origin_id
                AND t.destination_id = baseline_od_hourly.destination_id
                AND t.pattern_type = 'holiday_free'
                AND t.hour = baseline_od_hourly.hour
                AND t.baseline_batch_id = v_target_batch_id
        );

    GET DIAGNOSTICS v_holiday_free_count = ROW_COUNT;
    RAISE NOTICE '  Holiday_free supplemented: % records', v_holiday_free_count;

    v_inserted_count := v_workday_count + v_weekend_count + v_holiday_free_count;
    v_duration := EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time));

    RAISE NOTICE '';
    RAISE NOTICE '  SUCCESS: OD baseline imported for batch %', v_target_batch_id;
    RAISE NOTICE '    Workday: %, Weekend: %, Holiday_free: %',
        v_workday_count, v_weekend_count, v_holiday_free_count;
    RAISE NOTICE '    Total: % records in % seconds', v_inserted_count, ROUND(v_duration, 2);
    RAISE NOTICE '';

    RETURN FORMAT('SUCCESS: OD baseline imported. Total: %s records (Workday: %s, Weekend: %s, Holiday_free: %s)',
        v_inserted_count, v_workday_count, v_weekend_count, v_holiday_free_count);

EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE '  ERROR: %', SQLERRM;
        RETURN FORMAT('ERROR: %s', SQLERRM);
END;
$$;

-- =============================================
-- Usage Examples
-- =============================================

-- Import OD baseline for current batch (default 2400 OD pairs)
-- SELECT highway.import_od_baseline('20250616_20250713');

-- Import with different source and target batch IDs
-- SELECT highway.import_od_baseline('20250720_20250727', '20250721_20250727');

-- Import with custom OD pair limit
-- SELECT highway.import_od_baseline('20250616_20250713', NULL, 3000);

-- =============================================
-- Grant permissions
-- =============================================
GRANT EXECUTE ON FUNCTION highway.import_od_baseline(VARCHAR, VARCHAR, INTEGER) TO PUBLIC;

COMMENT ON FUNCTION highway.import_od_baseline(VARCHAR, VARCHAR, INTEGER) IS
'Import OD baseline data from baseline.baseflow_pattern_od to highway.baseline_od_hourly.
Imports top N OD pairs based on daily total flow, supplements holiday_free from workday data.';
