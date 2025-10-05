-- =====================================================
-- fix_ring_road_direction.sql
--
-- 功能：修正环线路段（G4202/SA2）的route_direction字段
--       将upstream/downstream改为counterclockwise/clockwise
--
-- 问题：环线不应使用upstream/downstream，应使用顺逆时针
-- 修正逻辑：
--   - 桩号增加（end_stake > start_stake）→ clockwise（顺时针=下行）
--   - 桩号减少（end_stake < start_stake）→ counterclockwise（逆时针=上行）
--
-- 日期：2025-10-05
-- =====================================================

-- Step 1: 分析当前状态
DO $$
DECLARE
    v_g4202_downstream INTEGER;
    v_g4202_upstream INTEGER;
    v_g4202_clockwise INTEGER;
    v_sa2_downstream INTEGER;
    v_sa2_upstream INTEGER;
    v_sa2_clockwise INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_g4202_downstream FROM dim.sim_network_edges WHERE route_code = 'G4202' AND route_direction = 'downstream';
    SELECT COUNT(*) INTO v_g4202_upstream FROM dim.sim_network_edges WHERE route_code = 'G4202' AND route_direction = 'upstream';
    SELECT COUNT(*) INTO v_g4202_clockwise FROM dim.sim_network_edges WHERE route_code = 'G4202' AND route_direction = 'clockwise';
    SELECT COUNT(*) INTO v_sa2_downstream FROM dim.sim_network_edges WHERE route_code = 'SA2' AND route_direction = 'downstream';
    SELECT COUNT(*) INTO v_sa2_upstream FROM dim.sim_network_edges WHERE route_code = 'SA2' AND route_direction = 'upstream';
    SELECT COUNT(*) INTO v_sa2_clockwise FROM dim.sim_network_edges WHERE route_code = 'SA2' AND route_direction = 'clockwise';

    RAISE NOTICE '========================================';
    RAISE NOTICE '环线方向修正 - 修正前统计';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'G4202:';
    RAISE NOTICE '  downstream (将改为clockwise): %', v_g4202_downstream;
    RAISE NOTICE '  upstream (将改为counterclockwise): %', v_g4202_upstream;
    RAISE NOTICE '  clockwise (保持不变): %', v_g4202_clockwise;
    RAISE NOTICE 'SA2:';
    RAISE NOTICE '  downstream (将改为clockwise): %', v_sa2_downstream;
    RAISE NOTICE '  upstream (将改为counterclockwise): %', v_sa2_upstream;
    RAISE NOTICE '  clockwise (保持不变): %', v_sa2_clockwise;
    RAISE NOTICE '========================================';
END $$;


-- Step 2: 验证桩号变化与方向一致性
SELECT
    route_code,
    route_direction AS current_direction,
    COUNT(*) AS edge_count,
    COUNT(*) FILTER (WHERE end_stake - start_stake > 0) AS stake_increase,
    COUNT(*) FILTER (WHERE end_stake - start_stake < 0) AS stake_decrease,
    COUNT(*) FILTER (WHERE end_stake IS NULL OR start_stake IS NULL) AS no_stake_data,
    CASE
        WHEN route_direction = 'downstream' THEN 'clockwise'
        WHEN route_direction = 'upstream' THEN 'counterclockwise'
        ELSE route_direction
    END AS recommended_direction
FROM dim.sim_network_edges
WHERE route_code IN ('G4202', 'SA2')
  AND type = 'highway.motorway'
  AND function <> 'internal'
GROUP BY route_code, route_direction
ORDER BY route_code, route_direction;


-- Step 3: 执行修正（基于桩号变化）
-- 注意：dim schema是只读的，需要先确认是否有修改权限

-- 方案A: 基于桩号判断（推荐）
UPDATE dim.sim_network_edges
SET route_direction = CASE
    WHEN end_stake - start_stake > 0 THEN 'clockwise'       -- 桩号增加 = 顺时针 = 下行
    WHEN end_stake - start_stake < 0 THEN 'counterclockwise' -- 桩号减少 = 逆时针 = 上行
    ELSE route_direction  -- 保持原值（无桩号数据时）
END
WHERE route_code IN ('G4202', 'SA2')
  AND route_direction IN ('downstream', 'upstream')
  AND type = 'highway.motorway'
  AND function <> 'internal'
  AND start_stake IS NOT NULL
  AND end_stake IS NOT NULL;


-- Step 4: 验证修正结果
DO $$
DECLARE
    v_g4202_clockwise INTEGER;
    v_g4202_counterclockwise INTEGER;
    v_g4202_null INTEGER;
    v_sa2_clockwise INTEGER;
    v_sa2_counterclockwise INTEGER;
    v_sa2_null INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_g4202_clockwise FROM dim.sim_network_edges WHERE route_code = 'G4202' AND route_direction = 'clockwise';
    SELECT COUNT(*) INTO v_g4202_counterclockwise FROM dim.sim_network_edges WHERE route_code = 'G4202' AND route_direction = 'counterclockwise';
    SELECT COUNT(*) INTO v_g4202_null FROM dim.sim_network_edges WHERE route_code = 'G4202' AND route_direction IS NULL;
    SELECT COUNT(*) INTO v_sa2_clockwise FROM dim.sim_network_edges WHERE route_code = 'SA2' AND route_direction = 'clockwise';
    SELECT COUNT(*) INTO v_sa2_counterclockwise FROM dim.sim_network_edges WHERE route_code = 'SA2' AND route_direction = 'counterclockwise';
    SELECT COUNT(*) INTO v_sa2_null FROM dim.sim_network_edges WHERE route_code = 'SA2' AND route_direction IS NULL;

    RAISE NOTICE '========================================';
    RAISE NOTICE '环线方向修正 - 修正后统计';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'G4202:';
    RAISE NOTICE '  clockwise (顺时针=下行): %', v_g4202_clockwise;
    RAISE NOTICE '  counterclockwise (逆时针=上行): %', v_g4202_counterclockwise;
    RAISE NOTICE '  NULL: %', v_g4202_null;
    RAISE NOTICE 'SA2:';
    RAISE NOTICE '  clockwise (顺时针=下行): %', v_sa2_clockwise;
    RAISE NOTICE '  counterclockwise (逆时针=上行): %', v_sa2_counterclockwise;
    RAISE NOTICE '  NULL: %', v_sa2_null;
    RAISE NOTICE '========================================';
END $$;


-- Step 5: 最终验证 - 检查方向与桩号变化一致性
SELECT
    route_code,
    route_direction,
    COUNT(*) AS edge_count,
    MIN(end_stake - start_stake) AS min_stake_change,
    MAX(end_stake - start_stake) AS max_stake_change,
    ROUND(AVG(end_stake - start_stake)::NUMERIC, 3) AS avg_stake_change
FROM dim.sim_network_edges
WHERE route_code IN ('G4202', 'SA2')
  AND type = 'highway.motorway'
  AND function <> 'internal'
  AND start_stake IS NOT NULL
  AND end_stake IS NOT NULL
GROUP BY route_code, route_direction
ORDER BY route_code, route_direction;


-- Step 6: 检查异常情况（如果有）
-- 应该没有clockwise但桩号减少的边缘
-- 应该没有counterclockwise但桩号增加的边缘
SELECT
    edge_id,
    route_code,
    route_direction,
    start_stake,
    end_stake,
    ROUND((end_stake - start_stake)::NUMERIC, 3) AS stake_change,
    CASE
        WHEN route_direction = 'clockwise' AND end_stake - start_stake < 0 THEN 'ERROR: clockwise but decreasing'
        WHEN route_direction = 'counterclockwise' AND end_stake - start_stake > 0 THEN 'ERROR: counterclockwise but increasing'
        ELSE 'OK'
    END AS validation_status
FROM dim.sim_network_edges
WHERE route_code IN ('G4202', 'SA2')
  AND route_direction IN ('clockwise', 'counterclockwise')
  AND type = 'highway.motorway'
  AND function <> 'internal'
  AND start_stake IS NOT NULL
  AND end_stake IS NOT NULL
  AND (
      (route_direction = 'clockwise' AND end_stake - start_stake < 0)
      OR (route_direction = 'counterclockwise' AND end_stake - start_stake > 0)
  );


-- =====================================================
-- 说明：修正后的影响
-- =====================================================
-- 1. 门架匹配率将进一步提升（环线上行门架现在能匹配到counterclockwise边缘）
-- 2. 需要重新执行门架-边缘匹配脚本
-- 3. 需要重新计算车道归一化流量和LOS分级
--
-- 后续步骤：
-- psql -f sql/01_schema/15_create_gantry_lane_matching_function.sql
-- psql -c "SELECT highway.calculate_lane_normalized_flow()"
-- psql -c "SELECT highway.calculate_los_level()"
-- =====================================================
