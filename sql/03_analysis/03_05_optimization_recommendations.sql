-- 第五阶段：高速公路专项分析 - 优化建议生成系统
-- 基于分析结果生成具体的优化建议和实施方案

-- 创建优化建议表
CREATE TABLE IF NOT EXISTS highway.optimization_recommendations (
    recommendation_id SERIAL PRIMARY KEY,
    recommendation_date DATE NOT NULL,
    target_type VARCHAR(20) NOT NULL, -- segment, facility, network
    target_id VARCHAR(50) NOT NULL,
    -- 建议信息
    recommendation_category VARCHAR(30) NOT NULL, -- capacity, safety, efficiency, maintenance, economic
    priority_level VARCHAR(10) NOT NULL, -- low, medium, high, critical
    urgency_level VARCHAR(10) NOT NULL, -- low, medium, high, urgent
    -- 建议内容
    recommendation_title VARCHAR(200) NOT NULL,
    recommendation_description TEXT NOT NULL,
    specific_actions TEXT[] NOT NULL,
    -- 实施信息
    implementation_difficulty VARCHAR(10) NOT NULL, -- low, medium, high
    estimated_cost NUMERIC(12,2), -- 估算成本
    estimated_duration INTEGER, -- 估算工期(天)
    required_resources TEXT[], -- 所需资源
    -- 预期效果
    expected_improvement NUMERIC(5,2), -- 预期改善程度(%)
    expected_benefit TEXT, -- 预期效益
    risk_mitigation TEXT[], -- 风险缓解措施
    -- 成本效益分析
    cost_benefit_ratio NUMERIC(5,4), -- 成本效益比
    payback_period NUMERIC(5,2), -- 投资回收期(年)
    net_present_value NUMERIC(15,2), -- 净现值
    -- 实施状态
    implementation_status VARCHAR(20) DEFAULT 'pending', -- pending, approved, in_progress, completed, cancelled
    approval_date DATE,
    start_date DATE,
    completion_date DATE,
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 创建路段优化建议生成函数
CREATE OR REPLACE FUNCTION user_generate_segment_recommendations(
    p_segment_id VARCHAR(50),
    p_recommendation_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 删除现有建议
    DELETE FROM highway.optimization_recommendations 
    WHERE target_id = p_segment_id AND target_type = 'segment' AND recommendation_date = p_recommendation_date;
    
    -- 插入路段优化建议
    INSERT INTO highway.optimization_recommendations (
        recommendation_date,
        target_type,
        target_id,
        recommendation_category,
        priority_level,
        urgency_level,
        recommendation_title,
        recommendation_description,
        specific_actions,
        implementation_difficulty,
        estimated_cost,
        estimated_duration,
        required_resources,
        expected_improvement,
        expected_benefit,
        risk_mitigation,
        cost_benefit_ratio,
        payback_period,
        net_present_value
    )
    WITH segment_analysis AS (
        SELECT 
            sa.segment_id,
            sa.level_of_service,
            sa.vc_ratio,
            sa.efficiency_score,
            sa.safety_score,
            sa.congestion_duration,
            sa.congestion_frequency,
            s.segment_length,
            s.lane_count,
            s.capacity,
            s.design_speed
        FROM highway.segment_analysis sa
        JOIN highway.segments s ON sa.segment_id = s.segment_id
        WHERE sa.segment_id = p_segment_id
        AND sa.analysis_date = p_recommendation_date
    ),
    capacity_recommendations AS (
        SELECT 
            sa.segment_id,
            'capacity' as category,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN 'critical'
                WHEN sa.vc_ratio > 0.85 THEN 'high'
                WHEN sa.vc_ratio > 0.75 THEN 'medium'
                ELSE 'low'
            END as priority,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN 'urgent'
                WHEN sa.vc_ratio > 0.85 THEN 'high'
                WHEN sa.vc_ratio > 0.75 THEN 'medium'
                ELSE 'low'
            END as urgency,
            '增加车道或提升通行能力' as title,
            '路段V/C比过高，需要增加车道或采取其他措施提升通行能力' as description,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN ARRAY['增加1-2条车道', '优化车道配置', '实施智能交通控制']
                WHEN sa.vc_ratio > 0.85 THEN ARRAY['增加1条车道', '优化交通信号', '改善几何设计']
                ELSE ARRAY['优化交通流', '改善道路几何']
            END as actions,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN 'high'
                WHEN sa.vc_ratio > 0.85 THEN 'medium'
                ELSE 'low'
            END as difficulty,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN sa.segment_length * 1000000 -- 每公里100万
                WHEN sa.vc_ratio > 0.85 THEN sa.segment_length * 500000 -- 每公里50万
                ELSE sa.segment_length * 200000 -- 每公里20万
            END as cost,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN 180 -- 6个月
                WHEN sa.vc_ratio > 0.85 THEN 90 -- 3个月
                ELSE 30 -- 1个月
            END as duration,
            ARRAY['施工队伍', '工程机械', '交通管制'] as resources,
            (sa.vc_ratio - 0.7) * 100 as improvement,
            '提升通行能力，减少拥堵，改善服务水平' as benefit,
            ARRAY['分阶段施工', '夜间作业', '临时交通管制'] as mitigation,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN 2.5
                WHEN sa.vc_ratio > 0.85 THEN 2.0
                ELSE 1.5
            END as cb_ratio,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN 3.0
                WHEN sa.vc_ratio > 0.85 THEN 2.5
                ELSE 2.0
            END as payback,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN sa.segment_length * 500000
                WHEN sa.vc_ratio > 0.85 THEN sa.segment_length * 300000
                ELSE sa.segment_length * 100000
            END as npv
        FROM segment_analysis sa
        WHERE sa.vc_ratio > 0.7
    ),
    safety_recommendations AS (
        SELECT 
            sa.segment_id,
            'safety' as category,
            CASE 
                WHEN sa.safety_score < 40 THEN 'critical'
                WHEN sa.safety_score < 60 THEN 'high'
                WHEN sa.safety_score < 80 THEN 'medium'
                ELSE 'low'
            END as priority,
            CASE 
                WHEN sa.safety_score < 40 THEN 'urgent'
                WHEN sa.safety_score < 60 THEN 'high'
                WHEN sa.safety_score < 80 THEN 'medium'
                ELSE 'low'
            END as urgency,
            '改善路段安全设施' as title,
            '路段安全评分较低，需要改善安全设施和交通管理' as description,
            CASE 
                WHEN sa.safety_score < 40 THEN ARRAY['增设护栏', '改善标志标线', '增加照明', '设置减速带']
                WHEN sa.safety_score < 60 THEN ARRAY['更新标志标线', '检查护栏', '改善照明']
                ELSE ARRAY['定期检查', '维护现有设施']
            END as actions,
            CASE 
                WHEN sa.safety_score < 40 THEN 'medium'
                WHEN sa.safety_score < 60 THEN 'low'
                ELSE 'low'
            END as difficulty,
            CASE 
                WHEN sa.safety_score < 40 THEN sa.segment_length * 200000
                WHEN sa.safety_score < 60 THEN sa.segment_length * 100000
                ELSE sa.segment_length * 50000
            END as cost,
            CASE 
                WHEN sa.safety_score < 40 THEN 60
                WHEN sa.safety_score < 60 THEN 30
                ELSE 15
            END as duration,
            ARRAY['安全设施', '施工队伍', '交通管制'] as resources,
            (80 - sa.safety_score) as improvement,
            '提升安全水平，减少事故风险' as benefit,
            ARRAY['分阶段实施', '夜间作业', '临时管制'] as mitigation,
            CASE 
                WHEN sa.safety_score < 40 THEN 3.0
                WHEN sa.safety_score < 60 THEN 2.5
                ELSE 2.0
            END as cb_ratio,
            CASE 
                WHEN sa.safety_score < 40 THEN 2.0
                WHEN sa.safety_score < 60 THEN 1.5
                ELSE 1.0
            END as payback,
            CASE 
                WHEN sa.safety_score < 40 THEN sa.segment_length * 300000
                WHEN sa.safety_score < 60 THEN sa.segment_length * 150000
                ELSE sa.segment_length * 75000
            END as npv
        FROM segment_analysis sa
        WHERE sa.safety_score < 80
    ),
    efficiency_recommendations AS (
        SELECT 
            sa.segment_id,
            'efficiency' as category,
            CASE 
                WHEN sa.efficiency_score < 40 THEN 'high'
                WHEN sa.efficiency_score < 60 THEN 'medium'
                ELSE 'low'
            END as priority,
            CASE 
                WHEN sa.efficiency_score < 40 THEN 'high'
                WHEN sa.efficiency_score < 60 THEN 'medium'
                ELSE 'low'
            END as urgency,
            '优化路段通行效率' as title,
            '路段效率评分较低，需要优化交通流和道路设计' as description,
            CASE 
                WHEN sa.efficiency_score < 40 THEN ARRAY['优化几何设计', '改善交通信号', '实施智能交通', '优化车道配置']
                WHEN sa.efficiency_score < 60 THEN ARRAY['优化交通信号', '改善几何设计', '优化车道配置']
                ELSE ARRAY['微调交通信号', '优化车道使用']
            END as actions,
            CASE 
                WHEN sa.efficiency_score < 40 THEN 'medium'
                WHEN sa.efficiency_score < 60 THEN 'low'
                ELSE 'low'
            END as difficulty,
            CASE 
                WHEN sa.efficiency_score < 40 THEN sa.segment_length * 300000
                WHEN sa.efficiency_score < 60 THEN sa.segment_length * 150000
                ELSE sa.segment_length * 50000
            END as cost,
            CASE 
                WHEN sa.efficiency_score < 40 THEN 120
                WHEN sa.efficiency_score < 60 THEN 60
                ELSE 30
            END as duration,
            ARRAY['设计团队', '施工队伍', '智能交通设备'] as resources,
            (80 - sa.efficiency_score) as improvement,
            '提升通行效率，减少延误，改善用户体验' as benefit,
            ARRAY['分阶段实施', '交通管制', '用户通知'] as mitigation,
            CASE 
                WHEN sa.efficiency_score < 40 THEN 2.8
                WHEN sa.efficiency_score < 60 THEN 2.2
                ELSE 1.8
            END as cb_ratio,
            CASE 
                WHEN sa.efficiency_score < 40 THEN 2.5
                WHEN sa.efficiency_score < 60 THEN 2.0
                ELSE 1.5
            END as payback,
            CASE 
                WHEN sa.efficiency_score < 40 THEN sa.segment_length * 400000
                WHEN sa.efficiency_score < 60 THEN sa.segment_length * 200000
                ELSE sa.segment_length * 80000
            END as npv
        FROM segment_analysis sa
        WHERE sa.efficiency_score < 80
    )
    SELECT 
        p_recommendation_date,
        'segment'::VARCHAR(20),
        cr.segment_id,
        cr.category,
        cr.priority,
        cr.urgency,
        cr.title,
        cr.description,
        cr.actions,
        cr.difficulty,
        cr.cost,
        cr.duration,
        cr.resources,
        cr.improvement,
        cr.benefit,
        cr.mitigation,
        cr.cb_ratio,
        cr.payback,
        cr.npv
    FROM capacity_recommendations cr
    UNION ALL
    SELECT 
        p_recommendation_date,
        'segment'::VARCHAR(20),
        sr.segment_id,
        sr.category,
        sr.priority,
        sr.urgency,
        sr.title,
        sr.description,
        sr.actions,
        sr.difficulty,
        sr.cost,
        sr.duration,
        sr.resources,
        sr.improvement,
        sr.benefit,
        sr.mitigation,
        sr.cb_ratio,
        sr.payback,
        sr.npv
    FROM safety_recommendations sr
    UNION ALL
    SELECT 
        p_recommendation_date,
        'segment'::VARCHAR(20),
        er.segment_id,
        er.category,
        er.priority,
        er.urgency,
        er.title,
        er.description,
        er.actions,
        er.difficulty,
        er.cost,
        er.duration,
        er.resources,
        er.improvement,
        er.benefit,
        er.mitigation,
        er.cb_ratio,
        er.payback,
        er.npv
    FROM efficiency_recommendations er;
END;
$$ LANGUAGE plpgsql;

-- 创建设施优化建议生成函数
CREATE OR REPLACE FUNCTION user_generate_facility_recommendations(
    p_facility_id VARCHAR(50),
    p_recommendation_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 删除现有建议
    DELETE FROM highway.optimization_recommendations 
    WHERE target_id = p_facility_id AND target_type = 'facility' AND recommendation_date = p_recommendation_date;
    
    -- 插入设施优化建议
    INSERT INTO highway.optimization_recommendations (
        recommendation_date,
        target_type,
        target_id,
        recommendation_category,
        priority_level,
        urgency_level,
        recommendation_title,
        recommendation_description,
        specific_actions,
        implementation_difficulty,
        estimated_cost,
        estimated_duration,
        required_resources,
        expected_improvement,
        expected_benefit,
        risk_mitigation,
        cost_benefit_ratio,
        payback_period,
        net_present_value
    )
    WITH facility_analysis AS (
        SELECT 
            fa.facility_id,
            fa.facility_type,
            fa.utilization_rate,
            fa.service_quality_score,
            fa.efficiency_score,
            fa.revenue,
            fa.operating_cost,
            fa.profit_margin,
            f.facility_name,
            f.capacity
        FROM highway.facility_analysis fa
        JOIN highway.facilities f ON fa.facility_id = f.facility_id
        WHERE fa.facility_id = p_facility_id
        AND fa.analysis_date = p_recommendation_date
    ),
    capacity_recommendations AS (
        SELECT 
            fa.facility_id,
            'capacity' as category,
            CASE 
                WHEN fa.utilization_rate > 0.9 THEN 'critical'
                WHEN fa.utilization_rate > 0.8 THEN 'high'
                WHEN fa.utilization_rate > 0.7 THEN 'medium'
                ELSE 'low'
            END as priority,
            CASE 
                WHEN fa.utilization_rate > 0.9 THEN 'urgent'
                WHEN fa.utilization_rate > 0.8 THEN 'high'
                WHEN fa.utilization_rate > 0.7 THEN 'medium'
                ELSE 'low'
            END as urgency,
            '扩建设施容量' as title,
            '设施利用率过高，需要扩大容量或优化服务流程' as description,
            CASE 
                WHEN fa.facility_type = 'toll_station' THEN ARRAY['增加收费车道', '优化收费流程', '增加ETC车道']
                WHEN fa.facility_type = 'service_area' THEN ARRAY['扩大停车区域', '增加服务设施', '优化布局']
                ELSE ARRAY['扩大设施规模', '优化空间利用']
            END as actions,
            CASE 
                WHEN fa.utilization_rate > 0.9 THEN 'high'
                WHEN fa.utilization_rate > 0.8 THEN 'medium'
                ELSE 'low'
            END as difficulty,
            CASE 
                WHEN fa.utilization_rate > 0.9 THEN 5000000
                WHEN fa.utilization_rate > 0.8 THEN 3000000
                ELSE 1000000
            END as cost,
            CASE 
                WHEN fa.utilization_rate > 0.9 THEN 180
                WHEN fa.utilization_rate > 0.8 THEN 120
                ELSE 60
            END as duration,
            ARRAY['施工队伍', '工程机械', '设计团队'] as resources,
            (fa.utilization_rate - 0.7) * 100 as improvement,
            '提升服务能力，减少排队等待，改善用户体验' as benefit,
            ARRAY['分阶段施工', '临时服务安排', '用户通知'] as mitigation,
            CASE 
                WHEN fa.utilization_rate > 0.9 THEN 2.5
                WHEN fa.utilization_rate > 0.8 THEN 2.0
                ELSE 1.5
            END as cb_ratio,
            CASE 
                WHEN fa.utilization_rate > 0.9 THEN 3.0
                WHEN fa.utilization_rate > 0.8 THEN 2.5
                ELSE 2.0
            END as payback,
            CASE 
                WHEN fa.utilization_rate > 0.9 THEN 7500000
                WHEN fa.utilization_rate > 0.8 THEN 4500000
                ELSE 1500000
            END as npv
        FROM facility_analysis fa
        WHERE fa.utilization_rate > 0.7
    ),
    service_quality_recommendations AS (
        SELECT 
            fa.facility_id,
            'efficiency' as category,
            CASE 
                WHEN fa.service_quality_score < 60 THEN 'high'
                WHEN fa.service_quality_score < 80 THEN 'medium'
                ELSE 'low'
            END as priority,
            CASE 
                WHEN fa.service_quality_score < 60 THEN 'high'
                WHEN fa.service_quality_score < 80 THEN 'medium'
                ELSE 'low'
            END as urgency,
            '提升服务质量' as title,
            '设施服务质量评分较低，需要改善服务流程和设施条件' as description,
            CASE 
                WHEN fa.facility_type = 'toll_station' THEN ARRAY['培训收费员', '优化收费系统', '改善服务态度', '增加便民设施']
                WHEN fa.facility_type = 'service_area' THEN ARRAY['改善卫生条件', '提升餐饮质量', '增加服务项目', '改善环境']
                ELSE ARRAY['改善服务流程', '提升设施条件', '加强人员培训']
            END as actions,
            'low' as difficulty,
            CASE 
                WHEN fa.service_quality_score < 60 THEN 500000
                WHEN fa.service_quality_score < 80 THEN 200000
                ELSE 50000
            END as cost,
            CASE 
                WHEN fa.service_quality_score < 60 THEN 90
                WHEN fa.service_quality_score < 80 THEN 60
                ELSE 30
            END as duration,
            ARRAY['培训团队', '服务设备', '管理团队'] as resources,
            (80 - fa.service_quality_score) as improvement,
            '提升用户满意度，增加客流量，提升收入' as benefit,
            ARRAY['分阶段实施', '员工培训', '用户反馈'] as mitigation,
            CASE 
                WHEN fa.service_quality_score < 60 THEN 3.0
                WHEN fa.service_quality_score < 80 THEN 2.5
                ELSE 2.0
            END as cb_ratio,
            CASE 
                WHEN fa.service_quality_score < 60 THEN 1.5
                WHEN fa.service_quality_score < 80 THEN 1.2
                ELSE 1.0
            END as payback,
            CASE 
                WHEN fa.service_quality_score < 60 THEN 750000
                WHEN fa.service_quality_score < 80 THEN 300000
                ELSE 75000
            END as npv
        FROM facility_analysis fa
        WHERE fa.service_quality_score < 80
    ),
    economic_recommendations AS (
        SELECT 
            fa.facility_id,
            'economic' as category,
            CASE 
                WHEN fa.profit_margin < 0.1 THEN 'high'
                WHEN fa.profit_margin < 0.2 THEN 'medium'
                ELSE 'low'
            END as priority,
            CASE 
                WHEN fa.profit_margin < 0.1 THEN 'high'
                WHEN fa.profit_margin < 0.2 THEN 'medium'
                ELSE 'low'
            END as urgency,
            '优化经济效益' as title,
            '设施经济效益较低，需要优化成本结构和收入模式' as description,
            CASE 
                WHEN fa.facility_type = 'toll_station' THEN ARRAY['优化收费策略', '降低运营成本', '提高通行效率', '增加增值服务']
                WHEN fa.facility_type = 'service_area' THEN ARRAY['优化商品结构', '降低采购成本', '提高客单价', '增加服务项目']
                ELSE ARRAY['优化运营模式', '降低成本', '提高效率']
            END as actions,
            'medium' as difficulty,
            CASE 
                WHEN fa.profit_margin < 0.1 THEN 1000000
                WHEN fa.profit_margin < 0.2 THEN 500000
                ELSE 200000
            END as cost,
            CASE 
                WHEN fa.profit_margin < 0.1 THEN 120
                WHEN fa.profit_margin < 0.2 THEN 90
                ELSE 60
            END as duration,
            ARRAY['管理团队', '财务团队', '运营团队'] as resources,
            (0.3 - fa.profit_margin) * 100 as improvement,
            '提升盈利能力，增加投资回报，改善财务状况' as benefit,
            ARRAY['分阶段实施', '风险控制', '效果监控'] as mitigation,
            CASE 
                WHEN fa.profit_margin < 0.1 THEN 2.8
                WHEN fa.profit_margin < 0.2 THEN 2.2
                ELSE 1.8
            END as cb_ratio,
            CASE 
                WHEN fa.profit_margin < 0.1 THEN 2.0
                WHEN fa.profit_margin < 0.2 THEN 1.5
                ELSE 1.2
            END as payback,
            CASE 
                WHEN fa.profit_margin < 0.1 THEN 1500000
                WHEN fa.profit_margin < 0.2 THEN 750000
                ELSE 300000
            END as npv
        FROM facility_analysis fa
        WHERE fa.profit_margin < 0.3
    )
    SELECT 
        p_recommendation_date,
        'facility'::VARCHAR(20),
        cr.facility_id,
        cr.category,
        cr.priority,
        cr.urgency,
        cr.title,
        cr.description,
        cr.actions,
        cr.difficulty,
        cr.cost,
        cr.duration,
        cr.resources,
        cr.improvement,
        cr.benefit,
        cr.mitigation,
        cr.cb_ratio,
        cr.payback,
        cr.npv
    FROM capacity_recommendations cr
    UNION ALL
    SELECT 
        p_recommendation_date,
        'facility'::VARCHAR(20),
        sqr.facility_id,
        sqr.category,
        sqr.priority,
        sqr.urgency,
        sqr.title,
        sqr.description,
        sqr.actions,
        sqr.difficulty,
        sqr.cost,
        sqr.duration,
        sqr.resources,
        sqr.improvement,
        sqr.benefit,
        sqr.mitigation,
        sqr.cb_ratio,
        sqr.payback,
        sqr.npv
    FROM service_quality_recommendations sqr
    UNION ALL
    SELECT 
        p_recommendation_date,
        'facility'::VARCHAR(20),
        er.facility_id,
        er.category,
        er.priority,
        er.urgency,
        er.title,
        er.description,
        er.actions,
        er.difficulty,
        er.cost,
        er.duration,
        er.resources,
        er.improvement,
        er.benefit,
        er.mitigation,
        er.cb_ratio,
        er.payback,
        er.npv
    FROM economic_recommendations er;
END;
$$ LANGUAGE plpgsql;

-- 创建路网优化建议生成函数
CREATE OR REPLACE FUNCTION user_generate_network_recommendations(
    p_route_code VARCHAR(20),
    p_recommendation_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 删除现有建议
    DELETE FROM highway.optimization_recommendations 
    WHERE target_id = p_route_code AND target_type = 'network' AND recommendation_date = p_recommendation_date;
    
    -- 插入路网优化建议
    INSERT INTO highway.optimization_recommendations (
        recommendation_date,
        target_type,
        target_id,
        recommendation_category,
        priority_level,
        urgency_level,
        recommendation_title,
        recommendation_description,
        specific_actions,
        implementation_difficulty,
        estimated_cost,
        estimated_duration,
        required_resources,
        expected_improvement,
        expected_benefit,
        risk_mitigation,
        cost_benefit_ratio,
        payback_period,
        net_present_value
    )
    WITH network_analysis AS (
        SELECT 
            na.route_code,
            na.connectivity_index,
            na.capacity_utilization,
            na.reliability_index,
            na.total_length,
            na.total_revenue,
            na.total_cost,
            na.net_profit
        FROM highway.network_analysis na
        WHERE na.route_code = p_route_code
        AND na.analysis_date = p_recommendation_date
    ),
    connectivity_recommendations AS (
        SELECT 
            na.route_code,
            'efficiency' as category,
            CASE 
                WHEN na.connectivity_index < 0.5 THEN 'high'
                WHEN na.connectivity_index < 0.7 THEN 'medium'
                ELSE 'low'
            END as priority,
            CASE 
                WHEN na.connectivity_index < 0.5 THEN 'high'
                WHEN na.connectivity_index < 0.7 THEN 'medium'
                ELSE 'low'
            END as urgency,
            '改善路网连通性' as title,
            '路网连通性指数较低，需要增加互通立交或优化连接' as description,
            CASE 
                WHEN na.connectivity_index < 0.5 THEN ARRAY['新建互通立交', '优化现有互通', '改善连接道路', '增加服务互通']
                WHEN na.connectivity_index < 0.7 THEN ARRAY['优化现有互通', '改善连接道路', '增加服务互通']
                ELSE ARRAY['微调连接', '优化标志']
            END as actions,
            CASE 
                WHEN na.connectivity_index < 0.5 THEN 'high'
                WHEN na.connectivity_index < 0.7 THEN 'medium'
                ELSE 'low'
            END as difficulty,
            CASE 
                WHEN na.connectivity_index < 0.5 THEN na.total_length * 2000000
                WHEN na.connectivity_index < 0.7 THEN na.total_length * 1000000
                ELSE na.total_length * 300000
            END as cost,
            CASE 
                WHEN na.connectivity_index < 0.5 THEN 365
                WHEN na.connectivity_index < 0.7 THEN 180
                ELSE 90
            END as duration,
            ARRAY['设计团队', '施工队伍', '工程机械', '交通管制'] as resources,
            (0.8 - na.connectivity_index) * 100 as improvement,
            '提升路网连通性，改善可达性，增加交通便利性' as benefit,
            ARRAY['分阶段实施', '交通管制', '环境影响评估'] as mitigation,
            CASE 
                WHEN na.connectivity_index < 0.5 THEN 2.5
                WHEN na.connectivity_index < 0.7 THEN 2.0
                ELSE 1.5
            END as cb_ratio,
            CASE 
                WHEN na.connectivity_index < 0.5 THEN 4.0
                WHEN na.connectivity_index < 0.7 THEN 3.0
                ELSE 2.0
            END as payback,
            CASE 
                WHEN na.connectivity_index < 0.5 THEN na.total_length * 3000000
                WHEN na.connectivity_index < 0.7 THEN na.total_length * 1500000
                ELSE na.total_length * 450000
            END as npv
        FROM network_analysis na
        WHERE na.connectivity_index < 0.8
    ),
    capacity_recommendations AS (
        SELECT 
            na.route_code,
            'capacity' as category,
            CASE 
                WHEN na.capacity_utilization > 0.9 THEN 'critical'
                WHEN na.capacity_utilization > 0.8 THEN 'high'
                WHEN na.capacity_utilization > 0.7 THEN 'medium'
                ELSE 'low'
            END as priority,
            CASE 
                WHEN na.capacity_utilization > 0.9 THEN 'urgent'
                WHEN na.capacity_utilization > 0.8 THEN 'high'
                WHEN na.capacity_utilization > 0.7 THEN 'medium'
                ELSE 'low'
            END as urgency,
            '提升路网通行能力' as title,
            '路网容量利用率过高，需要提升整体通行能力' as description,
            CASE 
                WHEN na.capacity_utilization > 0.9 THEN ARRAY['扩建主线', '增加车道', '新建平行道路', '实施智能交通']
                WHEN na.capacity_utilization > 0.8 THEN ARRAY['增加车道', '优化几何设计', '实施智能交通']
                WHEN na.capacity_utilization > 0.7 THEN ARRAY['优化交通流', '改善几何设计', '微调车道配置']
                ELSE ARRAY['优化交通管理', '改善信号控制']
            END as actions,
            CASE 
                WHEN na.capacity_utilization > 0.9 THEN 'high'
                WHEN na.capacity_utilization > 0.8 THEN 'medium'
                ELSE 'low'
            END as difficulty,
            CASE 
                WHEN na.capacity_utilization > 0.9 THEN na.total_length * 3000000
                WHEN na.capacity_utilization > 0.8 THEN na.total_length * 2000000
                WHEN na.capacity_utilization > 0.7 THEN na.total_length * 1000000
                ELSE na.total_length * 500000
            END as cost,
            CASE 
                WHEN na.capacity_utilization > 0.9 THEN 540
                WHEN na.capacity_utilization > 0.8 THEN 365
                WHEN na.capacity_utilization > 0.7 THEN 180
                ELSE 90
            END as duration,
            ARRAY['设计团队', '施工队伍', '工程机械', '智能交通设备'] as resources,
            (na.capacity_utilization - 0.7) * 100 as improvement,
            '提升路网通行能力，减少拥堵，改善服务水平' as benefit,
            ARRAY['分阶段实施', '交通管制', '环境影响评估', '用户通知'] as mitigation,
            CASE 
                WHEN na.capacity_utilization > 0.9 THEN 2.8
                WHEN na.capacity_utilization > 0.8 THEN 2.3
                WHEN na.capacity_utilization > 0.7 THEN 1.8
                ELSE 1.5
            END as cb_ratio,
            CASE 
                WHEN na.capacity_utilization > 0.9 THEN 3.5
                WHEN na.capacity_utilization > 0.8 THEN 3.0
                WHEN na.capacity_utilization > 0.7 THEN 2.5
                ELSE 2.0
            END as payback,
            CASE 
                WHEN na.capacity_utilization > 0.9 THEN na.total_length * 4500000
                WHEN na.capacity_utilization > 0.8 THEN na.total_length * 3000000
                WHEN na.capacity_utilization > 0.7 THEN na.total_length * 1500000
                ELSE na.total_length * 750000
            END as npv
        FROM network_analysis na
        WHERE na.capacity_utilization > 0.7
    ),
    reliability_recommendations AS (
        SELECT 
            na.route_code,
            'safety' as category,
            CASE 
                WHEN na.reliability_index < 0.6 THEN 'high'
                WHEN na.reliability_index < 0.8 THEN 'medium'
                ELSE 'low'
            END as priority,
            CASE 
                WHEN na.reliability_index < 0.6 THEN 'high'
                WHEN na.reliability_index < 0.8 THEN 'medium'
                ELSE 'low'
            END as urgency,
            '提升路网可靠性' as title,
            '路网可靠性指数较低，需要改善维护和应急响应' as description,
            CASE 
                WHEN na.reliability_index < 0.6 THEN ARRAY['加强维护管理', '改善应急响应', '增加监控设备', '优化交通管理']
                WHEN na.reliability_index < 0.8 THEN ARRAY['改善维护管理', '优化应急响应', '增加监控设备']
                ELSE ARRAY['微调维护计划', '优化监控']
            END as actions,
            CASE 
                WHEN na.reliability_index < 0.6 THEN 'medium'
                WHEN na.reliability_index < 0.8 THEN 'low'
                ELSE 'low'
            END as difficulty,
            CASE 
                WHEN na.reliability_index < 0.6 THEN na.total_length * 800000
                WHEN na.reliability_index < 0.8 THEN na.total_length * 400000
                ELSE na.total_length * 200000
            END as cost,
            CASE 
                WHEN na.reliability_index < 0.6 THEN 180
                WHEN na.reliability_index < 0.8 THEN 120
                ELSE 60
            END as duration,
            ARRAY['维护团队', '监控设备', '应急设备', '管理团队'] as resources,
            (0.9 - na.reliability_index) * 100 as improvement,
            '提升路网可靠性，减少中断，改善服务质量' as benefit,
            ARRAY['分阶段实施', '人员培训', '设备调试'] as mitigation,
            CASE 
                WHEN na.reliability_index < 0.6 THEN 2.5
                WHEN na.reliability_index < 0.8 THEN 2.0
                ELSE 1.5
            END as cb_ratio,
            CASE 
                WHEN na.reliability_index < 0.6 THEN 2.5
                WHEN na.reliability_index < 0.8 THEN 2.0
                ELSE 1.5
            END as payback,
            CASE 
                WHEN na.reliability_index < 0.6 THEN na.total_length * 1200000
                WHEN na.reliability_index < 0.8 THEN na.total_length * 600000
                ELSE na.total_length * 300000
            END as npv
        FROM network_analysis na
        WHERE na.reliability_index < 0.9
    )
    SELECT 
        p_recommendation_date,
        'network'::VARCHAR(20),
        cr.route_code,
        cr.category,
        cr.priority,
        cr.urgency,
        cr.title,
        cr.description,
        cr.actions,
        cr.difficulty,
        cr.cost,
        cr.duration,
        cr.resources,
        cr.improvement,
        cr.benefit,
        cr.mitigation,
        cr.cb_ratio,
        cr.payback,
        cr.npv
    FROM connectivity_recommendations cr
    UNION ALL
    SELECT 
        p_recommendation_date,
        'network'::VARCHAR(20),
        capr.route_code,
        capr.category,
        capr.priority,
        capr.urgency,
        capr.title,
        capr.description,
        capr.actions,
        capr.difficulty,
        capr.cost,
        capr.duration,
        capr.resources,
        capr.improvement,
        capr.benefit,
        capr.mitigation,
        capr.cb_ratio,
        capr.payback,
        capr.npv
    FROM capacity_recommendations capr
    UNION ALL
    SELECT 
        p_recommendation_date,
        'network'::VARCHAR(20),
        rr.route_code,
        rr.category,
        rr.priority,
        rr.urgency,
        rr.title,
        rr.description,
        rr.actions,
        rr.difficulty,
        rr.cost,
        rr.duration,
        rr.resources,
        rr.improvement,
        rr.benefit,
        rr.mitigation,
        rr.cb_ratio,
        rr.payback,
        rr.npv
    FROM reliability_recommendations rr;
END;
$$ LANGUAGE plpgsql;

-- 创建优化建议汇总函数
CREATE OR REPLACE FUNCTION user_generate_optimization_summary(
    p_recommendation_date DATE
) RETURNS TABLE(
    total_recommendations INTEGER,
    critical_priority_count INTEGER,
    high_priority_count INTEGER,
    medium_priority_count INTEGER,
    low_priority_count INTEGER,
    total_estimated_cost NUMERIC,
    avg_cost_benefit_ratio NUMERIC,
    high_value_recommendations INTEGER
) AS $$
BEGIN
    RETURN QUERY
    WITH recommendation_stats AS (
        SELECT 
            COUNT(*) as total_recommendations,
            COUNT(*) FILTER (WHERE priority_level = 'critical') as critical_count,
            COUNT(*) FILTER (WHERE priority_level = 'high') as high_count,
            COUNT(*) FILTER (WHERE priority_level = 'medium') as medium_count,
            COUNT(*) FILTER (WHERE priority_level = 'low') as low_count,
            SUM(estimated_cost) as total_cost,
            AVG(cost_benefit_ratio) as avg_cb_ratio,
            COUNT(*) FILTER (WHERE cost_benefit_ratio >= 2.0) as high_value_count
        FROM highway.optimization_recommendations
        WHERE recommendation_date = p_recommendation_date
    )
    SELECT 
        rs.total_recommendations::INTEGER,
        rs.critical_count::INTEGER,
        rs.high_count::INTEGER,
        rs.medium_count::INTEGER,
        rs.low_count::INTEGER,
        rs.total_cost,
        rs.avg_cb_ratio,
        rs.high_value_count::INTEGER
    FROM recommendation_stats rs;
END;
$$ LANGUAGE plpgsql;

-- 创建优化建议排名函数
CREATE OR REPLACE FUNCTION user_rank_recommendations_by_value(
    p_recommendation_date DATE,
    p_limit INTEGER DEFAULT 10
) RETURNS TABLE(
    rank INTEGER,
    recommendation_id INTEGER,
    target_type VARCHAR(20),
    target_id VARCHAR(50),
    recommendation_title VARCHAR(200),
    priority_level VARCHAR(10),
    estimated_cost NUMERIC,
    cost_benefit_ratio NUMERIC,
    expected_improvement NUMERIC,
    total_value_score NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ROW_NUMBER() OVER (ORDER BY (or.cost_benefit_ratio * or.expected_improvement / 100) DESC)::INTEGER as rank,
        or.recommendation_id,
        or.target_type,
        or.target_id,
        or.recommendation_title,
        or.priority_level,
        or.estimated_cost,
        or.cost_benefit_ratio,
        or.expected_improvement,
        (or.cost_benefit_ratio * or.expected_improvement / 100) as total_value_score
    FROM highway.optimization_recommendations or
    WHERE or.recommendation_date = p_recommendation_date
    ORDER BY total_value_score DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_optimization_recommendations_target ON highway.optimization_recommendations(target_id, target_type, recommendation_date);
CREATE INDEX IF NOT EXISTS idx_optimization_recommendations_date ON highway.optimization_recommendations(recommendation_date);
CREATE INDEX IF NOT EXISTS idx_optimization_recommendations_priority ON highway.optimization_recommendations(priority_level);

-- 执行示例优化建议生成
DO $$
DECLARE
    target_record RECORD;
    recommendation_date DATE := CURRENT_DATE;
BEGIN
    -- 为所有路段生成优化建议
    FOR target_record IN 
        SELECT segment_id as target_id, 'segment' as target_type FROM highway.segments
        UNION ALL
        SELECT facility_id as target_id, 'facility' as target_type FROM highway.facilities
        UNION ALL
        SELECT route_code as target_id, 'network' as target_type FROM highway.segments
    LOOP
        IF target_record.target_type = 'segment' THEN
            PERFORM user_generate_segment_recommendations(target_record.target_id, recommendation_date);
        ELSIF target_record.target_type = 'facility' THEN
            PERFORM user_generate_facility_recommendations(target_record.target_id, recommendation_date);
        ELSIF target_record.target_type = 'network' THEN
            PERFORM user_generate_network_recommendations(target_record.target_id, recommendation_date);
        END IF;
    END LOOP;
    
    -- 输出分析结果
    RAISE NOTICE '优化建议生成完成，建议日期: %', recommendation_date;
END;
$$;

-- 显示建议生成结果
SELECT 
    '优化建议生成完成' as status,
    COUNT(*) as total_recommendations
FROM highway.optimization_recommendations;

-- 显示优化建议汇总
SELECT * FROM user_generate_optimization_summary(CURRENT_DATE);

-- 显示高价值建议排名
SELECT * FROM user_rank_recommendations_by_value(CURRENT_DATE, 10);

-- 显示按优先级分布的建议
SELECT 
    priority_level,
    COUNT(*) as recommendation_count,
    SUM(estimated_cost) as total_cost,
    AVG(cost_benefit_ratio) as avg_cb_ratio
FROM highway.optimization_recommendations
WHERE recommendation_date = CURRENT_DATE
GROUP BY priority_level
ORDER BY 
    CASE priority_level 
        WHEN 'critical' THEN 1 
        WHEN 'high' THEN 2 
        WHEN 'medium' THEN 3 
        WHEN 'low' THEN 4 
    END;
