-- =====================================================================
-- Highway Schema: Edge层和Node层基准表
-- =====================================================================
-- 用途：完整四尺度聚合架构 - 底层尺度基准表
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- Phase：2A - 完整多尺度聚合
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. Edge层基准表 (baseline_edge_hourly)
-- =====================================================================

DROP TABLE IF EXISTS highway.baseline_edge_hourly CASCADE;

CREATE TABLE highway.baseline_edge_hourly (
    -- 主键
    edge_id VARCHAR(100) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,  -- workday/weekend/holiday_free/holiday_nofree
    hour INTEGER NOT NULL CHECK (hour BETWEEN 0 AND 23),

    -- Edge属性
    from_junction VARCHAR(100),
    to_junction VARCHAR(100),
    route_code VARCHAR(20),
    section_code VARCHAR(50),
    demonstration_id INTEGER,
    edge_length NUMERIC(10, 2),
    start_stake NUMERIC(10, 3),
    end_stake NUMERIC(10, 3),

    -- 流量统计指标（来自门架数据）
    mean_flow NUMERIC(10, 2),
    median_flow NUMERIC(10, 2),
    p75_flow NUMERIC(10, 2),
    p85_flow NUMERIC(10, 2),
    p95_flow NUMERIC(10, 2),
    stddev_flow NUMERIC(10, 2),

    -- 车型流量（小时平均流量，单位：veh/h）
    passenger_small NUMERIC(10, 2),
    passenger_large NUMERIC(10, 2),
    truck_small NUMERIC(10, 2),
    truck_large NUMERIC(10, 2),
    special_small NUMERIC(10, 2),
    special_large NUMERIC(10, 2),
    truck_ratio NUMERIC(5, 4),  -- 货车占比

    -- 速度指标
    avg_speed NUMERIC(6, 2),  -- km/h
    free_flow_speed NUMERIC(6, 2),  -- 自由流速度

    -- 容量指标
    estimated_capacity NUMERIC(10, 2),  -- 估算容量（veh/h）

    -- 数据来源元数据
    gantry_count INTEGER DEFAULT 0,  -- 包含的门架数量
    sample_count INTEGER DEFAULT 0,  -- 样本数
    gantry_ids TEXT[],  -- 使用的门架ID列表

    -- 批次信息
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (edge_id, pattern_type, hour, baseline_batch_id)
);

-- 创建索引
CREATE INDEX idx_baseline_edge_hourly_edge ON highway.baseline_edge_hourly(edge_id);
CREATE INDEX idx_baseline_edge_hourly_route ON highway.baseline_edge_hourly(route_code);
CREATE INDEX idx_baseline_edge_hourly_pattern ON highway.baseline_edge_hourly(pattern_type);
CREATE INDEX idx_baseline_edge_hourly_batch ON highway.baseline_edge_hourly(baseline_batch_id);

COMMENT ON TABLE highway.baseline_edge_hourly IS
'Edge层小时级基准数据（从门架数据按桩号/坐标匹配到边）- 完整四尺度架构第1层';

COMMENT ON COLUMN highway.baseline_edge_hourly.gantry_ids IS
'使用的门架ID数组（用于追溯数据来源）';

-- =====================================================================
-- 2. Node层基准表 (baseline_node_hourly)
-- =====================================================================

DROP TABLE IF EXISTS highway.baseline_node_hourly CASCADE;

CREATE TABLE highway.baseline_node_hourly (
    -- 主键
    unit_id VARCHAR(100) NOT NULL,  -- 对应 dim.multiscale_node_units.unit_id
    pattern_type VARCHAR(20) NOT NULL,
    hour INTEGER NOT NULL CHECK (hour BETWEEN 0 AND 23),

    -- Node属性
    unit_name VARCHAR(255),
    junction_id VARCHAR(100),
    node_type VARCHAR(50),  -- normal/diverging/merging/entrance/exit/lane_increase/lane_decrease
    route_code VARCHAR(20),
    section_code VARCHAR(50),
    demonstration_id INTEGER,
    stake_number NUMERIC(10, 3),

    -- 几何属性
    in_edge_count INTEGER,
    out_edge_count INTEGER,
    total_in_lanes INTEGER,
    total_out_lanes INTEGER,

    -- 流量统计指标（从进出边聚合）
    mean_flow NUMERIC(10, 2),
    median_flow NUMERIC(10, 2),
    p75_flow NUMERIC(10, 2),
    p85_flow NUMERIC(10, 2),
    p95_flow NUMERIC(10, 2),
    stddev_flow NUMERIC(10, 2),

    -- 车型流量
    passenger_small NUMERIC(10, 2),
    passenger_large NUMERIC(10, 2),
    truck_small NUMERIC(10, 2),
    truck_large NUMERIC(10, 2),
    special_small NUMERIC(10, 2),
    special_large NUMERIC(10, 2),
    truck_ratio NUMERIC(5, 4),

    -- 速度指标
    avg_speed NUMERIC(6, 2),

    -- 容量指标
    estimated_capacity NUMERIC(10, 2),

    -- 数据来源元数据
    edge_count INTEGER DEFAULT 0,  -- 聚合的边数量
    gantry_count INTEGER DEFAULT 0,  -- 间接来源的门架数量

    -- 批次信息
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (unit_id, pattern_type, hour, baseline_batch_id)
);

-- 创建索引
CREATE INDEX idx_baseline_node_hourly_unit ON highway.baseline_node_hourly(unit_id);
CREATE INDEX idx_baseline_node_hourly_type ON highway.baseline_node_hourly(node_type);
CREATE INDEX idx_baseline_node_hourly_route ON highway.baseline_node_hourly(route_code);
CREATE INDEX idx_baseline_node_hourly_pattern ON highway.baseline_node_hourly(pattern_type);
CREATE INDEX idx_baseline_node_hourly_batch ON highway.baseline_node_hourly(baseline_batch_id);

COMMENT ON TABLE highway.baseline_node_hourly IS
'Node层小时级基准数据（从Edge层聚合）- 完整四尺度架构第2层';

COMMENT ON COLUMN highway.baseline_node_hourly.node_type IS
'节点类型：normal(普通)/diverging(分流)/merging(汇流)/entrance(入口)/exit(出口)/lane_increase(车道增加)/lane_decrease(车道减少)';

-- =====================================================================
-- 3. 更新元数据表以支持四尺度
-- =====================================================================

-- 检查是否需要添加新字段
DO $$
BEGIN
    -- 添加 edge_records 字段
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'highway'
          AND table_name = 'baseline_metadata'
          AND column_name = 'edge_records'
    ) THEN
        ALTER TABLE highway.baseline_metadata ADD COLUMN edge_records INTEGER DEFAULT 0;
    END IF;

    -- 添加 node_records 字段
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'highway'
          AND table_name = 'baseline_metadata'
          AND column_name = 'node_records'
    ) THEN
        ALTER TABLE highway.baseline_metadata ADD COLUMN node_records INTEGER DEFAULT 0;
    END IF;
END $$;

COMMENT ON COLUMN highway.baseline_metadata.edge_records IS
'Edge层基准记录数';

COMMENT ON COLUMN highway.baseline_metadata.node_records IS
'Node层基准记录数';

-- =====================================================================
-- 4. 创建门架到Edge的映射辅助视图
-- =====================================================================

-- 视图：门架到Edge的映射关系（按桩号范围）
CREATE OR REPLACE VIEW highway.v_gantry_edge_mapping AS
SELECT
    pg.gantry_id,
    pg.route_code AS gantry_route_code,
    pg.gantry_stake,
    pg.lng_84,
    pg.lat_84,
    se.edge_id,
    se.route_code AS edge_route_code,
    se.demonstration_id,
    se.start_stake,
    se.end_stake,
    se.length AS edge_length,
    -- 匹配方式标记
    CASE
        WHEN pg.gantry_stake BETWEEN se.start_stake AND se.end_stake THEN 'stake_match'
        WHEN ST_Distance(
            ST_SetSRID(ST_MakePoint(pg.lng_84::DOUBLE PRECISION, pg.lat_84::DOUBLE PRECISION), 4326)::geography,
            se.geom::geography
        ) < 100 THEN 'geo_match'
        ELSE 'no_match'
    END AS match_type,
    -- 距离计算
    ST_Distance(
        ST_SetSRID(ST_MakePoint(pg.lng_84::DOUBLE PRECISION, pg.lat_84::DOUBLE PRECISION), 4326)::geography,
        se.geom::geography
    ) AS distance_meters
FROM dim.point_gantry pg
INNER JOIN dim.sim_network_edges se
    ON pg.route_code = se.route_code
    AND pg.demonstration_id = se.demonstration_id
WHERE
    -- 桩号匹配（优先）
    (pg.gantry_stake BETWEEN se.start_stake AND se.end_stake)
    OR
    -- 距离匹配（补充：100米范围内）
    (ST_Distance(
        ST_SetSRID(ST_MakePoint(pg.lng_84::DOUBLE PRECISION, pg.lat_84::DOUBLE PRECISION), 4326)::geography,
        se.geom::geography
    ) < 100)
ORDER BY pg.gantry_id, distance_meters;

COMMENT ON VIEW highway.v_gantry_edge_mapping IS
'门架到Edge的映射关系（优先桩号，补充经纬度100米范围）';

-- =====================================================================
-- 完成提示
-- =====================================================================
DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Edge层和Node层基准表创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建表：';
    RAISE NOTICE '  1. highway.baseline_edge_hourly';
    RAISE NOTICE '     - Edge层基准数据（从门架匹配）';
    RAISE NOTICE '  2. highway.baseline_node_hourly';
    RAISE NOTICE '     - Node层基准数据（从Edge聚合）';
    RAISE NOTICE '';
    RAISE NOTICE '已创建视图：';
    RAISE NOTICE '  - highway.v_gantry_edge_mapping';
    RAISE NOTICE '    （门架→Edge映射关系，桩号优先+经纬度补充）';
    RAISE NOTICE '';
    RAISE NOTICE '已更新元数据表：';
    RAISE NOTICE '  - 添加 edge_records 字段';
    RAISE NOTICE '  - 添加 node_records 字段';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  创建聚合函数 aggregate_edge_baseline()';
    RAISE NOTICE '  创建聚合函数 aggregate_node_baseline()';
    RAISE NOTICE '========================================';
END $$;
