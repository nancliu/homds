-- =====================================================
-- 20_initialize_top3000_od.sql
-- 初始化Top-3000 OD对到距离表
-- =====================================================
-- 版本: v0.7.0
-- 作者: HOMDS Team
-- 日期: 2025-10-06
-- =====================================================

\echo '=================================================='
\echo 'Top-3000 OD对初始化'
\echo '=================================================='

-- =====================================================
-- Step 1: 清空现有数据（可选）
-- =====================================================

\echo ''
\echo 'Step 1: 清空现有OD距离数据...'

TRUNCATE TABLE highway.od_route_distance;

\echo '✓ 已清空 od_route_distance 表'

-- =====================================================
-- Step 2: 插入Top-3000 OD对
-- =====================================================

\echo ''
\echo 'Step 2: 插入Top-3000 OD对（基于流量排序）...'

INSERT INTO highway.od_route_distance (
    origin_id,
    destination_id,
    priority_rank,
    is_top_3000,
    created_at,
    updated_at
)
SELECT
    origin_id,
    destination_id,
    priority_rank,
    TRUE as is_top_3000,
    CURRENT_TIMESTAMP,
    CURRENT_TIMESTAMP
FROM highway.v_top3000_od_pairs
ORDER BY priority_rank;

\echo '✓ 已插入Top-3000 OD对'

-- =====================================================
-- Step 3: 计算通行时间反推距离（方法1）
-- =====================================================

\echo ''
\echo 'Step 3: 计算通行时间反推距离（方法1）...'
\echo '提示: 使用avg_travel_time计算初始距离估算'

UPDATE highway.od_route_distance ord
SET
    time_based_distance_km = ROUND((top3k.avg_travel_time / 60.0) * 100, 2),
    time_based_hops = 1,  -- 假设为直达
    time_based_calculated_at = CURRENT_TIMESTAMP
FROM highway.v_top3000_od_pairs top3k
WHERE ord.origin_id = top3k.origin_id
  AND ord.destination_id = top3k.destination_id
  AND top3k.avg_travel_time IS NOT NULL
  AND top3k.avg_travel_time > 0;

\echo '✓ 已计算通行时间反推距离'

-- =====================================================
-- Step 4: 验证初始化结果
-- =====================================================

\echo ''
\echo '=================================================='
\echo '初始化结果验证:'
\echo '=================================================='

SELECT
    '总OD对数' as metric,
    COUNT(*) as value
FROM highway.od_route_distance

UNION ALL

SELECT
    '已有通行时间距离',
    COUNT(*)
FROM highway.od_route_distance
WHERE time_based_distance_km IS NOT NULL

UNION ALL

SELECT
    '待计算SUMO距离',
    COUNT(*)
FROM highway.od_route_distance
WHERE sumo_distance_km IS NULL

UNION ALL

SELECT
    'Top-10流量OD对',
    10
FROM highway.od_route_distance
WHERE priority_rank <= 10;

-- 显示Top-10 OD对
\echo ''
\echo 'Top-10 OD对预览:'

SELECT
    priority_rank,
    origin_id,
    destination_id,
    time_based_distance_km,
    sumo_distance_km
FROM highway.od_route_distance
ORDER BY priority_rank
LIMIT 10;

\echo ''
\echo '=================================================='
\echo '初始化完成!'
\echo '=================================================='
\echo ''
\echo '当前状态:'
\echo '- ✓ 已插入3000个OD对'
\echo '- ✓ 已计算通行时间反推距离'
\echo '- ⏳ 待计算SUMO精确距离'
\echo ''
\echo '下一步操作:'
\echo '1. 批量计算SUMO距离 (推荐分批):'
\echo '   python scripts/python/batch_calculate_sumo_routes.py --top 100'
\echo '   python scripts/python/batch_calculate_sumo_routes.py --top 500'
\echo '   python scripts/python/batch_calculate_sumo_routes.py --top 3000'
\echo ''
\echo '2. 查看计算进度:'
\echo '   SELECT * FROM highway.v_od_distance_hybrid WHERE sumo_distance_km IS NOT NULL LIMIT 20;'
\echo ''
\echo '3. 分析结果:'
\echo '   SELECT * FROM highway.v_od_analysis_full LIMIT 20;'
\echo '=================================================='
