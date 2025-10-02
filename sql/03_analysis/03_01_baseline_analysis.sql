-- ============================================================================
-- 模块 ①：基准分析模块 (Baseline Analysis Module)
-- G4202 专项 - 核心函数实现
--
-- 版本: v1.0
-- 日期: 2025-10-01
-- 说明: 门架映射、基准聚合、模式判定等核心功能
-- ============================================================================

-- ============================================================================
-- 1. 辅助函数：日期模式类型判定 (利用 dim.dim_holidays)
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.get_pattern_type(p_date DATE)
RETURNS VARCHAR(50) AS $$
DECLARE
    v_holiday_info RECORD;
BEGIN
    -- 查询假期表
    SELECT is_free, is_workday
    INTO v_holiday_info
    FROM dim.dim_holidays
    WHERE holiday_date = p_date;

    -- 判断逻辑
    IF FOUND THEN
        -- 在假期表中找到该日期
        IF v_holiday_info.is_free THEN
            RETURN 'holiday_free';        -- 免费假期（如春节、国庆）
        ELSIF v_holiday_info.is_workday THEN
            RETURN 'workday';              -- 调休工作日
        ELSE
            RETURN 'holiday_nofree';       -- 非免费假期
        END IF;
    ELSE
        -- 不在假期表中，使用星期判断
        IF EXTRACT(DOW FROM p_date) IN (0, 6) THEN
            RETURN 'weekend';              -- 周末
        ELSE
            RETURN 'workday';              -- 工作日
        END IF;
    END IF;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

COMMENT ON FUNCTION highway.get_pattern_type IS '基于 dim.dim_holidays 自动判定日期的流量模式类型（holiday_free/holiday_nofree/workday/weekend）';

-- ============================================================================
-- 2. 核心函数：门架与边匹配 (桩号优先 + 空间兜底)
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.match_gantry_to_edge(
    p_gantry_id VARCHAR(50)
) RETURNS TABLE (
    edge_id VARCHAR(255),
    unit_id VARCHAR(50),
    mapping_method VARCHAR(50),
    confidence_score NUMERIC(3,2),
    match_detail TEXT
) AS $$
BEGIN
    RETURN QUERY
    WITH gantry_info AS (
        SELECT
            g."GANTRYID" as gantry_id,
            g."GANTRY_STAKE" as gantry_stake,
            g."ROUTE_CODE" as route_code,
            g.geom
        FROM dim.all_gantry_84 g
        WHERE g."GANTRYID" = p_gantry_id
    ),
    -- 方法1: 桩号匹配（优先）
    stake_match AS (
        SELECT
            e.edge_id,
            n.unit_id,
            'stake_based'::VARCHAR(50) as method,
            0.98::NUMERIC(3,2) as confidence,
            format('桩号 %s 匹配到 edge [%s, %s]',
                   g.gantry_stake::TEXT, e.start_stake::TEXT, e.end_stake::TEXT) as detail
        FROM dim.sim_network_edges e
        CROSS JOIN gantry_info g
        LEFT JOIN dim.multiscale_node_units n
            ON e.from_junction = n.junction_id OR e.to_junction = n.junction_id
        WHERE e.route_code = g.route_code
          AND g.gantry_stake IS NOT NULL
          AND e.start_stake IS NOT NULL
          AND e.end_stake IS NOT NULL
          AND g.gantry_stake BETWEEN e.start_stake AND e.end_stake
        ORDER BY ABS((e.start_stake + e.end_stake)/2 - g.gantry_stake)
        LIMIT 1
    ),
    -- 方法2: 空间匹配（兜底）
    spatial_match AS (
        SELECT
            e.edge_id,
            n.unit_id,
            'spatial_fallback'::VARCHAR(50) as method,
            CASE
                WHEN ST_Distance(ST_Transform(e.geom, 3857), ST_Transform(g.geom, 3857)) <= 50 THEN 0.90
                WHEN ST_Distance(ST_Transform(e.geom, 3857), ST_Transform(g.geom, 3857)) <= 100 THEN 0.85
                WHEN ST_Distance(ST_Transform(e.geom, 3857), ST_Transform(g.geom, 3857)) <= 200 THEN 0.75
                ELSE 0.65
            END::NUMERIC(3,2) as confidence,
            format('空间距离 %s 米',
                   ROUND(ST_Distance(ST_Transform(e.geom, 3857), ST_Transform(g.geom, 3857))::NUMERIC, 2)::TEXT) as detail
        FROM dim.sim_network_edges e
        CROSS JOIN gantry_info g
        LEFT JOIN dim.multiscale_node_units n
            ON e.from_junction = n.junction_id OR e.to_junction = n.junction_id
        WHERE e.route_code = g.route_code
          AND NOT EXISTS (SELECT 1 FROM stake_match)
        ORDER BY ST_Distance(ST_Transform(e.geom, 3857), ST_Transform(g.geom, 3857))
        LIMIT 1
    )
    -- 返回桩号匹配结果，如不存在则返回空间匹配结果
    SELECT sm.edge_id, sm.unit_id, sm.method, sm.confidence, sm.detail
    FROM stake_match sm
    UNION ALL
    SELECT spm.edge_id, spm.unit_id, spm.method, spm.confidence, spm.detail
    FROM spatial_match spm
    WHERE NOT EXISTS (SELECT 1 FROM stake_match)
    LIMIT 1;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.match_gantry_to_edge IS 'G4202 门架匹配到仿真路网边：优先桩号匹配（置信度0.98），兜底空间匹配（置信度0.65-0.90）';

-- ============================================================================
-- 3. 批量门架映射函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.batch_match_gantries_g4202()
RETURNS TEXT AS $$
DECLARE
    v_gantry_record RECORD;
    v_match_result RECORD;
    v_matched_count INTEGER := 0;
    v_total_count INTEGER := 0;
BEGIN
    -- 清空现有映射
    DELETE FROM highway.gantry_to_edge_mapping WHERE route_code = 'G4202';

    -- 遍历所有 G4202 门架
    FOR v_gantry_record IN
        SELECT "GANTRYID" as gantry_id, "ROUTE_CODE" as route_code
        FROM dim.all_gantry_84
        WHERE "ROUTE_CODE" = 'G4202'
    LOOP
        v_total_count := v_total_count + 1;

        -- 调用匹配函数
        SELECT * INTO v_match_result
        FROM highway.match_gantry_to_edge(v_gantry_record.gantry_id);

        -- 插入映射结果
        IF FOUND THEN
            INSERT INTO highway.gantry_to_edge_mapping (
                gantry_id, edge_id, unit_id, route_code,
                mapping_method, confidence_score, match_detail, verified
            ) VALUES (
                v_gantry_record.gantry_id,
                v_match_result.edge_id,
                v_match_result.unit_id,
                v_gantry_record.route_code,
                v_match_result.mapping_method,
                v_match_result.confidence_score,
                v_match_result.match_detail,
                FALSE
            );
            v_matched_count := v_matched_count + 1;
        END IF;
    END LOOP;

    RETURN format('G4202 门架映射完成：%s/%s 成功匹配（%s%%）',
                  v_matched_count, v_total_count,
                  ROUND((v_matched_count * 100.0 / NULLIF(v_total_count, 0))::NUMERIC, 1)::TEXT);
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.batch_match_gantries_g4202 IS 'G4202 批量门架映射：遍历所有G4202门架并执行匹配';

-- ============================================================================
-- 4. 节点级基准流量聚合函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.aggregate_baseline_to_nodes(
    p_batch_id VARCHAR(20)
) RETURNS TEXT AS $$
DECLARE
    v_records_inserted INTEGER;
BEGIN
    -- 清除旧数据
    DELETE FROM highway.baseline_node_aggregated WHERE batch_id = p_batch_id;

    -- 聚合计算
    INSERT INTO highway.baseline_node_aggregated (
        unit_id, pattern_type, hour, batch_id,
        mean_flow, median_flow, p85_flow, stddev_flow,
        truck_ratio, avg_vc_ratio, design_capacity,
        gantry_count, data_points_count
    )
    SELECT
        m.unit_id,
        b.pattern_type,
        b.hour,
        b.batch_id,
        -- 流量指标（按映射的门架数量加权平均）
        AVG(b.mean) as mean_flow,
        AVG(b.median) as median_flow,
        AVG(b.p85) as p85_flow,
        AVG(b.stddev) as stddev_flow,
        AVG(b.truck_ratio) as truck_ratio,
        -- V/C 比计算（流量 / 容量）
        AVG(b.mean / NULLIF(n.total_in_lanes * 2000.0, 0)) as avg_vc_ratio,
        MAX(n.total_in_lanes * 2000) as design_capacity,
        COUNT(DISTINCT m.gantry_id) as gantry_count,
        SUM(b.data_points_count) as data_points_count
    FROM baseline.baseflow_pattern_gantry b
    JOIN highway.gantry_to_edge_mapping m ON b.gantry_id = m.gantry_id
    JOIN dim.multiscale_node_units n ON m.unit_id = n.unit_id
    WHERE b.batch_id = p_batch_id
      AND m.confidence_score >= 0.80  -- 仅使用高置信度映射（桩号0.98，空间0.65-0.90）
    GROUP BY m.unit_id, b.pattern_type, b.hour, b.batch_id;

    GET DIAGNOSTICS v_records_inserted = ROW_COUNT;

    RETURN format('成功聚合 %s 条节点级基准流量记录（批次：%s）', v_records_inserted, p_batch_id);
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.aggregate_baseline_to_nodes IS 'G4202 门架基准流量聚合到节点单元';

-- ============================================================================
-- 5. 设施级基准流量聚合函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.aggregate_baseline_to_facilities(
    p_batch_id VARCHAR(20)
) RETURNS TEXT AS $$
DECLARE
    v_records_inserted INTEGER;
BEGIN
    -- 清除旧数据
    DELETE FROM highway.baseline_facility_aggregated WHERE batch_id = p_batch_id;

    -- 聚合计算：从节点聚合到设施（通过节点的 connected_facilities）
    -- 暂时简化：按设施ID分组，设施关联在后续完善
    INSERT INTO highway.baseline_facility_aggregated (
        facility_id, pattern_type, hour, batch_id,
        avg_speed, avg_flow, peak_vc,
        bottleneck_node_count, avg_truck_ratio,
        node_count, data_points_count
    )
    SELECT
        f.facility_id,
        bn.pattern_type,
        bn.hour,
        bn.batch_id,
        -- 简化：假设速度=设计速度*（1-vc_ratio/2）的粗略估计
        AVG(100 * (1 - bn.avg_vc_ratio / 2)) as avg_speed,
        AVG(bn.mean_flow) as avg_flow,
        MAX(bn.avg_vc_ratio) as peak_vc,
        COUNT(*) FILTER (WHERE bn.avg_vc_ratio > 0.85) as bottleneck_node_count,
        AVG(bn.truck_ratio) as avg_truck_ratio,
        COUNT(DISTINCT bn.unit_id) as node_count,
        SUM(bn.data_points_count) as data_points_count
    FROM dim.multiscale_facility_units f
    CROSS JOIN highway.baseline_node_aggregated bn
    WHERE bn.batch_id = p_batch_id
      AND f.route_code = 'G4202'
      AND f.demonstration_id = 5  -- G4202 示范路线ID
    GROUP BY f.facility_id, bn.pattern_type, bn.hour, bn.batch_id;

    GET DIAGNOSTICS v_records_inserted = ROW_COUNT;

    RETURN format('成功聚合 %s 条设施级基准流量记录（批次：%s）', v_records_inserted, p_batch_id);
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.aggregate_baseline_to_facilities IS 'G4202 节点基准流量聚合到设施单元';

-- ============================================================================
-- 6. 路网级基准流量聚合函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.aggregate_baseline_to_network(
    p_batch_id VARCHAR(20)
) RETURNS TEXT AS $$
DECLARE
    v_records_inserted INTEGER;
BEGIN
    -- 清除旧数据
    DELETE FROM highway.baseline_network_aggregated WHERE batch_id = p_batch_id;

    -- 聚合计算：从设施聚合到路网
    INSERT INTO highway.baseline_network_aggregated (
        network_id, pattern_type, hour, batch_id,
        network_avg_speed, network_avg_flow, peak_vc_network,
        bottleneck_facility_count, bottleneck_node_count,
        avg_truck_ratio, facility_count, node_count, data_points_count
    )
    SELECT
        'G4202' as network_id,
        bf.pattern_type,
        bf.hour,
        bf.batch_id,
        AVG(bf.avg_speed) as network_avg_speed,
        AVG(bf.avg_flow) as network_avg_flow,
        MAX(bf.peak_vc) as peak_vc_network,
        COUNT(*) FILTER (WHERE bf.peak_vc > 0.85) as bottleneck_facility_count,
        SUM(bf.bottleneck_node_count) as bottleneck_node_count,
        AVG(bf.avg_truck_ratio) as avg_truck_ratio,
        COUNT(DISTINCT bf.facility_id) as facility_count,
        SUM(bf.node_count) as node_count,
        SUM(bf.data_points_count) as data_points_count
    FROM highway.baseline_facility_aggregated bf
    WHERE bf.batch_id = p_batch_id
    GROUP BY bf.pattern_type, bf.hour, bf.batch_id;

    GET DIAGNOSTICS v_records_inserted = ROW_COUNT;

    RETURN format('成功聚合 %s 条路网级基准流量记录（批次：%s）', v_records_inserted, p_batch_id);
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.aggregate_baseline_to_network IS 'G4202 设施基准流量聚合到路网单元';

-- ============================================================================
-- 7. 完整基准分析流程（all-in-one）
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.run_baseline_analysis_pipeline(
    p_batch_id VARCHAR(20) DEFAULT NULL
) RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(20);
    v_result TEXT;
    v_mapping_result TEXT;
    v_node_result TEXT;
    v_facility_result TEXT;
    v_network_result TEXT;
BEGIN
    -- 获取批次ID（如未指定则使用最新批次）
    IF p_batch_id IS NULL THEN
        SELECT batch_id INTO v_batch_id
        FROM baseline.baseflow_batch_stat
        WHERE data_type = 'gantry' AND is_latest = TRUE
        LIMIT 1;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    -- 步骤1：门架映射
    SELECT highway.batch_match_gantries_g4202() INTO v_mapping_result;

    -- 步骤2：节点聚合
    SELECT highway.aggregate_baseline_to_nodes(v_batch_id) INTO v_node_result;

    -- 步骤3：设施聚合
    SELECT highway.aggregate_baseline_to_facilities(v_batch_id) INTO v_facility_result;

    -- 步骤4：路网聚合
    SELECT highway.aggregate_baseline_to_network(v_batch_id) INTO v_network_result;

    -- 返回汇总结果
    v_result := format(E'G4202 基准分析流程完成：\n  1. %s\n  2. %s\n  3. %s\n  4. %s',
                       v_mapping_result, v_node_result, v_facility_result, v_network_result);

    RAISE NOTICE '%', v_result;
    RETURN v_result;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.run_baseline_analysis_pipeline IS 'G4202 完整基准分析流程：门架映射 → 节点聚合 → 设施聚合 → 路网聚合';

-- ============================================================================
-- 成功消息
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '✅ 模块① 基准分析模块函数创建成功！';
    RAISE NOTICE '   - highway.get_pattern_type(date)          日期模式判定';
    RAISE NOTICE '   - highway.match_gantry_to_edge(id)         单个门架匹配';
    RAISE NOTICE '   - highway.batch_match_gantries_g4202()     批量门架映射';
    RAISE NOTICE '   - highway.aggregate_baseline_to_nodes(batch) 节点基准聚合';
    RAISE NOTICE '   - highway.aggregate_baseline_to_facilities(batch) 设施基准聚合';
    RAISE NOTICE '   - highway.aggregate_baseline_to_network(batch) 路网基准聚合';
    RAISE NOTICE '   - highway.run_baseline_analysis_pipeline(batch) 完整流程';
    RAISE NOTICE '';
    RAISE NOTICE '快速开始：SELECT highway.run_baseline_analysis_pipeline();';
END $$;
