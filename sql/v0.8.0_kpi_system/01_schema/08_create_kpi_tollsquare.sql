-- ============================================================================
-- v0.8.0 KPI系统 - 收费站KPI汇总表
-- ============================================================================
-- 文件: 08_create_kpi_tollsquare.sql
-- 功能: 创建 highway.kpi_tollsquare_summary 表，存储收费站出入口流量KPI
-- ============================================================================

CREATE TABLE IF NOT EXISTS highway.kpi_tollsquare_summary (
    -- 主键
    batch_id VARCHAR(20) NOT NULL,
    square_code VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,

    -- 入口流量KPI
    inflow_mean NUMERIC(10,2),
    inflow_p85 NUMERIC(10,2),
    inflow_throughput_total NUMERIC(12,2),
    in_truck_ratio_mean NUMERIC(6,4),

    -- 出口流量KPI
    outflow_mean NUMERIC(10,2),
    outflow_p85 NUMERIC(10,2),
    outflow_throughput_total NUMERIC(12,2),
    out_truck_ratio_mean NUMERIC(6,4),

    -- 组合KPI
    net_flow_total NUMERIC(12,2),

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (batch_id, square_code, pattern_type)
);

COMMENT ON TABLE highway.kpi_tollsquare_summary IS 'v0.8.0 收费站KPI汇总表，存储出入口流量、货车比、吞吐量等';
COMMENT ON COLUMN highway.kpi_tollsquare_summary.inflow_throughput_total IS '入口日总吞吐量（veh/day），由小时均值聚合';
COMMENT ON COLUMN highway.kpi_tollsquare_summary.outflow_throughput_total IS '出口日总吞吐量（veh/day），由小时均值聚合';
COMMENT ON COLUMN highway.kpi_tollsquare_summary.net_flow_total IS '日净流量（入口-出口），反映区域吸引/发生';

DO $$
BEGIN
    RAISE NOTICE '✅ 表创建完成: highway.kpi_tollsquare_summary';
END $$;
