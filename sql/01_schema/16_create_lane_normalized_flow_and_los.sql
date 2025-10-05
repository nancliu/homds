-- =====================================================
-- 16_create_lane_normalized_flow_and_los.sql
--
-- 功能：实现车道归一化流量计算和服务水平(LOS)分级
--
-- 作者：HOMDS v0.7.0
-- 日期：2025-10-05
-- 版本：1.0
-- =====================================================

-- =====================================================
-- Step 1: 在baseline_gantry_hourly表添加车道数和LOS字段
-- =====================================================

ALTER TABLE highway.baseline_gantry_hourly
ADD COLUMN IF NOT EXISTS num_lanes INTEGER,
ADD COLUMN IF NOT EXISTS flow_per_lane NUMERIC,
ADD COLUMN IF NOT EXISTS capacity_per_lane INTEGER,
ADD COLUMN IF NOT EXISTS utilization_ratio NUMERIC,
ADD COLUMN IF NOT EXISTS los_level VARCHAR(1);

COMMENT ON COLUMN highway.baseline_gantry_hourly.num_lanes IS '车道数（从sim_network_edges匹配获得）';
COMMENT ON COLUMN highway.baseline_gantry_hourly.flow_per_lane IS '单车道流量（veh/lane/h）';
COMMENT ON COLUMN highway.baseline_gantry_hourly.capacity_per_lane IS '单车道容量（veh/lane/h），按路线等级设定';
COMMENT ON COLUMN highway.baseline_gantry_hourly.utilization_ratio IS '利用率（flow_per_lane / capacity_per_lane）';
COMMENT ON COLUMN highway.baseline_gantry_hourly.los_level IS '服务水平等级（A/B/C/D/E/F）';


-- =====================================================
-- Step 2: 更新车道数（从映射表获取）
-- =====================================================

UPDATE highway.baseline_gantry_hourly bg
SET num_lanes = gem.num_lanes
FROM dim.gantry_edge_mapping gem
WHERE bg.gantry_id = gem.gantry_id;


-- =====================================================
-- Step 3: 创建车道归一化流量计算函数
-- =====================================================

CREATE OR REPLACE FUNCTION highway.calculate_lane_normalized_flow()
RETURNS VOID AS $$
BEGIN
    -- 计算单车道流量（已换算为小时流量）
    UPDATE highway.baseline_gantry_hourly
    SET flow_per_lane = CASE
        WHEN num_lanes > 0 THEN ROUND((mean_flow / num_lanes)::NUMERIC, 2)
        ELSE NULL
    END
    WHERE num_lanes IS NOT NULL;

    RAISE NOTICE '单车道流量计算完成';
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_lane_normalized_flow() IS
'计算单车道流量 = mean_flow / num_lanes（veh/lane/h）';


-- =====================================================
-- Step 4: 创建服务水平(LOS)分级函数
-- =====================================================

CREATE OR REPLACE FUNCTION highway.get_capacity_per_lane(
    p_route_code VARCHAR
)
RETURNS INTEGER AS $$
BEGIN
    -- 按路线等级设定单车道容量标准
    RETURN CASE
        -- G开头国道：2000 veh/lane/h
        WHEN p_route_code LIKE 'G%' THEN 2000
        -- S开头省道：1800 veh/lane/h
        WHEN p_route_code LIKE 'S%' THEN 1800
        -- SA支线：1600 veh/lane/h
        WHEN p_route_code LIKE 'SA%' THEN 1600
        -- 默认：1800 veh/lane/h
        ELSE 1800
    END;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

COMMENT ON FUNCTION highway.get_capacity_per_lane(VARCHAR) IS
'根据路线等级返回单车道容量标准：
- G开头国道: 2000 veh/lane/h
- S开头省道: 1800 veh/lane/h
- SA支线: 1600 veh/lane/h';


CREATE OR REPLACE FUNCTION highway.calculate_los_level()
RETURNS VOID AS $$
BEGIN
    -- 1. 更新单车道容量
    UPDATE highway.baseline_gantry_hourly bg
    SET capacity_per_lane = highway.get_capacity_per_lane(
        (SELECT route_code FROM dim.point_gantry pg WHERE pg.gantry_id = bg.gantry_id)
    )
    WHERE num_lanes IS NOT NULL;

    -- 2. 计算利用率
    UPDATE highway.baseline_gantry_hourly
    SET utilization_ratio = CASE
        WHEN capacity_per_lane > 0 AND flow_per_lane IS NOT NULL THEN
            ROUND((flow_per_lane / capacity_per_lane)::NUMERIC, 4)
        ELSE NULL
    END
    WHERE num_lanes IS NOT NULL;

    -- 3. 计算LOS等级（基于HCM 2010高速公路服务水平标准）
    UPDATE highway.baseline_gantry_hourly
    SET los_level = CASE
        WHEN utilization_ratio IS NULL THEN NULL
        WHEN utilization_ratio < 0.35 THEN 'A'  -- 畅通
        WHEN utilization_ratio < 0.50 THEN 'B'  -- 较畅通
        WHEN utilization_ratio < 0.70 THEN 'C'  -- 基本畅通
        WHEN utilization_ratio < 0.85 THEN 'D'  -- 轻度拥挤
        WHEN utilization_ratio < 1.00 THEN 'E'  -- 中度拥挤
        ELSE 'F'  -- 严重拥挤
    END
    WHERE num_lanes IS NOT NULL;

    RAISE NOTICE 'LOS服务水平分级完成';
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_los_level() IS
'计算服务水平(LOS)等级，基于HCM 2010标准：
- LOS A: 利用率 < 35% (畅通)
- LOS B: 35-50% (较畅通)
- LOS C: 50-70% (基本畅通)
- LOS D: 70-85% (轻度拥挤)
- LOS E: 85-100% (中度拥挤)
- LOS F: >100% (严重拥挤)';


-- =====================================================
-- Step 5: 执行计算
-- =====================================================

-- 执行车道归一化流量计算
SELECT highway.calculate_lane_normalized_flow();

-- 执行LOS分级
SELECT highway.calculate_los_level();


-- =====================================================
-- Step 6: 验证结果统计
-- =====================================================

DO $$
DECLARE
    v_total_records INTEGER;
    v_with_lanes INTEGER;
    v_avg_flow_per_lane NUMERIC;
    v_avg_utilization NUMERIC;
BEGIN
    SELECT COUNT(*) INTO v_total_records
    FROM highway.baseline_gantry_hourly;

    SELECT COUNT(*) INTO v_with_lanes
    FROM highway.baseline_gantry_hourly
    WHERE num_lanes IS NOT NULL;

    SELECT ROUND(AVG(flow_per_lane), 2) INTO v_avg_flow_per_lane
    FROM highway.baseline_gantry_hourly
    WHERE flow_per_lane IS NOT NULL;

    SELECT ROUND(AVG(utilization_ratio) * 100, 2) INTO v_avg_utilization
    FROM highway.baseline_gantry_hourly
    WHERE utilization_ratio IS NOT NULL;

    RAISE NOTICE '========================================';
    RAISE NOTICE '车道归一化流量与LOS分级结果统计';
    RAISE NOTICE '========================================';
    RAISE NOTICE '总记录数: %', v_total_records;
    RAISE NOTICE '有车道数记录: %', v_with_lanes;
    RAISE NOTICE '车道数覆盖率: %%%', ROUND(v_with_lanes * 100.0 / v_total_records, 2);
    RAISE NOTICE '平均单车道流量: % veh/lane/h', v_avg_flow_per_lane;
    RAISE NOTICE '平均利用率: %%%', v_avg_utilization;
    RAISE NOTICE '========================================';
END $$;

-- LOS等级分布统计
SELECT
    los_level,
    COUNT(*) AS record_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS percentage,
    ROUND(AVG(flow_per_lane), 2) AS avg_flow_per_lane,
    ROUND(AVG(utilization_ratio) * 100, 2) AS avg_utilization_pct
FROM highway.baseline_gantry_hourly
WHERE los_level IS NOT NULL
GROUP BY los_level
ORDER BY los_level;

-- 查看高拥挤路段（LOS E/F）
SELECT
    gantry_id,
    pattern_type,
    hour,
    num_lanes,
    ROUND(flow_per_lane, 2) AS flow_per_lane,
    ROUND(utilization_ratio * 100, 2) AS utilization_pct,
    los_level
FROM highway.baseline_gantry_hourly
WHERE los_level IN ('E', 'F')
ORDER BY utilization_ratio DESC
LIMIT 20;

-- 按时段统计LOS分布
SELECT
    hour,
    COUNT(*) AS total_records,
    COUNT(*) FILTER (WHERE los_level = 'A') AS los_a,
    COUNT(*) FILTER (WHERE los_level = 'B') AS los_b,
    COUNT(*) FILTER (WHERE los_level = 'C') AS los_c,
    COUNT(*) FILTER (WHERE los_level = 'D') AS los_d,
    COUNT(*) FILTER (WHERE los_level = 'E') AS los_e,
    COUNT(*) FILTER (WHERE los_level = 'F') AS los_f,
    ROUND(AVG(utilization_ratio) * 100, 2) AS avg_utilization_pct
FROM highway.baseline_gantry_hourly
WHERE los_level IS NOT NULL AND pattern_type = 'workday'
GROUP BY hour
ORDER BY hour;


-- =====================================================
-- Step 7: 创建便捷查询视图
-- =====================================================

CREATE OR REPLACE VIEW highway.v_gantry_los_analysis AS
SELECT
    bg.gantry_id,
    pg.gantry_name,
    pg.route_code,
    pg.gantry_pos_desc AS direction,
    bg.baseline_batch_id,
    bg.pattern_type,
    bg.hour,
    bg.num_lanes,
    bg.mean_flow AS hourly_flow,
    bg.flow_per_lane,
    bg.capacity_per_lane,
    ROUND(bg.utilization_ratio * 100, 2) AS utilization_pct,
    bg.los_level,
    bg.avg_speed,
    -- 拥挤状态描述
    CASE bg.los_level
        WHEN 'A' THEN '畅通'
        WHEN 'B' THEN '较畅通'
        WHEN 'C' THEN '基本畅通'
        WHEN 'D' THEN '轻度拥挤'
        WHEN 'E' THEN '中度拥挤'
        WHEN 'F' THEN '严重拥挤'
        ELSE NULL
    END AS los_description,
    -- 异常偏离等级
    bg.deviation_level
FROM highway.baseline_gantry_hourly bg
JOIN dim.point_gantry pg ON bg.gantry_id = pg.gantry_id
WHERE bg.num_lanes IS NOT NULL
ORDER BY bg.gantry_id, bg.baseline_batch_id, bg.pattern_type, bg.hour;

COMMENT ON VIEW highway.v_gantry_los_analysis IS
'门架LOS服务水平分析视图，包含车道归一化流量、利用率和拥挤状态描述';


-- =====================================================
-- 示例查询
-- =====================================================

-- 1. 查询高峰时段拥挤门架（LOS D/E/F）
-- SELECT * FROM highway.v_gantry_los_analysis
-- WHERE hour BETWEEN 7 AND 9
--   AND los_level IN ('D', 'E', 'F')
--   AND pattern_type = 'workday'
-- ORDER BY utilization_pct DESC
-- LIMIT 20;

-- 2. 查询特定路线的LOS分布
-- SELECT
--     route_code,
--     los_level,
--     COUNT(*) AS count,
--     AVG(utilization_pct) AS avg_utilization
-- FROM highway.v_gantry_los_analysis
-- WHERE route_code = 'G4202'
-- GROUP BY route_code, los_level
-- ORDER BY los_level;

-- 3. 查询单车道流量Top 10门架
-- SELECT
--     gantry_id,
--     gantry_name,
--     route_code,
--     num_lanes,
--     flow_per_lane,
--     los_level
-- FROM highway.v_gantry_los_analysis
-- WHERE pattern_type = 'workday'
--   AND hour BETWEEN 7 AND 9
-- ORDER BY flow_per_lane DESC
-- LIMIT 10;
