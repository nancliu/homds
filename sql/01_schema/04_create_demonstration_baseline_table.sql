-- =====================================================================
-- Highway Schema: 示范段层基准表
-- =====================================================================
-- 用途：Phase 3B (v0.7.0) 示范段层基准数据
-- 版本：v0.7.0
-- 创建日期：2025-10-05
-- 说明：示范段层 = 重点示范路段深度分析
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. 示范段层小时级基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_demonstration_hourly (
    demonstration_id VARCHAR(50) NOT NULL,     -- 示范段ID
    demonstration_name VARCHAR(200),           -- 示范段名称
    route_code VARCHAR(20) NOT NULL,           -- 所属路线编码
    pattern_type VARCHAR(20) NOT NULL,         -- 模式类型
    hour INTEGER NOT NULL,                     -- 小时(0-23)

    -- 流量统计指标 (示范段总流量)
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

    -- 示范段运行指标
    avg_vc_ratio NUMERIC(5, 4),                -- 平均V/C比
    congested_section_count INTEGER,           -- 拥堵路段数
    total_section_count INTEGER,               -- 总路段数
    congestion_ratio NUMERIC(5, 4),            -- 拥堵率
    bottleneck_section_id VARCHAR(100),        -- 瓶颈路段ID

    -- 服务水平
    service_level VARCHAR(1),                  -- A/B/C/D/E/F

    -- 元数据
    gantry_count INTEGER,                      -- 门架数量
    section_count INTEGER,                     -- 路段数量
    length_km NUMERIC(8, 2),                   -- 示范段长度(km)
    sample_count INTEGER DEFAULT 0,
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (demonstration_id, pattern_type, hour, baseline_batch_id),

    -- 约束
    CHECK (hour >= 0 AND hour <= 23),
    CHECK (pattern_type IN ('workday', 'weekend', 'holiday_free', 'holiday_nofree')),
    CHECK (service_level IN ('A', 'B', 'C', 'D', 'E', 'F') OR service_level IS NULL)
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_demonstration_hourly_batch
    ON highway.baseline_demonstration_hourly(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_demonstration_hourly_demo
    ON highway.baseline_demonstration_hourly(demonstration_id);

CREATE INDEX IF NOT EXISTS idx_demonstration_hourly_route
    ON highway.baseline_demonstration_hourly(route_code);

CREATE INDEX IF NOT EXISTS idx_demonstration_hourly_pattern
    ON highway.baseline_demonstration_hourly(pattern_type);

-- 添加注释
COMMENT ON TABLE highway.baseline_demonstration_hourly IS
'v0.7.0 示范段层基准数据（小时级）：重点示范路段深度分析';

COMMENT ON COLUMN highway.baseline_demonstration_hourly.demonstration_id IS '示范段ID（如DEMO_G4202_NORTH）';
COMMENT ON COLUMN highway.baseline_demonstration_hourly.demonstration_name IS '示范段名称（如成都绕城高速北段）';
COMMENT ON COLUMN highway.baseline_demonstration_hourly.service_level IS '服务水平：A(优)/B(良)/C(中)/D(差)/E(拥堵)/F(严重拥堵)';
COMMENT ON COLUMN highway.baseline_demonstration_hourly.bottleneck_section_id IS '瓶颈路段ID（V/C比最高的路段）';

-- =====================================================================
-- 2. 示范段层日级基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_demonstration_daily (
    demonstration_id VARCHAR(50) NOT NULL,
    demonstration_name VARCHAR(200),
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

    -- 示范段运行指标
    avg_vc_ratio NUMERIC(5, 4),
    peak_congestion_ratio NUMERIC(5, 4),       -- 高峰拥堵率
    peak_hour INTEGER,                         -- 高峰时段

    -- 服务水平
    avg_service_level VARCHAR(1),              -- 平均服务水平

    -- 元数据
    gantry_count INTEGER,
    section_count INTEGER,
    length_km NUMERIC(8, 2),
    sample_count INTEGER DEFAULT 0,
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (demonstration_id, pattern_type, baseline_batch_id),

    -- 约束
    CHECK (pattern_type IN ('workday', 'weekend', 'holiday_free', 'holiday_nofree')),
    CHECK (avg_service_level IN ('A', 'B', 'C', 'D', 'E', 'F') OR avg_service_level IS NULL)
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_demonstration_daily_batch
    ON highway.baseline_demonstration_daily(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_demonstration_daily_demo
    ON highway.baseline_demonstration_daily(demonstration_id);

-- 添加注释
COMMENT ON TABLE highway.baseline_demonstration_daily IS
'v0.7.0 示范段层基准数据（日级）：示范段日总流量与运行状态';

-- =====================================================================
-- 3. 示范段层周级基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_demonstration_weekly (
    demonstration_id VARCHAR(50) NOT NULL,
    demonstration_name VARCHAR(200),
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

    -- 示范段运行指标
    avg_vc_ratio NUMERIC(5, 4),
    workday_avg_flow NUMERIC(12, 2),           -- 工作日平均流量
    weekend_avg_flow NUMERIC(12, 2),           -- 周末平均流量
    weekly_congestion_hours INTEGER,           -- 周拥堵小时数

    -- 元数据
    gantry_count INTEGER,
    section_count INTEGER,
    length_km NUMERIC(8, 2),
    sample_count INTEGER DEFAULT 0,
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (demonstration_id, baseline_batch_id)
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_demonstration_weekly_batch
    ON highway.baseline_demonstration_weekly(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_demonstration_weekly_demo
    ON highway.baseline_demonstration_weekly(demonstration_id);

-- 添加注释
COMMENT ON TABLE highway.baseline_demonstration_weekly IS
'v0.7.0 示范段层基准数据（周级）：示范段周总流量与运行趋势';

\echo ''
\echo '✓ Created 3 demonstration baseline tables:'
\echo '  - highway.baseline_demonstration_hourly'
\echo '  - highway.baseline_demonstration_daily'
\echo '  - highway.baseline_demonstration_weekly'
