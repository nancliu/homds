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
    -- 0) 解析基础表与实体列
    -- 本阶段仅支持 gantry，且统一使用 baseline 源表
    v_base_table := 'baseline.baseflow_pattern_gantry';
    v_entity_col := 'gantry_id';

    -- 1) 清理同批次同维度旧数据（幂等）
    DELETE FROM highway.batch_kpi_summary
    WHERE batch_id = p_batch_id AND dimension = p_dimension;

    -- 2) 插入基础KPI（时间类：仅在gantry维度按distance_km计算；其它维度暂置NULL）
    v_sql := format(
        'WITH dist AS (
            SELECT end_gantryid AS gantry_id, MAX(distance) AS distance_km
            FROM dim.gantry_distance
            GROUP BY end_gantryid
        )
        INSERT INTO highway.batch_kpi_summary (
            batch_id, dimension, entity_id, pattern_type,
            mtt_mean, mtt_p85, mtt_std,
            speed_mean, speed_p85, free_flow_speed,
            flow_p85, flow_p95, flow_mean,
            throughput_capacity, vc_ratio, congestion_hours,
            data_points_count, distance_km
        )
        SELECT
            $1 AS batch_id,
            $2 AS dimension,
            h.%1$I AS entity_id,
            h.pattern_type,
            CASE WHEN $2 = ''gantry'' THEN AVG(CASE WHEN d.distance_km IS NOT NULL AND h.avg_speed > 0 THEN (d.distance_km/h.avg_speed)*60 END)::NUMERIC(10,2) ELSE NULL::NUMERIC END AS mtt_mean,
            CASE WHEN $2 = ''gantry'' THEN PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY CASE WHEN d.distance_km IS NOT NULL AND h.avg_speed > 0 THEN (d.distance_km/h.avg_speed)*60 END)::NUMERIC(10,2) ELSE NULL::NUMERIC END AS mtt_p85,
            CASE WHEN $2 = ''gantry'' THEN STDDEV(CASE WHEN d.distance_km IS NOT NULL AND h.avg_speed > 0 THEN (d.distance_km/h.avg_speed)*60 END)::NUMERIC(10,2) ELSE NULL::NUMERIC END AS mtt_std,
            AVG(h.avg_speed)::NUMERIC(6,2) AS speed_mean,
            PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY h.avg_speed)::NUMERIC(6,2) AS speed_p85,
            -- 流量/容量类（以baseline小时均值为基础进行日内聚合）
            AVG(h.free_flow_speed)::NUMERIC(6,2) AS free_flow_speed,
            PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY h.mean)::NUMERIC(10,2) AS flow_p85,
            PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY h.mean)::NUMERIC(10,2) AS flow_p95,
            AVG(h.mean)::NUMERIC(10,2) AS flow_mean,
            SUM(h.mean)::NUMERIC(10,2) AS throughput_capacity,
            NULL::NUMERIC(5,3) AS vc_ratio,
            (COUNT(*) FILTER (WHERE h.avg_speed IS NOT NULL AND h.free_flow_speed IS NOT NULL AND h.avg_speed < 0.6 * h.free_flow_speed))::NUMERIC(6,2) AS congestion_hours,
            COUNT(*) AS data_points_count,
            CASE WHEN $2 = ''gantry'' THEN MAX(d.distance_km)::NUMERIC(10,3) ELSE NULL::NUMERIC END AS distance_km
        FROM %2$s h
        LEFT JOIN dist d ON ($2 = ''gantry'' AND d.gantry_id = h.%1$I)
        WHERE h.batch_id = $1
        GROUP BY h.%1$I, h.pattern_type',
        v_entity_col, v_base_table);

    EXECUTE v_sql USING p_batch_id, p_dimension;

    RAISE NOTICE 'calculate_batch_kpi completed: batch=%, dimension=%', p_batch_id, p_dimension;
END;
$$ LANGUAGE plpgsql;


