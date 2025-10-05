-- =====================================================
-- 函数: dim.update_edge_num_lanes()
-- 功能: 更新 dim.sim_network_edges 表的 num_lanes 字段
-- 说明: 通过关联 dim.sim_network_lanes 统计每条 edge 的车道数
-- 创建时间: 2025-10-05
-- =====================================================

CREATE OR REPLACE FUNCTION dim.update_edge_num_lanes()
RETURNS TABLE(
    edges_updated INTEGER,
    min_lanes INTEGER,
    max_lanes INTEGER,
    avg_lanes NUMERIC
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_edges_updated INTEGER;
    v_min_lanes INTEGER;
    v_max_lanes INTEGER;
    v_avg_lanes NUMERIC;
BEGIN
    -- 更新 num_lanes 字段
    UPDATE dim.sim_network_edges e
    SET num_lanes = lane_counts.cnt
    FROM (
        SELECT edge_id, COUNT(*) as cnt
        FROM dim.sim_network_lanes
        GROUP BY edge_id
    ) AS lane_counts
    WHERE e.edge_id = lane_counts.edge_id;

    -- 获取更新统计
    GET DIAGNOSTICS v_edges_updated = ROW_COUNT;

    -- 计算统计信息
    SELECT
        MIN(num_lanes),
        MAX(num_lanes),
        ROUND(AVG(num_lanes), 2)
    INTO v_min_lanes, v_max_lanes, v_avg_lanes
    FROM dim.sim_network_edges
    WHERE num_lanes IS NOT NULL;

    -- 返回统计结果
    RETURN QUERY SELECT
        v_edges_updated,
        v_min_lanes,
        v_max_lanes,
        v_avg_lanes;
END;
$$;

COMMENT ON FUNCTION dim.update_edge_num_lanes() IS '更新 dim.sim_network_edges 表的 num_lanes 字段，通过统计 dim.sim_network_lanes 中的车道数';

-- =====================================================
-- 执行函数并显示结果
-- =====================================================
SELECT * FROM dim.update_edge_num_lanes();

-- =====================================================
-- 验证结果（可选）
-- =====================================================
-- 查看车道数分布
SELECT num_lanes, COUNT(*) as edge_count
FROM dim.sim_network_edges
WHERE num_lanes IS NOT NULL
GROUP BY num_lanes
ORDER BY num_lanes;

-- 查看样例数据
SELECT edge_id, num_lanes, length, route_code, section_code
FROM dim.sim_network_edges
WHERE num_lanes IS NOT NULL
ORDER BY num_lanes DESC
LIMIT 10;
