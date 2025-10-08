-- ============================================================================
-- v0.8.0 KPI系统 - 计算收费站KPI函数
-- ============================================================================
-- 文件: 07_calculate_kpi_tollsquare.sql
-- 功能: 创建 highway.calculate_kpi_tollsquare() 函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.calculate_kpi_tollsquare(
    p_batch_id VARCHAR(20)
) RETURNS VOID AS $$
BEGIN
    -- 清理旧数据
    DELETE FROM highway.kpi_tollsquare_summary WHERE batch_id = p_batch_id;

    -- 计算并插入新数据
    INSERT INTO highway.kpi_tollsquare_summary (
        batch_id, square_code, pattern_type,
        inflow_mean, inflow_p85, inflow_throughput_total, in_truck_ratio_mean,
        outflow_mean, outflow_p85, outflow_throughput_total, out_truck_ratio_mean,
        net_flow_total
    )
    WITH inflow AS (
        SELECT
            square_code,
            pattern_type,
            AVG(mean) AS inflow_mean,
            PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY mean) AS inflow_p85,
            SUM(mean) AS inflow_throughput_total,
            AVG(truck_ratio) AS in_truck_ratio_mean
        FROM baseline.baseflow_pattern_tollsquare_on
        WHERE batch_id = p_batch_id
        GROUP BY square_code, pattern_type
    ),
    outflow AS (
        SELECT
            square_code,
            pattern_type,
            AVG(mean) AS outflow_mean,
            PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY mean) AS outflow_p85,
            SUM(mean) AS outflow_throughput_total,
            AVG(truck_ratio) AS out_truck_ratio_mean
        FROM baseline.baseflow_pattern_tollsquare_off
        WHERE batch_id = p_batch_id
        GROUP BY square_code, pattern_type
    )
    SELECT
        p_batch_id,
        COALESCE(i.square_code, o.square_code),
        COALESCE(i.pattern_type, o.pattern_type),
        i.inflow_mean,
        i.inflow_p85,
        i.inflow_throughput_total,
        i.in_truck_ratio_mean,
        o.outflow_mean,
        o.outflow_p85,
        o.outflow_throughput_total,
        o.out_truck_ratio_mean,
        COALESCE(i.inflow_throughput_total, 0) - COALESCE(o.outflow_throughput_total, 0) AS net_flow_total
    FROM inflow i
    FULL JOIN outflow o ON i.square_code = o.square_code AND i.pattern_type = o.pattern_type;

    RAISE NOTICE 'calculate_kpi_tollsquare completed: batch=%', p_batch_id;
END;
$$ LANGUAGE plpgsql;

DO $$
BEGIN
    RAISE NOTICE '✅ 函数创建完成: highway.calculate_kpi_tollsquare';
END $$;
