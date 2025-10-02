-- 第五阶段：高速公路专项分析 - 设施层分析
-- 开发收费设施、服务设施、安全设施分析功能

-- 创建设施分析结果表
CREATE TABLE IF NOT EXISTS highway.facility_analysis (
    analysis_id SERIAL PRIMARY KEY,
    facility_id VARCHAR(50) NOT NULL,
    analysis_date DATE NOT NULL,
    analysis_period VARCHAR(20) NOT NULL, -- daily, weekly, monthly
    -- 基础指标
    facility_type VARCHAR(20) NOT NULL,
    route_code VARCHAR(20) NOT NULL,
    -- 运营指标
    utilization_rate NUMERIC(5,4), -- 利用率
    service_quality_score NUMERIC(5,2), -- 服务质量评分
    efficiency_score NUMERIC(5,2), -- 效率评分
    -- 收费设施专用指标
    peak_throughput INTEGER, -- 高峰通行能力
    avg_processing_time NUMERIC(5,2), -- 平均处理时间(秒)
    queue_length NUMERIC(5,2), -- 平均排队长度
    etc_utilization NUMERIC(5,4), -- ETC利用率
    -- 服务设施专用指标
    parking_utilization NUMERIC(5,4), -- 停车位利用率
    fuel_demand NUMERIC(8,2), -- 燃油需求(升)
    food_service_rating NUMERIC(3,1), -- 餐饮服务评分
    restroom_cleanliness NUMERIC(3,1), -- 卫生间清洁度
    -- 安全设施专用指标
    safety_rating NUMERIC(5,2), -- 安全评分
    maintenance_status VARCHAR(20), -- 维护状态
    inspection_score NUMERIC(5,2), -- 检查评分
    -- 经济指标
    revenue NUMERIC(12,2), -- 收入
    operating_cost NUMERIC(12,2), -- 运营成本
    profit_margin NUMERIC(5,4), -- 利润率
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (facility_id) REFERENCES highway.facilities(facility_id)
);

-- 创建收费设施分析函数
CREATE OR REPLACE FUNCTION user_analyze_toll_station(
    p_station_id VARCHAR(50),
    p_analysis_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 删除现有分析结果
    DELETE FROM highway.facility_analysis 
    WHERE facility_id = p_station_id AND analysis_date = p_analysis_date;
    
    -- 插入收费设施分析结果
    INSERT INTO highway.facility_analysis (
        facility_id,
        analysis_date,
        analysis_period,
        facility_type,
        route_code,
        utilization_rate,
        service_quality_score,
        efficiency_score,
        peak_throughput,
        avg_processing_time,
        queue_length,
        etc_utilization,
        revenue,
        operating_cost,
        profit_margin
    )
    WITH toll_traffic AS (
        SELECT 
            ts.station_id,
            ts.route_code,
            ts.lane_count,
            ts.etc_lane_count,
            ts.manual_lane_count,
            ts.peak_capacity,
            -- 模拟交通数据（实际应用中应从真实数据源获取）
            COALESCE(SUM(td.volume), 0) as total_volume,
            COALESCE(AVG(td.volume), 0) as avg_volume,
            COALESCE(MAX(td.volume), 0) as peak_volume
        FROM highway.toll_stations ts
        LEFT JOIN highway.traffic_data td ON ts.route_code = (
            SELECT route_code FROM highway.segments 
            WHERE segment_id = td.segment_id 
            AND ABS(stake_number - ts.stake_number) <= 1
            LIMIT 1
        )
        WHERE ts.station_id = p_station_id
        AND (td.data_time IS NULL OR DATE(td.data_time) = p_analysis_date)
        GROUP BY ts.station_id, ts.route_code, ts.lane_count, ts.etc_lane_count, ts.manual_lane_count, ts.peak_capacity
    ),
    toll_metrics AS (
        SELECT 
            station_id,
            route_code,
            lane_count,
            etc_lane_count,
            manual_lane_count,
            peak_capacity,
            total_volume,
            avg_volume,
            peak_volume,
            -- 计算利用率
            CASE 
                WHEN peak_capacity > 0 THEN LEAST(total_volume::NUMERIC / peak_capacity::NUMERIC, 1.0)
                ELSE 0
            END as utilization_rate,
            -- 计算ETC利用率
            CASE 
                WHEN etc_lane_count > 0 THEN LEAST(total_volume::NUMERIC / (etc_lane_count * 1000), 1.0)
                ELSE 0
            END as etc_utilization,
            -- 计算平均处理时间（基于排队理论）
            CASE 
                WHEN total_volume > 0 THEN 3600.0 / (total_volume::NUMERIC / lane_count::NUMERIC)
                ELSE 0
            END as avg_processing_time,
            -- 计算排队长度（基于M/M/1模型）
            CASE 
                WHEN total_volume > 0 AND peak_capacity > total_volume THEN 
                    (total_volume::NUMERIC / peak_capacity::NUMERIC) / (1 - total_volume::NUMERIC / peak_capacity::NUMERIC)
                ELSE 0
            END as queue_length
        FROM toll_traffic
    )
    SELECT 
        tm.station_id,
        p_analysis_date,
        'daily'::VARCHAR(20),
        'toll_station'::VARCHAR(20),
        tm.route_code,
        tm.utilization_rate,
        -- 服务质量评分（基于处理时间和排队长度）
        CASE 
            WHEN tm.avg_processing_time <= 10 AND tm.queue_length <= 5 THEN 100
            WHEN tm.avg_processing_time <= 15 AND tm.queue_length <= 10 THEN 80
            WHEN tm.avg_processing_time <= 20 AND tm.queue_length <= 15 THEN 60
            ELSE 40
        END,
        -- 效率评分（基于利用率和ETC使用率）
        CASE 
            WHEN tm.utilization_rate >= 0.8 AND tm.etc_utilization >= 0.7 THEN 100
            WHEN tm.utilization_rate >= 0.6 AND tm.etc_utilization >= 0.5 THEN 80
            WHEN tm.utilization_rate >= 0.4 AND tm.etc_utilization >= 0.3 THEN 60
            ELSE 40
        END,
        tm.peak_volume,
        tm.avg_processing_time,
        tm.queue_length,
        tm.etc_utilization,
        -- 收入估算（基于交通量）
        tm.total_volume * 10.0, -- 假设每车次收费10元
        -- 运营成本估算
        tm.total_volume * 2.0, -- 假设每车次成本2元
        -- 利润率
        CASE 
            WHEN tm.total_volume > 0 THEN (tm.total_volume * 8.0) / (tm.total_volume * 10.0)
            ELSE 0
        END
    FROM toll_metrics tm;
END;
$$ LANGUAGE plpgsql;

-- 创建服务区分析函数
CREATE OR REPLACE FUNCTION user_analyze_service_area(
    p_area_id VARCHAR(50),
    p_analysis_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 删除现有分析结果
    DELETE FROM highway.facility_analysis 
    WHERE facility_id = p_area_id AND analysis_date = p_analysis_date;
    
    -- 插入服务区分析结果
    INSERT INTO highway.facility_analysis (
        facility_id,
        analysis_date,
        analysis_period,
        facility_type,
        route_code,
        utilization_rate,
        service_quality_score,
        efficiency_score,
        parking_utilization,
        fuel_demand,
        food_service_rating,
        restroom_cleanliness,
        revenue,
        operating_cost,
        profit_margin
    )
    WITH service_traffic AS (
        SELECT 
            sa.area_id,
            sa.route_code,
            sa.parking_spaces,
            sa.fuel_stations,
            sa.restaurants,
            sa.restrooms,
            -- 模拟交通数据
            COALESCE(SUM(td.volume), 0) as total_volume,
            COALESCE(AVG(td.volume), 0) as avg_volume
        FROM highway.service_areas sa
        LEFT JOIN highway.traffic_data td ON sa.route_code = (
            SELECT route_code FROM highway.segments 
            WHERE segment_id = td.segment_id 
            AND ABS(stake_number - sa.stake_number) <= 5
            LIMIT 1
        )
        WHERE sa.area_id = p_area_id
        AND (td.data_time IS NULL OR DATE(td.data_time) = p_analysis_date)
        GROUP BY sa.area_id, sa.route_code, sa.parking_spaces, sa.fuel_stations, sa.restaurants, sa.restrooms
    ),
    service_metrics AS (
        SELECT 
            area_id,
            route_code,
            parking_spaces,
            fuel_stations,
            restaurants,
            restrooms,
            total_volume,
            avg_volume,
            -- 计算停车位利用率
            CASE 
                WHEN parking_spaces > 0 THEN LEAST(total_volume::NUMERIC / parking_spaces::NUMERIC, 1.0)
                ELSE 0
            END as parking_utilization,
            -- 计算燃油需求
            total_volume * 0.3 * 50, -- 假设30%车辆加油，每车50升
            -- 模拟服务评分
            CASE 
                WHEN restaurants > 0 AND restrooms > 0 THEN 4.5
                WHEN restaurants > 0 OR restrooms > 0 THEN 3.5
                ELSE 2.5
            END as food_service_rating,
            CASE 
                WHEN restrooms > 0 THEN 4.0
                ELSE 2.0
            END as restroom_cleanliness
        FROM service_traffic
    )
    SELECT 
        sm.area_id,
        p_analysis_date,
        'daily'::VARCHAR(20),
        'service_area'::VARCHAR(20),
        sm.route_code,
        sm.parking_utilization,
        -- 服务质量评分（基于设施配置）
        (sm.food_service_rating + sm.restroom_cleanliness) * 10,
        -- 效率评分（基于利用率）
        CASE 
            WHEN sm.parking_utilization >= 0.8 THEN 100
            WHEN sm.parking_utilization >= 0.6 THEN 80
            WHEN sm.parking_utilization >= 0.4 THEN 60
            ELSE 40
        END,
        sm.parking_utilization,
        sm.fuel_demand,
        sm.food_service_rating,
        sm.restroom_cleanliness,
        -- 收入估算
        sm.total_volume * 5.0, -- 假设每车次消费5元
        -- 运营成本估算
        sm.total_volume * 2.0, -- 假设每车次成本2元
        -- 利润率
        CASE 
            WHEN sm.total_volume > 0 THEN (sm.total_volume * 3.0) / (sm.total_volume * 5.0)
            ELSE 0
        END
    FROM service_metrics sm;
END;
$$ LANGUAGE plpgsql;

-- 创建安全设施分析函数
CREATE OR REPLACE FUNCTION user_analyze_safety_facilities(
    p_facility_id VARCHAR(50),
    p_analysis_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 删除现有分析结果
    DELETE FROM highway.facility_analysis 
    WHERE facility_id = p_facility_id AND analysis_date = p_analysis_date;
    
    -- 插入安全设施分析结果
    INSERT INTO highway.facility_analysis (
        facility_id,
        analysis_date,
        analysis_period,
        facility_type,
        route_code,
        utilization_rate,
        service_quality_score,
        efficiency_score,
        safety_rating,
        maintenance_status,
        inspection_score,
        revenue,
        operating_cost,
        profit_margin
    )
    WITH safety_metrics AS (
        SELECT 
            sf.facility_id,
            sf.facility_type,
            sf.route_code,
            sf.condition_rating,
            sf.maintenance_required,
            sf.installation_date,
            sf.last_inspection_date,
            -- 计算使用年限
            EXTRACT(YEAR FROM AGE(CURRENT_DATE, sf.installation_date)) as age_years,
            -- 计算检查间隔
            EXTRACT(DAYS FROM (CURRENT_DATE - sf.last_inspection_date)) as days_since_inspection
        FROM highway.safety_facilities sf
        WHERE sf.facility_id = p_facility_id
    )
    SELECT 
        sm.facility_id,
        p_analysis_date,
        'daily'::VARCHAR(20),
        sm.facility_type,
        sm.route_code,
        -- 利用率（基于设施类型）
        CASE 
            WHEN sm.facility_type = 'camera' THEN 1.0
            WHEN sm.facility_type = 'lighting' THEN 0.8
            WHEN sm.facility_type = 'guardrail' THEN 0.6
            ELSE 0.5
        END,
        -- 服务质量评分（基于条件评级）
        CASE 
            WHEN sm.condition_rating = 'excellent' THEN 100
            WHEN sm.condition_rating = 'good' THEN 80
            WHEN sm.condition_rating = 'fair' THEN 60
            WHEN sm.condition_rating = 'poor' THEN 40
            ELSE 20
        END,
        -- 效率评分（基于维护状态）
        CASE 
            WHEN sm.maintenance_required = FALSE AND sm.days_since_inspection <= 30 THEN 100
            WHEN sm.maintenance_required = FALSE AND sm.days_since_inspection <= 90 THEN 80
            WHEN sm.maintenance_required = TRUE AND sm.days_since_inspection <= 30 THEN 60
            ELSE 40
        END,
        -- 安全评分（基于条件和使用年限）
        CASE 
            WHEN sm.condition_rating = 'excellent' AND sm.age_years <= 5 THEN 100
            WHEN sm.condition_rating = 'good' AND sm.age_years <= 10 THEN 80
            WHEN sm.condition_rating = 'fair' AND sm.age_years <= 15 THEN 60
            ELSE 40
        END,
        -- 维护状态
        CASE 
            WHEN sm.maintenance_required = TRUE THEN 'needs_maintenance'
            WHEN sm.days_since_inspection > 90 THEN 'needs_inspection'
            ELSE 'good'
        END,
        -- 检查评分
        CASE 
            WHEN sm.days_since_inspection <= 30 THEN 100
            WHEN sm.days_since_inspection <= 90 THEN 80
            WHEN sm.days_since_inspection <= 180 THEN 60
            ELSE 40
        END,
        -- 收入（安全设施通常不产生直接收入）
        0.0,
        -- 运营成本（基于维护需求）
        CASE 
            WHEN sm.maintenance_required = TRUE THEN 1000.0
            WHEN sm.days_since_inspection > 90 THEN 500.0
            ELSE 100.0
        END,
        -- 利润率（安全设施通常为负利润率）
        -1.0
    FROM safety_metrics sm;
END;
$$ LANGUAGE plpgsql;

-- 创建设施分析汇总函数
CREATE OR REPLACE FUNCTION user_generate_facility_summary(
    p_analysis_date DATE
) RETURNS TABLE(
    total_facilities INTEGER,
    toll_stations INTEGER,
    service_areas INTEGER,
    safety_facilities INTEGER,
    avg_service_quality NUMERIC,
    facilities_needing_maintenance INTEGER,
    high_performance_facilities INTEGER
) AS $$
BEGIN
    RETURN QUERY
    WITH facility_stats AS (
        SELECT 
            COUNT(*) as total_facilities,
            COUNT(*) FILTER (WHERE facility_type = 'toll_station') as toll_stations,
            COUNT(*) FILTER (WHERE facility_type = 'service_area') as service_areas,
            COUNT(*) FILTER (WHERE facility_type IN ('guardrail', 'sign', 'lighting', 'camera')) as safety_facilities,
            AVG(service_quality_score) as avg_service_quality,
            COUNT(*) FILTER (WHERE maintenance_status = 'needs_maintenance') as needs_maintenance,
            COUNT(*) FILTER (WHERE service_quality_score >= 80) as high_performance
        FROM highway.facility_analysis
        WHERE analysis_date = p_analysis_date
    )
    SELECT 
        fs.total_facilities::INTEGER,
        fs.toll_stations::INTEGER,
        fs.service_areas::INTEGER,
        fs.safety_facilities::INTEGER,
        fs.avg_service_quality,
        fs.needs_maintenance::INTEGER,
        fs.high_performance::INTEGER
    FROM facility_stats fs;
END;
$$ LANGUAGE plpgsql;

-- 创建设施性能排名函数
CREATE OR REPLACE FUNCTION user_rank_facilities_by_performance(
    p_facility_type VARCHAR(20),
    p_analysis_date DATE,
    p_limit INTEGER DEFAULT 10
) RETURNS TABLE(
    rank INTEGER,
    facility_id VARCHAR(50),
    facility_name VARCHAR(100),
    route_code VARCHAR(20),
    service_quality_score NUMERIC,
    efficiency_score NUMERIC,
    total_score NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ROW_NUMBER() OVER (ORDER BY (fa.service_quality_score + fa.efficiency_score) DESC)::INTEGER as rank,
        fa.facility_id,
        f.facility_name,
        fa.route_code,
        fa.service_quality_score,
        fa.efficiency_score,
        (fa.service_quality_score + fa.efficiency_score) as total_score
    FROM highway.facility_analysis fa
    JOIN highway.facilities f ON fa.facility_id = f.facility_id
    WHERE fa.analysis_date = p_analysis_date
    AND (p_facility_type IS NULL OR fa.facility_type = p_facility_type)
    ORDER BY total_score DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_facility_analysis_facility_date ON highway.facility_analysis(facility_id, analysis_date);
CREATE INDEX IF NOT EXISTS idx_facility_analysis_type ON highway.facility_analysis(facility_type);
CREATE INDEX IF NOT EXISTS idx_facility_analysis_date ON highway.facility_analysis(analysis_date);

-- 执行示例分析
DO $$
DECLARE
    facility_record RECORD;
    analysis_date DATE := CURRENT_DATE;
BEGIN
    -- 为所有设施执行分析
    FOR facility_record IN 
        SELECT facility_id, facility_type FROM highway.facilities
    LOOP
        IF facility_record.facility_type = 'toll_station' THEN
            PERFORM user_analyze_toll_station(facility_record.facility_id, analysis_date);
        ELSIF facility_record.facility_type = 'service_area' THEN
            PERFORM user_analyze_service_area(facility_record.facility_id, analysis_date);
        ELSE
            PERFORM user_analyze_safety_facilities(facility_record.facility_id, analysis_date);
        END IF;
    END LOOP;
    
    -- 输出分析结果
    RAISE NOTICE '设施层分析完成，分析日期: %', analysis_date;
END;
$$;

-- 显示分析结果
SELECT 
    '设施层分析完成' as status,
    COUNT(*) as analyzed_facilities
FROM highway.facility_analysis;

-- 显示分析汇总
SELECT * FROM user_generate_facility_summary(CURRENT_DATE);

-- 显示各类型设施性能排名
SELECT '收费设施排名' as facility_type, * FROM user_rank_facilities_by_performance('toll_station', CURRENT_DATE, 3)
UNION ALL
SELECT '服务区排名' as facility_type, * FROM user_rank_facilities_by_performance('service_area', CURRENT_DATE, 3)
UNION ALL
SELECT '安全设施排名' as facility_type, * FROM user_rank_facilities_by_performance('safety', CURRENT_DATE, 3);
