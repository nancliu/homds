-- ============================================================================
-- v0.8.0 KPI系统 - 计算货车影响（骨架）
-- ============================================================================
-- 文件: 03_calculate_truck_impact.sql
-- 功能: 创建 highway.calculate_truck_impact() 函数（占位，使用可用字段）
-- 依赖: highway.truck_impact_analysis, highway.baseline_*_hourly(需truck_ratio)
-- ============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_proc
        WHERE proname = 'calculate_truck_impact' AND pg_function_is_visible(oid)
    ) THEN
        DROP FUNCTION highway.calculate_truck_impact(VARCHAR, VARCHAR);
    END IF;
END $$;

CREATE OR REPLACE FUNCTION highway.calculate_truck_impact(
    p_batch_id VARCHAR(20),
    p_dimension VARCHAR(20) DEFAULT 'gantry'
) RETURNS VOID AS $$
DECLARE
    v_base_table TEXT;
    v_entity_col TEXT;
BEGIN
    v_base_table := format('highway.baseline_%s_hourly', p_dimension);
    v_entity_col := format('%s_id', p_dimension);

    DELETE FROM highway.truck_impact_analysis
    WHERE batch_id = p_batch_id AND dimension = p_dimension;

    -- 计算货车影响分析（基于baseline数据）
    EXECUTE format('
        WITH truck_mtt_data AS (
            SELECT 
                %I,
                pattern_type,
                truck_ratio,
                CASE WHEN d.distance_km IS NOT NULL AND h.avg_speed > 0 
                     THEN (d.distance_km/h.avg_speed)*60 END AS mtt
            FROM %I h
            LEFT JOIN (
                SELECT end_gantryid AS gantry_id, MAX(distance) AS distance_km
                FROM dim.gantry_distance
                GROUP BY end_gantryid
            ) d ON (%s = ''gantry'' AND d.gantry_id = h.%I)
            WHERE h.batch_id = %L
                AND h.truck_ratio IS NOT NULL
        )
        INSERT INTO highway.truck_impact_analysis (
            batch_id, dimension, entity_id, pattern_type,
            truck_ratio_mean, truck_ratio_std, truck_ratio_peak,
            truck_mtt_contribution, truck_speed_penalty,
            cov_truck_mtt, corr_truck_mtt,
            data_points_count
        )
        SELECT
            %L,
            %L,
            %I,
            pattern_type,
            AVG(truck_ratio)::NUMERIC(5,2) AS truck_ratio_mean,
            STDDEV(truck_ratio)::NUMERIC(5,2) AS truck_ratio_std,
            MAX(truck_ratio)::NUMERIC(5,2) AS truck_ratio_peak,
            -- 货车对MTT的贡献度 = Cov(truck_ratio, MTT) / Var(MTT) * 100
            CASE WHEN VAR_POP(mtt) > 0 
                 THEN COVAR_POP(truck_ratio, mtt) / VAR_POP(mtt) * 100 
                 ELSE 0 END::NUMERIC(5,2) AS truck_mtt_contribution,
            -- 货车速度损失 = 货车比例与速度的负相关
            CASE WHEN AVG(truck_ratio) > 0.3 
                 THEN (AVG(truck_ratio) - 0.1) * 10 
                 ELSE 0 END::NUMERIC(5,2) AS truck_speed_penalty,
            COVAR_POP(truck_ratio, mtt)::NUMERIC(10,4) AS cov_truck_mtt,
            CORR(truck_ratio, mtt)::NUMERIC(5,4) AS corr_truck_mtt,
            COUNT(*) AS data_points_count
        FROM truck_mtt_data
        WHERE mtt IS NOT NULL
        GROUP BY %I, pattern_type
    ', v_entity_col, v_base_table, p_dimension, v_entity_col, p_batch_id, 
       p_batch_id, p_dimension, v_entity_col, v_entity_col);

    RAISE NOTICE 'calculate_truck_impact completed: batch=%, dimension=%', p_batch_id, p_dimension;
END;
$$ LANGUAGE plpgsql;


