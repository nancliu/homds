-- 第五阶段：高速公路专项分析 - 数据映射脚本
-- 将第四阶段多尺度分析单元数据映射到第五阶段高速公路数据模型

-- 1. 创建数据映射日志表
CREATE TABLE IF NOT EXISTS highway.data_mapping_log (
    mapping_id SERIAL PRIMARY KEY,
    mapping_type VARCHAR(50) NOT NULL,
    source_table VARCHAR(100) NOT NULL,
    target_table VARCHAR(100) NOT NULL,
    records_mapped INTEGER NOT NULL,
    mapping_status VARCHAR(20) NOT NULL,
    error_message TEXT,
    mapping_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2. 节点层数据映射到路段数据
INSERT INTO highway.data_mapping_log (mapping_type, source_table, target_table, records_mapped, mapping_status)
VALUES ('node_to_segment', 'dim.multiscale_node_units', 'highway.segments', 0, 'started');

DO $$
DECLARE
    record_count INTEGER;
BEGIN
    -- 将第四阶段节点数据映射到第五阶段路段数据
    INSERT INTO highway.segments (
        segment_id, route_code, segment_name, start_stake, end_stake,
        segment_length, lane_count, design_speed, capacity, road_type, terrain_type, geometry
    )
    SELECT 
        unit_id as segment_id,
        route_code,
        COALESCE(unit_name, 'Segment_' || unit_id) as segment_name,
        stake_number as start_stake,
        stake_number + 1 as end_stake,
        1.0 as segment_length,
        total_in_lanes as lane_count,
        CASE 
            WHEN route_code IN ('G5', 'G76') THEN 120
            WHEN route_code IN ('G4202', 'SA2') THEN 100
            WHEN route_code IN ('S4', 'S81', 'S57') THEN 80
            ELSE 100
        END as design_speed,
        total_in_lanes * CASE 
            WHEN route_code IN ('G5', 'G76') THEN 2000
            WHEN route_code IN ('G4202', 'SA2') THEN 1800
            WHEN route_code IN ('S4', 'S81', 'S57') THEN 1500
            ELSE 1600
        END as capacity,
        CASE 
            WHEN node_type IN ('diverging', 'merging') THEN 'interchange'
            WHEN node_type IN ('exit', 'entrance') THEN 'ramp'
            ELSE 'mainline'
        END as road_type,
        CASE 
            WHEN route_code IN ('G5', 'G76') THEN 'plain'
            WHEN route_code IN ('G4202', 'SA2') THEN 'urban'
            ELSE 'plain'
        END as terrain_type,
        geometric_center as geometry
    FROM dim.multiscale_node_units
    WHERE node_type = 'normal';
    
    GET DIAGNOSTICS record_count = ROW_COUNT;
    
    -- 更新映射日志
    UPDATE highway.data_mapping_log 
    SET records_mapped = record_count, mapping_status = 'completed'
    WHERE mapping_type = 'node_to_segment' AND mapping_status = 'started';
    
    RAISE NOTICE '节点层数据映射完成，映射记录数: %', record_count;
EXCEPTION
    WHEN OTHERS THEN
        UPDATE highway.data_mapping_log 
        SET mapping_status = 'failed', error_message = SQLERRM
        WHERE mapping_type = 'node_to_segment' AND mapping_status = 'started';
        RAISE;
END;
$$;

-- 3. 设施层数据映射到设施数据
INSERT INTO highway.data_mapping_log (mapping_type, source_table, target_table, records_mapped, mapping_status)
VALUES ('facility_mapping', 'dim.multiscale_facility_units', 'highway.facilities', 0, 'started');

DO $$
DECLARE
    record_count INTEGER;
BEGIN
    -- 将第四阶段设施数据映射到第五阶段设施数据
    INSERT INTO highway.facilities (
        facility_id, facility_name, facility_type, route_code, stake_number,
        facility_level, capacity, service_radius, operating_hours, geometry
    )
    SELECT 
        facility_id,
        facility_name,
        facility_type,
        route_code,
        NULL as stake_number,  -- 需要从其他数据源获取
        CASE 
            WHEN facility_type = 'toll_station' THEN 'mainline'
            WHEN facility_type = 'service_area' THEN 'full_service'
            WHEN facility_type = 'interchange' THEN 'system'
            ELSE 'standard'
        END as facility_level,
        CASE 
            WHEN facility_type = 'toll_station' THEN 2000
            WHEN facility_type = 'service_area' THEN 500
            WHEN facility_type = 'interchange' THEN 3000
            ELSE 1000
        END as capacity,
        CASE 
            WHEN facility_type = 'toll_station' THEN 0
            WHEN facility_type = 'service_area' THEN 50
            WHEN facility_type = 'interchange' THEN 0
            ELSE 0
        END as service_radius,
        '24/7' as operating_hours,
        ST_Centroid(geometric_boundary) as geometry
    FROM dim.multiscale_facility_units;
    
    GET DIAGNOSTICS record_count = ROW_COUNT;
    
    -- 更新映射日志
    UPDATE highway.data_mapping_log 
    SET records_mapped = record_count, mapping_status = 'completed'
    WHERE mapping_type = 'facility_mapping' AND mapping_status = 'started';
    
    RAISE NOTICE '设施层数据映射完成，映射记录数: %', record_count;
EXCEPTION
    WHEN OTHERS THEN
        UPDATE highway.data_mapping_log 
        SET mapping_status = 'failed', error_message = SQLERRM
        WHERE mapping_type = 'facility_mapping' AND mapping_status = 'started';
        RAISE;
END;
$$;

-- 4. 创建收费站点详细数据
INSERT INTO highway.data_mapping_log (mapping_type, source_table, target_table, records_mapped, mapping_status)
VALUES ('toll_station_mapping', 'dim.multiscale_facility_units', 'highway.toll_stations', 0, 'started');

DO $$
DECLARE
    record_count INTEGER;
BEGIN
    -- 创建收费站点详细数据
    INSERT INTO highway.toll_stations (
        station_id, station_name, route_code, stake_number, station_type,
        lane_count, etc_lane_count, manual_lane_count, peak_capacity, operating_hours, geometry
    )
    SELECT 
        facility_id as station_id,
        facility_name as station_name,
        route_code,
        NULL as stake_number,  -- 需要从其他数据源获取
        CASE 
            WHEN facility_name LIKE '%主线%' THEN 'mainline'
            WHEN facility_name LIKE '%匝道%' THEN 'ramp'
            WHEN facility_name LIKE '%省界%' THEN 'boundary'
            ELSE 'mainline'
        END as station_type,
        CASE 
            WHEN facility_name LIKE '%主线%' THEN 8
            WHEN facility_name LIKE '%匝道%' THEN 4
            ELSE 6
        END as lane_count,
        CASE 
            WHEN facility_name LIKE '%主线%' THEN 6
            WHEN facility_name LIKE '%匝道%' THEN 2
            ELSE 4
        END as etc_lane_count,
        CASE 
            WHEN facility_name LIKE '%主线%' THEN 2
            WHEN facility_name LIKE '%匝道%' THEN 2
            ELSE 2
        END as manual_lane_count,
        CASE 
            WHEN facility_name LIKE '%主线%' THEN 8000
            WHEN facility_name LIKE '%匝道%' THEN 4000
            ELSE 6000
        END as peak_capacity,
        '24/7' as operating_hours,
        ST_Centroid(geometric_boundary) as geometry
    FROM dim.multiscale_facility_units
    WHERE facility_type = 'toll_station';
    
    GET DIAGNOSTICS record_count = ROW_COUNT;
    
    -- 更新映射日志
    UPDATE highway.data_mapping_log 
    SET records_mapped = record_count, mapping_status = 'completed'
    WHERE mapping_type = 'toll_station_mapping' AND mapping_status = 'started';
    
    RAISE NOTICE '收费站点数据映射完成，映射记录数: %', record_count;
EXCEPTION
    WHEN OTHERS THEN
        UPDATE highway.data_mapping_log 
        SET mapping_status = 'failed', error_message = SQLERRM
        WHERE mapping_type = 'toll_station_mapping' AND mapping_status = 'started';
        RAISE;
END;
$$;

-- 5. 创建服务区详细数据
INSERT INTO highway.data_mapping_log (mapping_type, source_table, target_table, records_mapped, mapping_status)
VALUES ('service_area_mapping', 'dim.multiscale_facility_units', 'highway.service_areas', 0, 'started');

DO $$
DECLARE
    record_count INTEGER;
BEGIN
    -- 创建服务区详细数据
    INSERT INTO highway.service_areas (
        area_id, area_name, route_code, stake_number, area_type,
        parking_spaces, fuel_stations, restaurants, restrooms, maintenance_facilities, wifi_available, operating_hours, geometry
    )
    SELECT 
        facility_id as area_id,
        facility_name as area_name,
        route_code,
        NULL as stake_number,  -- 需要从其他数据源获取
        CASE 
            WHEN facility_name LIKE '%大型%' THEN 'full_service'
            WHEN facility_name LIKE '%小型%' THEN 'limited_service'
            ELSE 'full_service'
        END as area_type,
        CASE 
            WHEN facility_name LIKE '%大型%' THEN 200
            WHEN facility_name LIKE '%小型%' THEN 100
            ELSE 150
        END as parking_spaces,
        CASE 
            WHEN facility_name LIKE '%大型%' THEN 2
            WHEN facility_name LIKE '%小型%' THEN 1
            ELSE 1
        END as fuel_stations,
        CASE 
            WHEN facility_name LIKE '%大型%' THEN 3
            WHEN facility_name LIKE '%小型%' THEN 1
            ELSE 2
        END as restaurants,
        CASE 
            WHEN facility_name LIKE '%大型%' THEN 4
            WHEN facility_name LIKE '%小型%' THEN 2
            ELSE 3
        END as restrooms,
        CASE 
            WHEN facility_name LIKE '%大型%' THEN TRUE
            ELSE FALSE
        END as maintenance_facilities,
        TRUE as wifi_available,
        '24/7' as operating_hours,
        geometric_boundary as geometry
    FROM dim.multiscale_facility_units
    WHERE facility_type = 'service_area';
    
    GET DIAGNOSTICS record_count = ROW_COUNT;
    
    -- 更新映射日志
    UPDATE highway.data_mapping_log 
    SET records_mapped = record_count, mapping_status = 'completed'
    WHERE mapping_type = 'service_area_mapping' AND mapping_status = 'started';
    
    RAISE NOTICE '服务区数据映射完成，映射记录数: %', record_count;
EXCEPTION
    WHEN OTHERS THEN
        UPDATE highway.data_mapping_log 
        SET mapping_status = 'failed', error_message = SQLERRM
        WHERE mapping_type = 'service_area_mapping' AND mapping_status = 'started';
        RAISE;
END;
$$;

-- 6. 创建互通立交详细数据
INSERT INTO highway.data_mapping_log (mapping_type, source_table, target_table, records_mapped, mapping_status)
VALUES ('interchange_mapping', 'dim.multiscale_facility_units', 'highway.interchanges', 0, 'started');

DO $$
DECLARE
    record_count INTEGER;
BEGIN
    -- 创建互通立交详细数据
    INSERT INTO highway.interchanges (
        interchange_id, interchange_name, route_code, stake_number, interchange_type,
        ramp_count, bridge_count, design_speed, capacity, geometry
    )
    SELECT 
        facility_id as interchange_id,
        facility_name as interchange_name,
        route_code,
        NULL as stake_number,  -- 需要从其他数据源获取
        CASE 
            WHEN facility_name LIKE '%枢纽%' THEN 'system'
            WHEN facility_name LIKE '%服务%' THEN 'service'
            WHEN facility_name LIKE '%菱形%' THEN 'diamond'
            ELSE 'system'
        END as interchange_type,
        CASE 
            WHEN facility_name LIKE '%枢纽%' THEN 8
            WHEN facility_name LIKE '%服务%' THEN 4
            ELSE 6
        END as ramp_count,
        CASE 
            WHEN facility_name LIKE '%枢纽%' THEN 4
            WHEN facility_name LIKE '%服务%' THEN 2
            ELSE 3
        END as bridge_count,
        CASE 
            WHEN route_code IN ('G5', 'G76') THEN 120
            WHEN route_code IN ('G4202', 'SA2') THEN 100
            ELSE 80
        END as design_speed,
        CASE 
            WHEN facility_name LIKE '%枢纽%' THEN 6000
            WHEN facility_name LIKE '%服务%' THEN 3000
            ELSE 4500
        END as capacity,
        ST_Centroid(geometric_boundary) as geometry
    FROM dim.multiscale_facility_units
    WHERE facility_type = 'interchange';
    
    GET DIAGNOSTICS record_count = ROW_COUNT;
    
    -- 更新映射日志
    UPDATE highway.data_mapping_log 
    SET records_mapped = record_count, mapping_status = 'completed'
    WHERE mapping_type = 'interchange_mapping' AND mapping_status = 'started';
    
    RAISE NOTICE '互通立交数据映射完成，映射记录数: %', record_count;
EXCEPTION
    WHEN OTHERS THEN
        UPDATE highway.data_mapping_log 
        SET mapping_status = 'failed', error_message = SQLERRM
        WHERE mapping_type = 'interchange_mapping' AND mapping_status = 'started';
        RAISE;
END;
$$;

-- 7. 生成模拟交通流数据
INSERT INTO highway.data_mapping_log (mapping_type, source_table, target_table, records_mapped, mapping_status)
VALUES ('traffic_data_generation', 'highway.segments', 'highway.traffic_data', 0, 'started');

DO $$
DECLARE
    record_count INTEGER;
BEGIN
    -- 生成30天模拟交通流数据
    INSERT INTO highway.traffic_data (segment_id, data_time, volume, speed, density, occupancy, heavy_vehicle_ratio, weather_condition, incident_flag)
    SELECT 
        s.segment_id,
        generate_series(
            CURRENT_DATE - INTERVAL '30 days',
            CURRENT_DATE,
            INTERVAL '5 minutes'
        ) as data_time,
        -- 基于路段类型和时段生成不同的交通量
        CASE 
            WHEN EXTRACT(HOUR FROM generate_series) BETWEEN 7 AND 9 OR EXTRACT(HOUR FROM generate_series) BETWEEN 17 AND 19 THEN
                (random() * 1500 + 1000)::INTEGER  -- 高峰时段
            WHEN EXTRACT(HOUR FROM generate_series) BETWEEN 22 AND 6 THEN
                (random() * 300 + 100)::INTEGER    -- 夜间时段
            ELSE
                (random() * 800 + 400)::INTEGER    -- 平峰时段
        END as volume,
        -- 基于交通量生成速度
        CASE 
            WHEN EXTRACT(HOUR FROM generate_series) BETWEEN 7 AND 9 OR EXTRACT(HOUR FROM generate_series) BETWEEN 17 AND 19 THEN
                (random() * 20 + 60)::NUMERIC      -- 高峰时段速度较低
            ELSE
                (random() * 30 + 80)::NUMERIC      -- 其他时段速度较高
        END as speed,
        -- 基于交通量和速度生成密度
        CASE 
            WHEN EXTRACT(HOUR FROM generate_series) BETWEEN 7 AND 9 OR EXTRACT(HOUR FROM generate_series) BETWEEN 17 AND 19 THEN
                (random() * 15 + 20)::NUMERIC      -- 高峰时段密度较高
            ELSE
                (random() * 10 + 10)::NUMERIC      -- 其他时段密度较低
        END as density,
        -- 基于密度生成占有率
        (random() * 0.2 + 0.1)::NUMERIC as occupancy,
        -- 大车比例
        (random() * 0.1 + 0.05)::NUMERIC as heavy_vehicle_ratio,
        -- 天气条件
        (ARRAY['clear', 'cloudy', 'rainy', 'foggy'])[floor(random() * 4 + 1)] as weather_condition,
        -- 事件标志
        (random() < 0.01) as incident_flag
    FROM highway.segments s;
    
    GET DIAGNOSTICS record_count = ROW_COUNT;
    
    -- 更新映射日志
    UPDATE highway.data_mapping_log 
    SET records_mapped = record_count, mapping_status = 'completed'
    WHERE mapping_type = 'traffic_data_generation' AND mapping_status = 'started';
    
    RAISE NOTICE '模拟交通流数据生成完成，生成记录数: %', record_count;
EXCEPTION
    WHEN OTHERS THEN
        UPDATE highway.data_mapping_log 
        SET mapping_status = 'failed', error_message = SQLERRM
        WHERE mapping_type = 'traffic_data_generation' AND mapping_status = 'started';
        RAISE;
END;
$$;

-- 8. 生成模拟事件数据
INSERT INTO highway.data_mapping_log (mapping_type, source_table, target_table, records_mapped, mapping_status)
VALUES ('incident_data_generation', 'highway.segments', 'highway.incidents', 0, 'started');

DO $$
DECLARE
    record_count INTEGER;
BEGIN
    -- 生成模拟事件数据
    INSERT INTO highway.incidents (incident_id, incident_type, severity_level, route_code, start_stake, end_stake, start_time, end_time, description, impact_level, lane_closures, detour_required, geometry)
    SELECT 
        'INC_' || generate_series(1, 200) as incident_id,
        (ARRAY['accident', 'construction', 'weather', 'maintenance'])[floor(random() * 4 + 1)] as incident_type,
        (ARRAY['low', 'medium', 'high', 'critical'])[floor(random() * 4 + 1)] as severity_level,
        (ARRAY['G5', 'G4202', 'SA2', 'G76', 'S4', 'S81', 'S57'])[floor(random() * 7 + 1)] as route_code,
        (random() * 100)::NUMERIC as start_stake,
        (random() * 100 + 1)::NUMERIC as end_stake,
        CURRENT_DATE - INTERVAL '30 days' + (random() * INTERVAL '30 days') as start_time,
        CURRENT_DATE - INTERVAL '30 days' + (random() * INTERVAL '30 days') + (random() * INTERVAL '4 hours' + INTERVAL '30 minutes') as end_time,
        '模拟事件描述 - ' || (ARRAY['accident', 'construction', 'weather', 'maintenance'])[floor(random() * 4 + 1)] as description,
        (ARRAY['low', 'medium', 'high'])[floor(random() * 3 + 1)] as impact_level,
        floor(random() * 3 + 1) as lane_closures,
        (random() < 0.3) as detour_required,
        ST_GeomFromText('POINT(' || (random() * 0.1 + 104.0) || ' ' || (random() * 0.1 + 30.5) || ')', 4326) as geometry;
    
    GET DIAGNOSTICS record_count = ROW_COUNT;
    
    -- 更新映射日志
    UPDATE highway.data_mapping_log 
    SET records_mapped = record_count, mapping_status = 'completed'
    WHERE mapping_type = 'incident_data_generation' AND mapping_status = 'started';
    
    RAISE NOTICE '模拟事件数据生成完成，生成记录数: %', record_count;
EXCEPTION
    WHEN OTHERS THEN
        UPDATE highway.data_mapping_log 
        SET mapping_status = 'failed', error_message = SQLERRM
        WHERE mapping_type = 'incident_data_generation' AND mapping_status = 'started';
        RAISE;
END;
$$;

-- 9. 生成模拟维护记录数据
INSERT INTO highway.data_mapping_log (mapping_type, source_table, target_table, records_mapped, mapping_status)
VALUES ('maintenance_data_generation', 'highway.segments', 'highway.maintenance_records', 0, 'started');

DO $$
DECLARE
    record_count INTEGER;
BEGIN
    -- 生成模拟维护记录数据
    INSERT INTO highway.maintenance_records (segment_id, maintenance_type, work_description, start_date, end_date, cost, contractor, work_hours, quality_rating)
    SELECT 
        s.segment_id,
        (ARRAY['routine', 'preventive', 'corrective', 'emergency'])[floor(random() * 4 + 1)] as maintenance_type,
        '模拟维护工作描述 - ' || (ARRAY['routine', 'preventive', 'corrective', 'emergency'])[floor(random() * 4 + 1)] as work_description,
        CURRENT_DATE - INTERVAL '365 days' + (random() * INTERVAL '365 days') as start_date,
        CURRENT_DATE - INTERVAL '365 days' + (random() * INTERVAL '365 days') + (random() * INTERVAL '7 days' + INTERVAL '1 day') as end_date,
        (random() * 50000 + 5000)::NUMERIC as cost,
        '承包商_' || floor(random() * 10 + 1) as contractor,
        (random() * 40 + 8)::NUMERIC as work_hours,
        floor(random() * 3 + 3) as quality_rating
    FROM highway.segments s
    WHERE random() < 0.1;  -- 10%的路段有维护记录
    
    GET DIAGNOSTICS record_count = ROW_COUNT;
    
    -- 更新映射日志
    UPDATE highway.data_mapping_log 
    SET records_mapped = record_count, mapping_status = 'completed'
    WHERE mapping_type = 'maintenance_data_generation' AND mapping_status = 'started';
    
    RAISE NOTICE '模拟维护记录数据生成完成，生成记录数: %', record_count;
EXCEPTION
    WHEN OTHERS THEN
        UPDATE highway.data_mapping_log 
        SET mapping_status = 'failed', error_message = SQLERRM
        WHERE mapping_type = 'maintenance_data_generation' AND mapping_status = 'started';
        RAISE;
END;
$$;

-- 10. 生成模拟安全设施数据
INSERT INTO highway.data_mapping_log (mapping_type, source_table, target_table, records_mapped, mapping_status)
VALUES ('safety_facility_generation', 'highway.segments', 'highway.safety_facilities', 0, 'started');

DO $$
DECLARE
    record_count INTEGER;
BEGIN
    -- 生成模拟安全设施数据
    INSERT INTO highway.safety_facilities (facility_id, facility_type, route_code, start_stake, end_stake, installation_date, last_inspection_date, condition_rating, maintenance_required, replacement_date, geometry)
    SELECT 
        'SF_' || generate_series(1, 1000) as facility_id,
        (ARRAY['guardrail', 'sign', 'lighting', 'camera'])[floor(random() * 4 + 1)] as facility_type,
        (ARRAY['G5', 'G4202', 'SA2', 'G76', 'S4', 'S81', 'S57'])[floor(random() * 7 + 1)] as route_code,
        (random() * 100)::NUMERIC as start_stake,
        (random() * 100 + 1)::NUMERIC as end_stake,
        CURRENT_DATE - INTERVAL '5 years' + (random() * INTERVAL '5 years') as installation_date,
        CURRENT_DATE - INTERVAL '90 days' + (random() * INTERVAL '90 days') as last_inspection_date,
        (ARRAY['excellent', 'good', 'fair', 'poor'])[floor(random() * 4 + 1)] as condition_rating,
        (random() < 0.2) as maintenance_required,
        CASE 
            WHEN random() < 0.1 THEN CURRENT_DATE + (random() * INTERVAL '365 days')
            ELSE NULL
        END as replacement_date,
        ST_GeomFromText('LINESTRING(' || (random() * 0.1 + 104.0) || ' ' || (random() * 0.1 + 30.5) || ', ' || (random() * 0.1 + 104.0) || ' ' || (random() * 0.1 + 30.5) || ')', 4326) as geometry;
    
    GET DIAGNOSTICS record_count = ROW_COUNT;
    
    -- 更新映射日志
    UPDATE highway.data_mapping_log 
    SET records_mapped = record_count, mapping_status = 'completed'
    WHERE mapping_type = 'safety_facility_generation' AND mapping_status = 'started';
    
    RAISE NOTICE '模拟安全设施数据生成完成，生成记录数: %', record_count;
EXCEPTION
    WHEN OTHERS THEN
        UPDATE highway.data_mapping_log 
        SET mapping_status = 'failed', error_message = SQLERRM
        WHERE mapping_type = 'safety_facility_generation' AND mapping_status = 'started';
        RAISE;
END;
$$;

-- 11. 显示数据映射结果
SELECT 
    '数据映射完成' as status,
    COUNT(*) as total_mappings,
    SUM(records_mapped) as total_records_mapped
FROM highway.data_mapping_log;

-- 显示各表数据统计
SELECT 
    'highway.segments' as table_name,
    COUNT(*) as record_count
FROM highway.segments
UNION ALL
SELECT 
    'highway.facilities' as table_name,
    COUNT(*) as record_count
FROM highway.facilities
UNION ALL
SELECT 
    'highway.toll_stations' as table_name,
    COUNT(*) as record_count
FROM highway.toll_stations
UNION ALL
SELECT 
    'highway.service_areas' as table_name,
    COUNT(*) as record_count
FROM highway.service_areas
UNION ALL
SELECT 
    'highway.interchanges' as table_name,
    COUNT(*) as record_count
FROM highway.interchanges
UNION ALL
SELECT 
    'highway.traffic_data' as table_name,
    COUNT(*) as record_count
FROM highway.traffic_data
UNION ALL
SELECT 
    'highway.incidents' as table_name,
    COUNT(*) as record_count
FROM highway.incidents
UNION ALL
SELECT 
    'highway.maintenance_records' as table_name,
    COUNT(*) as record_count
FROM highway.maintenance_records
UNION ALL
SELECT 
    'highway.safety_facilities' as table_name,
    COUNT(*) as record_count
FROM highway.safety_facilities;

-- 显示映射日志
SELECT 
    mapping_type,
    source_table,
    target_table,
    records_mapped,
    mapping_status,
    mapping_time
FROM highway.data_mapping_log
ORDER BY mapping_time;
