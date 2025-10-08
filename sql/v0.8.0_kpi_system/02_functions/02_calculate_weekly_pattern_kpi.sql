-- ============================================================================
-- v0.8.0 KPI系统 - 计算周模式KPI（骨架）
-- ============================================================================
-- 文件: 02_calculate_weekly_pattern_kpi.sql
-- 功能: 创建 highway.calculate_weekly_pattern_kpi() 函数（先占位，可安全重复执行）
-- 依赖: highway.weekly_pattern_kpi, highway.batch_kpi_summary（含mtt占位/后续补充）
-- ============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_proc
        WHERE proname = 'calculate_weekly_pattern_kpi' AND pg_function_is_visible(oid)
    ) THEN
        DROP FUNCTION highway.calculate_weekly_pattern_kpi(VARCHAR, VARCHAR);
    END IF;
END $$;

CREATE OR REPLACE FUNCTION highway.calculate_weekly_pattern_kpi(
    p_batch_id VARCHAR(20),
    p_dimension VARCHAR(20) DEFAULT 'gantry'
) RETURNS VOID AS $$
BEGIN
    -- 清理旧数据
    DELETE FROM highway.weekly_pattern_kpi
    WHERE batch_id = p_batch_id AND dimension = p_dimension;

    -- 基于baseline数据计算周模式KPI
    INSERT INTO highway.weekly_pattern_kpi (
        batch_id, dimension, entity_id,
        monday_mtt, tuesday_mtt, wednesday_mtt, thursday_mtt,
        friday_mtt, saturday_mtt, sunday_mtt,
        weekday_avg_mtt, weekend_avg_mtt, weekly_pattern_coef,
        weekday_data_points, weekend_data_points
    )
    WITH daily_mtt AS (
        SELECT 
            gantry_id AS entity_id,
            EXTRACT(DOW FROM stat_date) AS dow,
            AVG(CASE WHEN d.distance_km IS NOT NULL AND h.avg_speed > 0 
                     THEN (d.distance_km/h.avg_speed)*60 END) AS avg_mtt
        FROM baseline.baseflow_pattern_gantry h
        LEFT JOIN (
            SELECT end_gantryid AS gantry_id, MAX(distance) AS distance_km
            FROM dim.gantry_distance
            GROUP BY end_gantryid
        ) d ON d.gantry_id = h.gantry_id
        WHERE h.batch_id = p_batch_id
        GROUP BY gantry_id, EXTRACT(DOW FROM stat_date)
    ),
    pivoted AS (
        SELECT
            entity_id,
            MAX(CASE WHEN dow = 1 THEN avg_mtt END) AS mon_mtt,
            MAX(CASE WHEN dow = 2 THEN avg_mtt END) AS tue_mtt,
            MAX(CASE WHEN dow = 3 THEN avg_mtt END) AS wed_mtt,
            MAX(CASE WHEN dow = 4 THEN avg_mtt END) AS thu_mtt,
            MAX(CASE WHEN dow = 5 THEN avg_mtt END) AS fri_mtt,
            MAX(CASE WHEN dow = 6 THEN avg_mtt END) AS sat_mtt,
            MAX(CASE WHEN dow = 0 THEN avg_mtt END) AS sun_mtt
        FROM daily_mtt
        GROUP BY entity_id
    )
    SELECT
        p_batch_id,
        p_dimension,
        entity_id,
        mon_mtt, tue_mtt, wed_mtt, thu_mtt, fri_mtt, sat_mtt, sun_mtt,
        (mon_mtt + tue_mtt + wed_mtt + thu_mtt + fri_mtt) / 5.0 AS weekday_avg_mtt,
        (sat_mtt + sun_mtt) / 2.0 AS weekend_avg_mtt,
        (fri_mtt - sun_mtt) / NULLIF((mon_mtt + tue_mtt + wed_mtt + thu_mtt + fri_mtt + sat_mtt + sun_mtt) / 7.0, 0) AS weekly_pattern_coef,
        CASE WHEN mon_mtt IS NOT NULL THEN 1 ELSE 0 END + 
        CASE WHEN tue_mtt IS NOT NULL THEN 1 ELSE 0 END + 
        CASE WHEN wed_mtt IS NOT NULL THEN 1 ELSE 0 END + 
        CASE WHEN thu_mtt IS NOT NULL THEN 1 ELSE 0 END + 
        CASE WHEN fri_mtt IS NOT NULL THEN 1 ELSE 0 END AS weekday_data_points,
        CASE WHEN sat_mtt IS NOT NULL THEN 1 ELSE 0 END + 
        CASE WHEN sun_mtt IS NOT NULL THEN 1 ELSE 0 END AS weekend_data_points
    FROM pivoted;

    RAISE NOTICE 'calculate_weekly_pattern_kpi completed: batch=%, dimension=%', p_batch_id, p_dimension;
END;
$$ LANGUAGE plpgsql;


