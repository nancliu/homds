-- ============================================================================
-- v0.8.0 KPI系统 - 计算批次KPI主函数（骨架）
-- ============================================================================
-- 文件: 01_calculate_batch_kpi.sql
-- 功能: 创建 highway.calculate_batch_kpi() 主函数（幂等、仅骨架，安全执行）
-- 依赖: highway.batch_kpi_summary, highway.baseline_*_hourly
-- 注意: 分步实现，MTT等需要距离或OD数据，先占位
-- ============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_proc
        WHERE proname = 'calculate_batch_kpi' AND pg_function_is_visible(oid)
    ) THEN
        DROP FUNCTION highway.calculate_batch_kpi(VARCHAR, VARCHAR);
    END IF;
END $$;

CREATE OR REPLACE FUNCTION highway.calculate_batch_kpi(
    p_batch_id VARCHAR(20),
    p_dimension VARCHAR(20) DEFAULT 'gantry'
) RETURNS VOID AS $$
DECLARE
    v_base_table TEXT;
    v_entity_col TEXT;
    v_sql TEXT;
BEGIN
    -- 0) 根据维度确定基础表和实体列
    CASE p_dimension
        WHEN 'gantry' THEN
            v_base_table := 'baseline.baseflow_pattern_gantry';
            v_entity_col := 'gantry_id';
        WHEN 'tollsquare_entry' THEN
            v_base_table := 'baseline.baseflow_pattern_tollsquare_on';
            v_entity_col := 'square_code';
        WHEN 'tollsquare_exit' THEN
            v_base_table := 'baseline.baseflow_pattern_tollsquare_off';
            v_entity_col := 'square_code';
        WHEN 'od' THEN
            v_base_table := 'baseline.baseflow_pattern_od';
            v_entity_col := 'origin_id';
        ELSE
            RAISE EXCEPTION 'Unsupported dimension: %. Supported: gantry, tollsquare_entry, tollsquare_exit, od', p_dimension;
    END CASE;

    -- 1) 清理同批次同维度旧数据（幂等）
    DELETE FROM highway.batch_kpi_summary
    WHERE batch_id = p_batch_id AND dimension = p_dimension;

    -- 2) 插入基础KPI（根据维度适用性计算）
    v_sql := format(
        'WITH dist AS (
            SELECT end_gantryid AS gantry_id, MAX(distance) AS distance_km
            FROM dim.gantry_distance
            GROUP BY end_gantryid
        )
        INSERT INTO highway.batch_kpi_summary (
            batch_id, dimension, entity_id, pattern_type,
            mtt_mean, mtt_p50, mtt_p85, mtt_p95, mtt_std,
            speed_mean, speed_std, speed_p85, free_flow_speed,
            flow_p85, flow_p95, flow_mean,
            throughput_capacity, estimated_capacity, vc_ratio, congestion_hours,
            speed_volatility_index, peak_dispersion, capacity_redundancy,
            data_points_count, distance_km
        )
        SELECT
            $1 AS batch_id,
            $2 AS dimension,
            CASE WHEN $2 = ''od'' THEN CONCAT(h.origin_id, ''_'', h.destination_id) ELSE h.%1$I END AS entity_id,
            h.pattern_type,
            -- 时间指标（5项）- 仅适用于OD维度
            CASE WHEN $2 = ''od'' THEN AVG(h.avg_travel_time / 60.0)::NUMERIC(10,2) ELSE NULL::NUMERIC END AS mtt_mean,
            CASE WHEN $2 = ''od'' THEN PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY h.avg_travel_time / 60.0)::NUMERIC(10,2) ELSE NULL::NUMERIC END AS mtt_p50,
            CASE WHEN $2 = ''od'' THEN PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY h.avg_travel_time / 60.0)::NUMERIC(10,2) ELSE NULL::NUMERIC END AS mtt_p85,
            CASE WHEN $2 = ''od'' THEN PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY h.avg_travel_time / 60.0)::NUMERIC(10,2) ELSE NULL::NUMERIC END AS mtt_p95,
            CASE WHEN $2 = ''od'' THEN STDDEV(h.avg_travel_time / 60.0)::NUMERIC(10,2) ELSE NULL::NUMERIC END AS mtt_std,
            -- 速度指标（4项）- 仅适用于门架维度
            CASE WHEN $2 = ''gantry'' THEN AVG(h.avg_speed)::NUMERIC(6,2) ELSE NULL::NUMERIC END AS speed_mean,
            CASE WHEN $2 = ''gantry'' THEN STDDEV(h.avg_speed)::NUMERIC(6,2) ELSE NULL::NUMERIC END AS speed_std,
            CASE WHEN $2 = ''gantry'' THEN PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY h.avg_speed)::NUMERIC(6,2) ELSE NULL::NUMERIC END AS speed_p85,
            CASE WHEN $2 = ''gantry'' THEN AVG(h.free_flow_speed)::NUMERIC(6,2) ELSE NULL::NUMERIC END AS free_flow_speed,
            -- 流量指标（3项）
            PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY h.mean)::NUMERIC(10,2) AS flow_p85,
            PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY h.mean)::NUMERIC(10,2) AS flow_p95,
            AVG(h.mean)::NUMERIC(10,2) AS flow_mean,
            
            -- 通行能力指标（4项）
            SUM(h.mean)::NUMERIC(10,2) AS throughput_capacity,
            PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY h.mean) * 4::NUMERIC(10,2) AS estimated_capacity,
            PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY h.mean) / NULLIF(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY h.mean) * 4, 0)::NUMERIC(5,3) AS vc_ratio,
            CASE WHEN $2 = ''gantry'' THEN (COUNT(*) FILTER (WHERE h.avg_speed IS NOT NULL AND h.free_flow_speed IS NOT NULL AND h.avg_speed < 0.6 * h.free_flow_speed))::NUMERIC(6,2) ELSE 0::NUMERIC END AS congestion_hours,
            
            -- 衍生指标（4项）
            CASE WHEN $2 = ''gantry'' THEN STDDEV(h.avg_speed) / NULLIF(AVG(h.avg_speed), 0)::NUMERIC(5,2) ELSE NULL::NUMERIC END AS speed_volatility_index,
            CASE WHEN $2 = ''od'' THEN 
                (PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY h.avg_travel_time / 60.0) - 
                 PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY h.avg_travel_time / 60.0)) / 
                NULLIF(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY h.avg_travel_time / 60.0), 0)::NUMERIC(5,2)
            ELSE NULL::NUMERIC END AS peak_dispersion,
            (PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY h.mean) * 4 - PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY h.mean)) / 
            NULLIF(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY h.mean) * 4, 0)::NUMERIC(5,2) AS capacity_redundancy,
            
            -- 统计字段
            COUNT(*) AS data_points_count,
            CASE WHEN $2 = ''gantry'' THEN MAX(d.distance_km)::NUMERIC(10,3) ELSE NULL::NUMERIC END AS distance_km
        FROM %2$s h
        LEFT JOIN dist d ON ($2 = ''gantry'' AND d.gantry_id = h.%1$I)
        WHERE h.batch_id = $1
        GROUP BY %3$s, CASE WHEN $2 = ''od'' THEN h.destination_id ELSE NULL END, h.pattern_type',
        v_entity_col, v_base_table, v_entity_col);

    EXECUTE v_sql USING p_batch_id, p_dimension;

    RAISE NOTICE 'calculate_batch_kpi completed: batch=%, dimension=%', p_batch_id, p_dimension;
END;
$$ LANGUAGE plpgsql;


