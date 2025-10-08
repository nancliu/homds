-- =============================================
-- Phase 2C: OD Baseline Import Function (Optimized)
-- =============================================
-- Optimized version using materialized CTEs and indexes
-- =============================================

CREATE OR REPLACE FUNCTION highway.import_od_baseline_optimized(
    p_source_batch_id VARCHAR,
    p_target_batch_id VARCHAR DEFAULT NULL,
    p_max_od_pairs INTEGER DEFAULT 2400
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
    RAISE NOTICE 'Starting OD baseline import (Optimized)...';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Source batch: %', p_source_batch_id;
    RAISE NOTICE 'Target batch: %', v_target_batch_id;
    RAISE NOTICE 'Max OD pairs: %', p_max_od_pairs;
    RAISE NOTICE '';

    -- Create temporary table for top OD pairs
    DROP TABLE IF EXISTS temp_top_od_workday;
    CREATE TEMP TABLE temp_top_od_workday AS
    SELECT
        origin_id,
        destination_id,
        SUM(mean) as daily_total_flow,
        ROW_NUMBER() OVER (ORDER BY SUM(mean) DESC) as od_rank
    FROM baseline.baseflow_pattern_od
    WHERE batch_id = p_source_batch_id
        AND pattern_type = 'workday'
    GROUP BY origin_id, destination_id
    HAVING SUM(mean) > 0
    LIMIT p_max_od_pairs;

    CREATE INDEX idx_temp_top_od_workday ON temp_top_od_workday(origin_id, destination_id);

    -- Import workday
    RAISE NOTICE '[1/3] Importing workday pattern...';

    INSERT INTO highway.baseline_od_hourly (
        origin_id, destination_id, od_type_combination, pattern_type, hour,
        origin_type, destination_type, mean_flow, median_flow, p75_flow,
        p85_flow, p95_flow, stddev_flow, avg_travel_time,
        passenger_small, passenger_large, truck_small, truck_large,
        special_small, special_large, truck_ratio,
        od_rank, avg_flow_rank, sample_count, baseline_batch_id
    )
    SELECT
        src.origin_id, src.destination_id, src.od_type_combination,
        src.pattern_type, src.hour, src.origin_type, src.destination_type,
        src.mean, src.median, src.p75, src.p85,
        ROUND(src.p85 * 1.15, 2),
        src.stddev, src.avg_travel_time,
        src.passenger_small, src.passenger_large, src.truck_small, src.truck_large,
        src.special_small, src.special_large, src.truck_ratio,
        t.od_rank, src.mean, src.data_points_count, v_target_batch_id
    FROM baseline.baseflow_pattern_od src
    INNER JOIN temp_top_od_workday t USING (origin_id, destination_id)
    WHERE src.batch_id = p_source_batch_id
        AND src.pattern_type = 'workday';

    GET DIAGNOSTICS v_workday_count = ROW_COUNT;
    RAISE NOTICE '  Workday: % records', v_workday_count;

    -- Create temporary table for weekend top OD pairs
    DROP TABLE IF EXISTS temp_top_od_weekend;
    CREATE TEMP TABLE temp_top_od_weekend AS
    SELECT
        origin_id,
        destination_id,
        SUM(mean) as daily_total_flow,
        ROW_NUMBER() OVER (ORDER BY SUM(mean) DESC) as od_rank
    FROM baseline.baseflow_pattern_od
    WHERE batch_id = p_source_batch_id
        AND pattern_type = 'weekend'
    GROUP BY origin_id, destination_id
    HAVING SUM(mean) > 0
    LIMIT p_max_od_pairs;

    CREATE INDEX idx_temp_top_od_weekend ON temp_top_od_weekend(origin_id, destination_id);

    -- Import weekend
    RAISE NOTICE '[2/3] Importing weekend pattern...';

    INSERT INTO highway.baseline_od_hourly (
        origin_id, destination_id, od_type_combination, pattern_type, hour,
        origin_type, destination_type, mean_flow, median_flow, p75_flow,
        p85_flow, p95_flow, stddev_flow, avg_travel_time,
        passenger_small, passenger_large, truck_small, truck_large,
        special_small, special_large, truck_ratio,
        od_rank, avg_flow_rank, sample_count, baseline_batch_id
    )
    SELECT
        src.origin_id, src.destination_id, src.od_type_combination,
        src.pattern_type, src.hour, src.origin_type, src.destination_type,
        src.mean, src.median, src.p75, src.p85,
        ROUND(src.p85 * 1.15, 2),
        src.stddev, src.avg_travel_time,
        src.passenger_small, src.passenger_large, src.truck_small, src.truck_large,
        src.special_small, src.special_large, src.truck_ratio,
        t.od_rank, src.mean, src.data_points_count, v_target_batch_id
    FROM baseline.baseflow_pattern_od src
    INNER JOIN temp_top_od_weekend t USING (origin_id, destination_id)
    WHERE src.batch_id = p_source_batch_id
        AND src.pattern_type = 'weekend';

    GET DIAGNOSTICS v_weekend_count = ROW_COUNT;
    RAISE NOTICE '  Weekend: % records', v_weekend_count;

    -- Supplement holiday_free
    RAISE NOTICE '[3/3] Supplementing holiday_free...';

    INSERT INTO highway.baseline_od_hourly (
        origin_id, destination_id, od_type_combination, pattern_type, hour,
        origin_type, destination_type, mean_flow, median_flow, p75_flow,
        p85_flow, p95_flow, stddev_flow, avg_travel_time,
        passenger_small, passenger_large, truck_small, truck_large,
        special_small, special_large, truck_ratio,
        od_rank, avg_flow_rank, sample_count, baseline_batch_id
    )
    SELECT
        origin_id, destination_id, od_type_combination,
        'holiday_free', hour, origin_type, destination_type,
        mean_flow, median_flow, p75_flow, p85_flow, p95_flow,
        stddev_flow, avg_travel_time,
        passenger_small, passenger_large, truck_small, truck_large,
        special_small, special_large, truck_ratio,
        od_rank, avg_flow_rank, 0, baseline_batch_id
    FROM highway.baseline_od_hourly
    WHERE pattern_type = 'workday'
        AND baseline_batch_id = v_target_batch_id;

    GET DIAGNOSTICS v_holiday_free_count = ROW_COUNT;
    RAISE NOTICE '  Holiday_free: % records', v_holiday_free_count;

    v_inserted_count := v_workday_count + v_weekend_count + v_holiday_free_count;
    v_duration := EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time));

    RAISE NOTICE '';
    RAISE NOTICE 'SUCCESS: OD imported for batch %', v_target_batch_id;
    RAISE NOTICE '  Total: % records in % seconds', v_inserted_count, ROUND(v_duration, 2);

    RETURN FORMAT('SUCCESS: %s records (Workday: %s, Weekend: %s, Holiday_free: %s)',
        v_inserted_count, v_workday_count, v_weekend_count, v_holiday_free_count);

EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'ERROR: %', SQLERRM;
        RETURN FORMAT('ERROR: %s', SQLERRM);
END;
$$;

GRANT EXECUTE ON FUNCTION highway.import_od_baseline_optimized(VARCHAR, VARCHAR, INTEGER) TO PUBLIC;
