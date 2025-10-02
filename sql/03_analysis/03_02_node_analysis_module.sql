-- ============================================================================
-- 模块 ②：节点分析模块 (Node Analysis Module)
-- G4202 专项 - 核心函数实现
--
-- 版本: v1.0
-- 日期: 2025-10-02
-- 说明: 节点性能评估、LOS计算、瓶颈识别、基准对比
-- ============================================================================

-- ============================================================================
-- 1. LOS (Level of Service) 计算函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.calculate_level_of_service(
    p_volume NUMERIC,      -- 流量（veh/h）
    p_capacity NUMERIC,    -- 容量（veh/h）
    p_speed NUMERIC        -- 速度（km/h）
) RETURNS VARCHAR(2) AS $$
DECLARE
    v_vc_ratio NUMERIC;
BEGIN
    -- 计算 V/C 比
    v_vc_ratio := p_volume / NULLIF(p_capacity, 0);

    -- LOS 等级判定（参考 HCM 2010）
    IF v_vc_ratio IS NULL OR p_speed IS NULL THEN
        RETURN 'F';  -- 数据不足
    ELSIF v_vc_ratio <= 0.35 AND p_speed >= 100 THEN
        RETURN 'A';  -- 自由流
    ELSIF v_vc_ratio <= 0.50 AND p_speed >= 90 THEN
        RETURN 'B';  -- 稳定流
    ELSIF v_vc_ratio <= 0.70 AND p_speed >= 80 THEN
        RETURN 'C';  -- 稳定流（接近不稳定）
    ELSIF v_vc_ratio <= 0.85 AND p_speed >= 60 THEN
        RETURN 'D';  -- 接近不稳定流
    ELSIF v_vc_ratio <= 1.00 AND p_speed >= 40 THEN
        RETURN 'E';  -- 不稳定流
    ELSE
        RETURN 'F';  -- 强制流/拥堵
    END IF;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

COMMENT ON FUNCTION highway.calculate_level_of_service IS '计算服务水平（LOS）：A-F级，基于V/C比和速度';

-- ============================================================================
-- 2. 节点性能评估函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.analyze_node_performance(
    p_unit_id VARCHAR(50),
    p_start_time TIMESTAMP,
    p_end_time TIMESTAMP
) RETURNS TABLE (
    unit_id VARCHAR(50),
    time_period TEXT,
    avg_speed_in NUMERIC,
    avg_speed_out NUMERIC,
    avg_vc_in NUMERIC,
    avg_vc_out NUMERIC,
    speed_drop_pct NUMERIC,
    los_in VARCHAR(2),
    los_out VARCHAR(2),
    is_bottleneck BOOLEAN,
    congestion_hours NUMERIC,
    baseline_deviation_pct NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    WITH node_data AS (
        SELECT
            na.unit_id,
            AVG(na.avg_speed_in) as avg_spd_in,
            AVG(na.avg_speed_out) as avg_spd_out,
            AVG(na.vc_in) as avg_vc_in,
            AVG(na.vc_out) as avg_vc_out,
            AVG(na.speed_drop_pct) as avg_drop,
            COUNT(*) FILTER (WHERE na.is_bottleneck = TRUE) as bottleneck_count,
            COUNT(*) as total_records,
            AVG(na.flow_in) as avg_flow
        FROM highway.node_aggregates na
        WHERE na.unit_id = p_unit_id
          AND na.ts BETWEEN p_start_time AND p_end_time
        GROUP BY na.unit_id
    ),
    baseline_compare AS (
        SELECT
            bn.unit_id,
            AVG(bn.mean_flow) as baseline_flow
        FROM highway.baseline_node_aggregated bn
        WHERE bn.unit_id = p_unit_id
          AND bn.pattern_type = highway.get_pattern_type(p_start_time::DATE)
        GROUP BY bn.unit_id
    ),
    node_capacity AS (
        SELECT
            nu.unit_id,
            nu.total_in_lanes * 2000 as capacity_in,
            nu.total_out_lanes * 2000 as capacity_out
        FROM dim.multiscale_node_units nu
        WHERE nu.unit_id = p_unit_id
    )
    SELECT
        nd.unit_id,
        format('%s - %s', p_start_time::TEXT, p_end_time::TEXT) as time_period,
        ROUND(nd.avg_spd_in, 2) as avg_speed_in,
        ROUND(nd.avg_spd_out, 2) as avg_speed_out,
        ROUND(nd.avg_vc_in, 4) as avg_vc_in,
        ROUND(nd.avg_vc_out, 4) as avg_vc_out,
        ROUND(nd.avg_drop, 2) as speed_drop_pct,
        highway.calculate_level_of_service(nd.avg_flow, nc.capacity_in, nd.avg_spd_in) as los_in,
        highway.calculate_level_of_service(nd.avg_flow, nc.capacity_out, nd.avg_spd_out) as los_out,
        (nd.bottleneck_count::NUMERIC / NULLIF(nd.total_records, 0) > 0.3) as is_bottleneck,
        ROUND((nd.bottleneck_count::NUMERIC / NULLIF(nd.total_records, 0) *
               EXTRACT(EPOCH FROM (p_end_time - p_start_time)) / 3600), 2) as congestion_hours,
        ROUND(((nd.avg_flow - bc.baseline_flow) / NULLIF(bc.baseline_flow, 0) * 100), 1) as baseline_deviation_pct
    FROM node_data nd
    LEFT JOIN baseline_compare bc ON nd.unit_id = bc.unit_id
    LEFT JOIN node_capacity nc ON nd.unit_id = nc.unit_id;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.analyze_node_performance IS 'G4202 节点性能评估：LOS、瓶颈识别、基准对比';

-- ============================================================================
-- 3. 批量节点排名函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.rank_nodes_by_performance(
    p_start_time TIMESTAMP,
    p_end_time TIMESTAMP,
    p_order_by VARCHAR(20) DEFAULT 'vc_ratio',  -- 'vc_ratio', 'speed_drop', 'deviation'
    p_limit INTEGER DEFAULT 20
) RETURNS TABLE (
    rank INTEGER,
    unit_id VARCHAR(50),
    unit_name VARCHAR(100),
    node_type VARCHAR(20),
    avg_vc_in NUMERIC,
    avg_vc_out NUMERIC,
    speed_drop_pct NUMERIC,
    los VARCHAR(2),
    baseline_deviation_pct NUMERIC,
    is_bottleneck BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    WITH node_stats AS (
        SELECT
            na.unit_id,
            AVG(na.vc_in) as avg_vc_in,
            AVG(na.vc_out) as avg_vc_out,
            AVG(na.speed_drop_pct) as avg_drop,
            AVG(na.avg_speed_in) as avg_speed,
            AVG(na.flow_in) as avg_flow,
            BOOL_OR(na.is_bottleneck) as is_bottleneck
        FROM highway.node_aggregates na
        WHERE na.ts BETWEEN p_start_time AND p_end_time
        GROUP BY na.unit_id
    ),
    baseline_stats AS (
        SELECT
            bn.unit_id,
            AVG(bn.mean_flow) as baseline_flow
        FROM highway.baseline_node_aggregated bn
        WHERE bn.pattern_type = highway.get_pattern_type(p_start_time::DATE)
        GROUP BY bn.unit_id
    ),
    node_capacity AS (
        SELECT
            nu.unit_id,
            nu.unit_name,
            nu.node_type,
            nu.total_in_lanes * 2000 as capacity
        FROM dim.multiscale_node_units nu
        WHERE nu.route_code = 'G4202'
    )
    SELECT
        ROW_NUMBER() OVER (
            ORDER BY
                CASE WHEN p_order_by = 'vc_ratio' THEN ns.avg_vc_in END DESC,
                CASE WHEN p_order_by = 'speed_drop' THEN ns.avg_drop END DESC,
                CASE WHEN p_order_by = 'deviation' THEN ABS((ns.avg_flow - bs.baseline_flow) / NULLIF(bs.baseline_flow, 0)) END DESC
        )::INTEGER as rank,
        nc.unit_id,
        nc.unit_name,
        nc.node_type,
        ROUND(ns.avg_vc_in, 4) as avg_vc_in,
        ROUND(ns.avg_vc_out, 4) as avg_vc_out,
        ROUND(ns.avg_drop, 2) as speed_drop_pct,
        highway.calculate_level_of_service(ns.avg_flow, nc.capacity, ns.avg_speed) as los,
        ROUND(((ns.avg_flow - bs.baseline_flow) / NULLIF(bs.baseline_flow, 0) * 100), 1) as baseline_deviation_pct,
        ns.is_bottleneck
    FROM node_stats ns
    JOIN node_capacity nc ON ns.unit_id = nc.unit_id
    LEFT JOIN baseline_stats bs ON ns.unit_id = bs.unit_id
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.rank_nodes_by_performance IS 'G4202 节点性能排名：支持按V/C比、速度降幅、基准偏离度排序';

-- ============================================================================
-- 4. 瓶颈节点识别函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.identify_bottleneck_nodes(
    p_start_time TIMESTAMP,
    p_end_time TIMESTAMP,
    p_vc_threshold NUMERIC DEFAULT 0.85,
    p_speed_drop_threshold NUMERIC DEFAULT 20.0
) RETURNS TABLE (
    unit_id VARCHAR(50),
    unit_name VARCHAR(100),
    node_type VARCHAR(20),
    bottleneck_type VARCHAR(50),
    avg_vc NUMERIC,
    max_vc NUMERIC,
    avg_speed_drop NUMERIC,
    bottleneck_hours NUMERIC,
    baseline_vc NUMERIC,
    is_historical_bottleneck BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    WITH bottleneck_stats AS (
        SELECT
            na.unit_id,
            AVG(na.vc_in) as avg_vc,
            MAX(na.vc_in) as max_vc,
            AVG(na.speed_drop_pct) as avg_drop,
            COUNT(*) FILTER (WHERE na.is_bottleneck = TRUE) as bottleneck_count,
            COUNT(*) as total_count
        FROM highway.node_aggregates na
        WHERE na.ts BETWEEN p_start_time AND p_end_time
        GROUP BY na.unit_id
        HAVING AVG(na.vc_in) > p_vc_threshold
            OR AVG(na.speed_drop_pct) > p_speed_drop_threshold
    ),
    baseline_bottleneck AS (
        SELECT
            bn.unit_id,
            AVG(bn.avg_vc_ratio) as baseline_vc,
            (AVG(bn.avg_vc_ratio) > 0.85) as is_hist_bottleneck
        FROM highway.baseline_node_aggregated bn
        WHERE bn.pattern_type = highway.get_pattern_type(p_start_time::DATE)
        GROUP BY bn.unit_id
    )
    SELECT
        bs.unit_id,
        nu.unit_name,
        nu.node_type,
        CASE
            WHEN bs.avg_vc > p_vc_threshold AND bs.avg_drop > p_speed_drop_threshold THEN '复合瓶颈（容量+速度）'
            WHEN bs.avg_vc > p_vc_threshold THEN '容量瓶颈'
            WHEN bs.avg_drop > p_speed_drop_threshold THEN '速度瓶颈'
            ELSE '潜在瓶颈'
        END as bottleneck_type,
        ROUND(bs.avg_vc, 4) as avg_vc,
        ROUND(bs.max_vc, 4) as max_vc,
        ROUND(bs.avg_drop, 2) as avg_speed_drop,
        ROUND((bs.bottleneck_count::NUMERIC / NULLIF(bs.total_count, 0) *
               EXTRACT(EPOCH FROM (p_end_time - p_start_time)) / 3600), 2) as bottleneck_hours,
        ROUND(bb.baseline_vc, 4) as baseline_vc,
        COALESCE(bb.is_hist_bottleneck, FALSE) as is_historical_bottleneck
    FROM bottleneck_stats bs
    JOIN dim.multiscale_node_units nu ON bs.unit_id = nu.unit_id
    LEFT JOIN baseline_bottleneck bb ON bs.unit_id = bb.unit_id
    ORDER BY bs.avg_vc DESC;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.identify_bottleneck_nodes IS 'G4202 瓶颈节点识别：按V/C和速度降幅识别，区分历史性瓶颈';

-- ============================================================================
-- 5. 基准对比视图创建
-- ============================================================================

CREATE OR REPLACE VIEW highway.v_node_performance_with_baseline AS
SELECT
    na.unit_id,
    na.ts,
    na.scenario_id,
    EXTRACT(HOUR FROM na.ts)::INTEGER as hour,
    -- 当前动态指标
    na.avg_speed_in,
    na.avg_speed_out,
    na.vc_in as current_vc,
    na.flow_in as current_flow,
    na.is_bottleneck as current_bottleneck,
    -- 基准指标
    bn.mean_flow as baseline_flow,
    bn.p85_flow as baseline_p85,
    bn.avg_vc_ratio as baseline_vc,
    bn.truck_ratio as baseline_truck_ratio,
    -- 偏差计算
    (na.vc_in - bn.avg_vc_ratio) as vc_deviation,
    ROUND((na.vc_in - bn.avg_vc_ratio) / NULLIF(bn.avg_vc_ratio, 0) * 100, 1) as vc_deviation_pct,
    (na.flow_in - bn.mean_flow) as flow_deviation,
    ROUND((na.flow_in - bn.mean_flow) / NULLIF(bn.mean_flow, 0) * 100, 1) as flow_deviation_pct,
    -- 状态判断
    CASE
        WHEN na.vc_in > bn.avg_vc_ratio * 1.3 THEN '严重超基准（>130%）'
        WHEN na.vc_in > bn.avg_vc_ratio * 1.15 THEN '超基准（>115%）'
        WHEN na.vc_in < bn.avg_vc_ratio * 0.7 THEN '低于基准（<70%）'
        ELSE '正常'
    END as baseline_status,
    -- 瓶颈判别
    CASE
        WHEN na.vc_in > 0.85 AND na.vc_in > bn.avg_vc_ratio * 1.2 THEN '当前瓶颈（超基准）'
        WHEN na.vc_in > 0.85 AND bn.p85_flow / NULLIF(bn.design_capacity, 0) > 0.85 THEN '历史瓶颈'
        WHEN na.vc_in > 0.85 THEN '当前瓶颈（新增）'
        ELSE '非瓶颈'
    END as bottleneck_type,
    -- LOS
    highway.calculate_level_of_service(na.flow_in, bn.design_capacity, na.avg_speed_in) as los
FROM highway.node_aggregates na
LEFT JOIN highway.baseline_node_aggregated bn
    ON na.unit_id = bn.unit_id
    AND EXTRACT(HOUR FROM na.ts)::INTEGER = bn.hour
    AND bn.pattern_type = highway.get_pattern_type(na.ts::DATE)
    AND bn.batch_id = (
        SELECT batch_id FROM baseline.baseflow_batch_stat
        WHERE data_type = 'gantry' AND is_latest = TRUE LIMIT 1
    );

COMMENT ON VIEW highway.v_node_performance_with_baseline IS 'G4202 节点性能与基准对比视图：实时动态 vs 历史基准';

-- ============================================================================
-- 6. 节点汇总报告生成函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.generate_node_summary_report(
    p_start_time TIMESTAMP,
    p_end_time TIMESTAMP
) RETURNS TABLE (
    metric VARCHAR(50),
    value TEXT
) AS $$
BEGIN
    RETURN QUERY
    WITH stats AS (
        SELECT
            COUNT(DISTINCT unit_id) as total_nodes,
            COUNT(*) FILTER (WHERE is_bottleneck = TRUE) as bottleneck_records,
            COUNT(*) as total_records,
            AVG(vc_in) as avg_vc,
            MAX(vc_in) as max_vc,
            AVG(avg_speed_in) as avg_speed,
            MIN(avg_speed_in) as min_speed
        FROM highway.node_aggregates
        WHERE ts BETWEEN p_start_time AND p_end_time
    )
    SELECT '分析时段'::VARCHAR(50), format('%s 至 %s', p_start_time, p_end_time)::TEXT
    UNION ALL
    SELECT '分析节点总数', s.total_nodes::TEXT FROM stats s
    UNION ALL
    SELECT '瓶颈发生频率', format('%s%%', ROUND(s.bottleneck_records * 100.0 / NULLIF(s.total_records, 0), 1))::TEXT FROM stats s
    UNION ALL
    SELECT '平均V/C比', ROUND(s.avg_vc, 3)::TEXT FROM stats s
    UNION ALL
    SELECT '最大V/C比', ROUND(s.max_vc, 3)::TEXT FROM stats s
    UNION ALL
    SELECT '平均速度（km/h）', ROUND(s.avg_speed, 1)::TEXT FROM stats s
    UNION ALL
    SELECT '最低速度（km/h）', ROUND(s.min_speed, 1)::TEXT FROM stats s;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.generate_node_summary_report IS 'G4202 节点分析汇总报告';

-- ============================================================================
-- 成功消息
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '✅ 模块② 节点分析模块函数创建成功！';
    RAISE NOTICE '   - highway.calculate_level_of_service(volume, capacity, speed)  LOS计算';
    RAISE NOTICE '   - highway.analyze_node_performance(unit, start, end)  节点性能评估';
    RAISE NOTICE '   - highway.rank_nodes_by_performance(start, end, order, limit)  节点排名';
    RAISE NOTICE '   - highway.identify_bottleneck_nodes(start, end, thresholds)  瓶颈识别';
    RAISE NOTICE '   - highway.v_node_performance_with_baseline  基准对比视图';
    RAISE NOTICE '   - highway.generate_node_summary_report(start, end)  汇总报告';
    RAISE NOTICE '';
    RAISE NOTICE '注意：需要 highway.node_aggregates 表有动态数据才能使用这些函数';
END $$;
