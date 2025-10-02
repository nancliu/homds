-- 第五阶段：高速公路专项分析 - 数据模型设计
-- 创建高速公路专用的数据模型，包括路段、设施、事件等

-- 创建高速公路数据模型schema
CREATE SCHEMA IF NOT EXISTS highway;

-- 1. 高速公路路段表
CREATE TABLE IF NOT EXISTS highway.segments (
    segment_id VARCHAR(50) PRIMARY KEY,
    route_code VARCHAR(20) NOT NULL,
    segment_name VARCHAR(100),
    start_stake NUMERIC(10,3),
    end_stake NUMERIC(10,3),
    segment_length NUMERIC(10,3), -- 公里
    lane_count INTEGER, -- 车道数
    design_speed INTEGER, -- 设计速度 km/h
    capacity INTEGER, -- 设计通行能力 pcu/h
    road_type VARCHAR(20), -- 路段类型：mainline, ramp, bridge, tunnel
    terrain_type VARCHAR(20), -- 地形类型：plain, mountain, urban
    geometry GEOMETRY(LINESTRING, 4326),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2. 高速公路设施表
CREATE TABLE IF NOT EXISTS highway.facilities (
    facility_id VARCHAR(50) PRIMARY KEY,
    facility_name VARCHAR(100) NOT NULL,
    facility_type VARCHAR(20) NOT NULL, -- toll_station, service_area, interchange, maintenance
    route_code VARCHAR(20) NOT NULL,
    stake_number NUMERIC(10,3),
    facility_level VARCHAR(20), -- 设施等级
    capacity INTEGER, -- 设施容量
    service_radius NUMERIC(10,3), -- 服务半径 公里
    operating_hours VARCHAR(50), -- 运营时间
    contact_info VARCHAR(200), -- 联系信息
    geometry GEOMETRY(POINT, 4326),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 3. 收费站点表
CREATE TABLE IF NOT EXISTS highway.toll_stations (
    station_id VARCHAR(50) PRIMARY KEY,
    station_name VARCHAR(100) NOT NULL,
    route_code VARCHAR(20) NOT NULL,
    stake_number NUMERIC(10,3),
    station_type VARCHAR(20), -- mainline, ramp, boundary
    lane_count INTEGER, -- 收费车道数
    etc_lane_count INTEGER, -- ETC车道数
    manual_lane_count INTEGER, -- 人工车道数
    peak_capacity INTEGER, -- 高峰通行能力
    operating_hours VARCHAR(50),
    toll_rates JSONB, -- 收费标准
    geometry GEOMETRY(POINT, 4326),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 4. 服务区表
CREATE TABLE IF NOT EXISTS highway.service_areas (
    area_id VARCHAR(50) PRIMARY KEY,
    area_name VARCHAR(100) NOT NULL,
    route_code VARCHAR(20) NOT NULL,
    stake_number NUMERIC(10,3),
    area_type VARCHAR(20), -- full_service, limited_service, parking_only
    parking_spaces INTEGER, -- 停车位数量
    fuel_stations INTEGER, -- 加油站数量
    restaurants INTEGER, -- 餐厅数量
    restrooms INTEGER, -- 卫生间数量
    maintenance_facilities BOOLEAN, -- 维修设施
    wifi_available BOOLEAN, -- WiFi服务
    operating_hours VARCHAR(50),
    geometry GEOMETRY(POLYGON, 4326),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 5. 互通立交表
CREATE TABLE IF NOT EXISTS highway.interchanges (
    interchange_id VARCHAR(50) PRIMARY KEY,
    interchange_name VARCHAR(100) NOT NULL,
    route_code VARCHAR(20) NOT NULL,
    stake_number NUMERIC(10,3),
    interchange_type VARCHAR(20), -- system, service, diamond, cloverleaf
    ramp_count INTEGER, -- 匝道数量
    bridge_count INTEGER, -- 桥梁数量
    design_speed INTEGER, -- 设计速度
    capacity INTEGER, -- 设计通行能力
    geometry GEOMETRY(POINT, 4326),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 6. 交通流数据表
CREATE TABLE IF NOT EXISTS highway.traffic_data (
    data_id SERIAL PRIMARY KEY,
    segment_id VARCHAR(50) NOT NULL,
    data_time TIMESTAMP NOT NULL,
    volume INTEGER, -- 交通量 pcu/h
    speed NUMERIC(5,2), -- 平均速度 km/h
    density NUMERIC(5,2), -- 密度 pcu/km
    occupancy NUMERIC(5,2), -- 占有率 %
    heavy_vehicle_ratio NUMERIC(5,4), -- 大车比例
    weather_condition VARCHAR(20), -- 天气条件
    incident_flag BOOLEAN DEFAULT FALSE, -- 事件标志
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (segment_id) REFERENCES highway.segments(segment_id)
);

-- 7. 事件数据表
CREATE TABLE IF NOT EXISTS highway.incidents (
    incident_id VARCHAR(50) PRIMARY KEY,
    incident_type VARCHAR(20) NOT NULL, -- accident, construction, weather, maintenance
    severity_level VARCHAR(10), -- low, medium, high, critical
    route_code VARCHAR(20) NOT NULL,
    start_stake NUMERIC(10,3),
    end_stake NUMERIC(10,3),
    start_time TIMESTAMP NOT NULL,
    end_time TIMESTAMP,
    description TEXT,
    impact_level VARCHAR(10), -- 影响等级
    lane_closures INTEGER, -- 封闭车道数
    detour_required BOOLEAN, -- 需要绕行
    geometry GEOMETRY(LINESTRING, 4326),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 8. 维护记录表
CREATE TABLE IF NOT EXISTS highway.maintenance_records (
    record_id SERIAL PRIMARY KEY,
    segment_id VARCHAR(50),
    facility_id VARCHAR(50),
    maintenance_type VARCHAR(20) NOT NULL, -- routine, preventive, corrective, emergency
    work_description TEXT,
    start_date DATE,
    end_date DATE,
    cost NUMERIC(12,2), -- 维护成本
    contractor VARCHAR(100), -- 承包商
    work_hours NUMERIC(8,2), -- 工作小时数
    quality_rating INTEGER, -- 质量评级 1-5
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (segment_id) REFERENCES highway.segments(segment_id),
    FOREIGN KEY (facility_id) REFERENCES highway.facilities(facility_id)
);

-- 9. 安全设施表
CREATE TABLE IF NOT EXISTS highway.safety_facilities (
    facility_id VARCHAR(50) PRIMARY KEY,
    facility_type VARCHAR(20) NOT NULL, -- guardrail, sign, lighting, camera
    route_code VARCHAR(20) NOT NULL,
    start_stake NUMERIC(10,3),
    end_stake NUMERIC(10,3),
    installation_date DATE,
    last_inspection_date DATE,
    condition_rating VARCHAR(10), -- excellent, good, fair, poor
    maintenance_required BOOLEAN,
    replacement_date DATE,
    geometry GEOMETRY(LINESTRING, 4326),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 10. 性能指标表
CREATE TABLE IF NOT EXISTS highway.performance_metrics (
    metric_id SERIAL PRIMARY KEY,
    segment_id VARCHAR(50),
    facility_id VARCHAR(50),
    metric_type VARCHAR(20) NOT NULL, -- efficiency, safety, service, economic
    metric_name VARCHAR(50) NOT NULL,
    metric_value NUMERIC(12,4),
    metric_unit VARCHAR(20),
    calculation_date DATE,
    data_source VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (segment_id) REFERENCES highway.segments(segment_id),
    FOREIGN KEY (facility_id) REFERENCES highway.facilities(facility_id)
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_segments_route_code ON highway.segments(route_code);
CREATE INDEX IF NOT EXISTS idx_segments_geometry ON highway.segments USING GIST(geometry);
CREATE INDEX IF NOT EXISTS idx_segments_stake ON highway.segments(start_stake, end_stake);

CREATE INDEX IF NOT EXISTS idx_facilities_type ON highway.facilities(facility_type);
CREATE INDEX IF NOT EXISTS idx_facilities_route_code ON highway.facilities(route_code);
CREATE INDEX IF NOT EXISTS idx_facilities_geometry ON highway.facilities USING GIST(geometry);

CREATE INDEX IF NOT EXISTS idx_traffic_data_segment_time ON highway.traffic_data(segment_id, data_time);
CREATE INDEX IF NOT EXISTS idx_traffic_data_time ON highway.traffic_data(data_time);

CREATE INDEX IF NOT EXISTS idx_incidents_route_code ON highway.incidents(route_code);
CREATE INDEX IF NOT EXISTS idx_incidents_time ON highway.incidents(start_time);
CREATE INDEX IF NOT EXISTS idx_incidents_geometry ON highway.incidents USING GIST(geometry);

CREATE INDEX IF NOT EXISTS idx_maintenance_segment ON highway.maintenance_records(segment_id);
CREATE INDEX IF NOT EXISTS idx_maintenance_facility ON highway.maintenance_records(facility_id);
CREATE INDEX IF NOT EXISTS idx_maintenance_date ON highway.maintenance_records(start_date);

CREATE INDEX IF NOT EXISTS idx_safety_facilities_type ON highway.safety_facilities(facility_type);
CREATE INDEX IF NOT EXISTS idx_safety_facilities_route ON highway.safety_facilities(route_code);
CREATE INDEX IF NOT EXISTS idx_safety_facilities_geometry ON highway.safety_facilities USING GIST(geometry);

CREATE INDEX IF NOT EXISTS idx_performance_segment ON highway.performance_metrics(segment_id);
CREATE INDEX IF NOT EXISTS idx_performance_facility ON highway.performance_metrics(facility_id);
CREATE INDEX IF NOT EXISTS idx_performance_type ON highway.performance_metrics(metric_type);

-- 创建数据字典视图
CREATE OR REPLACE VIEW highway.data_dictionary AS
SELECT 
    'segments' as table_name,
    '高速公路路段基础信息表' as table_description,
    '存储高速公路路段的基本信息，包括几何参数、设计参数等' as table_purpose
UNION ALL
SELECT 
    'facilities' as table_name,
    '高速公路设施基础信息表' as table_description,
    '存储高速公路沿线设施的基本信息，包括收费站点、服务区等' as table_purpose
UNION ALL
SELECT 
    'traffic_data' as table_name,
    '交通流数据表' as table_description,
    '存储实时和历史交通流数据，包括流量、速度、密度等' as table_purpose
UNION ALL
SELECT 
    'incidents' as table_name,
    '事件数据表' as table_description,
    '存储高速公路事件信息，包括事故、施工、天气等' as table_purpose
UNION ALL
SELECT 
    'maintenance_records' as table_name,
    '维护记录表' as table_description,
    '存储维护和维修记录，包括维护类型、成本、质量等' as table_purpose
UNION ALL
SELECT 
    'safety_facilities' as table_name,
    '安全设施表' as table_description,
    '存储安全设施信息，包括护栏、标志、照明等' as table_purpose
UNION ALL
SELECT 
    'performance_metrics' as table_name,
    '性能指标表' as table_description,
    '存储计算得出的性能指标，包括效率、安全、服务等指标' as table_purpose;

-- 创建数据质量检查函数
CREATE OR REPLACE FUNCTION user_check_data_quality()
RETURNS TABLE(
    table_name VARCHAR(50),
    record_count BIGINT,
    quality_issues TEXT[]
) AS $$
BEGIN
    RETURN QUERY
    WITH quality_checks AS (
        -- 检查路段表数据质量
        SELECT 
            'segments' as table_name,
            COUNT(*) as record_count,
            ARRAY[
                CASE WHEN COUNT(*) = 0 THEN 'No data in segments table' END,
                CASE WHEN COUNT(*) FILTER (WHERE segment_length <= 0) > 0 THEN 'Invalid segment lengths found' END,
                CASE WHEN COUNT(*) FILTER (WHERE lane_count <= 0) > 0 THEN 'Invalid lane counts found' END,
                CASE WHEN COUNT(*) FILTER (WHERE design_speed <= 0) > 0 THEN 'Invalid design speeds found' END
            ] as quality_issues
        FROM highway.segments
        
        UNION ALL
        
        -- 检查设施表数据质量
        SELECT 
            'facilities' as table_name,
            COUNT(*) as record_count,
            ARRAY[
                CASE WHEN COUNT(*) = 0 THEN 'No data in facilities table' END,
                CASE WHEN COUNT(*) FILTER (WHERE facility_name IS NULL) > 0 THEN 'Missing facility names' END,
                CASE WHEN COUNT(*) FILTER (WHERE facility_type IS NULL) > 0 THEN 'Missing facility types' END
            ] as quality_issues
        FROM highway.facilities
        
        UNION ALL
        
        -- 检查交通流数据质量
        SELECT 
            'traffic_data' as table_name,
            COUNT(*) as record_count,
            ARRAY[
                CASE WHEN COUNT(*) = 0 THEN 'No data in traffic_data table' END,
                CASE WHEN COUNT(*) FILTER (WHERE volume < 0) > 0 THEN 'Negative volumes found' END,
                CASE WHEN COUNT(*) FILTER (WHERE speed < 0 OR speed > 200) > 0 THEN 'Invalid speeds found' END
            ] as quality_issues
        FROM highway.traffic_data
    )
    SELECT 
        qc.table_name,
        qc.record_count,
        ARRAY_REMOVE(qc.quality_issues, NULL) as quality_issues
    FROM quality_checks qc;
END;
$$ LANGUAGE plpgsql;

-- 插入示例数据（用于测试）
INSERT INTO highway.segments (segment_id, route_code, segment_name, start_stake, end_stake, segment_length, lane_count, design_speed, capacity, road_type, terrain_type)
VALUES 
('G5_001', 'G5', 'G5成都段主线', 0.000, 10.000, 10.000, 6, 120, 6000, 'mainline', 'urban'),
('G5_002', 'G5', 'G5成都段主线', 10.000, 20.000, 10.000, 6, 120, 6000, 'mainline', 'plain'),
('G4202_001', 'G4202', 'G4202绕城高速', 0.000, 15.000, 15.000, 8, 100, 8000, 'mainline', 'urban');

INSERT INTO highway.facilities (facility_id, facility_name, facility_type, route_code, stake_number, facility_level, capacity, service_radius, operating_hours)
VALUES 
('TS_G5_001', '成都收费站', 'toll_station', 'G5', 5.000, 'mainline', 2000, 0.000, '24/7'),
('SA_G5_001', '成都服务区', 'service_area', 'G5', 15.000, 'full_service', 500, 50.000, '24/7'),
('IC_G4202_001', '成都互通', 'interchange', 'G4202', 10.000, 'system', 3000, 0.000, '24/7');

-- 输出创建结果
SELECT 
    '高速公路数据模型创建完成' as status,
    COUNT(*) as table_count
FROM information_schema.tables 
WHERE table_schema = 'highway';

-- 显示数据字典
SELECT * FROM highway.data_dictionary;

-- 执行数据质量检查
SELECT * FROM user_check_data_quality();
