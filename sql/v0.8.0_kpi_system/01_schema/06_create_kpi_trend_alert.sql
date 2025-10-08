-- ============================================================================
-- v0.8.0 KPI系统 - 趋势预警表
-- ============================================================================
-- 文件: 06_create_kpi_trend_alert.sql
-- 功能: 创建 highway.kpi_trend_alert 表，存储批次级KPI趋势检测与预警结果
-- 依赖: highway.batch_kpi_summary, highway.historical_baseline
-- ============================================================================

-- 2.2.1 趋势预警表
CREATE TABLE IF NOT EXISTS highway.kpi_trend_alert (
    -- 主键
    alert_id SERIAL PRIMARY KEY,

    -- 关键维度
    batch_id VARCHAR(20) NOT NULL,
    dimension VARCHAR(20) NOT NULL,            -- gantry/section/route/demonstration
    entity_id VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,         -- workday/weekend/holiday_free/holiday_nofree

    -- KPI项
    kpi_name VARCHAR(50) NOT NULL,             -- 如: mtt_mean/speed_mean/flow_mean/capacity_utilization

    -- 当前值 vs 基线
    current_value NUMERIC(10,2),
    baseline_mean NUMERIC(10,2),
    baseline_std NUMERIC(10,2),
    deviation_value NUMERIC(10,2),            -- 偏离值 = current - mean
    deviation_sigma NUMERIC(6,3),             -- 偏离的标准差倍数 = (current-mean)/std

    -- 统计检验（可选）
    t_statistic NUMERIC(10,4),
    p_value NUMERIC(8,6),
    is_significant BOOLEAN,

    -- 趋势与等级
    trend_direction VARCHAR(10),              -- up/down/stable
    alert_level VARCHAR(20),                  -- normal/warning/critical
    consecutive_batches INT,                  -- 连续异常批次数

    -- 驱动因素（可选）
    primary_driver VARCHAR(100),
    driver_contribution_pct NUMERIC(5,2),
    secondary_driver VARCHAR(100),

    -- 元数据
    alert_message TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 索引
CREATE INDEX IF NOT EXISTS idx_kpi_alert_batch ON highway.kpi_trend_alert(batch_id);
CREATE INDEX IF NOT EXISTS idx_kpi_alert_level ON highway.kpi_trend_alert(alert_level, created_at);
CREATE INDEX IF NOT EXISTS idx_kpi_alert_entity ON highway.kpi_trend_alert(dimension, entity_id);

-- 注释
COMMENT ON TABLE highway.kpi_trend_alert IS 'v0.8.0 趋势预警表：记录批次KPI与历史基线的偏离与预警等级';
COMMENT ON COLUMN highway.kpi_trend_alert.deviation_sigma IS 'Z-score：偏离标准差倍数，绝对值>2为Critical';

-- 确认信息
DO $$
BEGIN
    RAISE NOTICE '✅ 表创建完成: highway.kpi_trend_alert';
END $$;


