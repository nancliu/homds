-- 第五阶段：高速公路专项分析 - 节点层分析（四类结构节点）
-- 数据来源：dim.multiscale_node_units（参考 docs/多尺度分析单元数据说明.md）

-- 1) 结果表：节点层分析（四类结构节点：diverging/merging/lane_increase/lane_decrease）
CREATE TABLE IF NOT EXISTS highway.node_analysis (
    analysis_id SERIAL PRIMARY KEY,
    node_id VARCHAR(64) NOT NULL,
    junction_id VARCHAR(64),
    route_code VARCHAR(32),
    node_type VARCHAR(32) NOT NULL, -- four structural types
    analysis_date DATE NOT NULL,
    -- 拓扑与规模
    in_edge_count INTEGER,
    out_edge_count INTEGER,
    total_in_lanes NUMERIC(10,2),
    total_out_lanes NUMERIC(10,2),
    -- 性能与健康（来自 analysis_metrics JSONB）
    capacity_utilization NUMERIC(10,4),
    delay_probability NUMERIC(10,4),
    node_health_score NUMERIC(10,4),
    -- 可靠性/效率（从 JSON 或派生）
    reliability_index NUMERIC(10,4),
    efficiency_score NUMERIC(10,4),
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2) 单节点分析函数：从 dim.multiscale_node_units 读取指标
CREATE OR REPLACE FUNCTION user_analyze_node_performance(
    p_node_id VARCHAR(64),
    p_analysis_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 只处理四类结构节点
    WITH src AS (
        SELECT 
            u.unit_id AS node_id,
            u.junction_id,
            u.route_code,
            u.node_type,
            u.in_edge_count,
            u.out_edge_count,
            u.total_in_lanes,
            u.total_out_lanes,
            (u.analysis_metrics->'health_metrics'->>'capacity_utilization')::NUMERIC AS capacity_utilization,
            (u.analysis_metrics->'health_metrics'->>'delay_probability')::NUMERIC AS delay_probability,
            (u.analysis_metrics->'health_metrics'->>'node_health_score')::NUMERIC AS node_health_score,
            -- 可靠性/效率可用已有指标近似，缺失则派生
            (u.analysis_metrics->'speed_metrics'->>'speed_variability')::NUMERIC AS speed_variability
        FROM dim.multiscale_node_units u
        WHERE u.unit_id = p_node_id
          AND u.node_type IN ('diverging','merging','lane_increase','lane_decrease')
    ), calc AS (
        SELECT 
            node_id,
            junction_id,
            route_code,
            node_type,
            in_edge_count,
            out_edge_count,
            total_in_lanes,
            total_out_lanes,
            capacity_utilization,
            delay_probability,
            node_health_score,
            -- 简易可靠性指数：速度波动越小越可靠；缺失时取0.5
            CASE 
                WHEN speed_variability IS NULL THEN 0.5
                WHEN speed_variability <= 0.1 THEN 0.9
                WHEN speed_variability <= 0.2 THEN 0.7
                WHEN speed_variability <= 0.3 THEN 0.6
                ELSE 0.4
            END AS reliability_index,
            -- 简易效率评分：容量利用率在[0.6,0.85]较优，叠加健康度
            CASE 
                WHEN capacity_utilization IS NULL OR node_health_score IS NULL THEN 0.5
                WHEN capacity_utilization BETWEEN 0.6 AND 0.85 THEN LEAST(1.0, 0.8 + node_health_score*0.2)
                WHEN capacity_utilization < 0.6 THEN LEAST(1.0, 0.6 + node_health_score*0.2)
                ELSE GREATEST(0.3, 0.8 - (capacity_utilization-0.85)*0.5)
            END AS efficiency_score
        FROM src
    )
    -- upsert 到结果表
    INSERT INTO highway.node_analysis (
        node_id, junction_id, route_code, node_type, analysis_date,
        in_edge_count, out_edge_count, total_in_lanes, total_out_lanes,
        capacity_utilization, delay_probability, node_health_score,
        reliability_index, efficiency_score
    )
    SELECT 
        node_id, junction_id, route_code, node_type, p_analysis_date,
        in_edge_count, out_edge_count, total_in_lanes, total_out_lanes,
        capacity_utilization, delay_probability, node_health_score,
        reliability_index, efficiency_score
    FROM calc
    ON CONFLICT DO NOTHING;
END;
$$ LANGUAGE plpgsql;

-- 3) 汇总函数
CREATE OR REPLACE FUNCTION user_generate_node_summary(
    p_analysis_date DATE
) RETURNS TABLE(
    total_nodes INTEGER,
    structural_nodes INTEGER,
    high_efficiency_nodes INTEGER,
    low_health_nodes INTEGER
) AS $$
BEGIN
    RETURN QUERY
    WITH x AS (
        SELECT * FROM highway.node_analysis WHERE analysis_date = p_analysis_date
    )
    SELECT 
        COUNT(*)::INTEGER AS total_nodes,
        COUNT(*)::INTEGER AS structural_nodes,
        COUNT(*) FILTER (WHERE efficiency_score >= 0.8)::INTEGER AS high_efficiency_nodes,
        COUNT(*) FILTER (WHERE node_health_score < 0.6)::INTEGER AS low_health_nodes
    FROM x;
END;
$$ LANGUAGE plpgsql;

-- 4) 排名函数
CREATE OR REPLACE FUNCTION user_rank_nodes_by_performance(
    p_analysis_date DATE,
    p_limit INTEGER DEFAULT 10
) RETURNS TABLE(
    rank INTEGER,
    node_id VARCHAR(64),
    junction_id VARCHAR(64),
    route_code VARCHAR(32),
    node_type VARCHAR(32),
    efficiency_score NUMERIC,
    node_health_score NUMERIC,
    total_score NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ROW_NUMBER() OVER (ORDER BY (na.efficiency_score + COALESCE(na.node_health_score,0)) DESC)::INTEGER AS rank,
        na.node_id,
        na.junction_id,
        na.route_code,
        na.node_type,
        na.efficiency_score,
        na.node_health_score,
        (na.efficiency_score + COALESCE(na.node_health_score,0)) AS total_score
    FROM highway.node_analysis na
    WHERE na.analysis_date = p_analysis_date
    ORDER BY total_score DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- 5) 索引
CREATE INDEX IF NOT EXISTS idx_node_analysis_node_date ON highway.node_analysis(node_id, analysis_date);
CREATE INDEX IF NOT EXISTS idx_node_analysis_date ON highway.node_analysis(analysis_date);
CREATE INDEX IF NOT EXISTS idx_node_analysis_type ON highway.node_analysis(node_type);

-- 6) 执行示例：对四类结构节点进行分析
DO $$
DECLARE
    r RECORD;
    d DATE := CURRENT_DATE;
BEGIN
    FOR r IN 
        SELECT unit_id FROM dim.multiscale_node_units 
        WHERE node_type IN ('diverging','merging','lane_increase','lane_decrease')
    LOOP
        PERFORM user_analyze_node_performance(r.unit_id, d);
    END LOOP;
END;
$$;

-- 查看汇总与排名
SELECT * FROM user_generate_node_summary(CURRENT_DATE);
SELECT * FROM user_rank_nodes_by_performance(CURRENT_DATE, 10);


