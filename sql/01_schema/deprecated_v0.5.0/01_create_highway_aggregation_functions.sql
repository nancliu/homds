-- =====================================================================
-- Highway Schema: Phase 2A - 多尺度聚合函数
-- =====================================================================
-- 用途：设施层和路网层基准数据聚合（综合门架+收费广场+OD数据）
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- Phase：2A - 多尺度聚合实现
-- 参考文档：docs/03-开发方案/Phase2A-多尺度聚合方案.md
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. 设施层聚合函数：综合门架层+收费广场数据
-- =====================================================================

-- 函数：aggregate_facility_baseline
-- 作用：从门架层和收费广场基准聚合到设施层
-- 策略：收费站优先使用收费广场数据，其他设施类型使用门架数据
-- 输入：baseline_batch_id（可选，默认使用最新批次）
-- 输出：执行结果消息
CREATE OR REPLACE FUNCTION highway.aggregate_facility_baseline(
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
    RAISE NOTICE 'Starting facility baseline aggregation...';
    RAISE NOTICE '  Strategy: Tollsquare data for toll_station, Gantry data for others';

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
    DELETE FROM highway.baseline_facility_hourly
    WHERE baseline_batch_id = v_batch_id;

    -- Step 3A: 聚合收费站设施（使用收费广场数据）
    RAISE NOTICE 'Aggregating toll_station facilities from tollsquare data...';

    BEGIN
        INSERT INTO highway.baseline_facility_hourly (
            facility_id,
            facility_type,
            pattern_type,
            hour,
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
            gantry_count,
            baseline_batch_id,
            created_at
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
            -- 货车占比：加权平均
            ROUND((AVG(te.truck_ratio) + AVG(tx.truck_ratio)) / 2.0, 4) AS truck_ratio,
            -- 速度和容量（暂无数据，设为NULL）
            NULL AS avg_speed,
            NULL AS estimated_capacity,
            -- 元数据：标记为收费广场数据源（gantry_count=0表示非门架聚合）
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
            -- 使用映射表匹配 square_code
            AND te.square_code LIKE rcm.baseline_code_prefix || '%'
        LEFT JOIN highway.baseline_tollsquare_exit_hourly tx
            ON tx.baseline_batch_id = v_batch_id
            AND tx.pattern_type = ph.pattern_type
            AND tx.hour = ph.hour
            AND tx.square_code LIKE rcm.baseline_code_prefix || '%'
        WHERE f.facility_type = 'toll_station'
        GROUP BY f.facility_id, f.facility_type, ph.pattern_type, ph.hour
        HAVING COUNT(te.square_code) > 0 OR COUNT(tx.square_code) > 0;  -- 至少有入口或出口数据

        GET DIAGNOSTICS v_tollstation_count = ROW_COUNT;
        RAISE NOTICE '  Toll stations aggregated: % records', v_tollstation_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error aggregating toll_station facilities: %', v_error_msg;
        RETURN 'ERROR: Toll station aggregation failed - ' || v_error_msg;
    END;

    -- Step 3B: 聚合其他设施类型（使用门架数据）
    RAISE NOTICE 'Aggregating other facilities (service_area, interchange) from gantry data...';

    BEGIN
        INSERT INTO highway.baseline_facility_hourly (
            facility_id,
            facility_type,
            pattern_type,
            hour,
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
            gantry_count,
            baseline_batch_id,
            created_at
        )
        SELECT
            f.facility_id,
            f.facility_type,
            ph.pattern_type,
            ph.hour,
            -- 流量指标：门架平均
            ROUND(AVG(g.mean_flow), 2) AS mean_flow,
            ROUND(AVG(g.median_flow), 2) AS median_flow,
            ROUND(AVG(g.p75_flow), 2) AS p75_flow,
            ROUND(AVG(g.p85_flow), 2) AS p85_flow,
            ROUND(AVG(g.p95_flow), 2) AS p95_flow,
            ROUND(SQRT(AVG(g.stddev_flow * g.stddev_flow)), 2) AS stddev_flow,
            -- 车型流量：门架求和
            ROUND(SUM(g.passenger_small), 2) AS passenger_small,
            ROUND(SUM(g.passenger_large), 2) AS passenger_large,
            ROUND(SUM(g.truck_small), 2) AS truck_small,
            ROUND(SUM(g.truck_large), 2) AS truck_large,
            ROUND(SUM(g.special_small), 2) AS special_small,
            ROUND(SUM(g.special_large), 2) AS special_large,
            -- 货车占比：加权平均
            ROUND(AVG(g.truck_ratio), 4) AS truck_ratio,
            -- 速度和容量
            ROUND(AVG(g.avg_speed), 2) AS avg_speed,
            ROUND(SUM(g.estimated_capacity), 2) AS estimated_capacity,
            -- 元数据
            COUNT(DISTINCT g.gantry_id)::INT AS gantry_count,
            v_batch_id,
            CURRENT_TIMESTAMP
        FROM dim.multiscale_facility_units f
        CROSS JOIN (
            SELECT DISTINCT pattern_type, hour
            FROM highway.baseline_gantry_hourly
            WHERE baseline_batch_id = v_batch_id
        ) ph
        INNER JOIN highway.route_code_mapping rcm
            ON rcm.dim_route_code = f.route_code
            AND rcm.verified = TRUE
        LEFT JOIN highway.baseline_gantry_hourly g
            ON g.baseline_batch_id = v_batch_id
            AND g.pattern_type = ph.pattern_type
            AND g.hour = ph.hour
            -- 使用映射表匹配 gantry_id
            AND g.gantry_id LIKE rcm.baseline_code_prefix || '%'
        WHERE f.facility_type IN ('service_area', 'interchange')
        GROUP BY f.facility_id, f.facility_type, ph.pattern_type, ph.hour
        HAVING COUNT(DISTINCT g.gantry_id) > 0;  -- 至少有1个门架

        GET DIAGNOSTICS v_other_facility_count = ROW_COUNT;
        RAISE NOTICE '  Other facilities aggregated: % records', v_other_facility_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error aggregating other facilities: %', v_error_msg;
        RETURN 'ERROR: Other facility aggregation failed - ' || v_error_msg;
    END;

    -- Step 4: 统计结果
    v_inserted_count := v_tollstation_count + v_other_facility_count;

    SELECT COUNT(DISTINCT facility_id) INTO v_facility_count
    FROM highway.baseline_facility_hourly
    WHERE baseline_batch_id = v_batch_id;

    RAISE NOTICE 'Total facility baseline aggregated: % records for % facilities',
        v_inserted_count, v_facility_count;

    -- Step 5: 更新元数据
    UPDATE highway.baseline_metadata
    SET facility_records = v_inserted_count,
        notes = COALESCE(notes || ' ', '') ||
                FORMAT('Phase 2A: Facility aggregation completed (%s facilities, %s from tollsquare, %s from gantry).',
                       v_facility_count, v_tollstation_count, v_other_facility_count),
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    RETURN FORMAT(
        'SUCCESS: Facility baseline aggregated for batch %s. Records: %s, Facilities: %s (Tollsquare: %s, Gantry: %s)',
        v_batch_id, v_inserted_count, v_facility_count, v_tollstation_count, v_other_facility_count
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in aggregate_facility_baseline: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.aggregate_facility_baseline(VARCHAR) IS
'Phase 2A: 设施层聚合（收费站用收费广场数据，其他用门架数据）';

-- =====================================================================
-- 2. 路网层聚合函数：从设施层聚合到路网层
-- =====================================================================

-- 函数：aggregate_network_baseline
-- 作用：从设施层基准数据聚合到路网层（基于 dim.multiscale_network_units）
-- 输入：baseline_batch_id（可选，默认使用最新批次）
-- 输出：执行结果消息
CREATE OR REPLACE FUNCTION highway.aggregate_network_baseline(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_inserted_count INT := 0;
    v_network_count INT := 0;
    v_error_msg TEXT;
BEGIN
    RAISE NOTICE 'Starting network baseline aggregation...';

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

    -- Step 2: 检查设施层数据是否存在
    IF NOT EXISTS (
        SELECT 1 FROM highway.baseline_facility_hourly
        WHERE baseline_batch_id = v_batch_id
        LIMIT 1
    ) THEN
        RETURN 'ERROR: No facility baseline data found for batch ' || v_batch_id ||
               '. Please run aggregate_facility_baseline first.';
    END IF;

    -- Step 3: 删除该批次的旧数据
    DELETE FROM highway.baseline_network_hourly
    WHERE baseline_batch_id = v_batch_id;

    -- Step 4: 聚合路网层基准数据
    RAISE NOTICE 'Aggregating network baseline data from facility layer...';

    BEGIN
        INSERT INTO highway.baseline_network_hourly (
            network_id,
            network_name,
            pattern_type,
            hour,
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
            avg_capacity_utilization,
            total_estimated_capacity,
            facility_count,
            gantry_count,
            baseline_batch_id,
            created_at
        )
        SELECT
            n.network_id,
            n.network_name,
            ph.pattern_type,
            ph.hour,
            -- 流量指标：取平均（反映路网平均流量水平）
            ROUND(AVG(f.mean_flow), 2) AS mean_flow,
            ROUND(AVG(f.median_flow), 2) AS median_flow,
            ROUND(AVG(f.p75_flow), 2) AS p75_flow,
            ROUND(AVG(f.p85_flow), 2) AS p85_flow,
            ROUND(AVG(f.p95_flow), 2) AS p95_flow,
            ROUND(SQRT(AVG(f.stddev_flow * f.stddev_flow)), 2) AS stddev_flow,
            -- 车型流量：求和（反映路网总流量）
            ROUND(SUM(f.passenger_small), 2) AS passenger_small,
            ROUND(SUM(f.passenger_large), 2) AS passenger_large,
            ROUND(SUM(f.truck_small), 2) AS truck_small,
            ROUND(SUM(f.truck_large), 2) AS truck_large,
            ROUND(SUM(f.special_small), 2) AS passenger_small,
            ROUND(SUM(f.special_large), 2) AS special_large,
            -- 货车占比：加权平均
            ROUND(AVG(f.truck_ratio), 4) AS truck_ratio,
            -- 速度：取平均
            ROUND(AVG(f.avg_speed), 2) AS avg_speed,
            -- 容量利用率：P85流量 / 总容量
            ROUND(
                AVG(f.p85_flow) / NULLIF(SUM(f.estimated_capacity), 0),
                4
            ) AS avg_capacity_utilization,
            -- 总容量：求和
            ROUND(SUM(f.estimated_capacity), 2) AS total_estimated_capacity,
            -- 元数据
            COUNT(DISTINCT f.facility_id)::INT AS facility_count,
            SUM(f.gantry_count)::INT AS gantry_count,
            v_batch_id,
            CURRENT_TIMESTAMP
        FROM dim.multiscale_network_units n
        CROSS JOIN (
            SELECT DISTINCT pattern_type, hour
            FROM highway.baseline_facility_hourly
            WHERE baseline_batch_id = v_batch_id
        ) ph
        INNER JOIN highway.baseline_facility_hourly f
            ON f.baseline_batch_id = v_batch_id
            AND f.pattern_type = ph.pattern_type
            AND f.hour = ph.hour
            AND f.facility_id = ANY(n.facility_ids)  -- 使用 facility_ids 数组匹配
        GROUP BY n.network_id, n.network_name, ph.pattern_type, ph.hour
        HAVING COUNT(DISTINCT f.facility_id) > 0;  -- 至少有1个设施

        GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

        SELECT COUNT(DISTINCT network_id) INTO v_network_count
        FROM highway.baseline_network_hourly
        WHERE baseline_batch_id = v_batch_id;

        RAISE NOTICE 'Network baseline aggregated: % records for % networks',
            v_inserted_count, v_network_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error aggregating network baseline: %', v_error_msg;
        RETURN 'ERROR: Network aggregation failed - ' || v_error_msg;
    END;

    -- Step 5: 更新元数据
    UPDATE highway.baseline_metadata
    SET network_records = v_inserted_count,
        notes = COALESCE(notes || ' ', '') ||
                FORMAT('Phase 2A: Network aggregation completed (%s networks).', v_network_count),
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    RETURN FORMAT(
        'SUCCESS: Network baseline aggregated for batch %s. Records: %s, Networks: %s',
        v_batch_id, v_inserted_count, v_network_count
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in aggregate_network_baseline: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.aggregate_network_baseline(VARCHAR) IS
'Phase 2A: 路网层聚合（从设施层聚合，基于 dim.multiscale_network_units）';

-- =====================================================================
-- 3. 补充 holiday_free 模式数据
-- =====================================================================

-- 函数：supplement_holiday_free_baseline
-- 作用：补充缺失的 holiday_free 模式基准数据（使用 workday 数据作为初始值）
-- 策略：节假日免费通行时，流量模式接近工作日（出行需求高）
-- 输入：baseline_batch_id（可选，默认使用最新批次）
-- 输出：执行结果消息
CREATE OR REPLACE FUNCTION highway.supplement_holiday_free_baseline(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_gantry_inserted INT := 0;
    v_edge_inserted INT := 0;
    v_node_inserted INT := 0;
    v_facility_inserted INT := 0;
    v_network_inserted INT := 0;
    v_error_msg TEXT;
BEGIN
    RAISE NOTICE 'Starting holiday_free baseline supplementation (ALL 5 layers)...';
    RAISE NOTICE '  Strategy: Use workday data as holiday_free initial value';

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

    -- Step 2: 补充门架层 holiday_free 数据
    RAISE NOTICE 'Supplementing gantry layer...';
    BEGIN
        INSERT INTO highway.baseline_gantry_hourly (
            gantry_id, pattern_type, hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            avg_speed, estimated_capacity,
            sample_count, baseline_batch_id, created_at
        )
        SELECT
            gantry_id,
            'holiday_free' AS pattern_type,  -- 新模式
            hour,
            mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            avg_speed, estimated_capacity,
            0 AS sample_count,  -- 标记为补充数据
            baseline_batch_id,
            CURRENT_TIMESTAMP
        FROM highway.baseline_gantry_hourly
        WHERE baseline_batch_id = v_batch_id
          AND pattern_type = 'workday'  -- 使用 workday 数据
          AND NOT EXISTS (
              -- 避免重复插入
              SELECT 1 FROM highway.baseline_gantry_hourly hf
              WHERE hf.gantry_id = baseline_gantry_hourly.gantry_id
                AND hf.pattern_type = 'holiday_free'
                AND hf.hour = baseline_gantry_hourly.hour
                AND hf.baseline_batch_id = v_batch_id
          );

        GET DIAGNOSTICS v_gantry_inserted = ROW_COUNT;
        RAISE NOTICE '  Gantry holiday_free records supplemented: %', v_gantry_inserted;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING 'Error supplementing gantry holiday_free: %', v_error_msg;
    END;

    -- Step 3: 补充Edge层 holiday_free 数据
    IF EXISTS (SELECT 1 FROM highway.baseline_edge_hourly WHERE baseline_batch_id = v_batch_id LIMIT 1) THEN
        RAISE NOTICE 'Supplementing edge layer...';
        BEGIN
            INSERT INTO highway.baseline_edge_hourly (
                edge_id, pattern_type, hour,
                from_junction, to_junction, route_code, section_code, demonstration_id,
                edge_length, start_stake, end_stake,
                mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
                passenger_small, passenger_large, truck_small, truck_large,
                special_small, special_large, truck_ratio,
                avg_speed, free_flow_speed, estimated_capacity,
                gantry_count, sample_count, gantry_ids,
                baseline_batch_id, created_at
            )
            SELECT
                edge_id,
                'holiday_free' AS pattern_type,
                hour,
                from_junction, to_junction, route_code, section_code, demonstration_id,
                edge_length, start_stake, end_stake,
                mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
                passenger_small, passenger_large, truck_small, truck_large,
                special_small, special_large, truck_ratio,
                avg_speed, free_flow_speed, estimated_capacity,
                gantry_count,
                0 AS sample_count,  -- 标记为补充数据
                gantry_ids,
                baseline_batch_id,
                CURRENT_TIMESTAMP
            FROM highway.baseline_edge_hourly
            WHERE baseline_batch_id = v_batch_id
              AND pattern_type = 'workday'
              AND NOT EXISTS (
                  SELECT 1 FROM highway.baseline_edge_hourly he
                  WHERE he.edge_id = baseline_edge_hourly.edge_id
                    AND he.pattern_type = 'holiday_free'
                    AND he.hour = baseline_edge_hourly.hour
                    AND he.baseline_batch_id = v_batch_id
              );

            GET DIAGNOSTICS v_edge_inserted = ROW_COUNT;
            RAISE NOTICE '  Edge holiday_free records supplemented: %', v_edge_inserted;

        EXCEPTION WHEN OTHERS THEN
            v_error_msg := SQLERRM;
            RAISE WARNING 'Error supplementing edge holiday_free: %', v_error_msg;
        END;
    END IF;

    -- Step 4: 补充Node层 holiday_free 数据
    IF EXISTS (SELECT 1 FROM highway.baseline_node_hourly WHERE baseline_batch_id = v_batch_id LIMIT 1) THEN
        RAISE NOTICE 'Supplementing node layer...';
        BEGIN
            INSERT INTO highway.baseline_node_hourly (
                unit_id, pattern_type, hour,
                unit_name, junction_id, node_type, route_code, section_code, demonstration_id,
                stake_number, in_edge_count, out_edge_count, total_in_lanes, total_out_lanes,
                mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
                passenger_small, passenger_large, truck_small, truck_large,
                special_small, special_large, truck_ratio,
                avg_speed, estimated_capacity,
                edge_count, gantry_count,
                baseline_batch_id, created_at
            )
            SELECT
                unit_id,
                'holiday_free' AS pattern_type,
                hour,
                unit_name, junction_id, node_type, route_code, section_code, demonstration_id,
                stake_number, in_edge_count, out_edge_count, total_in_lanes, total_out_lanes,
                mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
                passenger_small, passenger_large, truck_small, truck_large,
                special_small, special_large, truck_ratio,
                avg_speed, estimated_capacity,
                edge_count, gantry_count,
                baseline_batch_id,
                CURRENT_TIMESTAMP
            FROM highway.baseline_node_hourly
            WHERE baseline_batch_id = v_batch_id
              AND pattern_type = 'workday'
              AND NOT EXISTS (
                  SELECT 1 FROM highway.baseline_node_hourly hn
                  WHERE hn.unit_id = baseline_node_hourly.unit_id
                    AND hn.pattern_type = 'holiday_free'
                    AND hn.hour = baseline_node_hourly.hour
                    AND hn.baseline_batch_id = v_batch_id
              );

            GET DIAGNOSTICS v_node_inserted = ROW_COUNT;
            RAISE NOTICE '  Node holiday_free records supplemented: %', v_node_inserted;

        EXCEPTION WHEN OTHERS THEN
            v_error_msg := SQLERRM;
            RAISE WARNING 'Error supplementing node holiday_free: %', v_error_msg;
        END;
    END IF;

    -- Step 5: 补充设施层 holiday_free 数据
    IF EXISTS (SELECT 1 FROM highway.baseline_facility_hourly WHERE baseline_batch_id = v_batch_id LIMIT 1) THEN
        RAISE NOTICE 'Supplementing facility layer...';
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
                facility_id, facility_type,
                'holiday_free' AS pattern_type,
                hour,
                mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
                passenger_small, passenger_large, truck_small, truck_large,
                special_small, special_large, truck_ratio,
                avg_speed, estimated_capacity, gantry_count,
                baseline_batch_id,
                CURRENT_TIMESTAMP
            FROM highway.baseline_facility_hourly
            WHERE baseline_batch_id = v_batch_id
              AND pattern_type = 'workday'
              AND NOT EXISTS (
                  SELECT 1 FROM highway.baseline_facility_hourly hf
                  WHERE hf.facility_id = baseline_facility_hourly.facility_id
                    AND hf.pattern_type = 'holiday_free'
                    AND hf.hour = baseline_facility_hourly.hour
                    AND hf.baseline_batch_id = v_batch_id
              );

            GET DIAGNOSTICS v_facility_inserted = ROW_COUNT;
            RAISE NOTICE '  Facility holiday_free records supplemented: %', v_facility_inserted;

        EXCEPTION WHEN OTHERS THEN
            v_error_msg := SQLERRM;
            RAISE WARNING 'Error supplementing facility holiday_free: %', v_error_msg;
        END;
    END IF;

    -- Step 6: 补充路网层 holiday_free 数据
    IF EXISTS (SELECT 1 FROM highway.baseline_network_hourly WHERE baseline_batch_id = v_batch_id LIMIT 1) THEN
        RAISE NOTICE 'Supplementing network layer...';
        BEGIN
            INSERT INTO highway.baseline_network_hourly (
                network_id, network_name, pattern_type, hour,
                mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
                passenger_small, passenger_large, truck_small, truck_large,
                special_small, special_large, truck_ratio,
                avg_speed, avg_capacity_utilization, total_estimated_capacity,
                facility_count, gantry_count,
                baseline_batch_id, created_at
            )
            SELECT
                network_id, network_name,
                'holiday_free' AS pattern_type,
                hour,
                mean_flow, median_flow, p75_flow, p85_flow, p95_flow, stddev_flow,
                passenger_small, passenger_large, truck_small, truck_large,
                special_small, special_large, truck_ratio,
                avg_speed, avg_capacity_utilization, total_estimated_capacity,
                facility_count, gantry_count,
                baseline_batch_id,
                CURRENT_TIMESTAMP
            FROM highway.baseline_network_hourly
            WHERE baseline_batch_id = v_batch_id
              AND pattern_type = 'workday'
              AND NOT EXISTS (
                  SELECT 1 FROM highway.baseline_network_hourly hn
                  WHERE hn.network_id = baseline_network_hourly.network_id
                    AND hn.pattern_type = 'holiday_free'
                    AND hn.hour = baseline_network_hourly.hour
                    AND hn.baseline_batch_id = v_batch_id
              );

            GET DIAGNOSTICS v_network_inserted = ROW_COUNT;
            RAISE NOTICE '  Network holiday_free records supplemented: %', v_network_inserted;

        EXCEPTION WHEN OTHERS THEN
            v_error_msg := SQLERRM;
            RAISE WARNING 'Error supplementing network holiday_free: %', v_error_msg;
        END;
    END IF;

    -- Step 7: 更新元数据
    UPDATE highway.baseline_metadata
    SET missing_holiday_free_count = 0,  -- 已补充
        notes = COALESCE(notes || ' ', '') ||
                FORMAT('Phase 2A+: holiday_free supplemented (Gantry: %s, Edge: %s, Node: %s, Facility: %s, Network: %s).',
                       v_gantry_inserted, v_edge_inserted, v_node_inserted, v_facility_inserted, v_network_inserted),
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    RETURN FORMAT(
        'SUCCESS: holiday_free baseline supplemented for batch %s. Gantry: %s, Edge: %s, Node: %s, Facility: %s, Network: %s',
        v_batch_id, v_gantry_inserted, v_edge_inserted, v_node_inserted, v_facility_inserted, v_network_inserted
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in supplement_holiday_free_baseline: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.supplement_holiday_free_baseline(VARCHAR) IS
'Phase 2A: 补充 holiday_free 模式（使用 workday 作为初始值）';

-- =====================================================================
-- 4. 完整的 Phase 2A 执行函数（一键执行）
-- =====================================================================

-- 函数：execute_phase2a_aggregation
-- 作用：执行完整的 Phase 2A 聚合流程（设施层 → 路网层 → holiday_free补充）
-- 输入：baseline_batch_id（可选，默认使用最新批次）
-- 输出：执行结果消息
CREATE OR REPLACE FUNCTION highway.execute_phase2a_aggregation(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_result TEXT;
    v_error_msg TEXT;
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Starting Phase 2A: 多尺度聚合流程';
    RAISE NOTICE '========================================';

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

    -- Step 2: 设施层聚合
    RAISE NOTICE '----------------------------------------';
    RAISE NOTICE 'Step 1/3: 设施层聚合';
    RAISE NOTICE '----------------------------------------';

    SELECT highway.aggregate_facility_baseline(v_batch_id) INTO v_result;
    RAISE NOTICE '%', v_result;

    IF v_result LIKE 'ERROR:%' THEN
        RETURN v_result;
    END IF;

    -- Step 3: 路网层聚合
    RAISE NOTICE '----------------------------------------';
    RAISE NOTICE 'Step 2/3: 路网层聚合';
    RAISE NOTICE '----------------------------------------';

    SELECT highway.aggregate_network_baseline(v_batch_id) INTO v_result;
    RAISE NOTICE '%', v_result;

    IF v_result LIKE 'ERROR:%' THEN
        RETURN v_result;
    END IF;

    -- Step 4: 补充 holiday_free 模式
    RAISE NOTICE '----------------------------------------';
    RAISE NOTICE 'Step 3/3: 补充 holiday_free 模式';
    RAISE NOTICE '----------------------------------------';

    SELECT highway.supplement_holiday_free_baseline(v_batch_id) INTO v_result;
    RAISE NOTICE '%', v_result;

    IF v_result LIKE 'ERROR:%' THEN
        RETURN v_result;
    END IF;

    -- Step 5: 更新元数据状态
    UPDATE highway.baseline_metadata
    SET notes = COALESCE(notes || ' ', '') || 'Phase 2A: 多尺度聚合完成（设施层+路网层+holiday_free）。',
        data_quality_score = CASE
            WHEN facility_records >= 10000 AND network_records >= 500 THEN 98.0
            WHEN facility_records >= 5000 AND network_records >= 300 THEN 90.0
            ELSE 80.0
        END,
        updated_at = CURRENT_TIMESTAMP
    WHERE baseline_batch_id = v_batch_id;

    RAISE NOTICE '========================================';
    RAISE NOTICE 'Phase 2A 完成！';
    RAISE NOTICE '========================================';

    -- 返回汇总信息
    RETURN FORMAT(
        'SUCCESS: Phase 2A completed for batch %s. Check v_baseline_summary for details. ' ||
        'Facility records: %s, Network records: %s, Quality score: %s',
        v_batch_id,
        (SELECT facility_records FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id),
        (SELECT network_records FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id),
        (SELECT data_quality_score FROM highway.baseline_metadata WHERE baseline_batch_id = v_batch_id)
    );

EXCEPTION WHEN OTHERS THEN
    v_error_msg := SQLERRM;
    RAISE WARNING 'Unexpected error in execute_phase2a_aggregation: %', v_error_msg;
    RETURN 'ERROR: Unexpected error - ' || v_error_msg;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.execute_phase2a_aggregation(VARCHAR) IS
'Phase 2A: 一键执行多尺度聚合流程（设施层 → 路网层 → holiday_free补充）';

-- =====================================================================
-- 测试查询示例
-- =====================================================================

-- 示例 1: 执行完整的 Phase 2A 流程（推荐）⭐
-- SELECT highway.execute_phase2a_aggregation();

-- 示例 2: 单独执行各步骤（调试用）
-- SELECT highway.aggregate_facility_baseline();
-- SELECT highway.aggregate_network_baseline();
-- SELECT highway.supplement_holiday_free_baseline();

-- 示例 3: 查看聚合结果统计
-- SELECT * FROM highway.v_baseline_summary;

-- 示例 4: 检查设施层数据
-- SELECT facility_type, pattern_type, COUNT(*) as records, COUNT(DISTINCT facility_id) as facilities
-- FROM highway.baseline_facility_hourly
-- GROUP BY facility_type, pattern_type
-- ORDER BY facility_type, pattern_type;

-- 示例 5: 检查路网层数据
-- SELECT network_id, network_name, pattern_type,
--        ROUND(AVG(mean_flow), 2) as avg_flow,
--        ROUND(AVG(avg_capacity_utilization), 4) as avg_util,
--        AVG(facility_count) as avg_facilities
-- FROM highway.baseline_network_hourly
-- GROUP BY network_id, network_name, pattern_type
-- ORDER BY network_id, pattern_type;

-- 示例 6: 验证模式覆盖（应该有4种）
-- SELECT 'Gantry' as layer, pattern_type, COUNT(*) as records
-- FROM highway.baseline_gantry_hourly GROUP BY pattern_type
-- UNION ALL
-- SELECT 'Facility', pattern_type, COUNT(*)
-- FROM highway.baseline_facility_hourly GROUP BY pattern_type
-- UNION ALL
-- SELECT 'Network', pattern_type, COUNT(*)
-- FROM highway.baseline_network_hourly GROUP BY pattern_type
-- ORDER BY layer, pattern_type;

-- =====================================================================
-- 完成提示
-- =====================================================================
DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Phase 2A 聚合函数创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建函数：';
    RAISE NOTICE '  1. highway.aggregate_facility_baseline(batch_id)';
    RAISE NOTICE '     - 设施层聚合（收费站用收费广场数据，其他用门架数据）';
    RAISE NOTICE '  2. highway.aggregate_network_baseline(batch_id)';
    RAISE NOTICE '     - 路网层聚合（从设施层聚合）';
    RAISE NOTICE '  3. highway.supplement_holiday_free_baseline(batch_id)';
    RAISE NOTICE '     - 补充 holiday_free 模式（使用 workday 数据）';
    RAISE NOTICE '  4. highway.execute_phase2a_aggregation(batch_id) ⭐主函数';
    RAISE NOTICE '     - 一键执行完整流程';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  执行: SELECT highway.execute_phase2a_aggregation();';
    RAISE NOTICE '  查看: SELECT * FROM highway.v_baseline_summary;';
    RAISE NOTICE '========================================';
END $$;
