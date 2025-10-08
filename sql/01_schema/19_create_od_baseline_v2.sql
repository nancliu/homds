-- =====================================================
-- 19_create_od_baseline_v2.sql
-- OD基准表v2 - 基于混合策略的轻量级设计
-- =====================================================
-- 版本: v0.7.0
-- 作者: HOMDS Team
-- 日期: 2025-10-06
-- =====================================================

-- 设计原则：
-- 1. 分离距离计算和流量统计（避免6M+记录存储距离）
-- 2. OD距离表：仅存储Top-3000 OD对的距离信息（轻量级）
-- 3. 流量数据：直接查询baseline.baseflow_pattern_od（已有6.1M记录）
-- 4. 混合策略：SUMO精确距离 + 通行时间拥堵分析

\echo '=================================================='
\echo 'Step 1: 创建OD距离主表（轻量级）'
\echo '=================================================='

-- OD距离表：仅存储距离相关信息
CREATE TABLE IF NOT EXISTS highway.od_route_distance (
    origin_id VARCHAR(100) NOT NULL,
    destination_id VARCHAR(100) NOT NULL,

    -- SUMO计算结果（方法4 - 精确几何距离）
    sumo_distance_km NUMERIC(10,2),
    sumo_edge_count INTEGER,
    sumo_edges JSONB,  -- 完整边缘序列
    sumo_calculated_at TIMESTAMP,

    -- 通行时间反推法（方法1 - 包含拥堵延误）
    time_based_distance_km NUMERIC(10,2),
    time_based_hops INTEGER,
    time_based_calculated_at TIMESTAMP,

    -- 元数据
    is_top_3000 BOOLEAN DEFAULT TRUE,
    priority_rank INTEGER,  -- 优先级排名（基于流量）
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (origin_id, destination_id)
);

-- 索引
CREATE INDEX IF NOT EXISTS idx_od_distance_top3000
ON highway.od_route_distance(priority_rank)
WHERE is_top_3000 = TRUE;

CREATE INDEX IF NOT EXISTS idx_od_distance_sumo
ON highway.od_route_distance(origin_id, destination_id)
WHERE sumo_distance_km IS NOT NULL;

-- 注释
COMMENT ON TABLE highway.od_route_distance IS
'OD路径距离表 - 存储Top-3000 OD对的路径距离信息（SUMO+通行时间混合策略）';

COMMENT ON COLUMN highway.od_route_distance.sumo_distance_km IS
'SUMO duarouter计算的最短路径距离（km）- 纯几何距离，基于Dijkstra算法';

COMMENT ON COLUMN highway.od_route_distance.time_based_distance_km IS
'基于通行时间反推的距离（km）- 包含拥堵延误，公式: (avg_travel_time/60) × 100km/h';

COMMENT ON COLUMN highway.od_route_distance.sumo_edges IS
'SUMO路径的完整边缘序列（JSONB数组）- 用于路径验证和可视化';

COMMENT ON COLUMN highway.od_route_distance.priority_rank IS
'优先级排名 - 基于总流量降序，1=最高流量';

\echo '✓ 已创建 highway.od_route_distance 表'

-- =====================================================
-- Step 2: 创建Top-3000 OD筛选视图
-- =====================================================

\echo ''
\echo 'Step 2: 创建Top-3000 OD筛选视图...'

DROP VIEW IF EXISTS highway.v_top3000_od_pairs CASCADE;

CREATE VIEW highway.v_top3000_od_pairs AS
WITH od_flow_by_type AS (
    SELECT
        origin_id,
        destination_id,
        origin_type,
        destination_type,
        od_type_combination,
        SUM(mean) as total_flow,
        AVG(avg_travel_time) as avg_travel_time,
        SUM(data_points_count) as total_data_points,
        COUNT(DISTINCT pattern_type) as pattern_count,
        COUNT(DISTINCT batch_id) as batch_count
    FROM baseline.baseflow_pattern_od
    GROUP BY origin_id, destination_id, origin_type, destination_type, od_type_combination
),
-- 每个OD对选择流量最高的类型组合
od_deduplicated AS (
    SELECT DISTINCT ON (origin_id, destination_id)
        origin_id,
        destination_id,
        origin_type,
        destination_type,
        od_type_combination,
        total_flow,
        avg_travel_time,
        total_data_points,
        pattern_count,
        batch_count
    FROM od_flow_by_type
    ORDER BY origin_id, destination_id, total_flow DESC
),
ranked_od AS (
    SELECT
        *,
        ROW_NUMBER() OVER (ORDER BY total_flow DESC) as flow_rank,
        ROUND(total_flow / NULLIF(total_data_points, 0), 2) as avg_flow_per_record
    FROM od_deduplicated
)
SELECT
    origin_id,
    destination_id,
    origin_type,
    destination_type,
    od_type_combination,
    flow_rank as priority_rank,
    ROUND(total_flow, 2) as total_flow,
    total_data_points,
    avg_flow_per_record,
    ROUND(avg_travel_time, 2) as avg_travel_time,
    pattern_count,
    batch_count
FROM ranked_od
WHERE flow_rank <= 3000
ORDER BY flow_rank;

COMMENT ON VIEW highway.v_top3000_od_pairs IS
'Top-3000 OD对筛选视图 - 基于总流量降序排序（数据源: baseline.baseflow_pattern_od）';

\echo '✓ 已创建 v_top3000_od_pairs 视图'

-- =====================================================
-- Step 3: 创建混合策略视图
-- =====================================================

\echo ''
\echo 'Step 3: 创建混合策略视图...'

DROP VIEW IF EXISTS highway.v_od_distance_hybrid CASCADE;

CREATE VIEW highway.v_od_distance_hybrid AS
SELECT
    ord.origin_id,
    ord.destination_id,
    ord.priority_rank,

    -- 距离字段（混合策略）
    COALESCE(ord.sumo_distance_km, ord.time_based_distance_km) as best_distance_km,
    ord.sumo_distance_km,
    ord.time_based_distance_km,

    -- 距离来源标识
    CASE
        WHEN ord.sumo_distance_km IS NOT NULL THEN 'sumo'
        WHEN ord.time_based_distance_km IS NOT NULL THEN 'time_based'
        ELSE 'none'
    END as distance_source,

    -- SUMO路径信息
    ord.sumo_edge_count,
    ord.sumo_edges,

    -- 计算覆盖率
    CASE
        WHEN ord.sumo_distance_km IS NOT NULL THEN 100.0
        ELSE 0.0
    END as sumo_coverage_pct,

    -- 时间戳
    ord.sumo_calculated_at,
    ord.time_based_calculated_at,
    ord.updated_at

FROM highway.od_route_distance ord
WHERE ord.is_top_3000 = TRUE
ORDER BY ord.priority_rank;

COMMENT ON VIEW highway.v_od_distance_hybrid IS
'OD距离混合策略视图 - 优先使用SUMO距离，回退到通行时间法';

\echo '✓ 已创建 v_od_distance_hybrid 视图'

-- =====================================================
-- Step 4: 创建OD完整分析视图
-- =====================================================

\echo ''
\echo 'Step 4: 创建OD完整分析视图...'

DROP VIEW IF EXISTS highway.v_od_analysis_full CASCADE;

CREATE VIEW highway.v_od_analysis_full AS
SELECT
    -- OD标识
    top3k.origin_id,
    top3k.destination_id,
    top3k.priority_rank,
    top3k.od_type_combination,

    -- 流量统计
    top3k.total_flow,
    top3k.avg_flow_per_record,
    top3k.total_data_points,

    -- 距离信息（混合策略）
    COALESCE(dist.sumo_distance_km, dist.time_based_distance_km) as distance_km,
    dist.distance_source,

    -- 通行时间
    top3k.avg_travel_time,

    -- 拥堵分析（仅当有SUMO距离时有效）
    CASE
        WHEN dist.sumo_distance_km IS NOT NULL AND top3k.avg_travel_time > 0 THEN
            ROUND(dist.sumo_distance_km / (top3k.avg_travel_time / 60.0), 2)
    END as actual_avg_speed_kmh,

    -- 拥堵指数（实际时间 / 自由流时间）
    CASE
        WHEN dist.sumo_distance_km IS NOT NULL AND dist.sumo_distance_km > 0 THEN
            ROUND(top3k.avg_travel_time / ((dist.sumo_distance_km / 100.0) * 60), 2)
    END as congestion_index,

    -- 边缘信息
    dist.sumo_edge_count,

    -- 数据质量
    top3k.pattern_count,
    top3k.batch_count

FROM highway.v_top3000_od_pairs top3k
LEFT JOIN highway.v_od_distance_hybrid dist
    ON top3k.origin_id = dist.origin_id
    AND top3k.destination_id = dist.destination_id
ORDER BY top3k.priority_rank;

COMMENT ON VIEW highway.v_od_analysis_full IS
'OD完整分析视图 - 整合流量统计、距离信息、拥堵指数（数据源: baseline.baseflow_pattern_od + highway.od_route_distance）';

\echo '✓ 已创建 v_od_analysis_full 视图'

-- =====================================================
-- Step 5: 创建更新时间戳触发器
-- =====================================================

\echo ''
\echo 'Step 5: 创建更新时间戳触发器...'

CREATE OR REPLACE FUNCTION highway.update_od_distance_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_od_distance_updated ON highway.od_route_distance;

CREATE TRIGGER trg_od_distance_updated
    BEFORE UPDATE ON highway.od_route_distance
    FOR EACH ROW
    EXECUTE FUNCTION highway.update_od_distance_timestamp();

\echo '✓ 已创建时间戳触发器'

-- =====================================================
-- Step 6: 验证创建结果
-- =====================================================

\echo ''
\echo '=================================================='
\echo '验证创建结果:'
\echo '=================================================='

-- 检查Top-3000视图
SELECT
    'Top-3000 OD视图' as object_name,
    COUNT(*) as od_count,
    MIN(priority_rank) as min_rank,
    MAX(priority_rank) as max_rank
FROM highway.v_top3000_od_pairs;

-- 检查距离表
SELECT
    'OD距离表' as object_name,
    COUNT(*) as total_records,
    COUNT(CASE WHEN sumo_distance_km IS NOT NULL THEN 1 END) as with_sumo,
    COUNT(CASE WHEN time_based_distance_km IS NOT NULL THEN 1 END) as with_time_based
FROM highway.od_route_distance;

\echo ''
\echo '=================================================='
\echo '创建完成!'
\echo '=================================================='
\echo ''
\echo '下一步操作:'
\echo '1. 初始化Top-3000 OD对: psql -f 20_initialize_top3000_od.sql'
\echo '2. 批量计算SUMO距离: python scripts/python/batch_calculate_sumo_routes.py'
\echo '3. 查看分析结果: SELECT * FROM highway.v_od_analysis_full LIMIT 20;'
\echo '=================================================='
