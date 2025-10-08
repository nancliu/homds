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
    -- 简化占位：先清理再插入空值结构，待MTT完善后回填
    DELETE FROM highway.weekly_pattern_kpi
    WHERE batch_id = p_batch_id AND dimension = p_dimension;

    -- 暂以 batch_kpi_summary 的实体清单为基准，插入空值行，防止前端联表时报错
    INSERT INTO highway.weekly_pattern_kpi (
        batch_id, dimension, entity_id,
        monday_mtt, tuesday_mtt, wednesday_mtt, thursday_mtt,
        friday_mtt, saturday_mtt, sunday_mtt,
        weekday_avg_mtt, weekend_avg_mtt, weekly_pattern_coef,
        weekday_data_points, weekend_data_points
    )
    SELECT DISTINCT
        p_batch_id,
        p_dimension,
        bks.entity_id,
        NULL::NUMERIC, NULL::NUMERIC, NULL::NUMERIC, NULL::NUMERIC,
        NULL::NUMERIC, NULL::NUMERIC, NULL::NUMERIC,
        NULL::NUMERIC, NULL::NUMERIC, NULL::NUMERIC,
        NULL::INT, NULL::INT
    FROM highway.batch_kpi_summary bks
    WHERE bks.batch_id = p_batch_id AND bks.dimension = p_dimension;

    RAISE NOTICE 'calculate_weekly_pattern_kpi completed: batch=%, dimension=%', p_batch_id, p_dimension;
END;
$$ LANGUAGE plpgsql;


