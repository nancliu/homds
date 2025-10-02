-- 第五阶段：高速公路专项分析 - 安全风险评估系统
-- 开发高速公路安全风险评估和预警系统

-- 创建安全风险评估结果表
CREATE TABLE IF NOT EXISTS highway.safety_risk_assessment (
    assessment_id SERIAL PRIMARY KEY,
    assessment_date DATE NOT NULL,
    assessment_type VARCHAR(20) NOT NULL, -- segment, facility, network
    target_id VARCHAR(50) NOT NULL, -- segment_id, facility_id, route_code
    -- 风险指标
    overall_risk_score NUMERIC(5,2), -- 总体风险评分 (0-100)
    risk_level VARCHAR(10), -- low, medium, high, critical
    -- 事故风险
    accident_risk_score NUMERIC(5,2), -- 事故风险评分
    historical_accident_rate NUMERIC(8,4), -- 历史事故率
    predicted_accident_rate NUMERIC(8,4), -- 预测事故率
    -- 几何风险
    geometric_risk_score NUMERIC(5,2), -- 几何风险评分
    curve_risk_factor NUMERIC(5,4), -- 弯道风险因子
    grade_risk_factor NUMERIC(5,4), -- 纵坡风险因子
    sight_distance_risk NUMERIC(5,4), -- 视距风险
    -- 交通风险
    traffic_risk_score NUMERIC(5,2), -- 交通风险评分
    speed_variance_risk NUMERIC(5,4), -- 速度差异风险
    volume_risk_factor NUMERIC(5,4), -- 流量风险因子
    congestion_risk_factor NUMERIC(5,4), -- 拥堵风险因子
    -- 环境风险
    environmental_risk_score NUMERIC(5,2), -- 环境风险评分
    weather_risk_factor NUMERIC(5,4), -- 天气风险因子
    visibility_risk_factor NUMERIC(5,4), -- 能见度风险因子
    -- 设施风险
    facility_risk_score NUMERIC(5,2), -- 设施风险评分
    safety_facility_condition NUMERIC(5,2), -- 安全设施状况
    maintenance_risk_factor NUMERIC(5,4), -- 维护风险因子
    -- 预警信息
    warning_level VARCHAR(10), -- none, low, medium, high, critical
    warning_message TEXT, -- 预警信息
    recommended_actions TEXT[], -- 建议措施
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 创建事故风险分析函数
CREATE OR REPLACE FUNCTION user_analyze_accident_risk(
    p_target_id VARCHAR(50),
    p_assessment_type VARCHAR(20),
    p_assessment_date DATE
) RETURNS TABLE(
    accident_risk_score NUMERIC,
    historical_accident_rate NUMERIC,
    predicted_accident_rate NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH historical_incidents AS (
        SELECT 
            COUNT(*) as incident_count,
            SUM(EXTRACT(EPOCH FROM (end_time - start_time)) / 3600) as total_duration_hours
        FROM highway.incidents i
        WHERE 
            CASE 
                WHEN p_assessment_type = 'segment' THEN 
                    i.route_code = (SELECT route_code FROM highway.segments WHERE segment_id = p_target_id)
                WHEN p_assessment_type = 'facility' THEN 
                    i.route_code = (SELECT route_code FROM highway.facilities WHERE facility_id = p_target_id)
                WHEN p_assessment_type = 'network' THEN 
                    i.route_code = p_target_id
                ELSE FALSE
            END
        AND i.incident_type = 'accident'
        AND i.start_time >= p_assessment_date - INTERVAL '365 days'
    ),
    traffic_volume AS (
        SELECT 
            COALESCE(SUM(td.volume), 0) as total_volume
        FROM highway.traffic_data td
        JOIN highway.segments s ON td.segment_id = s.segment_id
        WHERE 
            CASE 
                WHEN p_assessment_type = 'segment' THEN s.segment_id = p_target_id
                WHEN p_assessment_type = 'network' THEN s.route_code = p_target_id
                ELSE TRUE
            END
        AND DATE(td.data_time) >= p_assessment_date - INTERVAL '30 days'
    ),
    risk_calculation AS (
        SELECT 
            hi.incident_count,
            hi.total_duration_hours,
            tv.total_volume,
            -- 历史事故率 = 事故数 / 交通量
            CASE 
                WHEN tv.total_volume > 0 THEN hi.incident_count::NUMERIC / (tv.total_volume / 1000000)
                ELSE 0
            END as historical_rate,
            -- 预测事故率（基于历史数据和趋势）
            CASE 
                WHEN tv.total_volume > 0 THEN 
                    hi.incident_count::NUMERIC / (tv.total_volume / 1000000) * 1.1 -- 假设10%增长
                ELSE 0
            END as predicted_rate
        FROM historical_incidents hi
        CROSS JOIN traffic_volume tv
    ),
    risk_scoring AS (
        SELECT 
            rc.historical_rate,
            rc.predicted_rate,
            -- 事故风险评分 (0-100)
            CASE 
                WHEN rc.historical_rate = 0 THEN 0
                WHEN rc.historical_rate <= 0.5 THEN 20
                WHEN rc.historical_rate <= 1.0 THEN 40
                WHEN rc.historical_rate <= 2.0 THEN 60
                WHEN rc.historical_rate <= 5.0 THEN 80
                ELSE 100
            END as accident_risk_score
        FROM risk_calculation rc
    )
    SELECT 
        rs.accident_risk_score,
        rs.historical_rate,
        rs.predicted_rate
    FROM risk_scoring rs;
END;
$$ LANGUAGE plpgsql;

-- 创建几何风险分析函数
CREATE OR REPLACE FUNCTION user_analyze_geometric_risk(
    p_target_id VARCHAR(50),
    p_assessment_type VARCHAR(20)
) RETURNS TABLE(
    geometric_risk_score NUMERIC,
    curve_risk_factor NUMERIC,
    grade_risk_factor NUMERIC,
    sight_distance_risk NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH segment_geometry AS (
        SELECT 
            s.segment_id,
            s.segment_length,
            s.design_speed,
            -- 模拟几何参数（实际应用中应从几何数据获取）
            CASE 
                WHEN s.terrain_type = 'mountain' THEN 0.3 -- 山区弯道多
                WHEN s.terrain_type = 'urban' THEN 0.1 -- 城市区弯道少
                ELSE 0.2 -- 平原区弯道适中
            END as curve_ratio,
            CASE 
                WHEN s.terrain_type = 'mountain' THEN 0.05 -- 山区纵坡大
                WHEN s.terrain_type = 'urban' THEN 0.02 -- 城市区纵坡小
                ELSE 0.03 -- 平原区纵坡适中
            END as grade_ratio,
            CASE 
                WHEN s.terrain_type = 'mountain' THEN 0.7 -- 山区视距受限
                WHEN s.terrain_type = 'urban' THEN 0.9 -- 城市区视距好
                ELSE 0.8 -- 平原区视距一般
            END as sight_distance_ratio
        FROM highway.segments s
        WHERE 
            CASE 
                WHEN p_assessment_type = 'segment' THEN s.segment_id = p_target_id
                WHEN p_assessment_type = 'network' THEN s.route_code = p_target_id
                ELSE TRUE
            END
    ),
    risk_factors AS (
        SELECT 
            AVG(sg.curve_ratio) as avg_curve_ratio,
            AVG(sg.grade_ratio) as avg_grade_ratio,
            AVG(sg.sight_distance_ratio) as avg_sight_ratio
        FROM segment_geometry sg
    ),
    risk_scoring AS (
        SELECT 
            rf.avg_curve_ratio,
            rf.avg_grade_ratio,
            rf.avg_sight_ratio,
            -- 弯道风险因子
            rf.avg_curve_ratio as curve_risk_factor,
            -- 纵坡风险因子
            rf.avg_grade_ratio * 20 as grade_risk_factor, -- 放大系数
            -- 视距风险
            1 - rf.avg_sight_ratio as sight_distance_risk,
            -- 几何风险评分
            (rf.avg_curve_ratio + rf.avg_grade_ratio * 20 + (1 - rf.avg_sight_ratio)) * 50 as geometric_risk_score
        FROM risk_factors rf
    )
    SELECT 
        rs.geometric_risk_score,
        rs.curve_risk_factor,
        rs.grade_risk_factor,
        rs.sight_distance_risk
    FROM risk_scoring rs;
END;
$$ LANGUAGE plpgsql;

-- 创建交通风险分析函数
CREATE OR REPLACE FUNCTION user_analyze_traffic_risk(
    p_target_id VARCHAR(50),
    p_assessment_type VARCHAR(20),
    p_assessment_date DATE
) RETURNS TABLE(
    traffic_risk_score NUMERIC,
    speed_variance_risk NUMERIC,
    volume_risk_factor NUMERIC,
    congestion_risk_factor NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH traffic_analysis AS (
        SELECT 
            AVG(td.speed) as avg_speed,
            STDDEV(td.speed) as speed_stddev,
            AVG(td.volume) as avg_volume,
            MAX(td.volume) as max_volume,
            COUNT(*) FILTER (WHERE td.speed < 60) as low_speed_count,
            COUNT(*) as total_records
        FROM highway.traffic_data td
        JOIN highway.segments s ON td.segment_id = s.segment_id
        WHERE 
            CASE 
                WHEN p_assessment_type = 'segment' THEN s.segment_id = p_target_id
                WHEN p_assessment_type = 'network' THEN s.route_code = p_target_id
                ELSE TRUE
            END
        AND DATE(td.data_time) >= p_assessment_date - INTERVAL '30 days'
    ),
    capacity_analysis AS (
        SELECT 
            AVG(s.capacity) as avg_capacity
        FROM highway.segments s
        WHERE 
            CASE 
                WHEN p_assessment_type = 'segment' THEN s.segment_id = p_target_id
                WHEN p_assessment_type = 'network' THEN s.route_code = p_target_id
                ELSE TRUE
            END
    ),
    risk_calculation AS (
        SELECT 
            ta.avg_speed,
            ta.speed_stddev,
            ta.avg_volume,
            ta.max_volume,
            ta.low_speed_count,
            ta.total_records,
            ca.avg_capacity,
            -- 速度差异风险
            CASE 
                WHEN ta.avg_speed > 0 THEN ta.speed_stddev / ta.avg_speed
                ELSE 0
            END as speed_variance_risk,
            -- 流量风险因子
            CASE 
                WHEN ca.avg_capacity > 0 THEN ta.avg_volume / ca.avg_capacity
                ELSE 0
            END as volume_risk_factor,
            -- 拥堵风险因子
            CASE 
                WHEN ta.total_records > 0 THEN ta.low_speed_count::NUMERIC / ta.total_records
                ELSE 0
            END as congestion_risk_factor
        FROM traffic_analysis ta
        CROSS JOIN capacity_analysis ca
    ),
    risk_scoring AS (
        SELECT 
            rc.speed_variance_risk,
            rc.volume_risk_factor,
            rc.congestion_risk_factor,
            -- 交通风险评分
            (rc.speed_variance_risk * 30 + rc.volume_risk_factor * 40 + rc.congestion_risk_factor * 30) as traffic_risk_score
        FROM risk_calculation rc
    )
    SELECT 
        rs.traffic_risk_score,
        rs.speed_variance_risk,
        rs.volume_risk_factor,
        rs.congestion_risk_factor
    FROM risk_scoring rs;
END;
$$ LANGUAGE plpgsql;

-- 创建环境风险分析函数
CREATE OR REPLACE FUNCTION user_analyze_environmental_risk(
    p_target_id VARCHAR(50),
    p_assessment_type VARCHAR(20),
    p_assessment_date DATE
) RETURNS TABLE(
    environmental_risk_score NUMERIC,
    weather_risk_factor NUMERIC,
    visibility_risk_factor NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH weather_incidents AS (
        SELECT 
            COUNT(*) as weather_incident_count,
            COUNT(*) FILTER (WHERE i.severity_level = 'high' OR i.severity_level = 'critical') as severe_weather_count
        FROM highway.incidents i
        WHERE 
            CASE 
                WHEN p_assessment_type = 'segment' THEN 
                    i.route_code = (SELECT route_code FROM highway.segments WHERE segment_id = p_target_id)
                WHEN p_assessment_type = 'network' THEN 
                    i.route_code = p_target_id
                ELSE TRUE
            END
        AND i.incident_type = 'weather'
        AND i.start_time >= p_assessment_date - INTERVAL '90 days'
    ),
    risk_calculation AS (
        SELECT 
            wi.weather_incident_count,
            wi.severe_weather_count,
            -- 天气风险因子
            CASE 
                WHEN wi.weather_incident_count = 0 THEN 0.1
                WHEN wi.weather_incident_count <= 2 THEN 0.3
                WHEN wi.weather_incident_count <= 5 THEN 0.5
                WHEN wi.weather_incident_count <= 10 THEN 0.7
                ELSE 0.9
            END as weather_risk_factor,
            -- 能见度风险因子（基于严重天气事件）
            CASE 
                WHEN wi.severe_weather_count = 0 THEN 0.1
                WHEN wi.severe_weather_count <= 1 THEN 0.3
                WHEN wi.severe_weather_count <= 3 THEN 0.5
                WHEN wi.severe_weather_count <= 5 THEN 0.7
                ELSE 0.9
            END as visibility_risk_factor
        FROM weather_incidents wi
    ),
    risk_scoring AS (
        SELECT 
            rc.weather_risk_factor,
            rc.visibility_risk_factor,
            -- 环境风险评分
            (rc.weather_risk_factor * 60 + rc.visibility_risk_factor * 40) as environmental_risk_score
        FROM risk_calculation rc
    )
    SELECT 
        rs.environmental_risk_score,
        rs.weather_risk_factor,
        rs.visibility_risk_factor
    FROM risk_scoring rs;
END;
$$ LANGUAGE plpgsql;

-- 创建设施风险分析函数
CREATE OR REPLACE FUNCTION user_analyze_facility_risk(
    p_target_id VARCHAR(50),
    p_assessment_type VARCHAR(20)
) RETURNS TABLE(
    facility_risk_score NUMERIC,
    safety_facility_condition NUMERIC,
    maintenance_risk_factor NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH safety_facility_analysis AS (
        SELECT 
            AVG(
                CASE 
                    WHEN sf.condition_rating = 'excellent' THEN 100
                    WHEN sf.condition_rating = 'good' THEN 80
                    WHEN sf.condition_rating = 'fair' THEN 60
                    WHEN sf.condition_rating = 'poor' THEN 40
                    ELSE 20
                END
            ) as avg_condition_score,
            COUNT(*) FILTER (WHERE sf.maintenance_required = TRUE) as maintenance_required_count,
            COUNT(*) as total_facilities
        FROM highway.safety_facilities sf
        WHERE 
            CASE 
                WHEN p_assessment_type = 'segment' THEN 
                    sf.route_code = (SELECT route_code FROM highway.segments WHERE segment_id = p_target_id)
                WHEN p_assessment_type = 'network' THEN 
                    sf.route_code = p_target_id
                ELSE TRUE
            END
    ),
    maintenance_analysis AS (
        SELECT 
            COUNT(*) as maintenance_count,
            AVG(EXTRACT(DAYS FROM (CURRENT_DATE - mr.start_date))) as avg_days_since_maintenance
        FROM highway.maintenance_records mr
        WHERE 
            CASE 
                WHEN p_assessment_type = 'segment' THEN mr.segment_id = p_target_id
                WHEN p_assessment_type = 'facility' THEN mr.facility_id = p_target_id
                ELSE TRUE
            END
        AND mr.start_date >= CURRENT_DATE - INTERVAL '365 days'
    ),
    risk_calculation AS (
        SELECT 
            sfa.avg_condition_score,
            sfa.maintenance_required_count,
            sfa.total_facilities,
            ma.maintenance_count,
            ma.avg_days_since_maintenance,
            -- 安全设施状况
            COALESCE(sfa.avg_condition_score, 50) as safety_facility_condition,
            -- 维护风险因子
            CASE 
                WHEN sfa.total_facilities > 0 THEN sfa.maintenance_required_count::NUMERIC / sfa.total_facilities
                ELSE 0
            END as maintenance_risk_factor
        FROM safety_facility_analysis sfa
        CROSS JOIN maintenance_analysis ma
    ),
    risk_scoring AS (
        SELECT 
            rc.safety_facility_condition,
            rc.maintenance_risk_factor,
            -- 设施风险评分
            (100 - rc.safety_facility_condition) * 0.6 + rc.maintenance_risk_factor * 100 * 0.4 as facility_risk_score
        FROM risk_calculation rc
    )
    SELECT 
        rs.facility_risk_score,
        rs.safety_facility_condition,
        rs.maintenance_risk_factor
    FROM risk_scoring rs;
END;
$$ LANGUAGE plpgsql;

-- 创建综合风险评估函数
CREATE OR REPLACE FUNCTION user_assess_comprehensive_risk(
    p_target_id VARCHAR(50),
    p_assessment_type VARCHAR(20),
    p_assessment_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 删除现有评估结果
    DELETE FROM highway.safety_risk_assessment 
    WHERE target_id = p_target_id AND assessment_type = p_assessment_type AND assessment_date = p_assessment_date;
    
    -- 插入综合风险评估结果
    INSERT INTO highway.safety_risk_assessment (
        assessment_date,
        assessment_type,
        target_id,
        overall_risk_score,
        risk_level,
        accident_risk_score,
        historical_accident_rate,
        predicted_accident_rate,
        geometric_risk_score,
        curve_risk_factor,
        grade_risk_factor,
        sight_distance_risk,
        traffic_risk_score,
        speed_variance_risk,
        volume_risk_factor,
        congestion_risk_factor,
        environmental_risk_score,
        weather_risk_factor,
        visibility_risk_factor,
        facility_risk_score,
        safety_facility_condition,
        maintenance_risk_factor,
        warning_level,
        warning_message,
        recommended_actions
    )
    WITH risk_components AS (
        SELECT 
            ar.accident_risk_score,
            ar.historical_accident_rate,
            ar.predicted_accident_rate,
            gr.geometric_risk_score,
            gr.curve_risk_factor,
            gr.grade_risk_factor,
            gr.sight_distance_risk,
            tr.traffic_risk_score,
            tr.speed_variance_risk,
            tr.volume_risk_factor,
            tr.congestion_risk_factor,
            er.environmental_risk_score,
            er.weather_risk_factor,
            er.visibility_risk_factor,
            fr.facility_risk_score,
            fr.safety_facility_condition,
            fr.maintenance_risk_factor
        FROM user_analyze_accident_risk(p_target_id, p_assessment_type, p_assessment_date) ar
        CROSS JOIN user_analyze_geometric_risk(p_target_id, p_assessment_type) gr
        CROSS JOIN user_analyze_traffic_risk(p_target_id, p_assessment_type, p_assessment_date) tr
        CROSS JOIN user_analyze_environmental_risk(p_target_id, p_assessment_type, p_assessment_date) er
        CROSS JOIN user_analyze_facility_risk(p_target_id, p_assessment_type) fr
    ),
    risk_aggregation AS (
        SELECT 
            rc.*,
            -- 综合风险评分 (加权平均)
            (rc.accident_risk_score * 0.3 + 
             rc.geometric_risk_score * 0.2 + 
             rc.traffic_risk_score * 0.25 + 
             rc.environmental_risk_score * 0.15 + 
             rc.facility_risk_score * 0.1) as overall_risk_score
        FROM risk_components rc
    ),
    risk_classification AS (
        SELECT 
            ra.*,
            -- 风险等级
            CASE 
                WHEN ra.overall_risk_score >= 80 THEN 'critical'
                WHEN ra.overall_risk_score >= 60 THEN 'high'
                WHEN ra.overall_risk_score >= 40 THEN 'medium'
                ELSE 'low'
            END as risk_level,
            -- 预警等级
            CASE 
                WHEN ra.overall_risk_score >= 80 THEN 'critical'
                WHEN ra.overall_risk_score >= 60 THEN 'high'
                WHEN ra.overall_risk_score >= 40 THEN 'medium'
                WHEN ra.overall_risk_score >= 20 THEN 'low'
                ELSE 'none'
            END as warning_level
        FROM risk_aggregation ra
    ),
    warning_generation AS (
        SELECT 
            rc.*,
            -- 预警信息
            CASE 
                WHEN rc.overall_risk_score >= 80 THEN '严重安全风险，需要立即处理'
                WHEN rc.overall_risk_score >= 60 THEN '高风险，需要重点关注'
                WHEN rc.overall_risk_score >= 40 THEN '中等风险，需要监控'
                WHEN rc.overall_risk_score >= 20 THEN '低风险，保持关注'
                ELSE '风险较低'
            END as warning_message,
            -- 建议措施
            CASE 
                WHEN rc.overall_risk_score >= 80 THEN ARRAY['立即进行安全整改', '加强监控', '限制通行']
                WHEN rc.overall_risk_score >= 60 THEN ARRAY['制定整改计划', '增加检查频率', '加强维护']
                WHEN rc.overall_risk_score >= 40 THEN ARRAY['定期检查', '优化交通流', '改善设施']
                WHEN rc.overall_risk_score >= 20 THEN ARRAY['保持现状', '定期维护']
                ELSE ARRAY['继续监控']
            END as recommended_actions
        FROM risk_classification rc
    )
    SELECT 
        p_assessment_date,
        p_assessment_type,
        p_target_id,
        wg.overall_risk_score,
        wg.risk_level,
        wg.accident_risk_score,
        wg.historical_accident_rate,
        wg.predicted_accident_rate,
        wg.geometric_risk_score,
        wg.curve_risk_factor,
        wg.grade_risk_factor,
        wg.sight_distance_risk,
        wg.traffic_risk_score,
        wg.speed_variance_risk,
        wg.volume_risk_factor,
        wg.congestion_risk_factor,
        wg.environmental_risk_score,
        wg.weather_risk_factor,
        wg.visibility_risk_factor,
        wg.facility_risk_score,
        wg.safety_facility_condition,
        wg.maintenance_risk_factor,
        wg.warning_level,
        wg.warning_message,
        wg.recommended_actions
    FROM warning_generation wg;
END;
$$ LANGUAGE plpgsql;

-- 创建安全风险汇总函数
CREATE OR REPLACE FUNCTION user_generate_safety_summary(
    p_assessment_date DATE
) RETURNS TABLE(
    total_assessments INTEGER,
    critical_risk_count INTEGER,
    high_risk_count INTEGER,
    medium_risk_count INTEGER,
    low_risk_count INTEGER,
    avg_risk_score NUMERIC,
    critical_warnings INTEGER
) AS $$
BEGIN
    RETURN QUERY
    WITH risk_stats AS (
        SELECT 
            COUNT(*) as total_assessments,
            COUNT(*) FILTER (WHERE risk_level = 'critical') as critical_count,
            COUNT(*) FILTER (WHERE risk_level = 'high') as high_count,
            COUNT(*) FILTER (WHERE risk_level = 'medium') as medium_count,
            COUNT(*) FILTER (WHERE risk_level = 'low') as low_count,
            AVG(overall_risk_score) as avg_score,
            COUNT(*) FILTER (WHERE warning_level = 'critical') as critical_warnings
        FROM highway.safety_risk_assessment
        WHERE assessment_date = p_assessment_date
    )
    SELECT 
        rs.total_assessments::INTEGER,
        rs.critical_count::INTEGER,
        rs.high_count::INTEGER,
        rs.medium_count::INTEGER,
        rs.low_count::INTEGER,
        rs.avg_score,
        rs.critical_warnings::INTEGER
    FROM risk_stats rs;
END;
$$ LANGUAGE plpgsql;

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_safety_risk_assessment_target ON highway.safety_risk_assessment(target_id, assessment_type, assessment_date);
CREATE INDEX IF NOT EXISTS idx_safety_risk_assessment_date ON highway.safety_risk_assessment(assessment_date);
CREATE INDEX IF NOT EXISTS idx_safety_risk_assessment_level ON highway.safety_risk_assessment(risk_level);

-- 执行示例风险评估
DO $$
DECLARE
    target_record RECORD;
    assessment_date DATE := CURRENT_DATE;
BEGIN
    -- 为所有路段执行风险评估
    FOR target_record IN 
        SELECT segment_id as target_id, 'segment' as assessment_type FROM highway.segments
        UNION ALL
        SELECT facility_id as target_id, 'facility' as assessment_type FROM highway.facilities
        UNION ALL
        SELECT route_code as target_id, 'network' as assessment_type FROM highway.segments
    LOOP
        PERFORM user_assess_comprehensive_risk(
            target_record.target_id, 
            target_record.assessment_type, 
            assessment_date
        );
    END LOOP;
    
    -- 输出分析结果
    RAISE NOTICE '安全风险评估完成，评估日期: %', assessment_date;
END;
$$;

-- 显示评估结果
SELECT 
    '安全风险评估完成' as status,
    COUNT(*) as total_assessments
FROM highway.safety_risk_assessment;

-- 显示安全风险汇总
SELECT * FROM user_generate_safety_summary(CURRENT_DATE);

-- 显示高风险项目
SELECT 
    target_id,
    assessment_type,
    risk_level,
    overall_risk_score,
    warning_message
FROM highway.safety_risk_assessment
WHERE risk_level IN ('critical', 'high')
ORDER BY overall_risk_score DESC
LIMIT 10;
