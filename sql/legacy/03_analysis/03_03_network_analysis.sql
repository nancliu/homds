-- 第五阶段：高速公路专项分析 - 路网层分析
-- 开发路网连通性、效率分析、瓶颈识别等功能

-- 创建路网分析结果表
CREATE TABLE IF NOT EXISTS highway.network_analysis (
    analysis_id SERIAL PRIMARY KEY,
    route_code VARCHAR(20) NOT NULL,
    analysis_date DATE NOT NULL,
    analysis_period VARCHAR(20) NOT NULL, -- daily, weekly, monthly
    -- 基础指标
    total_length NUMERIC(10,3), -- 总长度(公里)
    segment_count INTEGER, -- 路段数量
    facility_count INTEGER, -- 设施数量
    -- 连通性指标
    connectivity_index NUMERIC(5,4), -- 连通性指数
    node_degree_avg NUMERIC(5,2), -- 平均节点度
    path_efficiency NUMERIC(5,4), -- 路径效率
    detour_factor NUMERIC(5,4), -- 绕行系数
    -- 效率指标
    network_speed NUMERIC(5,2), -- 路网平均速度
    network_capacity NUMERIC(12,0), -- 路网总容量
    capacity_utilization NUMERIC(5,4), -- 容量利用率
    delay_per_km NUMERIC(5,2), -- 每公里延误(秒)
    -- 可靠性指标
    reliability_index NUMERIC(5,4), -- 可靠性指数
    incident_frequency NUMERIC(8,4), -- 事件频率
    recovery_time NUMERIC(5,2), -- 恢复时间(小时)
    -- 经济指标
    total_revenue NUMERIC(15,2), -- 总收入
    total_cost NUMERIC(15,2), -- 总成本
    net_profit NUMERIC(15,2), -- 净利润
    roi NUMERIC(5,4), -- 投资回报率
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 创建路网连通性分析函数
CREATE OR REPLACE FUNCTION user_analyze_network_connectivity(
    p_route_code VARCHAR(20),
    p_analysis_date DATE
) RETURNS TABLE(
    connectivity_index NUMERIC,
    node_degree_avg NUMERIC,
    path_efficiency NUMERIC,
    detour_factor NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH network_nodes AS (
        -- 获取路网节点（互通立交、收费站等）
        SELECT 
            facility_id as node_id,
            facility_name as node_name,
            stake_number,
            geometry
        FROM highway.facilities
        WHERE route_code = p_route_code
        AND facility_type IN ('interchange', 'toll_station')
        ORDER BY stake_number
    ),
    node_connections AS (
        -- 计算节点连接关系
        SELECT 
            n1.node_id as from_node,
            n2.node_id as to_node,
            ABS(n2.stake_number - n1.stake_number) as distance,
            ST_Distance(n1.geometry, n2.geometry) as geometric_distance
        FROM network_nodes n1
        CROSS JOIN network_nodes n2
        WHERE n1.node_id != n2.node_id
        AND ABS(n2.stake_number - n1.stake_number) <= 50 -- 50公里内的连接
    ),
    connectivity_metrics AS (
        SELECT 
            COUNT(DISTINCT from_node) as total_nodes,
            COUNT(*) as total_connections,
            AVG(distance) as avg_distance,
            AVG(geometric_distance) as avg_geometric_distance
        FROM node_connections
    ),
    path_analysis AS (
        SELECT 
            -- 连通性指数 = 实际连接数 / 最大可能连接数
            CASE 
                WHEN cm.total_nodes > 1 THEN 
                    cm.total_connections::NUMERIC / (cm.total_nodes * (cm.total_nodes - 1) / 2)
                ELSE 0
            END as connectivity_index,
            -- 平均节点度 = 总连接数 / 节点数
            CASE 
                WHEN cm.total_nodes > 0 THEN cm.total_connections::NUMERIC / cm.total_nodes
                ELSE 0
            END as node_degree_avg,
            -- 路径效率 = 直线距离 / 实际距离
            CASE 
                WHEN cm.avg_distance > 0 THEN cm.avg_geometric_distance / (cm.avg_distance * 1000)
                ELSE 0
            END as path_efficiency,
            -- 绕行系数 = 实际距离 / 直线距离
            CASE 
                WHEN cm.avg_geometric_distance > 0 THEN (cm.avg_distance * 1000) / cm.avg_geometric_distance
                ELSE 1
            END as detour_factor
        FROM connectivity_metrics cm
    )
    SELECT 
        pa.connectivity_index,
        pa.node_degree_avg,
        pa.path_efficiency,
        pa.detour_factor
    FROM path_analysis pa;
END;
$$ LANGUAGE plpgsql;

-- 创建路网效率分析函数
CREATE OR REPLACE FUNCTION user_analyze_network_efficiency(
    p_route_code VARCHAR(20),
    p_analysis_date DATE
) RETURNS TABLE(
    network_speed NUMERIC,
    network_capacity NUMERIC,
    capacity_utilization NUMERIC,
    delay_per_km NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH segment_performance AS (
        SELECT 
            s.segment_id,
            s.segment_length,
            s.capacity,
            s.design_speed,
            COALESCE(sa.avg_speed, s.design_speed) as actual_speed,
            COALESCE(sa.total_volume, 0) as volume,
            COALESCE(sa.delay_per_vehicle, 0) as delay_per_vehicle
        FROM highway.segments s
        LEFT JOIN highway.segment_analysis sa ON s.segment_id = sa.segment_id
        WHERE s.route_code = p_route_code
        AND (sa.analysis_date = p_analysis_date OR sa.analysis_date IS NULL)
    ),
    network_metrics AS (
        SELECT 
            SUM(sp.segment_length) as total_length,
            SUM(sp.capacity * sp.segment_length) as total_capacity,
            SUM(sp.volume * sp.segment_length) as total_volume,
            AVG(sp.actual_speed) as avg_speed,
            AVG(sp.delay_per_vehicle) as avg_delay
        FROM segment_performance sp
    )
    SELECT 
        nm.avg_speed,
        nm.total_capacity,
        CASE 
            WHEN nm.total_capacity > 0 THEN nm.total_volume / nm.total_capacity
            ELSE 0
        END as capacity_utilization,
        CASE 
            WHEN nm.total_length > 0 THEN nm.avg_delay / nm.total_length
            ELSE 0
        END as delay_per_km
    FROM network_metrics nm;
END;
$$ LANGUAGE plpgsql;

-- 创建路网可靠性分析函数
CREATE OR REPLACE FUNCTION user_analyze_network_reliability(
    p_route_code VARCHAR(20),
    p_analysis_date DATE
) RETURNS TABLE(
    reliability_index NUMERIC,
    incident_frequency NUMERIC,
    recovery_time NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH incident_analysis AS (
        SELECT 
            COUNT(*) as incident_count,
            AVG(EXTRACT(EPOCH FROM (end_time - start_time)) / 3600) as avg_duration,
            SUM(EXTRACT(EPOCH FROM (end_time - start_time)) / 3600) as total_duration
        FROM highway.incidents
        WHERE route_code = p_route_code
        AND DATE(start_time) = p_analysis_date
    ),
    network_length AS (
        SELECT SUM(segment_length) as total_length
        FROM highway.segments
        WHERE route_code = p_route_code
    ),
    reliability_metrics AS (
        SELECT 
            ia.incident_count,
            ia.avg_duration,
            ia.total_duration,
            nl.total_length,
            -- 事件频率 = 事件数 / 路网长度
            CASE 
                WHEN nl.total_length > 0 THEN ia.incident_count / nl.total_length
                ELSE 0
            END as incident_frequency,
            -- 恢复时间 = 平均事件持续时间
            COALESCE(ia.avg_duration, 0) as recovery_time
        FROM incident_analysis ia
        CROSS JOIN network_length nl
    ),
    reliability_calculation AS (
        SELECT 
            rm.incident_frequency,
            rm.recovery_time,
            -- 可靠性指数 = 1 - (事件频率 * 恢复时间权重)
            CASE 
                WHEN rm.incident_frequency = 0 THEN 1.0
                ELSE GREATEST(0, 1 - (rm.incident_frequency * 0.1 + rm.recovery_time * 0.01))
            END as reliability_index
        FROM reliability_metrics rm
    )
    SELECT 
        rc.reliability_index,
        rc.incident_frequency,
        rc.recovery_time
    FROM reliability_calculation rc;
END;
$$ LANGUAGE plpgsql;

-- 创建路网经济分析函数
CREATE OR REPLACE FUNCTION user_analyze_network_economics(
    p_route_code VARCHAR(20),
    p_analysis_date DATE
) RETURNS TABLE(
    total_revenue NUMERIC,
    total_cost NUMERIC,
    net_profit NUMERIC,
    roi NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH facility_revenue AS (
        SELECT 
            SUM(COALESCE(fa.revenue, 0)) as total_revenue,
            SUM(COALESCE(fa.operating_cost, 0)) as total_cost
        FROM highway.facility_analysis fa
        WHERE fa.route_code = p_route_code
        AND fa.analysis_date = p_analysis_date
    ),
    economic_metrics AS (
        SELECT 
            fr.total_revenue,
            fr.total_cost,
            fr.total_revenue - fr.total_cost as net_profit,
            CASE 
                WHEN fr.total_cost > 0 THEN (fr.total_revenue - fr.total_cost) / fr.total_cost
                ELSE 0
            END as roi
        FROM facility_revenue fr
    )
    SELECT 
        em.total_revenue,
        em.total_cost,
        em.net_profit,
        em.roi
    FROM economic_metrics em;
END;
$$ LANGUAGE plpgsql;

-- 创建路网分析主函数
CREATE OR REPLACE FUNCTION user_analyze_network_performance(
    p_route_code VARCHAR(20),
    p_analysis_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 删除现有分析结果
    DELETE FROM highway.network_analysis 
    WHERE route_code = p_route_code AND analysis_date = p_analysis_date;
    
    -- 插入路网分析结果
    INSERT INTO highway.network_analysis (
        route_code,
        analysis_date,
        analysis_period,
        total_length,
        segment_count,
        facility_count,
        connectivity_index,
        node_degree_avg,
        path_efficiency,
        detour_factor,
        network_speed,
        network_capacity,
        capacity_utilization,
        delay_per_km,
        reliability_index,
        incident_frequency,
        recovery_time,
        total_revenue,
        total_cost,
        net_profit,
        roi
    )
    WITH network_basics AS (
        SELECT 
            p_route_code as route_code,
            SUM(s.segment_length) as total_length,
            COUNT(s.segment_id) as segment_count,
            COUNT(f.facility_id) as facility_count
        FROM highway.segments s
        LEFT JOIN highway.facilities f ON s.route_code = f.route_code
        WHERE s.route_code = p_route_code
        GROUP BY p_route_code
    ),
    connectivity_data AS (
        SELECT * FROM user_analyze_network_connectivity(p_route_code, p_analysis_date)
    ),
    efficiency_data AS (
        SELECT * FROM user_analyze_network_efficiency(p_route_code, p_analysis_date)
    ),
    reliability_data AS (
        SELECT * FROM user_analyze_network_reliability(p_route_code, p_analysis_date)
    ),
    economic_data AS (
        SELECT * FROM user_analyze_network_economics(p_route_code, p_analysis_date)
    )
    SELECT 
        nb.route_code,
        p_analysis_date,
        'daily'::VARCHAR(20),
        nb.total_length,
        nb.segment_count,
        nb.facility_count,
        cd.connectivity_index,
        cd.node_degree_avg,
        cd.path_efficiency,
        cd.detour_factor,
        ed.network_speed,
        ed.network_capacity,
        ed.capacity_utilization,
        ed.delay_per_km,
        rd.reliability_index,
        rd.incident_frequency,
        rd.recovery_time,
        ec.total_revenue,
        ec.total_cost,
        ec.net_profit,
        ec.roi
    FROM network_basics nb
    CROSS JOIN connectivity_data cd
    CROSS JOIN efficiency_data ed
    CROSS JOIN reliability_data rd
    CROSS JOIN economic_data ec;
END;
$$ LANGUAGE plpgsql;

-- 创建路网分析汇总函数
CREATE OR REPLACE FUNCTION user_generate_network_summary(
    p_analysis_date DATE
) RETURNS TABLE(
    total_routes INTEGER,
    total_length NUMERIC,
    avg_connectivity NUMERIC,
    avg_efficiency NUMERIC,
    avg_reliability NUMERIC,
    high_performance_routes INTEGER,
    routes_needing_attention INTEGER
) AS $$
BEGIN
    RETURN QUERY
    WITH network_stats AS (
        SELECT 
            COUNT(*) as total_routes,
            SUM(total_length) as total_length,
            AVG(connectivity_index) as avg_connectivity,
            AVG(capacity_utilization) as avg_efficiency,
            AVG(reliability_index) as avg_reliability,
            COUNT(*) FILTER (WHERE connectivity_index >= 0.8 AND capacity_utilization >= 0.7 AND reliability_index >= 0.8) as high_performance,
            COUNT(*) FILTER (WHERE connectivity_index < 0.5 OR capacity_utilization < 0.5 OR reliability_index < 0.5) as needs_attention
        FROM highway.network_analysis
        WHERE analysis_date = p_analysis_date
    )
    SELECT 
        ns.total_routes::INTEGER,
        ns.total_length,
        ns.avg_connectivity,
        ns.avg_efficiency,
        ns.avg_reliability,
        ns.high_performance::INTEGER,
        ns.needs_attention::INTEGER
    FROM network_stats ns;
END;
$$ LANGUAGE plpgsql;

-- 创建路网性能排名函数
CREATE OR REPLACE FUNCTION user_rank_networks_by_performance(
    p_analysis_date DATE,
    p_limit INTEGER DEFAULT 10
) RETURNS TABLE(
    rank INTEGER,
    route_code VARCHAR(20),
    total_length NUMERIC,
    connectivity_index NUMERIC,
    capacity_utilization NUMERIC,
    reliability_index NUMERIC,
    total_score NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ROW_NUMBER() OVER (ORDER BY (na.connectivity_index + na.capacity_utilization + na.reliability_index) DESC)::INTEGER as rank,
        na.route_code,
        na.total_length,
        na.connectivity_index,
        na.capacity_utilization,
        na.reliability_index,
        (na.connectivity_index + na.capacity_utilization + na.reliability_index) as total_score
    FROM highway.network_analysis na
    WHERE na.analysis_date = p_analysis_date
    ORDER BY total_score DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- 创建路网瓶颈识别函数
CREATE OR REPLACE FUNCTION user_identify_network_bottlenecks(
    p_route_code VARCHAR(20),
    p_analysis_date DATE
) RETURNS TABLE(
    bottleneck_type VARCHAR(20),
    bottleneck_location VARCHAR(100),
    severity_level VARCHAR(10),
    impact_score NUMERIC,
    recommendation TEXT
) AS $$
BEGIN
    RETURN QUERY
    WITH segment_bottlenecks AS (
        SELECT 
            'capacity' as bottleneck_type,
            s.segment_name as bottleneck_location,
            CASE 
                WHEN sa.vc_ratio > 0.95 THEN 'critical'
                WHEN sa.vc_ratio > 0.85 THEN 'high'
                WHEN sa.vc_ratio > 0.75 THEN 'medium'
                ELSE 'low'
            END as severity_level,
            sa.vc_ratio as impact_score,
            '考虑增加车道或优化交通流' as recommendation
        FROM highway.segment_analysis sa
        JOIN highway.segments s ON sa.segment_id = s.segment_id
        WHERE s.route_code = p_route_code
        AND sa.analysis_date = p_analysis_date
        AND sa.vc_ratio > 0.75
    ),
    facility_bottlenecks AS (
        SELECT 
            'facility' as bottleneck_type,
            f.facility_name as bottleneck_location,
            CASE 
                WHEN fa.utilization_rate > 0.9 THEN 'critical'
                WHEN fa.utilization_rate > 0.8 THEN 'high'
                WHEN fa.utilization_rate > 0.7 THEN 'medium'
                ELSE 'low'
            END as severity_level,
            fa.utilization_rate as impact_score,
            '考虑扩建设施或优化服务流程' as recommendation
        FROM highway.facility_analysis fa
        JOIN highway.facilities f ON fa.facility_id = f.facility_id
        WHERE f.route_code = p_route_code
        AND fa.analysis_date = p_analysis_date
        AND fa.utilization_rate > 0.7
    ),
    connectivity_bottlenecks AS (
        SELECT 
            'connectivity' as bottleneck_type,
            '路网连通性' as bottleneck_location,
            CASE 
                WHEN na.connectivity_index < 0.3 THEN 'critical'
                WHEN na.connectivity_index < 0.5 THEN 'high'
                WHEN na.connectivity_index < 0.7 THEN 'medium'
                ELSE 'low'
            END as severity_level,
            1 - na.connectivity_index as impact_score,
            '考虑增加互通立交或优化连接' as recommendation
        FROM highway.network_analysis na
        WHERE na.route_code = p_route_code
        AND na.analysis_date = p_analysis_date
        AND na.connectivity_index < 0.7
    )
    SELECT * FROM segment_bottlenecks
    UNION ALL
    SELECT * FROM facility_bottlenecks
    UNION ALL
    SELECT * FROM connectivity_bottlenecks
    ORDER BY impact_score DESC;
END;
$$ LANGUAGE plpgsql;

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_network_analysis_route_date ON highway.network_analysis(route_code, analysis_date);
CREATE INDEX IF NOT EXISTS idx_network_analysis_date ON highway.network_analysis(analysis_date);

-- 执行示例分析
DO $$
DECLARE
    route_record RECORD;
    analysis_date DATE := CURRENT_DATE;
BEGIN
    -- 为所有路线执行路网分析
    FOR route_record IN 
        SELECT DISTINCT route_code FROM highway.segments
    LOOP
        PERFORM user_analyze_network_performance(route_record.route_code, analysis_date);
    END LOOP;
    
    -- 输出分析结果
    RAISE NOTICE '路网层分析完成，分析日期: %', analysis_date;
END;
$$;

-- 显示分析结果
SELECT 
    '路网层分析完成' as status,
    COUNT(*) as analyzed_routes
FROM highway.network_analysis;

-- 显示分析汇总
SELECT * FROM user_generate_network_summary(CURRENT_DATE);

-- 显示路网性能排名
SELECT * FROM user_rank_networks_by_performance(CURRENT_DATE, 5);

-- 显示路网瓶颈识别结果
SELECT 
    route_code,
    bottleneck_type,
    bottleneck_location,
    severity_level,
    impact_score,
    recommendation
FROM user_identify_network_bottlenecks('G5', CURRENT_DATE)
LIMIT 5;
