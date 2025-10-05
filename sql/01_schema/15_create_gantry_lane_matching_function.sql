-- =====================================================
-- 15_create_gantry_lane_matching_function.sql
--
-- 功能：通过PostGIS空间匹配将门架点匹配到sim_network_edges
--       获取车道数，用于车道归一化流量计算和LOS分级
--
-- 作者：HOMDS v0.7.0
-- 日期：2025-10-05
-- 版本：1.0
-- =====================================================

-- Step 1: 创建门架-边缘匹配函数
-- 输入：gantry_id
-- 输出：edge_id, num_lanes, distance, direction_match
-- =====================================================

CREATE OR REPLACE FUNCTION dim.match_gantry_to_edge(
    p_gantry_id VARCHAR
)
RETURNS TABLE (
    gantry_id VARCHAR,
    edge_id VARCHAR,
    num_lanes INTEGER,
    distance_meters NUMERIC,
    direction_match BOOLEAN,
    route_code VARCHAR,
    edge_direction VARCHAR
) AS $$
DECLARE
    v_gantry_geom GEOMETRY;
    v_gantry_route VARCHAR;
    v_gantry_direction INTEGER; -- gantry_pos: 1=上行, 2=下行
BEGIN
    -- 获取门架点的几何和路线信息
    SELECT pg.geom, pg.route_code, pg.gantry_pos
    INTO v_gantry_geom, v_gantry_route, v_gantry_direction
    FROM dim.point_gantry pg
    WHERE pg.gantry_id = p_gantry_id;

    IF v_gantry_geom IS NULL THEN
        RAISE NOTICE 'Gantry % not found', p_gantry_id;
        RETURN;
    END IF;

    -- 匹配最近的1-2条边缘
    RETURN QUERY
    WITH nearest_edges AS (
        SELECT
            p_gantry_id AS gantry_id,
            e.edge_id,
            e.num_lanes,
            ST_Distance(
                ST_Transform(v_gantry_geom, 4547),  -- 转换为米制投影坐标系(CGCS2000)
                ST_Transform(e.geom, 4547)
            ) AS distance_meters,
            e.route_direction,
            e.route_code,
            e.type,
            e.function,
            -- 方向匹配判断
            -- 注意：环线(G4202/SA2)的gantry_pos不代表traffic direction，而是双幅路的左右侧
            -- 环线两侧都沿同一方向(clockwise/counterclockwise)行驶，因此环线不进行方向匹配
            CASE
                -- 环线：不过滤方向（G4202和SA2的gantry_pos仅表示内外环，不表示traffic direction）
                WHEN v_gantry_route IN ('G4202', 'SA2') THEN TRUE
                -- 上行门架(gantry_pos=1)：桩号减少
                -- 匹配：upstream 或 counterclockwise
                WHEN v_gantry_direction = 1 THEN
                    (e.route_direction IN ('upstream', 'counterclockwise')
                     OR e.route_direction IS NULL)  -- 允许NULL
                -- 下行门架(gantry_pos=2)：桩号增加
                -- 匹配：downstream 或 clockwise（顺时针=桩号增加=下行）
                WHEN v_gantry_direction = 2 THEN
                    (e.route_direction IN ('downstream', 'clockwise')
                     OR e.route_direction IS NULL)  -- 允许NULL
                ELSE TRUE  -- 方向未知时不过滤
            END AS direction_match,
            -- 距离排名
            ROW_NUMBER() OVER (
                ORDER BY ST_Distance(
                    ST_Transform(v_gantry_geom, 4547),
                    ST_Transform(e.geom, 4547)
                )
            ) AS rank
        FROM dim.sim_network_edges e
        WHERE
            -- 只匹配主线(motorway)
            e.type = 'highway.motorway'
            -- 排除匝道(motorway_link)
            AND e.type <> 'highway.motorway_link'
            -- 排除内部边缘
            AND e.function <> 'internal'
            -- 路线代码匹配（放宽条件，允许NULL）
            AND (e.route_code = v_gantry_route OR e.route_code IS NULL)
            -- 距离限制：最多500米
            AND ST_DWithin(
                ST_Transform(v_gantry_geom, 4547),
                ST_Transform(e.geom, 4547),
                500  -- 500米范围内
            )
    )
    SELECT
        ne.gantry_id,
        ne.edge_id,
        ne.num_lanes,
        ROUND(ne.distance_meters::NUMERIC, 2) AS distance_meters,
        ne.direction_match,
        ne.route_code,
        ne.route_direction
    FROM nearest_edges ne
    WHERE
        -- 优先匹配方向一致的边缘
        ne.rank <= 2
        -- 如果有方向匹配的，只返回方向匹配的
        AND (
            ne.direction_match = TRUE
            OR NOT EXISTS (
                SELECT 1 FROM nearest_edges ne2
                WHERE ne2.direction_match = TRUE
            )
        )
    ORDER BY
        -- 优先：方向匹配
        ne.direction_match DESC,
        -- 次优：距离最近
        ne.distance_meters ASC
    LIMIT 1;  -- 只返回最佳匹配

END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION dim.match_gantry_to_edge(VARCHAR) IS
'通过PostGIS空间匹配将门架点匹配到sim_network_edges，获取车道数。
匹配规则：
1. 只匹配主线(highway.motorway)，排除匝道和内部边缘
2. 优先匹配方向一致的边缘（上行/下行）
3. 距离限制500米，返回距离最近的1条边缘
4. 环线顺时针方向为下行
返回：edge_id, num_lanes, distance_meters, direction_match';


-- =====================================================
-- Step 2: 批量匹配所有门架，存储到映射表
-- =====================================================

-- 创建门架-边缘映射表
DROP TABLE IF EXISTS dim.gantry_edge_mapping CASCADE;

CREATE TABLE dim.gantry_edge_mapping (
    gantry_id VARCHAR PRIMARY KEY,
    edge_id VARCHAR,
    num_lanes INTEGER,
    distance_meters NUMERIC,
    direction_match BOOLEAN,
    route_code VARCHAR,
    edge_direction VARCHAR,
    matched_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_gantry_edge_mapping_edge ON dim.gantry_edge_mapping(edge_id);
CREATE INDEX idx_gantry_edge_mapping_route ON dim.gantry_edge_mapping(route_code);

COMMENT ON TABLE dim.gantry_edge_mapping IS
'门架点到sim_network_edges的空间匹配映射表，存储车道数信息';


-- 执行批量匹配
INSERT INTO dim.gantry_edge_mapping (
    gantry_id, edge_id, num_lanes, distance_meters,
    direction_match, route_code, edge_direction
)
SELECT
    m.gantry_id,
    m.edge_id,
    m.num_lanes,
    m.distance_meters,
    m.direction_match,
    m.route_code,
    m.edge_direction
FROM dim.point_gantry pg
CROSS JOIN LATERAL dim.match_gantry_to_edge(pg.gantry_id) m;


-- =====================================================
-- Step 3: 验证匹配结果
-- =====================================================

-- 统计匹配情况
DO $$
DECLARE
    v_total_gantries INTEGER;
    v_matched_gantries INTEGER;
    v_avg_distance NUMERIC;
    v_direction_matched INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_total_gantries FROM dim.point_gantry;
    SELECT COUNT(*) INTO v_matched_gantries FROM dim.gantry_edge_mapping;
    SELECT ROUND(AVG(distance_meters), 2) INTO v_avg_distance
    FROM dim.gantry_edge_mapping;
    SELECT COUNT(*) INTO v_direction_matched
    FROM dim.gantry_edge_mapping WHERE direction_match = TRUE;

    RAISE NOTICE '========================================';
    RAISE NOTICE '门架-边缘匹配结果统计';
    RAISE NOTICE '========================================';
    RAISE NOTICE '总门架数: %', v_total_gantries;
    RAISE NOTICE '成功匹配: %', v_matched_gantries;
    RAISE NOTICE '匹配率: %%%', ROUND(v_matched_gantries * 100.0 / v_total_gantries, 2);
    RAISE NOTICE '平均匹配距离: % 米', v_avg_distance;
    RAISE NOTICE '方向一致匹配: %', v_direction_matched;
    RAISE NOTICE '方向一致率: %%%', ROUND(v_direction_matched * 100.0 / v_matched_gantries, 2);
    RAISE NOTICE '========================================';
END $$;

-- 查看匹配示例
SELECT
    gantry_id,
    edge_id,
    num_lanes,
    distance_meters,
    direction_match,
    route_code,
    edge_direction
FROM dim.gantry_edge_mapping
ORDER BY distance_meters ASC
LIMIT 10;

-- 查看未匹配的门架
SELECT
    pg.gantry_id,
    pg.gantry_name,
    pg.route_code,
    pg.gantry_pos_desc
FROM dim.point_gantry pg
LEFT JOIN dim.gantry_edge_mapping gem ON pg.gantry_id = gem.gantry_id
WHERE gem.gantry_id IS NULL
ORDER BY pg.route_code, pg.gantry_id;

-- 按车道数统计
SELECT
    num_lanes,
    COUNT(*) AS gantry_count,
    ROUND(AVG(distance_meters), 2) AS avg_distance_m
FROM dim.gantry_edge_mapping
GROUP BY num_lanes
ORDER BY num_lanes;
