-- =====================================================
-- Highway Schema 基准表结构定义
-- =====================================================
-- 版本: v0.6.0
-- 创建时间: 2025-10-02
-- 说明:
--   Highway 基准数据从 baseline schema 初始化并定期更新
--   支持三级空间尺度（门架/设施/路网）
--   支持四种时间模式（workday/weekend/holiday_free/holiday_nofree）
-- =====================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================
-- 表1: baseline_gantry_hourly - 门架层小时级基准
-- =====================================================

DROP TABLE IF EXISTS highway.baseline_gantry_hourly CASCADE;

CREATE TABLE highway.baseline_gantry_hourly (
    -- 主键维度
    gantry_id VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,        -- workday/weekend/holiday_free/holiday_nofree
    hour INT NOT NULL CHECK (hour >= 0 AND hour <= 23),

    -- 流量统计指标
    mean_flow NUMERIC(10,2),                  -- 均值流量（veh/h）
    median_flow NUMERIC(10,2),                -- 中位数流量 P50
    p75_flow NUMERIC(10,2),                   -- 75分位数流量
    p85_flow NUMERIC(10,2),                   -- 85分位数流量（接近高峰）
    p95_flow NUMERIC(10,2),                   -- 95分位数流量（极端峰值，估算）
    stddev_flow NUMERIC(10,2),                -- 流量标准差

    -- 车型流量（6类聚合，veh/h）
    passenger_small NUMERIC(10,2),            -- 客车-小型
    passenger_large NUMERIC(10,2),            -- 客车-大型
    truck_small NUMERIC(10,2),                -- 货车-小型
    truck_large NUMERIC(10,2),                -- 货车-大型
    special_small NUMERIC(10,2),              -- 专项-小型
    special_large NUMERIC(10,2),              -- 专项-大型
    truck_ratio NUMERIC(6,4),                 -- 货车占比 [0-1]

    -- 速度相关（如果 baseline 提供）
    avg_speed NUMERIC(10,2),                  -- 平均速度（km/h）
    free_flow_speed NUMERIC(10,2),            -- 自由流速度（估算，km/h）

    -- 容量相关
    estimated_capacity NUMERIC(10,2),         -- 估算容量（veh/h, p85/0.85）

    -- 元数据
    sample_count INT,                         -- 样本数量（数据可靠性指标）
    baseline_batch_id VARCHAR(50),            -- 来源批次ID（对应 baseline.baseflow_batch_stat）
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键约束
    PRIMARY KEY (gantry_id, pattern_type, hour)
);

-- 索引
CREATE INDEX idx_baseline_gantry_pattern ON highway.baseline_gantry_hourly(pattern_type);
CREATE INDEX idx_baseline_gantry_batch ON highway.baseline_gantry_hourly(baseline_batch_id);
CREATE INDEX idx_baseline_gantry_updated ON highway.baseline_gantry_hourly(updated_at);

-- 注释
COMMENT ON TABLE highway.baseline_gantry_hourly IS
'门架层小时级基准流量表，从 baseline.baseflow_pattern_gantry 初始化并定期更新（周频度）';

COMMENT ON COLUMN highway.baseline_gantry_hourly.pattern_type IS
'模式类型：workday（工作日含调休），weekend（周末），holiday_free（节假日免费），holiday_nofree（节假日不免费）';

COMMENT ON COLUMN highway.baseline_gantry_hourly.p95_flow IS
'95分位数流量，baseline无此字段，使用 p85 * 1.1 估算';

COMMENT ON COLUMN highway.baseline_gantry_hourly.estimated_capacity IS
'估算容量，使用 P85 反推法：capacity = p85_flow / 0.85';

-- =====================================================
-- 表2: baseline_facility_hourly - 设施层小时级基准
-- =====================================================

DROP TABLE IF EXISTS highway.baseline_facility_hourly CASCADE;

CREATE TABLE highway.baseline_facility_hourly (
    -- 主键维度
    facility_id VARCHAR(50) NOT NULL,         -- 设施ID（从 dim.multiscale_facility_units）
    facility_type VARCHAR(20) NOT NULL,       -- toll_station/service_area/interchange
    pattern_type VARCHAR(20) NOT NULL,
    hour INT NOT NULL CHECK (hour >= 0 AND hour <= 23),

    -- 聚合流量统计（基于包含的门架聚合）
    mean_flow NUMERIC(10,2),
    median_flow NUMERIC(10,2),
    p75_flow NUMERIC(10,2),
    p85_flow NUMERIC(10,2),
    p95_flow NUMERIC(10,2),
    stddev_flow NUMERIC(10,2),

    -- 车型流量
    passenger_small NUMERIC(10,2),
    passenger_large NUMERIC(10,2),
    truck_small NUMERIC(10,2),
    truck_large NUMERIC(10,2),
    special_small NUMERIC(10,2),
    special_large NUMERIC(10,2),
    truck_ratio NUMERIC(6,4),

    -- 速度和容量
    avg_speed NUMERIC(10,2),
    estimated_capacity NUMERIC(10,2),

    -- 聚合元数据
    gantry_count INT,                         -- 包含的门架数量
    baseline_batch_id VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (facility_id, pattern_type, hour)
);

-- 索引
CREATE INDEX idx_baseline_facility_type ON highway.baseline_facility_hourly(facility_type);
CREATE INDEX idx_baseline_facility_pattern ON highway.baseline_facility_hourly(pattern_type);
CREATE INDEX idx_baseline_facility_batch ON highway.baseline_facility_hourly(baseline_batch_id);

-- 注释
COMMENT ON TABLE highway.baseline_facility_hourly IS
'设施层小时级基准流量表，从 baseline_gantry_hourly 聚合计算（基于 dim.multiscale_facility_units）';

COMMENT ON COLUMN highway.baseline_facility_hourly.gantry_count IS
'该设施包含的门架数量，用于验证聚合完整性';

-- =====================================================
-- 表3: baseline_network_hourly - 路网层小时级基准
-- =====================================================

DROP TABLE IF EXISTS highway.baseline_network_hourly CASCADE;

CREATE TABLE highway.baseline_network_hourly (
    -- 主键维度
    network_id VARCHAR(50) NOT NULL,          -- 路网ID（从 dim.multiscale_network_units）
    network_name VARCHAR(100),
    pattern_type VARCHAR(20) NOT NULL,
    hour INT NOT NULL CHECK (hour >= 0 AND hour <= 23),

    -- 聚合流量统计
    mean_flow NUMERIC(10,2),
    median_flow NUMERIC(10,2),
    p75_flow NUMERIC(10,2),
    p85_flow NUMERIC(10,2),
    p95_flow NUMERIC(10,2),
    stddev_flow NUMERIC(10,2),

    -- 车型流量
    passenger_small NUMERIC(10,2),
    passenger_large NUMERIC(10,2),
    truck_small NUMERIC(10,2),
    truck_large NUMERIC(10,2),
    special_small NUMERIC(10,2),
    special_large NUMERIC(10,2),
    truck_ratio NUMERIC(6,4),

    -- 路网级指标
    avg_speed NUMERIC(10,2),
    avg_capacity_utilization NUMERIC(6,4),    -- 平均容量利用率 [0-1]
    total_estimated_capacity NUMERIC(10,2),   -- 路网总容量

    -- 聚合元数据
    facility_count INT,                       -- 包含的设施数量
    gantry_count INT,                         -- 包含的门架总数
    baseline_batch_id VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (network_id, pattern_type, hour)
);

-- 索引
CREATE INDEX idx_baseline_network_pattern ON highway.baseline_network_hourly(pattern_type);
CREATE INDEX idx_baseline_network_batch ON highway.baseline_network_hourly(baseline_batch_id);

-- 注释
COMMENT ON TABLE highway.baseline_network_hourly IS
'路网层小时级基准流量表，从 baseline_facility_hourly 聚合计算（基于 dim.multiscale_network_units）';

-- =====================================================
-- 表4: baseline_metadata - 基准元数据管理
-- =====================================================

DROP TABLE IF EXISTS highway.baseline_metadata CASCADE;

CREATE TABLE highway.baseline_metadata (
    metadata_id SERIAL PRIMARY KEY,
    baseline_batch_id VARCHAR(50) NOT NULL UNIQUE,  -- 对应 baseline.baseflow_batch_stat.batch_id
    baseline_start_time TIMESTAMP,                  -- baseline 统计起始时间
    baseline_end_time TIMESTAMP,                    -- baseline 统计结束时间

    -- Highway 处理信息
    highway_process_time TIMESTAMP,                 -- Highway 处理时间
    highway_process_status VARCHAR(20),             -- processing/completed/failed

    -- 数据量统计
    gantry_records INT,                            -- 门架基准记录数
    facility_records INT,                          -- 设施基准记录数
    network_records INT,                           -- 路网基准记录数

    -- 数据质量指标
    missing_holiday_free_count INT DEFAULT 0,      -- 缺失 holiday_free 模式的记录数
    data_quality_score NUMERIC(5,2),               -- 数据质量评分（0-100）
    quality_issues TEXT,                           -- 质量问题描述

    -- 备注
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 索引
CREATE INDEX idx_baseline_meta_status ON highway.baseline_metadata(highway_process_status);
CREATE INDEX idx_baseline_meta_process_time ON highway.baseline_metadata(highway_process_time);

-- 注释
COMMENT ON TABLE highway.baseline_metadata IS
'基准数据批次元数据管理表，记录每次从 baseline 导入/更新的信息';

COMMENT ON COLUMN highway.baseline_metadata.highway_process_status IS
'处理状态：processing（处理中）, completed（完成）, failed（失败）';

COMMENT ON COLUMN highway.baseline_metadata.missing_holiday_free_count IS
'缺失 holiday_free 模式的记录数，baseline 当前不提供此模式';

-- =====================================================
-- 触发器：自动更新 updated_at 字段
-- =====================================================

CREATE OR REPLACE FUNCTION highway.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 为所有基准表添加触发器
CREATE TRIGGER update_baseline_gantry_updated_at
    BEFORE UPDATE ON highway.baseline_gantry_hourly
    FOR EACH ROW
    EXECUTE FUNCTION highway.update_updated_at_column();

CREATE TRIGGER update_baseline_facility_updated_at
    BEFORE UPDATE ON highway.baseline_facility_hourly
    FOR EACH ROW
    EXECUTE FUNCTION highway.update_updated_at_column();

CREATE TRIGGER update_baseline_network_updated_at
    BEFORE UPDATE ON highway.baseline_network_hourly
    FOR EACH ROW
    EXECUTE FUNCTION highway.update_updated_at_column();

CREATE TRIGGER update_baseline_metadata_updated_at
    BEFORE UPDATE ON highway.baseline_metadata
    FOR EACH ROW
    EXECUTE FUNCTION highway.update_updated_at_column();

-- =====================================================
-- 数据统计视图
-- =====================================================

CREATE OR REPLACE VIEW highway.v_baseline_summary AS
SELECT
    m.baseline_batch_id,
    m.baseline_start_time,
    m.baseline_end_time,
    m.highway_process_time,
    m.highway_process_status,
    m.gantry_records,
    m.facility_records,
    m.network_records,
    m.gantry_records + m.facility_records + m.network_records AS total_records,
    m.data_quality_score,
    m.missing_holiday_free_count,
    -- 检查是否为最新批次
    (m.baseline_batch_id = (
        SELECT batch_id FROM baseline.baseflow_batch_stat
        WHERE is_latest = true AND data_type = 'gantry' LIMIT 1
    )) AS is_latest_batch,
    m.created_at,
    m.updated_at
FROM highway.baseline_metadata m
ORDER BY m.highway_process_time DESC;

COMMENT ON VIEW highway.v_baseline_summary IS
'基准数据批次汇总视图，显示所有批次的处理状态和数据量';

-- =====================================================
-- 完成提示
-- =====================================================

DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Highway 基准表结构创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建表：';
    RAISE NOTICE '  - highway.baseline_gantry_hourly';
    RAISE NOTICE '  - highway.baseline_facility_hourly';
    RAISE NOTICE '  - highway.baseline_network_hourly';
    RAISE NOTICE '  - highway.baseline_metadata';
    RAISE NOTICE '';
    RAISE NOTICE '已创建视图：';
    RAISE NOTICE '  - highway.v_baseline_summary';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  1. 执行初始化函数导入 baseline 数据';
    RAISE NOTICE '  2. 执行: SELECT highway.initialize_baseline_from_source();';
    RAISE NOTICE '========================================';
END $$;
