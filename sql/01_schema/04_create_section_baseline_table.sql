-- =====================================================================
-- Highway Schema: 路段层基准表
-- =====================================================================
-- 用途：Phase 3B (v0.7.0) 路段层基准数据
-- 版本：v0.7.0
-- 创建日期：2025-10-05
-- 说明：路段层 = 相邻门架间路段性能评估
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. 路段层小时级基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_section_hourly (
    section_id VARCHAR(100) NOT NULL,          -- 路段ID (upstream_gantry_id_downstream_gantry_id)
    upstream_gantry_id VARCHAR(50) NOT NULL,   -- 上游门架ID
    downstream_gantry_id VARCHAR(50) NOT NULL, -- 下游门架ID
    route_code VARCHAR(20) NOT NULL,           -- 路线编码
    pattern_type VARCHAR(20) NOT NULL,         -- 模式类型
    hour INTEGER NOT NULL,                     -- 小时(0-23)

    -- 流量统计指标 (聚合上下游门架流量)
    mean_flow NUMERIC(10, 2) NOT NULL,
    median_flow NUMERIC(10, 2),
    p75_flow NUMERIC(10, 2),
    p85_flow NUMERIC(10, 2),
    p95_flow NUMERIC(10, 2),
    stddev_flow NUMERIC(10, 2),

    -- 速度统计指标
    mean_speed NUMERIC(6, 2),
    median_speed NUMERIC(6, 2),
    p15_speed NUMERIC(6, 2),
    stddev_speed NUMERIC(6, 2),

    -- 车型流量（6类聚合）
    passenger_small NUMERIC(12, 2),
    passenger_large NUMERIC(12, 2),
    truck_small NUMERIC(12, 2),
    truck_large NUMERIC(12, 2),
    special_small NUMERIC(12, 2),
    special_large NUMERIC(12, 2),
    truck_ratio NUMERIC(5, 4),

    -- 容量与运行状态
    estimated_capacity NUMERIC(10, 2),         -- 估算容量
    vc_ratio NUMERIC(5, 4),                    -- V/C比
    free_flow_speed NUMERIC(6, 2),             -- 自由流速度

    -- 元数据
    sample_count INTEGER DEFAULT 0,
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (section_id, pattern_type, hour, baseline_batch_id),

    -- 约束
    CHECK (hour >= 0 AND hour <= 23),
    CHECK (pattern_type IN ('workday', 'weekend', 'holiday_free', 'holiday_nofree'))
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_section_hourly_batch
    ON highway.baseline_section_hourly(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_section_hourly_section
    ON highway.baseline_section_hourly(section_id);

CREATE INDEX IF NOT EXISTS idx_section_hourly_route
    ON highway.baseline_section_hourly(route_code);

CREATE INDEX IF NOT EXISTS idx_section_hourly_pattern
    ON highway.baseline_section_hourly(pattern_type);

CREATE INDEX IF NOT EXISTS idx_section_hourly_gantry_pair
    ON highway.baseline_section_hourly(upstream_gantry_id, downstream_gantry_id);

-- 添加注释
COMMENT ON TABLE highway.baseline_section_hourly IS
'v0.7.0 路段层基准数据（小时级）：相邻门架间路段性能评估';

COMMENT ON COLUMN highway.baseline_section_hourly.section_id IS '路段ID，格式：上游门架_下游门架';
COMMENT ON COLUMN highway.baseline_section_hourly.route_code IS '路线编码（如G4202）';
COMMENT ON COLUMN highway.baseline_section_hourly.pattern_type IS '模式类型：workday/weekend/holiday_free/holiday_nofree';

-- =====================================================================
-- 2. 路段层日级基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_section_daily (
    section_id VARCHAR(100) NOT NULL,
    upstream_gantry_id VARCHAR(50) NOT NULL,
    downstream_gantry_id VARCHAR(50) NOT NULL,
    route_code VARCHAR(20) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,

    -- 流量统计指标 (日总流量)
    mean_flow NUMERIC(12, 2) NOT NULL,
    median_flow NUMERIC(12, 2),
    p75_flow NUMERIC(12, 2),
    p85_flow NUMERIC(12, 2),
    p95_flow NUMERIC(12, 2),
    stddev_flow NUMERIC(12, 2),

    -- 速度统计指标
    mean_speed NUMERIC(6, 2),
    median_speed NUMERIC(6, 2),
    p15_speed NUMERIC(6, 2),
    stddev_speed NUMERIC(6, 2),

    -- 车型流量（6类聚合）
    passenger_small NUMERIC(12, 2),
    passenger_large NUMERIC(12, 2),
    truck_small NUMERIC(12, 2),
    truck_large NUMERIC(12, 2),
    special_small NUMERIC(12, 2),
    special_large NUMERIC(12, 2),
    truck_ratio NUMERIC(5, 4),

    -- 元数据
    sample_count INTEGER DEFAULT 0,
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (section_id, pattern_type, baseline_batch_id),

    -- 约束
    CHECK (pattern_type IN ('workday', 'weekend', 'holiday_free', 'holiday_nofree'))
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_section_daily_batch
    ON highway.baseline_section_daily(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_section_daily_section
    ON highway.baseline_section_daily(section_id);

CREATE INDEX IF NOT EXISTS idx_section_daily_route
    ON highway.baseline_section_daily(route_code);

-- 添加注释
COMMENT ON TABLE highway.baseline_section_daily IS
'v0.7.0 路段层基准数据（日级）：日总流量统计';

-- =====================================================================
-- 3. 路段层周级基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_section_weekly (
    section_id VARCHAR(100) NOT NULL,
    upstream_gantry_id VARCHAR(50) NOT NULL,
    downstream_gantry_id VARCHAR(50) NOT NULL,
    route_code VARCHAR(20) NOT NULL,

    -- 流量统计指标 (周总流量)
    mean_flow NUMERIC(12, 2) NOT NULL,
    median_flow NUMERIC(12, 2),
    p75_flow NUMERIC(12, 2),
    p85_flow NUMERIC(12, 2),
    p95_flow NUMERIC(12, 2),
    stddev_flow NUMERIC(12, 2),

    -- 速度统计指标
    mean_speed NUMERIC(6, 2),
    median_speed NUMERIC(6, 2),
    p15_speed NUMERIC(6, 2),
    stddev_speed NUMERIC(6, 2),

    -- 车型流量（6类聚合）
    passenger_small NUMERIC(12, 2),
    passenger_large NUMERIC(12, 2),
    truck_small NUMERIC(12, 2),
    truck_large NUMERIC(12, 2),
    special_small NUMERIC(12, 2),
    special_large NUMERIC(12, 2),
    truck_ratio NUMERIC(5, 4),

    -- 元数据
    sample_count INTEGER DEFAULT 0,
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (section_id, baseline_batch_id)
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_section_weekly_batch
    ON highway.baseline_section_weekly(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_section_weekly_section
    ON highway.baseline_section_weekly(section_id);

CREATE INDEX IF NOT EXISTS idx_section_weekly_route
    ON highway.baseline_section_weekly(route_code);

-- 添加注释
COMMENT ON TABLE highway.baseline_section_weekly IS
'v0.7.0 路段层基准数据（周级）：周总流量统计';

\echo ''
\echo '✓ Created 3 section baseline tables:'
\echo '  - highway.baseline_section_hourly'
\echo '  - highway.baseline_section_daily'
\echo '  - highway.baseline_section_weekly'
