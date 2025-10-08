-- ============================================================================
-- v0.8.0 KPI系统 - OD KPI汇总表
-- ============================================================================
-- 文件: 09_create_kpi_od.sql
-- 功能: 创建 highway.kpi_od_summary 表，存储OD流量与行程时间KPI
-- ============================================================================

CREATE TABLE IF NOT EXISTS highway.kpi_od_summary (
    -- 主键
    batch_id VARCHAR(20) NOT NULL,
    origin_id VARCHAR(100) NOT NULL,
    destination_id VARCHAR(100) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,

    -- 流量KPI
    flow_mean NUMERIC(10,2),
    flow_p85 NUMERIC(10,2),
    flow_throughput_total NUMERIC(12,2),
    truck_ratio_mean NUMERIC(6,4),

    -- 行程时间KPI
    avg_travel_time_mean NUMERIC(10,2), -- 单位：分钟

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (batch_id, origin_id, destination_id, pattern_type)
);

CREATE INDEX IF NOT EXISTS idx_kpi_od_batch ON highway.kpi_od_summary(batch_id);
CREATE INDEX IF NOT EXISTS idx_kpi_od_origin ON highway.kpi_od_summary(origin_id);
CREATE INDEX IF NOT EXISTS idx_kpi_od_destination ON highway.kpi_od_summary(destination_id);

COMMENT ON TABLE highway.kpi_od_summary IS 'v0.8.0 OD KPI汇总表，存储OD流量、货车比、平均行程时间等';
COMMENT ON COLUMN highway.kpi_od_summary.avg_travel_time_mean IS '日均的平均行程时间（分钟），由baseline小时级avg_travel_time聚合';

DO $$
BEGIN
    RAISE NOTICE '✅ 表创建完成: highway.kpi_od_summary';
END $$;
