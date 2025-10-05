-- =====================================================================
-- Highway Schema: 完整四尺度聚合函数 (Edge → Node → Facility → Network)
-- =====================================================================
-- 用途：Phase 2A 完整多尺度聚合实现
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- 参考文档：docs/03-开发方案/Phase2A-多尺度聚合方案.md
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. Edge层聚合函数：从门架数据聚合到Edge
-- =====================================================================

CREATE OR REPLACE FUNCTION highway.aggregate_edge_baseline(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_inserted_count INT := 0;
    v_edge_count INT := 0;
    v_error_msg TEXT;
BEGIN
    RAISE NOTICE 'Starting Edge baseline aggregation (Gantry → Edge)...';
    RAISE NOTICE '  Mapping strategy: Stake number (priority) + Geographic distance (<100m)';

    -- Step 1: 确定批次ID
    IF p_batch_id IS NULL THEN
        SELECT baseline_batch_id INTO v_batch_id
        FROM highway.baseline_metadata
        WHERE highway_process_status = 'completed'
        ORDER BY highway_process_time DESC
        LIMIT 1;

        IF v_batch_id IS NULL THEN
            RETURN 'ERROR: No completed baseline batch found';
        END IF;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    RAISE NOTICE 'Using batch: %', v_batch_id;

    -- Step 2: 删除该批次的旧数据
    DELETE FROM highway.baseline_edge_hourly
    WHERE baseline_batch_id = v_batch_id;

    -- Step 3: 聚合Edge层基准数据
    RAISE NOTICE 'Aggregating gantry data to edges via v_gantry_edge_mapping...';

    BEGIN
        INSERT INTO highway.baseline_edge_hourly (
            edge_id,
            pattern_type,
            hour,
            from_junction,
            to_junction,
            route_code,
            section_code,
            demonstration_id,
            edge_length,
            start_stake,
            end_stake,
            mean_flow,
            median_flow,
            p75_flow,
            p85_flow,
            p95_flow,
            stddev_flow,
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            avg_speed,
            free_flow_speed,
            estimated_capacity,
            gantry_count,
            sample_count,
            gantry_ids,
            baseline_batch_id,
            created_at
        )
        SELECT
            gem.edge_id,
            g.pattern_type,
            g.hour,
            se.from_junction,
            se.to_junction,
            se.route_code,
            se.section_code,
            se.demonstration_id,
            se.length::NUMERIC(10, 2) AS edge_length,
            se.start_stake,
            se.end_stake,
            -- 流量指标：多门架取平均（同一edge上可能有多个门架）
            ROUND(AVG(g.mean_flow), 2) AS mean_flow,
            ROUND(AVG(g.median_flow), 2) AS median_flow,
            ROUND(AVG(g.p75_flow), 2) AS p75_flow,
            ROUND(AVG(g.p85_flow), 2) AS p85_flow,
            ROUND(AVG(g.p95_flow), 2) AS p95_flow,
            ROUND(SQRT(AVG(g.stddev_flow * g.stddev_flow)), 2) AS stddev_flow,
            -- 车型流量：多门架求和
            ROUND(SUM(g.passenger_small), 2) AS passenger_small,
            ROUND(SUM(g.passenger_large), 2) AS passenger_large,
            ROUND(SUM(g.truck_small), 2) AS truck_small,
            ROUND(SUM(g.truck_large), 2) AS truck_large,
            ROUND(SUM(g.special_small), 2) AS special_small,
            ROUND(SUM(g.special_large), 2) AS special_large,
            -- 货车占比：加权平均
            ROUND(AVG(g.truck_ratio), 4) AS truck_ratio,
            -- 速度
            ROUND(AVG(g.avg_speed), 2) AS avg_speed,
            NULL AS free_flow_speed,  -- 待计算
            -- 容量：多门架求和
            ROUND(SUM(g.estimated_capacity), 2) AS estimated_capacity,
            -- 元数据
            COUNT(DISTINCT g.gantry_id)::INT AS gantry_count,
            SUM(g.sample_count)::INT AS sample_count,
            ARRAY_AGG(DISTINCT g.gantry_id) AS gantry_ids,
            v_batch_id,
            CURRENT_TIMESTAMP
        FROM highway.v_gantry_edge_mapping gem
        INNER JOIN highway.baseline_gantry_hourly g
            ON g.gantry_id = gem.gantry_id
            AND g.baseline_batch_id = v_batch_id
        INNER JOIN dim.sim_network_edges se
            ON se.edge_id = gem.edge_id
        WHERE gem.match_type IN ('stake_match', 'geo_match')  -- 使用桩号或地理匹配
        GROUP BY
            gem.edge_id, g.pattern_type, g.hour,
            se.from_junction, se.to_junction, se.route_code, se.section_code,
            se.demonstration_id, se.length, se.start_stake, se.end_stake
        HAVING COUNT(DISTINCT g.gantry_id) > 0;  -- 至少有1个门架

        GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

        SELECT COUNT(DISTINCT edge_id) INTO v_edge_count
        FROM highway.baseline_edge_hourly
        WHERE baseline_batch_id = v_batch_id;

        RAISE NOTICE '  Edge baseline aggregated: % records for % edges', v_inserted_count, v_edge_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error aggregating edge baseline: %', v_error_msg;
        RETURN 'ERROR: Edge aggregation failed - ' || v_error_msg;
    END;

    -- Step 4: 更新元数据
    UPDATE highway.baseline_metadata
    SET edge_records = v_inserted_count,
        notes = COALESCE(notes || ' ', '') ||
                FORMAT('Phase 2A-Edge: %s records for %s edges. ', v_inserted_count, v_edge_count),
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    RETURN FORMAT(
        'SUCCESS: Edge baseline aggregated for batch %s. Records: %s, Edges: %s',
        v_batch_id, v_inserted_count, v_edge_count
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in aggregate_edge_baseline: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.aggregate_edge_baseline(VARCHAR) IS
'Phase 2A-1: Edge层聚合（门架→Edge，桩号优先+经纬度补充）';

-- =====================================================================
-- 2. Node层聚合函数：从Edge聚合到Node
-- =====================================================================

CREATE OR REPLACE FUNCTION highway.aggregate_node_baseline(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_inserted_count INT := 0;
    v_node_count INT := 0;
    v_error_msg TEXT;
BEGIN
    RAISE NOTICE 'Starting Node baseline aggregation (Edge → Node)...';

    -- Step 1: 确定批次ID
    IF p_batch_id IS NULL THEN
        SELECT baseline_batch_id INTO v_batch_id
        FROM highway.baseline_metadata
        WHERE highway_process_status = 'completed'
        ORDER BY highway_process_time DESC
        LIMIT 1;

        IF v_batch_id IS NULL THEN
            RETURN 'ERROR: No completed baseline batch found';
        END IF;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    RAISE NOTICE 'Using batch: %', v_batch_id;

    -- Step 2: 检查Edge层数据是否存在
    IF NOT EXISTS (
        SELECT 1 FROM highway.baseline_edge_hourly
        WHERE baseline_batch_id = v_batch_id
        LIMIT 1
    ) THEN
        RETURN 'ERROR: No edge baseline data found for batch ' || v_batch_id ||
               '. Please run aggregate_edge_baseline first.';
    END IF;

    -- Step 3: 删除该批次的旧数据
    DELETE FROM highway.baseline_node_hourly
    WHERE baseline_batch_id = v_batch_id;

    -- Step 4: 聚合Node层基准数据
    RAISE NOTICE 'Aggregating edge data to nodes via multiscale_node_units...';

    BEGIN
        INSERT INTO highway.baseline_node_hourly (
            unit_id,
            pattern_type,
            hour,
            unit_name,
            junction_id,
            node_type,
            route_code,
            section_code,
            demonstration_id,
            stake_number,
            in_edge_count,
            out_edge_count,
            total_in_lanes,
            total_out_lanes,
            mean_flow,
            median_flow,
            p75_flow,
            p85_flow,
            p95_flow,
            stddev_flow,
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            avg_speed,
            estimated_capacity,
            edge_count,
            gantry_count,
            baseline_batch_id,
            created_at
        )
        SELECT
            nu.unit_id,
            ph.pattern_type,
            ph.hour,
            nu.unit_name,
            nu.junction_id,
            nu.node_type,
            nu.route_code,
            nu.section_code,
            nu.demonstration_id,
            nu.stake_number,
            nu.in_edge_count,
            nu.out_edge_count,
            nu.total_in_lanes,
            nu.total_out_lanes,
            -- 流量指标：相连边的平均值
            ROUND(AVG(e.mean_flow), 2) AS mean_flow,
            ROUND(AVG(e.median_flow), 2) AS median_flow,
            ROUND(AVG(e.p75_flow), 2) AS p75_flow,
            ROUND(AVG(e.p85_flow), 2) AS p85_flow,
            ROUND(AVG(e.p95_flow), 2) AS p95_flow,
            ROUND(SQRT(AVG(e.stddev_flow * e.stddev_flow)), 2) AS stddev_flow,
            -- 车型流量：相连边求和
            ROUND(SUM(e.passenger_small), 2) AS passenger_small,
            ROUND(SUM(e.passenger_large), 2) AS passenger_large,
            ROUND(SUM(e.truck_small), 2) AS truck_small,
            ROUND(SUM(e.truck_large), 2) AS truck_large,
            ROUND(SUM(e.special_small), 2) AS special_small,
            ROUND(SUM(e.special_large), 2) AS special_large,
            -- 货车占比：加权平均
            ROUND(AVG(e.truck_ratio), 4) AS truck_ratio,
            -- 速度
            ROUND(AVG(e.avg_speed), 2) AS avg_speed,
            -- 容量：相连边求和
            ROUND(SUM(e.estimated_capacity), 2) AS estimated_capacity,
            -- 元数据
            COUNT(DISTINCT e.edge_id)::INT AS edge_count,
            SUM(e.gantry_count)::INT AS gantry_count,
            v_batch_id,
            CURRENT_TIMESTAMP
        FROM dim.multiscale_node_units nu
        CROSS JOIN (
            SELECT DISTINCT pattern_type, hour
            FROM highway.baseline_edge_hourly
            WHERE baseline_batch_id = v_batch_id
        ) ph
        INNER JOIN highway.baseline_edge_hourly e
            ON e.baseline_batch_id = v_batch_id
            AND e.pattern_type = ph.pattern_type
            AND e.hour = ph.hour
            AND e.edge_id = ANY(nu.connected_edge_ids)  -- 使用connected_edge_ids数组匹配
        GROUP BY
            nu.unit_id, ph.pattern_type, ph.hour,
            nu.unit_name, nu.junction_id, nu.node_type,
            nu.route_code, nu.section_code, nu.demonstration_id, nu.stake_number,
            nu.in_edge_count, nu.out_edge_count, nu.total_in_lanes, nu.total_out_lanes
        HAVING COUNT(DISTINCT e.edge_id) > 0;  -- 至少有1条边

        GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

        SELECT COUNT(DISTINCT unit_id) INTO v_node_count
        FROM highway.baseline_node_hourly
        WHERE baseline_batch_id = v_batch_id;

        RAISE NOTICE '  Node baseline aggregated: % records for % nodes', v_inserted_count, v_node_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error aggregating node baseline: %', v_error_msg;
        RETURN 'ERROR: Node aggregation failed - ' || v_error_msg;
    END;

    -- Step 5: 更新元数据
    UPDATE highway.baseline_metadata
    SET node_records = v_inserted_count,
        notes = COALESCE(notes || ' ', '') ||
                FORMAT('Phase 2A-Node: %s records for %s nodes. ', v_inserted_count, v_node_count),
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    RETURN FORMAT(
        'SUCCESS: Node baseline aggregated for batch %s. Records: %s, Nodes: %s',
        v_batch_id, v_inserted_count, v_node_count
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in aggregate_node_baseline: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.aggregate_node_baseline(VARCHAR) IS
'Phase 2A-2: Node层聚合（从Edge层聚合，基于connected_edge_ids）';

-- =====================================================================
-- 3. Facility层聚合函数：从Node+Tollsquare聚合到Facility
-- =====================================================================

CREATE OR REPLACE FUNCTION highway.aggregate_facility_baseline_v2(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_inserted_count INT := 0;
    v_facility_count INT := 0;
    v_tollstation_count INT := 0;
    v_other_facility_count INT := 0;
    v_error_msg TEXT;
BEGIN
    RAISE NOTICE 'Starting Facility baseline aggregation (Node + Tollsquare → Facility)...';
    RAISE NOTICE '  Strategy: Tollsquare for toll_station, Node aggregation for others';

    -- Step 1: 确定批次ID
    IF p_batch_id IS NULL THEN
        SELECT baseline_batch_id INTO v_batch_id
        FROM highway.baseline_metadata
        WHERE highway_process_status = 'completed'
        ORDER BY highway_process_time DESC
        LIMIT 1;

        IF v_batch_id IS NULL THEN
            RETURN 'ERROR: No completed baseline batch found';
        END IF;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    RAISE NOTICE 'Using batch: %', v_batch_id;

    -- Step 2: 检查Node层数据是否存在
    IF NOT EXISTS (
        SELECT 1 FROM highway.baseline_node_hourly
        WHERE baseline_batch_id = v_batch_id
        LIMIT 1
    ) THEN
        RETURN 'ERROR: No node baseline data found for batch ' || v_batch_id ||
               '. Please run aggregate_node_baseline first.';
    END IF;

    -- Step 3: 删除该批次的旧数据
    DELETE FROM highway.baseline_facility_hourly
    WHERE baseline_batch_id = v_batch_id;

    -- Step 4A: 聚合收费站设施（使用收费广场数据）
    RAISE NOTICE 'Aggregating toll_station facilities from tollsquare data...';

    BEGIN
        INSERT INTO highway.baseline_facility_hourly (
            facility_id, facility_type, pattern_type, hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            avg_speed, estimated_capacity, gantry_count,
            baseline_batch_id, created_at
        )
        SELECT
            f.facility_id,
            f.facility_type,
            ph.pattern_type,
            ph.hour,
            -- 流量指标：入口+出口聚合平均
            ROUND((AVG(te.mean_flow) + AVG(tx.mean_flow)) / 2.0, 2) AS mean_flow,
            ROUND((AVG(te.median_flow) + AVG(tx.median_flow)) / 2.0, 2) AS median_flow,
            ROUND((AVG(te.p75_flow) + AVG(tx.p75_flow)) / 2.0, 2) AS p75_flow,
            ROUND((AVG(te.p85_flow) + AVG(tx.p85_flow)) / 2.0, 2) AS p85_flow,
            ROUND((AVG(te.p95_flow) + AVG(tx.p95_flow)) / 2.0, 2) AS p95_flow,
            ROUND(SQRT((AVG(te.stddev_flow * te.stddev_flow) + AVG(tx.stddev_flow * tx.stddev_flow)) / 2.0), 2) AS stddev_flow,
            -- 车型流量：入口+出口求和
            ROUND(SUM(te.passenger_small) + SUM(tx.passenger_small), 2) AS passenger_small,
            ROUND(SUM(te.passenger_large) + SUM(tx.passenger_large), 2) AS passenger_large,
            ROUND(SUM(te.truck_small) + SUM(tx.truck_small), 2) AS truck_small,
            ROUND(SUM(te.truck_large) + SUM(tx.truck_large), 2) AS truck_large,
            ROUND(SUM(te.special_small) + SUM(tx.special_small), 2) AS special_small,
            ROUND(SUM(te.special_large) + SUM(tx.special_large), 2) AS special_large,
            -- 货车占比
            ROUND((AVG(te.truck_ratio) + AVG(tx.truck_ratio)) / 2.0, 4) AS truck_ratio,
            -- 速度和容量
            NULL AS avg_speed,
            NULL AS estimated_capacity,
            -- 元数据
            0 AS gantry_count,
            v_batch_id,
            CURRENT_TIMESTAMP
        FROM dim.multiscale_facility_units f
        CROSS JOIN (
            SELECT DISTINCT pattern_type, hour
            FROM highway.baseline_tollsquare_entry_hourly
            WHERE baseline_batch_id = v_batch_id
        ) ph
        INNER JOIN highway.route_code_mapping rcm
            ON rcm.dim_route_code = f.route_code
            AND rcm.verified = TRUE
        LEFT JOIN highway.baseline_tollsquare_entry_hourly te
            ON te.baseline_batch_id = v_batch_id
            AND te.pattern_type = ph.pattern_type
            AND te.hour = ph.hour
            AND te.square_code LIKE rcm.baseline_code_prefix || '%'
        LEFT JOIN highway.baseline_tollsquare_exit_hourly tx
            ON tx.baseline_batch_id = v_batch_id
            AND tx.pattern_type = ph.pattern_type
            AND tx.hour = ph.hour
            AND tx.square_code LIKE rcm.baseline_code_prefix || '%'
        WHERE f.facility_type = 'toll_station'
        GROUP BY f.facility_id, f.facility_type, ph.pattern_type, ph.hour
        HAVING COUNT(te.square_code) > 0 OR COUNT(tx.square_code) > 0;

        GET DIAGNOSTICS v_tollstation_count = ROW_COUNT;
        RAISE NOTICE '  Toll stations aggregated: % records', v_tollstation_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error aggregating toll_station facilities: %', v_error_msg;
        RETURN 'ERROR: Toll station aggregation failed - ' || v_error_msg;
    END;

    -- Step 4B: 聚合其他设施类型（从Node层聚合）
    RAISE NOTICE 'Aggregating other facilities (service_area, interchange) from node data...';

    BEGIN
        INSERT INTO highway.baseline_facility_hourly (
            facility_id, facility_type, pattern_type, hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            avg_speed, estimated_capacity, gantry_count,
            baseline_batch_id, created_at
        )
        SELECT
            f.facility_id,
            f.facility_type,
            n.pattern_type,
            n.hour,
            -- 流量指标：节点平均
            ROUND(AVG(n.mean_flow), 2) AS mean_flow,
            ROUND(AVG(n.median_flow), 2) AS median_flow,
            ROUND(AVG(n.p75_flow), 2) AS p75_flow,
            ROUND(AVG(n.p85_flow), 2) AS p85_flow,
            ROUND(AVG(n.p95_flow), 2) AS p95_flow,
            ROUND(SQRT(AVG(n.stddev_flow * n.stddev_flow)), 2) AS stddev_flow,
            -- 车型流量：节点求和
            ROUND(SUM(n.passenger_small), 2) AS passenger_small,
            ROUND(SUM(n.passenger_large), 2) AS passenger_large,
            ROUND(SUM(n.truck_small), 2) AS truck_small,
            ROUND(SUM(n.truck_large), 2) AS truck_large,
            ROUND(SUM(n.special_small), 2) AS special_small,
            ROUND(SUM(n.special_large), 2) AS special_large,
            -- 货车占比
            ROUND(AVG(n.truck_ratio), 4) AS truck_ratio,
            -- 速度和容量
            ROUND(AVG(n.avg_speed), 2) AS avg_speed,
            ROUND(SUM(n.estimated_capacity), 2) AS estimated_capacity,
            -- 元数据
            SUM(n.gantry_count)::INT AS gantry_count,
            v_batch_id,
            CURRENT_TIMESTAMP
        FROM dim.multiscale_facility_units f
        INNER JOIN highway.baseline_node_hourly n
            ON n.baseline_batch_id = v_batch_id
            AND n.unit_id = ANY(f.node_ids)  -- 使用node_ids数组匹配
        WHERE f.facility_type IN ('service_area', 'interchange')
        GROUP BY f.facility_id, f.facility_type, n.pattern_type, n.hour
        HAVING COUNT(DISTINCT n.unit_id) > 0;

        GET DIAGNOSTICS v_other_facility_count = ROW_COUNT;
        RAISE NOTICE '  Other facilities aggregated: % records', v_other_facility_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error aggregating other facilities: %', v_error_msg;
        RETURN 'ERROR: Other facility aggregation failed - ' || v_error_msg;
    END;

    -- Step 5: 统计结果
    v_inserted_count := v_tollstation_count + v_other_facility_count;

    SELECT COUNT(DISTINCT facility_id) INTO v_facility_count
    FROM highway.baseline_facility_hourly
    WHERE baseline_batch_id = v_batch_id;

    RAISE NOTICE 'Total facility baseline aggregated: % records for % facilities',
        v_inserted_count, v_facility_count;

    -- Step 6: 更新元数据
    UPDATE highway.baseline_metadata
    SET facility_records = v_inserted_count,
        notes = COALESCE(notes || ' ', '') ||
                FORMAT('Phase 2A-Facility: %s records for %s facilities (Tollsquare: %s, Node: %s). ',
                       v_inserted_count, v_facility_count, v_tollstation_count, v_other_facility_count),
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    RETURN FORMAT(
        'SUCCESS: Facility baseline aggregated for batch %s. Records: %s, Facilities: %s (Tollsquare: %s, Node: %s)',
        v_batch_id, v_inserted_count, v_facility_count, v_tollstation_count, v_other_facility_count
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in aggregate_facility_baseline_v2: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.aggregate_facility_baseline_v2(VARCHAR) IS
'Phase 2A-3: Facility层聚合（收费站用Tollsquare，其他用Node聚合）- 完整四尺度版本';

-- =====================================================================
-- 完成提示
-- =====================================================================
DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE '完整四尺度聚合函数创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建函数：';
    RAISE NOTICE '  1. highway.aggregate_edge_baseline(batch_id)';
    RAISE NOTICE '     - Edge层聚合（门架→Edge）';
    RAISE NOTICE '  2. highway.aggregate_node_baseline(batch_id)';
    RAISE NOTICE '     - Node层聚合（Edge→Node）';
    RAISE NOTICE '  3. highway.aggregate_facility_baseline_v2(batch_id)';
    RAISE NOTICE '     - Facility层聚合（Node+Tollsquare→Facility）';
    RAISE NOTICE '';
    RAISE NOTICE '聚合链：';
    RAISE NOTICE '  Gantry(228) → Edge(20K) → Node(9.5K) → Facility(271) → Network(8)';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  更新 execute_phase2a_aggregation() 主执行函数';
    RAISE NOTICE '========================================';
END $$;
