-- ============================================================================
-- 模块 ③④：设施与路网分析模块
-- G4202 专项 - 核心函数实现
--
-- 版本: v1.0
-- 日期: 2025-10-02
-- 说明: 设施性能评估、路网性能评估、瓶颈链识别
-- ============================================================================

-- ============================================================================
-- 模块 ③：设施分析模块 (Facility Analysis Module)
-- ============================================================================

-- 1. 设施性能评估函数
CREATE OR REPLACE FUNCTION highway.analyze_facility_performance(
    p_facility_id VARCHAR(50),
    p_start_time TIMESTAMP,
    p_end_time TIMESTAMP
) RETURNS TABLE (
    facility_id VARCHAR(50),
    facility_name VARCHAR(100),
    facility_type VARCHAR(50),
    time_period TEXT,
    avg_travel_speed NUMERIC,
    avg_flow NUMERIC,
    peak_vc NUMERIC,
    bottleneck_node_count INTEGER,
    congestion_duration_hours NUMERIC,
    baseline_speed NUMERIC,
    speed_deviation_pct NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH facility_stats AS (
        SELECT
            fa.facility_id,
            AVG(fa.avg_travel_speed) as avg_speed,
            AVG(fa.avg_flow) as avg_flow,
            MAX(fa.peak_vc) as max_vc,
            AVG(fa.bottleneck_node_count) as avg_bottleneck_count,
            SUM(fa.duration_congested_min) / 60.0 as total_congestion_hours
        FROM highway.facility_aggregates fa
        WHERE fa.facility_id = p_facility_id
          AND fa.ts BETWEEN p_start_time AND p_end_time
        GROUP BY fa.facility_id
    ),
    baseline_stats AS (
        SELECT
            bf.facility_id,
            AVG(bf.avg_speed) as baseline_speed
        FROM highway.baseline_facility_aggregated bf
        WHERE bf.facility_id = p_facility_id
          AND bf.pattern_type = highway.get_pattern_type(p_start_time::DATE)
        GROUP BY bf.facility_id
    )
    SELECT
        fs.facility_id,
        fu.facility_name,
        fu.facility_type,
        format('%s - %s', p_start_time::TEXT, p_end_time::TEXT),
        ROUND(fs.avg_speed, 2),
        ROUND(fs.avg_flow, 2),
        ROUND(fs.max_vc, 4),
        ROUND(fs.avg_bottleneck_count)::INTEGER,
        ROUND(fs.total_congestion_hours, 2),
        ROUND(bs.baseline_speed, 2),
        ROUND((fs.avg_speed - bs.baseline_speed) / NULLIF(bs.baseline_speed, 0) * 100, 1)
    FROM facility_stats fs
    JOIN dim.multiscale_facility_units fu ON fs.facility_id = fu.facility_id
    LEFT JOIN baseline_stats bs ON fs.facility_id = bs.facility_id;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.analyze_facility_performance IS 'G4202 设施性能评估：通行速度、瓶颈节点、拥堵时长';

-- 2. 设施排名函数
CREATE OR REPLACE FUNCTION highway.rank_facilities_by_performance(
    p_start_time TIMESTAMP,
    p_end_time TIMESTAMP,
    p_facility_type VARCHAR(50) DEFAULT NULL,
    p_order_by VARCHAR(20) DEFAULT 'peak_vc',
    p_limit INTEGER DEFAULT 10
) RETURNS TABLE (
    rank INTEGER,
    facility_id VARCHAR(50),
    facility_name VARCHAR(100),
    facility_type VARCHAR(50),
    avg_speed NUMERIC,
    peak_vc NUMERIC,
    bottleneck_hours NUMERIC,
    performance_score NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH facility_stats AS (
        SELECT
            fa.facility_id,
            AVG(fa.avg_travel_speed) as avg_speed,
            MAX(fa.peak_vc) as max_vc,
            SUM(fa.duration_congested_min) / 60.0 as bottleneck_hours,
            -- 性能评分：速度权重0.5 + (1-V/C)权重0.3 + (1-拥堵占比)权重0.2
            (AVG(fa.avg_travel_speed) / 100.0 * 0.5 +
             (1 - MAX(fa.peak_vc)) * 0.3 +
             (1 - SUM(fa.duration_congested_min) / NULLIF(EXTRACT(EPOCH FROM (p_end_time - p_start_time)) / 60, 0)) * 0.2
            ) * 100 as perf_score
        FROM highway.facility_aggregates fa
        WHERE fa.ts BETWEEN p_start_time AND p_end_time
        GROUP BY fa.facility_id
    )
    SELECT
        ROW_NUMBER() OVER (
            ORDER BY
                CASE WHEN p_order_by = 'peak_vc' THEN fs.max_vc END DESC,
                CASE WHEN p_order_by = 'speed' THEN fs.avg_speed END ASC,
                CASE WHEN p_order_by = 'performance' THEN fs.perf_score END DESC
        )::INTEGER,
        fs.facility_id,
        fu.facility_name,
        fu.facility_type,
        ROUND(fs.avg_speed, 2),
        ROUND(fs.max_vc, 4),
        ROUND(fs.bottleneck_hours, 2),
        ROUND(fs.perf_score, 2)
    FROM facility_stats fs
    JOIN dim.multiscale_facility_units fu ON fs.facility_id = fu.facility_id
    WHERE p_facility_type IS NULL OR fu.facility_type = p_facility_type
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.rank_facilities_by_performance IS 'G4202 设施性能排名：支持按类型筛选和多种排序方式';

-- ============================================================================
-- 模块 ④：路网分析模块 (Network Analysis Module)
-- ============================================================================

-- 3. 路网性能评估函数
CREATE OR REPLACE FUNCTION highway.analyze_network_performance(
    p_network_id VARCHAR(50),
    p_start_time TIMESTAMP,
    p_end_time TIMESTAMP
) RETURNS TABLE (
    network_id VARCHAR(50),
    time_period TEXT,
    avg_network_speed NUMERIC,
    avg_network_flow NUMERIC,
    total_delay_hours NUMERIC,
    bottleneck_node_count INTEGER,
    bottleneck_facility_count INTEGER,
    congestion_hours NUMERIC,
    baseline_speed NUMERIC,
    performance_index NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH network_stats AS (
        SELECT
            na.network_id,
            AVG(na.network_avg_speed) as avg_speed,
            AVG(na.network_avg_flow) as avg_flow,
            SUM(na.total_delay_hours) as total_delay,
            MAX(na.bottleneck_node_count) as max_bottleneck_nodes,
            MAX(na.bottleneck_facility_count) as max_bottleneck_facilities,
            SUM(na.congested_hours) as total_congested_hours
        FROM highway.network_aggregates na
        WHERE na.network_id = p_network_id
          AND na.ts BETWEEN p_start_time AND p_end_time
        GROUP BY na.network_id
    ),
    baseline_stats AS (
        SELECT
            bn.network_id,
            AVG(bn.network_avg_speed) as baseline_speed
        FROM highway.baseline_network_aggregated bn
        WHERE bn.network_id = p_network_id
          AND bn.pattern_type = highway.get_pattern_type(p_start_time::DATE)
        GROUP BY bn.network_id
    )
    SELECT
        ns.network_id,
        format('%s - %s', p_start_time::TEXT, p_end_time::TEXT),
        ROUND(ns.avg_speed, 2),
        ROUND(ns.avg_flow, 2),
        ROUND(ns.total_delay, 2),
        ns.max_bottleneck_nodes,
        ns.max_bottleneck_facilities,
        ROUND(ns.total_congested_hours, 2),
        ROUND(bs.baseline_speed, 2),
        -- 性能指数：速度占50% + (1-延误归一化)占30% + (1-拥堵占比)占20%
        ROUND((ns.avg_speed / 100.0 * 50 +
               (1 - LEAST(ns.total_delay / 1000, 1)) * 30 +
               (1 - LEAST(ns.total_congested_hours / 24, 1)) * 20), 2)
    FROM network_stats ns
    LEFT JOIN baseline_stats bs ON ns.network_id = bs.network_id;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.analyze_network_performance IS 'G4202 路网性能评估：速度、延误、拥堵、性能指数';

-- 4. 瓶颈链识别函数
CREATE OR REPLACE FUNCTION highway.identify_bottleneck_chains(
    p_network_id VARCHAR(50),
    p_timestamp TIMESTAMP,
    p_max_distance_m NUMERIC DEFAULT 2000
) RETURNS TABLE (
    chain_id INTEGER,
    chain_length INTEGER,
    node_ids TEXT[],
    facility_ids TEXT[],
    total_length_m NUMERIC,
    avg_vc NUMERIC,
    chain_type VARCHAR(50)
) AS $$
DECLARE
    v_chain_counter INTEGER := 0;
BEGIN
    -- 注意：这是一个简化版本，实际瓶颈链识别需要复杂的图算法
    -- 此处仅返回示例结构
    RETURN QUERY
    WITH bottleneck_nodes AS (
        SELECT
            na.unit_id,
            na.vc_in,
            nu.geometric_center
        FROM highway.node_aggregates na
        JOIN dim.multiscale_node_units nu ON na.unit_id = nu.unit_id
        WHERE na.ts = p_timestamp
          AND na.is_bottleneck = TRUE
          AND nu.route_code = 'G4202'
    )
    SELECT
        1 as chain_id,
        COUNT(*)::INTEGER as chain_length,
        ARRAY_AGG(bn.unit_id) as node_ids,
        ARRAY[]::TEXT[] as facility_ids,
        0.0 as total_length_m,
        AVG(bn.vc_in) as avg_vc,
        '连续瓶颈'::VARCHAR(50) as chain_type
    FROM bottleneck_nodes bn
    GROUP BY chain_id;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.identify_bottleneck_chains IS 'G4202 瓶颈链识别：识别连续的瓶颈节点形成的链（简化版）';

-- 5. 路网汇总报告生成函数
CREATE OR REPLACE FUNCTION highway.generate_network_summary_report(
    p_network_id VARCHAR(50),
    p_start_time TIMESTAMP,
    p_end_time TIMESTAMP
) RETURNS TABLE (
    metric VARCHAR(50),
    value TEXT
) AS $$
BEGIN
    RETURN QUERY
    WITH network_stats AS (
        SELECT
            AVG(network_avg_speed) as avg_speed,
            MIN(network_avg_speed) as min_speed,
            MAX(network_avg_speed) as max_speed,
            SUM(total_delay_hours) as total_delay,
            AVG(bottleneck_node_count) as avg_bottleneck_nodes,
            MAX(congested_hours) as max_congestion
        FROM highway.network_aggregates
        WHERE network_id = p_network_id
          AND ts BETWEEN p_start_time AND p_end_time
    ),
    baseline_stats AS (
        SELECT
            AVG(network_avg_speed) as baseline_speed
        FROM highway.baseline_network_aggregated
        WHERE network_id = p_network_id
          AND pattern_type = highway.get_pattern_type(p_start_time::DATE)
    )
    SELECT '路网ID'::VARCHAR(50), p_network_id::TEXT
    UNION ALL SELECT '分析时段', format('%s 至 %s', p_start_time, p_end_time)::TEXT
    UNION ALL SELECT '平均路网速度（km/h）', ROUND(ns.avg_speed, 1)::TEXT FROM network_stats ns
    UNION ALL SELECT '最低路网速度（km/h）', ROUND(ns.min_speed, 1)::TEXT FROM network_stats ns
    UNION ALL SELECT '最高路网速度（km/h）', ROUND(ns.max_speed, 1)::TEXT FROM network_stats ns
    UNION ALL SELECT '总延误时长（车·小时）', ROUND(ns.total_delay, 1)::TEXT FROM network_stats ns
    UNION ALL SELECT '平均瓶颈节点数', ROUND(ns.avg_bottleneck_nodes, 1)::TEXT FROM network_stats ns
    UNION ALL SELECT '最大拥堵时长（小时）', ROUND(ns.max_congestion, 2)::TEXT FROM network_stats ns
    UNION ALL SELECT '基准速度（km/h）', ROUND(bs.baseline_speed, 1)::TEXT FROM baseline_stats bs
    UNION ALL SELECT '速度偏离（%）',
        ROUND((ns.avg_speed - bs.baseline_speed) / NULLIF(bs.baseline_speed, 0) * 100, 1)::TEXT
        FROM network_stats ns, baseline_stats bs;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.generate_network_summary_report IS 'G4202 路网汇总报告：关键指标统计';

-- ============================================================================
-- 6. 综合分析视图：三级联动
-- ============================================================================

CREATE OR REPLACE VIEW highway.v_multiscale_performance_summary AS
WITH node_summary AS (
    SELECT
        'node' as level,
        COUNT(DISTINCT unit_id) as unit_count,
        AVG(vc_in) as avg_vc,
        COUNT(*) FILTER (WHERE is_bottleneck = TRUE) * 100.0 / COUNT(*) as bottleneck_pct
    FROM highway.node_aggregates
    WHERE ts >= NOW() - INTERVAL '24 hours'
),
facility_summary AS (
    SELECT
        'facility' as level,
        COUNT(DISTINCT facility_id) as unit_count,
        AVG(peak_vc) as avg_vc,
        AVG(bottleneck_node_count) as avg_bottleneck_count
    FROM highway.facility_aggregates
    WHERE ts >= NOW() - INTERVAL '24 hours'
),
network_summary AS (
    SELECT
        'network' as level,
        COUNT(DISTINCT network_id) as unit_count,
        AVG(network_avg_speed) as avg_speed,
        SUM(total_delay_hours) as total_delay
    FROM highway.network_aggregates
    WHERE ts >= NOW() - INTERVAL '24 hours'
)
SELECT
    ns.level,
    ns.unit_count,
    ROUND(ns.avg_vc, 4) as avg_vc,
    ROUND(ns.bottleneck_pct, 2) as bottleneck_pct_24h,
    NULL::NUMERIC as avg_speed,
    NULL::NUMERIC as total_delay
FROM node_summary ns
UNION ALL
SELECT
    fs.level,
    fs.unit_count,
    ROUND(fs.avg_vc, 4),
    NULL,
    NULL,
    NULL
FROM facility_summary fs
UNION ALL
SELECT
    ns.level,
    ns.unit_count,
    NULL,
    NULL,
    ROUND(ns.avg_speed, 2),
    ROUND(ns.total_delay, 2)
FROM network_summary ns;

COMMENT ON VIEW highway.v_multiscale_performance_summary IS 'G4202 多尺度性能汇总：节点-设施-路网三级联动（最近24小时）';

-- ============================================================================
-- 成功消息
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '✅ 模块③④ 设施与路网分析模块函数创建成功！';
    RAISE NOTICE '';
    RAISE NOTICE '模块③ 设施分析：';
    RAISE NOTICE '   - highway.analyze_facility_performance(facility, start, end)  设施性能评估';
    RAISE NOTICE '   - highway.rank_facilities_by_performance(start, end, type, order, limit)  设施排名';
    RAISE NOTICE '';
    RAISE NOTICE '模块④ 路网分析：';
    RAISE NOTICE '   - highway.analyze_network_performance(network, start, end)  路网性能评估';
    RAISE NOTICE '   - highway.identify_bottleneck_chains(network, timestamp, distance)  瓶颈链识别';
    RAISE NOTICE '   - highway.generate_network_summary_report(network, start, end)  路网汇总报告';
    RAISE NOTICE '   - highway.v_multiscale_performance_summary  多尺度性能汇总视图';
    RAISE NOTICE '';
    RAISE NOTICE '注意：需要动态数据表（node_aggregates/facility_aggregates/network_aggregates）有数据';
END $$;
