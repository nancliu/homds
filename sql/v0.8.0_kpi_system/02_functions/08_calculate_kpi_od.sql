-- ============================================================================
-- v0.8.0 KPI系统 - 计算OD KPI函数
-- ============================================================================
-- 文件: 08_calculate_kpi_od.sql
-- 功能: 创建 highway.calculate_kpi_od() 函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.calculate_kpi_od(
    p_batch_id VARCHAR(20)
) RETURNS VOID AS $$
BEGIN
    -- 清理旧数据
    DELETE FROM highway.kpi_od_summary WHERE batch_id = p_batch_id;

    -- 计算并插入新数据
    INSERT INTO highway.kpi_od_summary (
        batch_id, origin_id, destination_id, pattern_type,
        flow_mean, flow_p85, flow_throughput_total, truck_ratio_mean,
        avg_travel_time_mean
    )
    SELECT
        p_batch_id,
        origin_id,
        destination_id,
        pattern_type,
        AVG(mean) AS flow_mean,
        PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY mean) AS flow_p85,
        SUM(mean) AS flow_throughput_total,
        AVG(truck_ratio) AS truck_ratio_mean,
        AVG(avg_travel_time / 60.0) AS avg_travel_time_mean -- 秒转换为分钟
    FROM baseline.baseflow_pattern_od
    WHERE batch_id = p_batch_id
    GROUP BY origin_id, destination_id, pattern_type;

    RAISE NOTICE 'calculate_kpi_od completed: batch=%', p_batch_id;
END;
$$ LANGUAGE plpgsql;

DO $$
BEGIN
    RAISE NOTICE '✅ 函数创建完成: highway.calculate_kpi_od';
END $$;
