-- 第五阶段：高速公路专项分析 - 路段层分析
-- 开发路段性能评估、服务水平分析、拥堵识别等功能

-- 创建路段分析结果表
CREATE TABLE IF NOT EXISTS highway.segment_analysis (
    analysis_id SERIAL PRIMARY KEY,
    segment_id VARCHAR(50) NOT NULL,
    analysis_date DATE NOT NULL,
    analysis_period VARCHAR(20) NOT NULL, -- daily, weekly, monthly
    -- 基础指标
    total_volume INTEGER, -- 总交通量
    avg_speed NUMERIC(5,2), -- 平均速度
    avg_density NUMERIC(5,2), -- 平均密度
    avg_occupancy NUMERIC(5,2), -- 平均占有率
    -- 服务水平指标
    level_of_service VARCHAR(1), -- A-F级服务水平
    vc_ratio NUMERIC(5,4), -- V/C比
    speed_ratio NUMERIC(5,4), -- 速度比
    -- 拥堵指标
    congestion_duration INTEGER, -- 拥堵持续时间(分钟)
    congestion_frequency INTEGER, -- 拥堵发生次数
    peak_hour_factor NUMERIC(5,4), -- 高峰小时系数
    -- 安全指标
    incident_count INTEGER, -- 事件数量
    incident_rate NUMERIC(8,4), -- 事件率(次/百万车公里)
    safety_score NUMERIC(5,2), -- 安全评分
    -- 效率指标
    efficiency_score NUMERIC(5,2), -- 效率评分
    capacity_utilization NUMERIC(5,4), -- 容量利用率
    delay_per_vehicle NUMERIC(5,2), -- 单车延误(秒)
    -- 质量指标
    reliability_index NUMERIC(5,4), -- 可靠性指数
    comfort_level VARCHAR(10), -- 舒适度等级
    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (segment_id) REFERENCES highway.segments(segment_id)
);

-- 创建服务水平计算函数
CREATE OR REPLACE FUNCTION user_calculate_level_of_service(
    volume INTEGER,
    capacity INTEGER,
    speed NUMERIC,
    design_speed NUMERIC
) RETURNS VARCHAR(1) AS $$
BEGIN
    DECLARE
        vc_ratio NUMERIC;
        speed_ratio NUMERIC;
        los VARCHAR(1);
    BEGIN
        -- 计算V/C比
        vc_ratio := volume::NUMERIC / capacity::NUMERIC;
        
        -- 计算速度比
        speed_ratio := speed / design_speed;
        
        -- 根据V/C比和速度比确定服务水平
        IF vc_ratio <= 0.3 AND speed_ratio >= 0.9 THEN
            los := 'A';
        ELSIF vc_ratio <= 0.5 AND speed_ratio >= 0.8 THEN
            los := 'B';
        ELSIF vc_ratio <= 0.7 AND speed_ratio >= 0.7 THEN
            los := 'C';
        ELSIF vc_ratio <= 0.85 AND speed_ratio >= 0.6 THEN
            los := 'D';
        ELSIF vc_ratio <= 1.0 AND speed_ratio >= 0.5 THEN
            los := 'E';
        ELSE
            los := 'F';
        END IF;
        
        RETURN los;
    END;
END;
$$ LANGUAGE plpgsql;

-- 创建拥堵识别函数
CREATE OR REPLACE FUNCTION user_identify_congestion(
    segment_id VARCHAR(50),
    analysis_date DATE
) RETURNS TABLE(
    congestion_start TIMESTAMP,
    congestion_end TIMESTAMP,
    congestion_duration INTEGER,
    max_volume INTEGER,
    min_speed NUMERIC,
    congestion_level VARCHAR(10)
) AS $$
BEGIN
    RETURN QUERY
    WITH traffic_with_congestion AS (
        SELECT 
            td.data_time,
            td.volume,
            td.speed,
            td.density,
            s.capacity,
            s.design_speed,
            -- 判断是否拥堵
            CASE 
                WHEN td.speed < s.design_speed * 0.6 OR td.volume > s.capacity * 0.8 THEN TRUE
                ELSE FALSE
            END as is_congested,
            -- 计算拥堵等级
            CASE 
                WHEN td.speed < s.design_speed * 0.4 OR td.volume > s.capacity * 0.95 THEN 'severe'
                WHEN td.speed < s.design_speed * 0.6 OR td.volume > s.capacity * 0.8 THEN 'moderate'
                ELSE 'mild'
            END as congestion_level
        FROM highway.traffic_data td
        JOIN highway.segments s ON td.segment_id = s.segment_id
        WHERE td.segment_id = segment_id
        AND DATE(td.data_time) = analysis_date
        ORDER BY td.data_time
    ),
    congestion_periods AS (
        SELECT 
            data_time,
            volume,
            speed,
            congestion_level,
            -- 识别拥堵开始和结束
            LAG(is_congested) OVER (ORDER BY data_time) as prev_congested,
            LEAD(is_congested) OVER (ORDER BY data_time) as next_congested
        FROM traffic_with_congestion
        WHERE is_congested = TRUE
    )
    SELECT 
        cp.data_time as congestion_start,
        LEAD(cp.data_time) OVER (ORDER BY cp.data_time) as congestion_end,
        EXTRACT(EPOCH FROM (LEAD(cp.data_time) OVER (ORDER BY cp.data_time) - cp.data_time))::INTEGER / 60 as congestion_duration,
        MAX(cp.volume) OVER (PARTITION BY cp.data_time) as max_volume,
        MIN(cp.speed) OVER (PARTITION BY cp.data_time) as min_speed,
        cp.congestion_level
    FROM congestion_periods cp
    WHERE cp.prev_congested IS FALSE OR cp.prev_congested IS NULL;
END;
$$ LANGUAGE plpgsql;

-- 创建路段性能分析主函数
CREATE OR REPLACE FUNCTION user_analyze_segment_performance(
    p_segment_id VARCHAR(50),
    p_analysis_date DATE
) RETURNS VOID AS $$
BEGIN
    -- 删除现有分析结果
    DELETE FROM highway.segment_analysis 
    WHERE segment_id = p_segment_id AND analysis_date = p_analysis_date;
    
    -- 插入新的分析结果
    INSERT INTO highway.segment_analysis (
        segment_id,
        analysis_date,
        analysis_period,
        total_volume,
        avg_speed,
        avg_density,
        avg_occupancy,
        level_of_service,
        vc_ratio,
        speed_ratio,
        congestion_duration,
        congestion_frequency,
        peak_hour_factor,
        incident_count,
        incident_rate,
        safety_score,
        efficiency_score,
        capacity_utilization,
        delay_per_vehicle,
        reliability_index,
        comfort_level
    )
    WITH segment_traffic AS (
        SELECT 
            td.segment_id,
            SUM(td.volume) as total_volume,
            AVG(td.speed) as avg_speed,
            AVG(td.density) as avg_density,
            AVG(td.occupancy) as avg_occupancy,
            MAX(td.volume) as max_volume,
            MIN(td.speed) as min_speed,
            s.capacity,
            s.design_speed
        FROM highway.traffic_data td
        JOIN highway.segments s ON td.segment_id = s.segment_id
        WHERE td.segment_id = p_segment_id
        AND DATE(td.data_time) = p_analysis_date
        GROUP BY td.segment_id, s.capacity, s.design_speed
    ),
    congestion_analysis AS (
        SELECT 
            segment_id,
            COUNT(*) as congestion_frequency,
            SUM(congestion_duration) as total_congestion_duration
        FROM user_identify_congestion(p_segment_id, p_analysis_date)
        GROUP BY segment_id
    ),
    incident_analysis AS (
        SELECT 
            i.route_code,
            COUNT(*) as incident_count,
            s.segment_length
        FROM highway.incidents i
        JOIN highway.segments s ON i.route_code = s.route_code
        WHERE s.segment_id = p_segment_id
        AND DATE(i.start_time) = p_analysis_date
        GROUP BY i.route_code, s.segment_length
    ),
    peak_hour_analysis AS (
        SELECT 
            segment_id,
            MAX(volume) as peak_volume,
            AVG(volume) as avg_volume
        FROM highway.traffic_data
        WHERE segment_id = p_segment_id
        AND DATE(data_time) = p_analysis_date
        GROUP BY segment_id
    )
    SELECT 
        st.segment_id,
        p_analysis_date,
        'daily'::VARCHAR(20),
        st.total_volume,
        st.avg_speed,
        st.avg_density,
        st.avg_occupancy,
        user_calculate_level_of_service(st.total_volume, st.capacity, st.avg_speed, st.design_speed),
        st.total_volume::NUMERIC / st.capacity::NUMERIC,
        st.avg_speed / st.design_speed,
        COALESCE(ca.total_congestion_duration, 0),
        COALESCE(ca.congestion_frequency, 0),
        COALESCE(pha.peak_volume::NUMERIC / pha.avg_volume::NUMERIC, 1.0),
        COALESCE(ia.incident_count, 0),
        COALESCE(ia.incident_count::NUMERIC / (st.total_volume * 0.001), 0), -- 事件率
        -- 安全评分 (基于事件率和速度)
        CASE 
            WHEN COALESCE(ia.incident_count, 0) = 0 AND st.avg_speed >= st.design_speed * 0.8 THEN 100
            WHEN COALESCE(ia.incident_count, 0) <= 1 AND st.avg_speed >= st.design_speed * 0.7 THEN 80
            WHEN COALESCE(ia.incident_count, 0) <= 3 AND st.avg_speed >= st.design_speed * 0.6 THEN 60
            ELSE 40
        END,
        -- 效率评分 (基于V/C比和速度)
        CASE 
            WHEN st.total_volume::NUMERIC / st.capacity::NUMERIC <= 0.7 AND st.avg_speed >= st.design_speed * 0.8 THEN 100
            WHEN st.total_volume::NUMERIC / st.capacity::NUMERIC <= 0.85 AND st.avg_speed >= st.design_speed * 0.7 THEN 80
            WHEN st.total_volume::NUMERIC / st.capacity::NUMERIC <= 1.0 AND st.avg_speed >= st.design_speed * 0.6 THEN 60
            ELSE 40
        END,
        st.total_volume::NUMERIC / st.capacity::NUMERIC,
        -- 单车延误 (基于速度差异)
        CASE 
            WHEN st.avg_speed < st.design_speed THEN (st.design_speed - st.avg_speed) * 3.6 -- 转换为秒
            ELSE 0
        END,
        -- 可靠性指数 (基于速度稳定性)
        CASE 
            WHEN st.avg_speed >= st.design_speed * 0.8 THEN 0.9
            WHEN st.avg_speed >= st.design_speed * 0.7 THEN 0.7
            WHEN st.avg_speed >= st.design_speed * 0.6 THEN 0.5
            ELSE 0.3
        END,
        -- 舒适度等级
        CASE 
            WHEN st.avg_speed >= st.design_speed * 0.8 AND st.avg_density <= 20 THEN 'excellent'
            WHEN st.avg_speed >= st.design_speed * 0.7 AND st.avg_density <= 30 THEN 'good'
            WHEN st.avg_speed >= st.design_speed * 0.6 AND st.avg_density <= 40 THEN 'fair'
            ELSE 'poor'
        END
    FROM segment_traffic st
    LEFT JOIN congestion_analysis ca ON st.segment_id = ca.segment_id
    LEFT JOIN incident_analysis ia ON st.segment_id = p_segment_id
    LEFT JOIN peak_hour_analysis pha ON st.segment_id = pha.segment_id;
END;
$$ LANGUAGE plpgsql;

-- 创建路段分析汇总函数
CREATE OR REPLACE FUNCTION user_generate_segment_summary(
    p_analysis_date DATE
) RETURNS TABLE(
    total_segments INTEGER,
    avg_level_of_service VARCHAR(1),
    congested_segments INTEGER,
    high_performance_segments INTEGER,
    safety_issues INTEGER,
    efficiency_issues INTEGER
) AS $$
BEGIN
    RETURN QUERY
    WITH segment_stats AS (
        SELECT 
            COUNT(*) as total_segments,
            COUNT(*) FILTER (WHERE level_of_service IN ('A', 'B')) as high_performance,
            COUNT(*) FILTER (WHERE level_of_service = 'F') as congested,
            COUNT(*) FILTER (WHERE safety_score < 60) as safety_issues,
            COUNT(*) FILTER (WHERE efficiency_score < 60) as efficiency_issues,
            MODE() WITHIN GROUP (ORDER BY level_of_service) as most_common_los
        FROM highway.segment_analysis
        WHERE analysis_date = p_analysis_date
    )
    SELECT 
        ss.total_segments::INTEGER,
        ss.most_common_los::VARCHAR(1),
        ss.congested::INTEGER,
        ss.high_performance::INTEGER,
        ss.safety_issues::INTEGER,
        ss.efficiency_issues::INTEGER
    FROM segment_stats ss;
END;
$$ LANGUAGE plpgsql;

-- 创建路段性能排名函数
CREATE OR REPLACE FUNCTION user_rank_segments_by_performance(
    p_analysis_date DATE,
    p_limit INTEGER DEFAULT 10
) RETURNS TABLE(
    rank INTEGER,
    segment_id VARCHAR(50),
    segment_name VARCHAR(100),
    route_code VARCHAR(20),
    level_of_service VARCHAR(1),
    efficiency_score NUMERIC,
    safety_score NUMERIC,
    total_score NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        ROW_NUMBER() OVER (ORDER BY (sa.efficiency_score + sa.safety_score) DESC)::INTEGER as rank,
        sa.segment_id,
        s.segment_name,
        s.route_code,
        sa.level_of_service,
        sa.efficiency_score,
        sa.safety_score,
        (sa.efficiency_score + sa.safety_score) as total_score
    FROM highway.segment_analysis sa
    JOIN highway.segments s ON sa.segment_id = s.segment_id
    WHERE sa.analysis_date = p_analysis_date
    ORDER BY total_score DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_segment_analysis_segment_date ON highway.segment_analysis(segment_id, analysis_date);
CREATE INDEX IF NOT EXISTS idx_segment_analysis_date ON highway.segment_analysis(analysis_date);
CREATE INDEX IF NOT EXISTS idx_segment_analysis_los ON highway.segment_analysis(level_of_service);

-- 执行示例分析
DO $$
DECLARE
    segment_record RECORD;
    analysis_date DATE := CURRENT_DATE;
BEGIN
    -- 为所有路段执行性能分析
    FOR segment_record IN 
        SELECT segment_id FROM highway.segments
    LOOP
        PERFORM user_analyze_segment_performance(segment_record.segment_id, analysis_date);
    END LOOP;
    
    -- 输出分析结果
    RAISE NOTICE '路段性能分析完成，分析日期: %', analysis_date;
END;
$$;

-- 显示分析结果
SELECT 
    '路段层分析完成' as status,
    COUNT(*) as analyzed_segments
FROM highway.segment_analysis;

-- 显示分析汇总
SELECT * FROM user_generate_segment_summary(CURRENT_DATE);

-- 显示性能排名
SELECT * FROM user_rank_segments_by_performance(CURRENT_DATE, 5);
