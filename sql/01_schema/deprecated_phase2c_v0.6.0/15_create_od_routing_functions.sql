-- =====================================================
-- 15_create_od_routing_functions.sql
-- OD路径计算与指标更新函数
-- =====================================================
-- 版本: v0.7.0
-- 作者: HOMDS Team
-- 日期: 2025-10-05
-- =====================================================

-- 功能：
-- 1. 计算Top-3000高流量OD对的路径
-- 2. 基于sim_network_edges计算路径距离
-- 3. 计算通行时间统计指标
-- 4. 更新baseline_od_hourly表的路径和时间字段

-- =====================================================
-- Step 1: 创建OD路径扩展字段
-- =====================================================

-- 检查并添加路径相关字段到baseline_od_hourly
DO $$
BEGIN
    -- 路径距离（公里）
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'highway'
        AND table_name = 'baseline_od_hourly'
        AND column_name = 'route_distance_km'
    ) THEN
        ALTER TABLE highway.baseline_od_hourly
        ADD COLUMN route_distance_km NUMERIC(10,2);
        RAISE NOTICE '已添加字段: route_distance_km';
    END IF;

    -- 路径边缘列表（JSON数组）
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'highway'
        AND table_name = 'baseline_od_hourly'
        AND column_name = 'route_edges'
    ) THEN
        ALTER TABLE highway.baseline_od_hourly
        ADD COLUMN route_edges JSONB;
        RAISE NOTICE '已添加字段: route_edges';
    END IF;

    -- 路径跳数
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'highway'
        AND table_name = 'baseline_od_hourly'
        AND column_name = 'route_hops'
    ) THEN
        ALTER TABLE highway.baseline_od_hourly
        ADD COLUMN route_hops INTEGER;
        RAISE NOTICE '已添加字段: route_hops';
    END IF;

    -- 估算自由流通行时间（分钟）- 基于距离和自由流速度
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'highway'
        AND table_name = 'baseline_od_hourly'
        AND column_name = 'estimated_free_flow_time'
    ) THEN
        ALTER TABLE highway.baseline_od_hourly
        ADD COLUMN estimated_free_flow_time NUMERIC(10,2);
        RAISE NOTICE '已添加字段: estimated_free_flow_time';
    END IF;

    -- 路径计算时间戳
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'highway'
        AND table_name = 'baseline_od_hourly'
        AND column_name = 'route_calculated_at'
    ) THEN
        ALTER TABLE highway.baseline_od_hourly
        ADD COLUMN route_calculated_at TIMESTAMP;
        RAISE NOTICE '已添加字段: route_calculated_at';
    END IF;
END $$;

-- =====================================================
-- Step 2: 创建Top-3000 OD对视图
-- =====================================================

DROP VIEW IF EXISTS highway.v_top3000_od_pairs CASCADE;

CREATE VIEW highway.v_top3000_od_pairs AS
WITH od_total_flow AS (
    SELECT
        origin_id,
        destination_id,
        SUM(mean_flow) as total_flow,
        COUNT(DISTINCT pattern_type) as pattern_count,
        MAX(baseline_batch_id) as latest_batch
    FROM highway.baseline_od_hourly
    GROUP BY origin_id, destination_id
)
SELECT
    ROW_NUMBER() OVER (ORDER BY total_flow DESC) as rank,
    origin_id,
    destination_id,
    origin_id || '_' || destination_id as od_pair_key,
    total_flow,
    pattern_count,
    latest_batch
FROM od_total_flow
ORDER BY total_flow DESC
LIMIT 3000;

COMMENT ON VIEW highway.v_top3000_od_pairs IS 'Top-3000高流量OD对（用于路径计算优先级）';

-- =====================================================
-- Step 3: 创建基于地理距离的估算函数
-- =====================================================

CREATE OR REPLACE FUNCTION highway.calculate_od_route_distance(
    p_origin_id VARCHAR,
    p_destination_id VARCHAR
)
RETURNS TABLE (
    distance_km NUMERIC,
    hop_count INTEGER,
    edge_path JSONB
) AS $$
DECLARE
    v_origin_geom GEOMETRY;
    v_dest_geom GEOMETRY;
    v_straight_distance NUMERIC;
    v_route_distance NUMERIC;
    v_detour_factor NUMERIC := 1.3;  -- 绕行系数：实际路径通常是直线距离的1.3倍
    v_hop_count INTEGER;
BEGIN
    -- 方法1：尝试从门架点位表获取几何信息
    SELECT geom INTO v_origin_geom
    FROM dim.point_gantry
    WHERE gantry_id = p_origin_id
    LIMIT 1;

    SELECT geom INTO v_dest_geom
    FROM dim.point_gantry
    WHERE gantry_id = p_destination_id
    LIMIT 1;

    -- 如果找到了两个点的几何信息
    IF v_origin_geom IS NOT NULL AND v_dest_geom IS NOT NULL THEN
        -- 计算球面距离（单位：米）
        v_straight_distance := ST_Distance(
            v_origin_geom::geography,
            v_dest_geom::geography
        ) / 1000.0;  -- 转换为公里

        -- 应用绕行系数估算实际路径距离
        v_route_distance := ROUND(v_straight_distance * v_detour_factor, 2);

        -- 估算跳数：假设平均每个路段5km
        v_hop_count := CEIL(v_route_distance / 5.0)::INTEGER;

        -- 返回估算结果
        RETURN QUERY SELECT
            v_route_distance,
            v_hop_count,
            jsonb_build_object(
                'method', 'geo_distance_estimate',
                'straight_distance_km', ROUND(v_straight_distance, 2),
                'detour_factor', v_detour_factor,
                'origin_id', p_origin_id,
                'destination_id', p_destination_id
            );
        RETURN;
    END IF;

    -- 方法2：基于实际通行时间反推距离（如果有数据）
    SELECT
        CASE
            WHEN AVG(avg_travel_time) > 0 THEN
                ROUND(AVG(avg_travel_time) / 60.0 * 100.0, 2)  -- 假设100km/h平均速度
            ELSE NULL
        END,
        10  -- 默认10跳
    INTO v_route_distance, v_hop_count
    FROM highway.baseline_od_hourly
    WHERE origin_id = p_origin_id
      AND destination_id = p_destination_id
      AND avg_travel_time IS NOT NULL
      AND avg_travel_time > 0;

    IF v_route_distance IS NOT NULL THEN
        RETURN QUERY SELECT
            v_route_distance,
            v_hop_count,
            jsonb_build_object(
                'method', 'travel_time_backtrack',
                'assumed_speed_kmh', 100
            );
        RETURN;
    END IF;

    -- 如果所有方法都失败，返回NULL
    RETURN QUERY SELECT NULL::NUMERIC, NULL::INTEGER, NULL::JSONB;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION highway.calculate_od_route_distance IS '计算OD对的路径距离（基于地理距离估算或通行时间反推）';

-- =====================================================
-- Step 4: 创建OD指标批量更新函数
-- =====================================================

CREATE OR REPLACE FUNCTION highway.update_od_routing_metrics(
    p_limit INTEGER DEFAULT 3000,
    p_free_flow_speed NUMERIC DEFAULT 100.0  -- 默认自由流速度100km/h
)
RETURNS TABLE (
    processed_count INTEGER,
    success_count INTEGER,
    failed_count INTEGER,
    avg_distance_km NUMERIC,
    avg_hops NUMERIC
) AS $$
DECLARE
    v_processed INTEGER := 0;
    v_success INTEGER := 0;
    v_failed INTEGER := 0;
    v_total_distance NUMERIC := 0;
    v_total_hops INTEGER := 0;

    rec RECORD;
    route_result RECORD;
BEGIN
    RAISE NOTICE '开始计算Top-%高流量OD对的路径指标...', p_limit;

    -- 遍历Top-N OD对
    FOR rec IN (
        SELECT origin_id, destination_id, od_pair_key, rank
        FROM highway.v_top3000_od_pairs
        WHERE rank <= p_limit
    ) LOOP
        v_processed := v_processed + 1;

        -- 每100条记录报告一次进度
        IF v_processed % 100 = 0 THEN
            RAISE NOTICE '已处理: % / %, 成功: %, 失败: %',
                v_processed, p_limit, v_success, v_failed;
        END IF;

        -- 计算路径
        BEGIN
            SELECT * INTO route_result
            FROM highway.calculate_od_route_distance(rec.origin_id, rec.destination_id);

            -- 如果成功计算出路径
            IF route_result.distance_km IS NOT NULL THEN
                -- 更新OD基准表
                UPDATE highway.baseline_od_hourly
                SET
                    route_distance_km = route_result.distance_km,
                    route_edges = route_result.edge_path,
                    route_hops = route_result.hop_count,
                    estimated_free_flow_time = ROUND((route_result.distance_km / p_free_flow_speed) * 60, 2),  -- 公里/时速 * 60 = 分钟
                    route_calculated_at = CURRENT_TIMESTAMP
                WHERE origin_id = rec.origin_id
                  AND destination_id = rec.destination_id;

                v_success := v_success + 1;
                v_total_distance := v_total_distance + route_result.distance_km;
                v_total_hops := v_total_hops + route_result.hop_count;
            ELSE
                v_failed := v_failed + 1;
            END IF;
        EXCEPTION WHEN OTHERS THEN
            v_failed := v_failed + 1;
            RAISE WARNING 'OD对 % 路径计算失败: %', rec.od_pair_key, SQLERRM;
        END;
    END LOOP;

    RAISE NOTICE '路径计算完成！总计: %, 成功: %, 失败: %',
        v_processed, v_success, v_failed;

    RETURN QUERY SELECT
        v_processed,
        v_success,
        v_failed,
        CASE WHEN v_success > 0 THEN ROUND(v_total_distance / v_success, 2) ELSE 0 END,
        CASE WHEN v_success > 0 THEN ROUND(v_total_hops::NUMERIC / v_success, 2) ELSE 0 END;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.update_od_routing_metrics IS '批量更新Top-N OD对的路径距离和通行时间指标';

-- =====================================================
-- Step 5: 创建OD路径查询视图
-- =====================================================

DROP VIEW IF EXISTS highway.v_od_routing_summary CASCADE;

CREATE VIEW highway.v_od_routing_summary AS
SELECT
    origin_id,
    destination_id,
    origin_id || '_' || destination_id as od_pair_key,
    pattern_type,
    hour,
    mean_flow,
    avg_travel_time,
    route_distance_km,
    route_hops,
    estimated_free_flow_time,
    CASE
        WHEN avg_travel_time > 0 AND estimated_free_flow_time > 0
        THEN ROUND((avg_travel_time / estimated_free_flow_time), 2)
        ELSE NULL
    END as congestion_index,  -- 拥堵指数 = 实际时间/自由流时间
    CASE
        WHEN route_distance_km > 0 AND avg_travel_time > 0
        THEN ROUND((route_distance_km / (avg_travel_time / 60.0)), 2)  -- 平均速度 = 距离/小时
        ELSE NULL
    END as avg_speed_kmh,
    route_calculated_at,
    baseline_batch_id
FROM highway.baseline_od_hourly
WHERE route_distance_km IS NOT NULL
  AND route_hops IS NOT NULL;

COMMENT ON VIEW highway.v_od_routing_summary IS 'OD路径与通行时间综合视图（含拥堵指数和平均速度）';

-- =====================================================
-- 使用说明
-- =====================================================

-- 1. 查看Top-3000 OD对列表
-- SELECT * FROM highway.v_top3000_od_pairs LIMIT 10;

-- 2. 批量计算Top-3000 OD对的路径（可能需要较长时间）
-- SELECT * FROM highway.update_od_routing_metrics(3000, 100.0);

-- 3. 查询已计算路径的OD对统计
-- SELECT
--     COUNT(*) as total_od_with_route,
--     AVG(route_distance_km) as avg_distance,
--     AVG(route_hops) as avg_hops,
--     AVG(congestion_index) as avg_congestion_index
-- FROM highway.v_od_routing_summary;

-- 4. 查看高拥堵OD对
-- SELECT * FROM highway.v_od_routing_summary
-- WHERE congestion_index > 1.5
-- ORDER BY congestion_index DESC
-- LIMIT 20;

-- =====================================================
-- 注意事项
-- =====================================================

-- 1. 路径计算采用简化算法，未实现完整的图搜索
-- 2. 需要进一步优化拓扑匹配逻辑
-- 3. 建议分批次执行，避免长时间锁表
-- 4. 拥堵指数 > 1.5 表示严重拥堵
-- 5. 自由流速度默认100km/h，可根据实际调整

-- =====================================================
-- 脚本执行完成
-- =====================================================
DO $$
BEGIN
    RAISE NOTICE '===== OD路径计算函数创建完成 =====';
    RAISE NOTICE '提示：使用 SELECT * FROM highway.update_od_routing_metrics(3000); 开始计算';
END $$;