-- =====================================================================
-- Highway Schema: 路线层基准表
-- =====================================================================
-- 用途：Phase 3B (v0.7.0) 路线层基准数据
-- 版本：v0.7.0
-- 创建日期：2025-10-05
-- 说明：路线层 = 8条路线整体运行状态评估
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. 路线层小时级基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_route_hourly (
    route_code VARCHAR(20) NOT NULL,           -- 路线编码 (如G4202)
    pattern_type VARCHAR(20) NOT NULL,         -- 模式类型
    hour INTEGER NOT NULL,                     -- 小时(0-23)

    -- 流量统计指标 (路线全线总流量)
    mean_flow NUMERIC(12, 2) NOT NULL,
    median_flow NUMERIC(12, 2),
    p75_flow NUMERIC(12, 2),
    p85_flow NUMERIC(12, 2),
    p95_flow NUMERIC(12, 2),
    stddev_flow NUMERIC(12, 2),

    -- 速度统计指标 (加权平均)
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

    -- 路网运行指标
    avg_vc_ratio NUMERIC(5, 4),                -- 平均V/C比
    congested_section_count INTEGER,           -- 拥堵路段数
    total_section_count INTEGER,               -- 总路段数
    congestion_ratio NUMERIC(5, 4),            -- 拥堵率

    -- 元数据
    gantry_count INTEGER,                      -- 门架数量
    sample_count INTEGER DEFAULT 0,
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (route_code, pattern_type, hour, baseline_batch_id),

    -- 约束
    CHECK (hour >= 0 AND hour <= 23),
    CHECK (pattern_type IN ('workday', 'weekend', 'holiday_free', 'holiday_nofree'))
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_route_hourly_batch
    ON highway.baseline_route_hourly(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_route_hourly_route
    ON highway.baseline_route_hourly(route_code);

CREATE INDEX IF NOT EXISTS idx_route_hourly_pattern
    ON highway.baseline_route_hourly(pattern_type);

-- 添加注释
COMMENT ON TABLE highway.baseline_route_hourly IS
'v0.7.0 路线层基准数据（小时级）：8条路线整体运行状态';

COMMENT ON COLUMN highway.baseline_route_hourly.route_code IS '路线编码（G4202/G4215等8条路线）';
COMMENT ON COLUMN highway.baseline_route_hourly.pattern_type IS '模式类型：workday/weekend/holiday_free/holiday_nofree';
COMMENT ON COLUMN highway.baseline_route_hourly.congestion_ratio IS '拥堵率 = 拥堵路段数 / 总路段数';

-- =====================================================================
-- 2. 路线层日级基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_route_daily (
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

    -- 路网运行指标
    avg_vc_ratio NUMERIC(5, 4),
    peak_congestion_ratio NUMERIC(5, 4),       -- 高峰拥堵率

    -- 元数据
    gantry_count INTEGER,
    sample_count INTEGER DEFAULT 0,
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (route_code, pattern_type, baseline_batch_id),

    -- 约束
    CHECK (pattern_type IN ('workday', 'weekend', 'holiday_free', 'holiday_nofree'))
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_route_daily_batch
    ON highway.baseline_route_daily(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_route_daily_route
    ON highway.baseline_route_daily(route_code);

-- 添加注释
COMMENT ON TABLE highway.baseline_route_daily IS
'v0.7.0 路线层基准数据（日级）：路线日总流量与运行状态';

-- =====================================================================
-- 3. 路线层周级基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_route_weekly (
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

    -- 路网运行指标
    avg_vc_ratio NUMERIC(5, 4),
    workday_avg_flow NUMERIC(12, 2),           -- 工作日平均流量
    weekend_avg_flow NUMERIC(12, 2),           -- 周末平均流量

    -- 元数据
    gantry_count INTEGER,
    sample_count INTEGER DEFAULT 0,
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (route_code, baseline_batch_id)
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_route_weekly_batch
    ON highway.baseline_route_weekly(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_route_weekly_route
    ON highway.baseline_route_weekly(route_code);

-- 添加注释
COMMENT ON TABLE highway.baseline_route_weekly IS
'v0.7.0 路线层基准数据（周级）：路线周总流量与运行趋势';

\echo ''
\echo '✓ Created 3 route baseline tables:'
\echo '  - highway.baseline_route_hourly'
\echo '  - highway.baseline_route_daily'
\echo '  - highway.baseline_route_weekly'
