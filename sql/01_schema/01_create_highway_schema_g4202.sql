-- ============================================================================
-- 高速公路运营管理决策支持系统 (HOMDS) - G4202 专项
-- Schema 创建脚本
--
-- 版本: v1.0
-- 日期: 2025-10-01
-- 说明: 创建 highway schema 和核心表结构
-- ============================================================================

-- 创建 highway schema
CREATE SCHEMA IF NOT EXISTS highway;

COMMENT ON SCHEMA highway IS 'G4202 高速公路运营管理决策支持系统核心数据层';

-- ============================================================================
-- 模块 ①：基准分析模块核心表
-- ============================================================================

-- 表 1：门架与边映射表
CREATE TABLE IF NOT EXISTS highway.gantry_to_edge_mapping (
    gantry_id VARCHAR(50) PRIMARY KEY,           -- 使用 dim.all_gantry_84."GANTRYID"
    edge_id VARCHAR(255) NOT NULL,
    unit_id VARCHAR(50) NOT NULL,
    route_code VARCHAR(20) DEFAULT 'G4202',
    mapping_method VARCHAR(50),                  -- 'stake_based', 'spatial_fallback', 'manual'
    confidence_score NUMERIC(3,2) DEFAULT 0.90,  -- 桩号匹配0.98，空间匹配0.65-0.90
    match_detail TEXT,                           -- 匹配详情（桩号区间或距离）
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    verified BOOLEAN DEFAULT FALSE
    -- 注意：edge_id 和 unit_id 外键暂不启用，dim表无UNIQUE约束
);

CREATE INDEX idx_gantry_mapping_edge ON highway.gantry_to_edge_mapping(edge_id);
CREATE INDEX idx_gantry_mapping_unit ON highway.gantry_to_edge_mapping(unit_id);
CREATE INDEX idx_gantry_mapping_method ON highway.gantry_to_edge_mapping(mapping_method);

COMMENT ON TABLE highway.gantry_to_edge_mapping IS 'G4202 门架与仿真路网边映射关系表';
COMMENT ON COLUMN highway.gantry_to_edge_mapping.gantry_id IS '门架ID，来自 dim.all_gantry_84';
COMMENT ON COLUMN highway.gantry_to_edge_mapping.mapping_method IS '匹配方法：stake_based(桩号匹配0.98), spatial_fallback(空间匹配0.65-0.90), manual(人工)';
COMMENT ON COLUMN highway.gantry_to_edge_mapping.confidence_score IS '匹配置信度：桩号0.98，空间0.65-0.90';

-- 表 2：节点级基准流量聚合表
CREATE TABLE IF NOT EXISTS highway.baseline_node_aggregated (
    unit_id VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(50) NOT NULL,  -- 'workday', 'weekend', 'holiday_free', 'holiday_nofree'
    hour INTEGER NOT NULL,
    batch_id VARCHAR(20) NOT NULL,
    -- 流量指标
    mean_flow NUMERIC(10,2),
    median_flow NUMERIC(10,2),
    p85_flow NUMERIC(10,2),
    stddev_flow NUMERIC(10,2),
    -- 车型结构
    truck_ratio NUMERIC(6,4),
    -- 容量相关
    avg_vc_ratio NUMERIC(5,4),  -- 基准 V/C 比
    design_capacity INTEGER,    -- 设计容量（veh/h）
    -- 元数据
    gantry_count INTEGER,       -- 映射的门架数
    data_points_count INTEGER,  -- 样本数
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (unit_id, pattern_type, hour, batch_id)
);

CREATE INDEX idx_baseline_node_unit ON highway.baseline_node_aggregated(unit_id);
CREATE INDEX idx_baseline_node_pattern_hour ON highway.baseline_node_aggregated(pattern_type, hour);
CREATE INDEX idx_baseline_node_batch ON highway.baseline_node_aggregated(batch_id);

COMMENT ON TABLE highway.baseline_node_aggregated IS 'G4202 节点级历史基准流量聚合表';
COMMENT ON COLUMN highway.baseline_node_aggregated.pattern_type IS '流量模式：workday(工作日), weekend(周末), holiday_free(免费假期), holiday_nofree(非免费假期)';

-- 表 3：设施级基准流量聚合表
CREATE TABLE IF NOT EXISTS highway.baseline_facility_aggregated (
    facility_id VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(50) NOT NULL,
    hour INTEGER NOT NULL,
    batch_id VARCHAR(20) NOT NULL,
    -- 流量指标
    avg_speed NUMERIC(5,2),           -- 平均速度（km/h）
    avg_flow NUMERIC(10,2),           -- 平均流量（veh/h）
    peak_vc NUMERIC(5,4),             -- 峰值 V/C 比
    -- 瓶颈统计
    bottleneck_node_count INTEGER,    -- 超容量节点数
    avg_truck_ratio NUMERIC(6,4),
    -- 元数据
    node_count INTEGER,                -- 设施内节点数
    data_points_count INTEGER,
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (facility_id, pattern_type, hour, batch_id)
);

CREATE INDEX idx_baseline_facility_id ON highway.baseline_facility_aggregated(facility_id);
CREATE INDEX idx_baseline_facility_pattern_hour ON highway.baseline_facility_aggregated(pattern_type, hour);

COMMENT ON TABLE highway.baseline_facility_aggregated IS 'G4202 设施级历史基准流量聚合表';

-- 表 4：路网级基准流量聚合表
CREATE TABLE IF NOT EXISTS highway.baseline_network_aggregated (
    network_id VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(50) NOT NULL,
    hour INTEGER NOT NULL,
    batch_id VARCHAR(20) NOT NULL,
    -- 流量指标
    network_avg_speed NUMERIC(5,2),
    network_avg_flow NUMERIC(10,2),
    peak_vc_network NUMERIC(5,4),
    -- 瓶颈统计
    bottleneck_facility_count INTEGER,
    bottleneck_node_count INTEGER,
    avg_truck_ratio NUMERIC(6,4),
    -- 元数据
    facility_count INTEGER,
    node_count INTEGER,
    data_points_count INTEGER,
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (network_id, pattern_type, hour, batch_id)
);

CREATE INDEX idx_baseline_network_id ON highway.baseline_network_aggregated(network_id);
CREATE INDEX idx_baseline_network_pattern_hour ON highway.baseline_network_aggregated(pattern_type, hour);

COMMENT ON TABLE highway.baseline_network_aggregated IS 'G4202 路网级历史基准流量聚合表';

-- ============================================================================
-- 模块 ②③④：动态分析模块核心表
-- ============================================================================

-- 表 5：节点动态聚合表（Node Aggregates）
CREATE TABLE IF NOT EXISTS highway.node_aggregates (
    id SERIAL PRIMARY KEY,
    unit_id VARCHAR(50) NOT NULL,
    ts TIMESTAMP NOT NULL,
    scenario_id VARCHAR(50),
    -- 流量指标
    avg_speed_in NUMERIC(5,2),        -- 进入平均速度（km/h）
    avg_speed_out NUMERIC(5,2),       -- 驶出平均速度（km/h）
    flow_in NUMERIC(10,2),            -- 进入流量（veh/h）
    flow_out NUMERIC(10,2),           -- 驶出流量（veh/h）
    -- 容量指标
    vc_in NUMERIC(5,4),               -- 进入 V/C 比
    vc_out NUMERIC(5,4),              -- 驶出 V/C 比
    -- 派生指标
    speed_drop_pct NUMERIC(5,2),      -- 速度下降百分比
    is_bottleneck BOOLEAN DEFAULT FALSE,
    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_node_agg_unit_ts ON highway.node_aggregates(unit_id, ts);
CREATE INDEX idx_node_agg_scenario ON highway.node_aggregates(scenario_id);
CREATE INDEX idx_node_agg_ts ON highway.node_aggregates(ts);
CREATE INDEX idx_node_agg_bottleneck ON highway.node_aggregates(is_bottleneck) WHERE is_bottleneck = TRUE;

COMMENT ON TABLE highway.node_aggregates IS 'G4202 节点动态聚合数据表';

-- 表 6：设施动态聚合表（Facility Aggregates）
CREATE TABLE IF NOT EXISTS highway.facility_aggregates (
    id SERIAL PRIMARY KEY,
    facility_id VARCHAR(50) NOT NULL,
    ts TIMESTAMP NOT NULL,
    scenario_id VARCHAR(50),
    -- 流量指标
    avg_travel_speed NUMERIC(5,2),    -- 平均行程速度（km/h）
    avg_flow NUMERIC(10,2),           -- 平均流量（veh/h）
    peak_vc NUMERIC(5,4),             -- 峰值 V/C 比
    -- 瓶颈统计
    bottleneck_node_count INTEGER DEFAULT 0,
    duration_congested_min NUMERIC(8,2),  -- 拥堵持续时间（分钟）
    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_facility_agg_facility_ts ON highway.facility_aggregates(facility_id, ts);
CREATE INDEX idx_facility_agg_scenario ON highway.facility_aggregates(scenario_id);
CREATE INDEX idx_facility_agg_ts ON highway.facility_aggregates(ts);

COMMENT ON TABLE highway.facility_aggregates IS 'G4202 设施动态聚合数据表';

-- 表 7：路网动态聚合表（Network Aggregates）
CREATE TABLE IF NOT EXISTS highway.network_aggregates (
    id SERIAL PRIMARY KEY,
    network_id VARCHAR(50) NOT NULL,
    ts TIMESTAMP NOT NULL,
    scenario_id VARCHAR(50),
    -- 流量指标
    network_avg_speed NUMERIC(5,2),   -- 路网平均速度（km/h）
    network_avg_flow NUMERIC(10,2),   -- 路网平均流量（veh/h）
    -- 延误指标
    total_delay_hours NUMERIC(10,2),  -- 总延误时长（车·小时）
    -- 瓶颈统计
    bottleneck_chain_count INTEGER DEFAULT 0,
    bottleneck_facility_count INTEGER DEFAULT 0,
    bottleneck_node_count INTEGER DEFAULT 0,
    congested_hours NUMERIC(8,2),     -- 拥堵时长（小时）
    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_network_agg_network_ts ON highway.network_aggregates(network_id, ts);
CREATE INDEX idx_network_agg_scenario ON highway.network_aggregates(scenario_id);
CREATE INDEX idx_network_agg_ts ON highway.network_aggregates(ts);

COMMENT ON TABLE highway.network_aggregates IS 'G4202 路网动态聚合数据表';

-- ============================================================================
-- 模块 ⑤：指标计算与决策支持模块核心表
-- ============================================================================

-- 表 8：安全风险评估表
CREATE TABLE IF NOT EXISTS highway.safety_risk_assessment (
    id SERIAL PRIMARY KEY,
    unit_id VARCHAR(50) NOT NULL,
    assessment_date DATE NOT NULL,
    risk_level VARCHAR(20),  -- 'low', 'medium', 'high', 'critical'
    risk_score NUMERIC(5,2),
    -- 风险因素
    geometric_risk NUMERIC(5,2),
    traffic_risk NUMERIC(5,2),
    incident_risk NUMERIC(5,2),
    -- 详情
    risk_factors TEXT[],
    recommendations TEXT,
    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_safety_risk_unit ON highway.safety_risk_assessment(unit_id);
CREATE INDEX idx_safety_risk_date ON highway.safety_risk_assessment(assessment_date);
CREATE INDEX idx_safety_risk_level ON highway.safety_risk_assessment(risk_level);

COMMENT ON TABLE highway.safety_risk_assessment IS 'G4202 安全风险评估表';

-- 表 9：优化建议表
CREATE TABLE IF NOT EXISTS highway.optimization_recommendations (
    id SERIAL PRIMARY KEY,
    target_type VARCHAR(20),  -- 'node', 'facility', 'network'
    target_id VARCHAR(50) NOT NULL,
    recommendation_date DATE NOT NULL,
    priority_level VARCHAR(20),  -- 'low', 'medium', 'high', 'urgent'
    category VARCHAR(50),  -- 'capacity', 'safety', 'efficiency', 'maintenance'
    title VARCHAR(200),
    description TEXT,
    -- 成本效益
    estimated_cost NUMERIC(12,2),
    expected_benefit NUMERIC(12,2),
    cost_benefit_ratio NUMERIC(6,2),
    payback_period_months INTEGER,
    -- 状态
    status VARCHAR(20) DEFAULT 'pending',  -- 'pending', 'approved', 'in_progress', 'completed', 'rejected'
    implementation_date DATE,
    completion_date DATE,
    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_optimization_target ON highway.optimization_recommendations(target_type, target_id);
CREATE INDEX idx_optimization_priority ON highway.optimization_recommendations(priority_level);
CREATE INDEX idx_optimization_status ON highway.optimization_recommendations(status);
CREATE INDEX idx_optimization_date ON highway.optimization_recommendations(recommendation_date);

COMMENT ON TABLE highway.optimization_recommendations IS 'G4202 优化建议与决策支持表';

-- ============================================================================
-- 成功消息
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '✅ Highway schema 和核心表结构创建成功！';
    RAISE NOTICE '   - 模块①：4个基准分析表';
    RAISE NOTICE '   - 模块②③④：3个动态聚合表';
    RAISE NOTICE '   - 模块⑤：2个决策支持表';
    RAISE NOTICE '   总计：9个核心表';
END $$;
