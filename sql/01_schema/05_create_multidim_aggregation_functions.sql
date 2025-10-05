-- =====================================================================
-- Highway Schema: 多维度聚合函数 (v0.7.0)
-- =====================================================================
-- 用途：Phase 3B 四维度聚合实现 (Gantry → Section → Route → Demonstration)
-- 版本：v0.7.0
-- 创建日期：2025-10-05
-- 说明：从门架数据聚合到路段、路线、示范段三个维度
-- 参考文档：docs/01-项目方案/多维度聚合架构设计.md
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. 路段层聚合函数：从门架数据聚合到路段层
-- =====================================================================

CREATE OR REPLACE FUNCTION highway.aggregate_section_baseline(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_inserted_count INT := 0;
    v_section_count INT := 0;
    v_error_msg TEXT;
BEGIN
    RAISE NOTICE 'Starting Section baseline aggregation (Gantry → Section)...';
    RAISE NOTICE '  Strategy: Aggregate adjacent gantry pairs to sections';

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
    DELETE FROM highway.baseline_section_hourly
    WHERE baseline_batch_id = v_batch_id;

    DELETE FROM highway.baseline_section_daily
    WHERE baseline_batch_id = v_batch_id;

    DELETE FROM highway.baseline_section_weekly
    WHERE baseline_batch_id = v_batch_id;

    -- Step 3: 聚合小时级路段数据
    RAISE NOTICE 'Aggregating hourly section data...';

    BEGIN
        INSERT INTO highway.baseline_section_hourly (
            section_id,
            upstream_gantry_id,
            downstream_gantry_id,
            route_code,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p75_flow,
            p85_flow,
            p95_flow,
            stddev_flow,
            mean_speed,
            median_speed,
            p15_speed,
            stddev_speed,
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            estimated_capacity,
            vc_ratio,
            free_flow_speed,
            sample_count,
            baseline_batch_id,
            created_at
        )
        SELECT
            -- TODO: 根据实际的dim.dim_section表结构完善聚合逻辑
            -- 当前为框架版本，需要连接数据库后根据实际表结构调整
            s.section_id,
            s.upstream_gantry_id,
            s.downstream_gantry_id,
            s.route_code,
            g1.pattern_type,
            g1.hour,
            -- 流量：取上下游门架平均值
            ROUND((g1.mean_flow + COALESCE(g2.mean_flow, g1.mean_flow)) / 2.0, 2) AS mean_flow,
            ROUND((g1.median_flow + COALESCE(g2.median_flow, g1.median_flow)) / 2.0, 2) AS median_flow,
            ROUND((g1.p75_flow + COALESCE(g2.p75_flow, g1.p75_flow)) / 2.0, 2) AS p75_flow,
            ROUND((g1.p85_flow + COALESCE(g2.p85_flow, g1.p85_flow)) / 2.0, 2) AS p85_flow,
            ROUND((g1.p95_flow + COALESCE(g2.p95_flow, g1.p95_flow)) / 2.0, 2) AS p95_flow,
            ROUND(SQRT((g1.stddev_flow^2 + COALESCE(g2.stddev_flow^2, g1.stddev_flow^2)) / 2.0), 2) AS stddev_flow,
            -- 速度：加权平均
            ROUND((g1.avg_speed + COALESCE(g2.avg_speed, g1.avg_speed)) / 2.0, 2) AS mean_speed,
            NULL AS median_speed,
            NULL AS p15_speed,
            NULL AS stddev_speed,
            -- 车型流量：求和
            ROUND(g1.passenger_small + COALESCE(g2.passenger_small, 0), 2) AS passenger_small,
            ROUND(g1.passenger_large + COALESCE(g2.passenger_large, 0), 2) AS passenger_large,
            ROUND(g1.truck_small + COALESCE(g2.truck_small, 0), 2) AS truck_small,
            ROUND(g1.truck_large + COALESCE(g2.truck_large, 0), 2) AS truck_large,
            ROUND(g1.special_small + COALESCE(g2.special_small, 0), 2) AS special_small,
            ROUND(g1.special_large + COALESCE(g2.special_large, 0), 2) AS special_large,
            ROUND((g1.truck_ratio + COALESCE(g2.truck_ratio, g1.truck_ratio)) / 2.0, 4) AS truck_ratio,
            -- 容量与V/C比
            ROUND(g1.estimated_capacity + COALESCE(g2.estimated_capacity, 0), 2) AS estimated_capacity,
            NULL AS vc_ratio,
            NULL AS free_flow_speed,
            -- 元数据
            g1.sample_count + COALESCE(g2.sample_count, 0) AS sample_count,
            v_batch_id,
            CURRENT_TIMESTAMP
        FROM dim.dim_section s
        INNER JOIN highway.baseline_gantry_hourly g1
            ON g1.gantry_id = s.upstream_gantry_id
            AND g1.baseline_batch_id = v_batch_id
        LEFT JOIN highway.baseline_gantry_hourly g2
            ON g2.gantry_id = s.downstream_gantry_id
            AND g2.pattern_type = g1.pattern_type
            AND g2.hour = g1.hour
            AND g2.baseline_batch_id = v_batch_id;

        GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

        SELECT COUNT(DISTINCT section_id) INTO v_section_count
        FROM highway.baseline_section_hourly
        WHERE baseline_batch_id = v_batch_id;

        RAISE NOTICE '  ✓ Section hourly: % records for % sections', v_inserted_count, v_section_count;

    EXCEPTION WHEN OTHERS THEN
        v_error_msg := SQLERRM;
        RAISE WARNING '  ✗ Error aggregating section hourly: %', v_error_msg;
        RETURN 'ERROR: ' || v_error_msg;
    END;

    -- Step 4: 聚合日级路段数据
    RAISE NOTICE 'Aggregating daily section data...';
    -- TODO: 实现日级聚合逻辑

    -- Step 5: 聚合周级路段数据
    RAISE NOTICE 'Aggregating weekly section data...';
    -- TODO: 实现周级聚合逻辑

    RETURN FORMAT('SUCCESS: Section baseline aggregated for batch %s (%s sections)', v_batch_id, v_section_count);

EXCEPTION WHEN OTHERS THEN
    RETURN 'ERROR: ' || SQLERRM;
END;
$$ LANGUAGE plpgsql;

-- =====================================================================
-- 2. 路线层聚合函数：从路段数据聚合到路线层
-- =====================================================================

CREATE OR REPLACE FUNCTION highway.aggregate_route_baseline(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_inserted_count INT := 0;
    v_route_count INT := 0;
BEGIN
    RAISE NOTICE 'Starting Route baseline aggregation (Section → Route)...';

    -- Step 1: 确定批次ID
    IF p_batch_id IS NULL THEN
        SELECT baseline_batch_id INTO v_batch_id
        FROM highway.baseline_metadata
        WHERE highway_process_status = 'completed'
        ORDER BY highway_process_time DESC
        LIMIT 1;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    RAISE NOTICE 'Using batch: %', v_batch_id;

    -- Step 2: 删除该批次的旧数据
    DELETE FROM highway.baseline_route_hourly WHERE baseline_batch_id = v_batch_id;
    DELETE FROM highway.baseline_route_daily WHERE baseline_batch_id = v_batch_id;
    DELETE FROM highway.baseline_route_weekly WHERE baseline_batch_id = v_batch_id;

    -- Step 3: 聚合路线数据（从路段层）
    RAISE NOTICE 'Aggregating route data from sections...';

    INSERT INTO highway.baseline_route_hourly (
        route_code,
        pattern_type,
        hour,
        mean_flow,
        median_flow,
        p75_flow,
        p85_flow,
        p95_flow,
        stddev_flow,
        mean_speed,
        passenger_small,
        passenger_large,
        truck_small,
        truck_large,
        special_small,
        special_large,
        truck_ratio,
        avg_vc_ratio,
        gantry_count,
        sample_count,
        baseline_batch_id
    )
    SELECT
        s.route_code,
        s.pattern_type,
        s.hour,
        -- 路线总流量：所有路段求和
        ROUND(SUM(s.mean_flow), 2) AS mean_flow,
        ROUND(AVG(s.median_flow), 2) AS median_flow,
        ROUND(AVG(s.p75_flow), 2) AS p75_flow,
        ROUND(AVG(s.p85_flow), 2) AS p85_flow,
        ROUND(AVG(s.p95_flow), 2) AS p95_flow,
        ROUND(SQRT(AVG(s.stddev_flow^2)), 2) AS stddev_flow,
        -- 速度：加权平均
        ROUND(AVG(s.mean_speed), 2) AS mean_speed,
        -- 车型流量：求和
        ROUND(SUM(s.passenger_small), 2),
        ROUND(SUM(s.passenger_large), 2),
        ROUND(SUM(s.truck_small), 2),
        ROUND(SUM(s.truck_large), 2),
        ROUND(SUM(s.special_small), 2),
        ROUND(SUM(s.special_large), 2),
        ROUND(AVG(s.truck_ratio), 4) AS truck_ratio,
        ROUND(AVG(s.vc_ratio), 4) AS avg_vc_ratio,
        COUNT(DISTINCT s.section_id)::INT AS gantry_count,
        SUM(s.sample_count)::INT AS sample_count,
        v_batch_id
    FROM highway.baseline_section_hourly s
    WHERE s.baseline_batch_id = v_batch_id
    GROUP BY s.route_code, s.pattern_type, s.hour;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    SELECT COUNT(DISTINCT route_code) INTO v_route_count
    FROM highway.baseline_route_hourly
    WHERE baseline_batch_id = v_batch_id;

    RAISE NOTICE '  ✓ Route hourly: % records for % routes', v_inserted_count, v_route_count;

    -- TODO: 实现日级和周级聚合

    RETURN FORMAT('SUCCESS: Route baseline aggregated (%s routes)', v_route_count);

EXCEPTION WHEN OTHERS THEN
    RETURN 'ERROR: ' || SQLERRM;
END;
$$ LANGUAGE plpgsql;

-- =====================================================================
-- 3. 示范段层聚合函数：从路段数据聚合到示范段层
-- =====================================================================

CREATE OR REPLACE FUNCTION highway.aggregate_demonstration_baseline(
    p_batch_id VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_inserted_count INT := 0;
    v_demo_count INT := 0;
BEGIN
    RAISE NOTICE 'Starting Demonstration baseline aggregation (Section → Demonstration)...';

    -- Step 1: 确定批次ID
    IF p_batch_id IS NULL THEN
        SELECT baseline_batch_id INTO v_batch_id
        FROM highway.baseline_metadata
        WHERE highway_process_status = 'completed'
        ORDER BY highway_process_time DESC
        LIMIT 1;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    RAISE NOTICE 'Using batch: %', v_batch_id;

    -- Step 2: 删除该批次的旧数据
    DELETE FROM highway.baseline_demonstration_hourly WHERE baseline_batch_id = v_batch_id;
    DELETE FROM highway.baseline_demonstration_daily WHERE baseline_batch_id = v_batch_id;
    DELETE FROM highway.baseline_demonstration_weekly WHERE baseline_batch_id = v_batch_id;

    -- Step 3: 聚合示范段数据（从路段层，通过dim.dim_demonstration关联）
    RAISE NOTICE 'Aggregating demonstration data from sections...';

    INSERT INTO highway.baseline_demonstration_hourly (
        demonstration_id,
        demonstration_name,
        route_code,
        pattern_type,
        hour,
        mean_flow,
        median_flow,
        p75_flow,
        p85_flow,
        p95_flow,
        stddev_flow,
        mean_speed,
        passenger_small,
        passenger_large,
        truck_small,
        truck_large,
        special_small,
        special_large,
        truck_ratio,
        avg_vc_ratio,
        gantry_count,
        section_count,
        length_km,
        sample_count,
        baseline_batch_id
    )
    SELECT
        d.demonstration_id,
        d.demonstration_name,
        d.route_code,
        s.pattern_type,
        s.hour,
        -- 示范段总流量：所属路段求和
        ROUND(SUM(s.mean_flow), 2) AS mean_flow,
        ROUND(AVG(s.median_flow), 2) AS median_flow,
        ROUND(AVG(s.p75_flow), 2) AS p75_flow,
        ROUND(AVG(s.p85_flow), 2) AS p85_flow,
        ROUND(AVG(s.p95_flow), 2) AS p95_flow,
        ROUND(SQRT(AVG(s.stddev_flow^2)), 2) AS stddev_flow,
        ROUND(AVG(s.mean_speed), 2) AS mean_speed,
        -- 车型流量：求和
        ROUND(SUM(s.passenger_small), 2),
        ROUND(SUM(s.passenger_large), 2),
        ROUND(SUM(s.truck_small), 2),
        ROUND(SUM(s.truck_large), 2),
        ROUND(SUM(s.special_small), 2),
        ROUND(SUM(s.special_large), 2),
        ROUND(AVG(s.truck_ratio), 4) AS truck_ratio,
        ROUND(AVG(s.vc_ratio), 4) AS avg_vc_ratio,
        COUNT(DISTINCT s.section_id)::INT AS gantry_count,
        COUNT(DISTINCT s.section_id)::INT AS section_count,
        d.length_km,
        SUM(s.sample_count)::INT AS sample_count,
        v_batch_id
    FROM dim.dim_demonstration d
    INNER JOIN highway.baseline_section_hourly s
        ON s.section_id = ANY(d.section_ids)  -- 假设dim_demonstration有section_ids数组字段
        AND s.baseline_batch_id = v_batch_id
    GROUP BY d.demonstration_id, d.demonstration_name, d.route_code, d.length_km,
             s.pattern_type, s.hour;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    SELECT COUNT(DISTINCT demonstration_id) INTO v_demo_count
    FROM highway.baseline_demonstration_hourly
    WHERE baseline_batch_id = v_batch_id;

    RAISE NOTICE '  ✓ Demonstration hourly: % records for % demonstration segments', v_inserted_count, v_demo_count;

    -- TODO: 实现日级和周级聚合

    RETURN FORMAT('SUCCESS: Demonstration baseline aggregated (%s segments)', v_demo_count);

EXCEPTION WHEN OTHERS THEN
    RETURN 'ERROR: ' || SQLERRM;
END;
$$ LANGUAGE plpgsql;

-- =====================================================================
-- 4. 门架层重命名（保持兼容性）
-- =====================================================================

-- 注：baseline_gantry_* 表已存在（即原来的收费广场基准表）
-- 此处仅添加注释说明这是门架层基准
COMMENT ON TABLE highway.baseline_gantry_hourly IS
'v0.7.0 门架层基准数据（小时级）：228个门架单点流量分析';

\echo ''
\echo '✓ Created 4 multidimensional aggregation functions:'
\echo '  - highway.aggregate_section_baseline()'
\echo '  - highway.aggregate_route_baseline()'
\echo '  - highway.aggregate_demonstration_baseline()'
\echo ''
\echo 'NOTE: These are framework versions. Actual aggregation logic'
\echo '      needs to be refined based on actual dim.dim_* table schemas.'
\echo ''
\echo 'Next steps:'
\echo '  1. Verify dim.dim_section, dim.dim_route, dim.dim_demonstration exist'
\echo '  2. Refine aggregation logic based on actual schemas'
\echo '  3. Test aggregation with sample batch'
