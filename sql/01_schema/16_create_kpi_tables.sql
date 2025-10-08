-- =============================================================
-- v0.8.0 KPI核心表（本期5张，不含天气）
-- =============================================================

CREATE SCHEMA IF NOT EXISTS highway;

-- 1) 批次KPI汇总（核心）
CREATE TABLE IF NOT EXISTS highway.batch_kpi_summary (
    batch_id VARCHAR(20) NOT NULL,
    dimension VARCHAR(20) NOT NULL,      -- 'gantry' | 'tollsquare_entry' | 'tollsquare_exit' | 'od'
    entity_id VARCHAR(100) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,   -- 'workday' | 'weekend' | 'holiday_free' | 'holiday_nofree'

    -- 时间指标（分钟，仅OD；门架为距离/速度换算近似）
    mtt_mean NUMERIC(8,2),
    mtt_std NUMERIC(8,2),
    tt50 NUMERIC(8,2),
    tt85 NUMERIC(8,2),
    tt95 NUMERIC(8,2),

    -- 速度指标（km/h，仅门架）
    speed_mean NUMERIC(6,2),
    speed_std NUMERIC(6,2),
    free_flow_speed NUMERIC(6,2),

    -- 流量指标（veh/h）
    flow_mean NUMERIC(10,2),
    flow_p85 NUMERIC(10,2),
    flow_p95 NUMERIC(10,2),

    -- 通行能力
    throughput_total NUMERIC(14,2),
    estimated_capacity NUMERIC(10,2),
    capacity_utilization NUMERIC(7,4),    -- %
    congestion_hours INT,                 -- 小时数，仅门架

    -- 衍生指标
    speed_volatility_index NUMERIC(6,4),
    peak_dispersion NUMERIC(12,4),
    capacity_redundancy NUMERIC(6,4),

    -- 元数据
    sample_count INT,
    data_completeness NUMERIC(7,4),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (batch_id, dimension, entity_id, pattern_type)
);

CREATE INDEX IF NOT EXISTS idx_kpi_batch ON highway.batch_kpi_summary(batch_id);
CREATE INDEX IF NOT EXISTS idx_kpi_dimension ON highway.batch_kpi_summary(dimension, entity_id);

-- 2) 周模式KPI
CREATE TABLE IF NOT EXISTS highway.weekly_pattern_kpi (
    batch_id VARCHAR(20) NOT NULL,
    dimension VARCHAR(20) NOT NULL,
    entity_id VARCHAR(100) NOT NULL,

    monday_mtt NUMERIC(8,2),
    tuesday_mtt NUMERIC(8,2),
    wednesday_mtt NUMERIC(8,2),
    thursday_mtt NUMERIC(8,2),
    friday_mtt NUMERIC(8,2),
    saturday_mtt NUMERIC(8,2),
    sunday_mtt NUMERIC(8,2),

    monday_flow NUMERIC(12,2),
    tuesday_flow NUMERIC(12,2),
    wednesday_flow NUMERIC(12,2),
    thursday_flow NUMERIC(12,2),
    friday_flow NUMERIC(12,2),
    saturday_flow NUMERIC(12,2),
    sunday_flow NUMERIC(12,2),

    weekly_pattern_coef NUMERIC(12,4),
    weekday_weekend_ratio NUMERIC(12,4),
    friday_premium NUMERIC(12,4),

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (batch_id, dimension, entity_id)
);

-- 3) 货车影响分析
CREATE TABLE IF NOT EXISTS highway.truck_impact_analysis (
    batch_id VARCHAR(20) NOT NULL,
    dimension VARCHAR(20) NOT NULL,
    entity_id VARCHAR(100) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,

    truck_ratio_mean NUMERIC(6,2),
    truck_ratio_std NUMERIC(6,2),
    truck_ratio_peak NUMERIC(6,2),

    truck_mtt_contribution NUMERIC(6,2),
    truck_speed_penalty NUMERIC(6,2),
    cov_truck_mtt NUMERIC(12,4),
    corr_truck_mtt NUMERIC(8,4),

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (batch_id, dimension, entity_id, pattern_type)
);

-- 4) 历史基线（3个月滚动）
CREATE TABLE IF NOT EXISTS highway.historical_baseline (
    dimension VARCHAR(20) NOT NULL,
    entity_id VARCHAR(100) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,

    mtt_baseline_mean NUMERIC(8,2),
    mtt_baseline_std NUMERIC(8,2),
    speed_baseline_mean NUMERIC(6,2),
    speed_baseline_std NUMERIC(6,2),
    flow_baseline_mean NUMERIC(10,2),
    flow_baseline_std NUMERIC(10,2),

    mtt_upper_threshold NUMERIC(8,2),
    mtt_lower_threshold NUMERIC(8,2),
    speed_upper_threshold NUMERIC(6,2),
    speed_lower_threshold NUMERIC(6,2),
    flow_upper_threshold NUMERIC(10,2),
    flow_lower_threshold NUMERIC(10,2),

    baseline_batch_ids TEXT[],
    baseline_batch_count INT,
    baseline_start_date DATE,
    baseline_end_date DATE,
    baseline_updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (dimension, entity_id, pattern_type)
);

-- 5) 趋势预警
CREATE TABLE IF NOT EXISTS highway.kpi_trend_alert (
    alert_id SERIAL PRIMARY KEY,
    batch_id VARCHAR(20) NOT NULL,
    dimension VARCHAR(20) NOT NULL,
    entity_id VARCHAR(100) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,
    kpi_name VARCHAR(50) NOT NULL,

    current_value NUMERIC(12,2),
    baseline_mean NUMERIC(12,2),
    baseline_std NUMERIC(12,2),
    deviation_value NUMERIC(12,2),
    deviation_sigma NUMERIC(8,2),

    t_statistic NUMERIC(10,4),
    p_value NUMERIC(8,4),
    is_significant BOOLEAN,

    trend_direction VARCHAR(10),
    alert_level VARCHAR(20),
    consecutive_batches INT,

    primary_driver VARCHAR(100),
    driver_contribution_pct NUMERIC(6,2),
    secondary_driver VARCHAR(100),

    alert_message TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);


