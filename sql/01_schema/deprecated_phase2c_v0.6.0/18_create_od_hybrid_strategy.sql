-- =====================================================
-- 18_create_od_hybrid_strategy.sql
-- OD路径计算混合策略：SUMO精确距离 + 通行时间拥堵分析
-- =====================================================
-- 版本: v0.7.0
-- 作者: HOMDS Team
-- 日期: 2025-10-06
-- =====================================================

-- 策略说明：
-- 方法1（通行时间反推）：route_distance_km - 反映运营特征，包含延误
-- 方法4（SUMO duarouter）：sumo_distance_km - 路网最短距离，纯几何
-- 混合策略：优先使用SUMO距离，结合真实通行时间进行拥堵分析

-- =====================================================
-- Step 1: 扩展baseline_od_hourly表结构
-- =====================================================

-- 添加SUMO相关字段
ALTER TABLE highway.baseline_od_hourly
ADD COLUMN IF NOT EXISTS sumo_distance_km NUMERIC(10,2);

ALTER TABLE highway.baseline_od_hourly
ADD COLUMN IF NOT EXISTS sumo_edge_count INTEGER;

ALTER TABLE highway.baseline_od_hourly
ADD COLUMN IF NOT EXISTS sumo_edges JSONB;

ALTER TABLE highway.baseline_od_hourly
ADD COLUMN IF NOT EXISTS sumo_calculated_at TIMESTAMP;

-- 添加注释
COMMENT ON COLUMN highway.baseline_od_hourly.sumo_distance_km
IS 'SUMO duarouter计算的路网最短距离（km）- 基于Dijkstra算法';

COMMENT ON COLUMN highway.baseline_od_hourly.sumo_edge_count
IS 'SUMO路径包含的边缘数量';

COMMENT ON COLUMN highway.baseline_od_hourly.sumo_edges
IS 'SUMO路径的完整边缘序列（JSON数组）';

COMMENT ON COLUMN highway.baseline_od_hourly.sumo_calculated_at
IS 'SUMO路径计算时间戳';

-- =====================================================
-- Step 2: 创建混合策略核心视图
-- =====================================================

DROP VIEW IF EXISTS highway.v_od_hybrid_metrics CASCADE;

CREATE VIEW highway.v_od_hybrid_metrics AS
SELECT
    origin_id,
    destination_id,
    od_type_combination,
    pattern_type,
    hour,

    -- ===== 距离指标 =====
    route_distance_km as time_based_distance,      -- 方法1：通行时间反推
    sumo_distance_km as sumo_distance,             -- 方法4：SUMO精确距离

    -- 智能距离选择（优先SUMO）
    COALESCE(sumo_distance_km, route_distance_km) as best_distance_km,

    -- 距离来源标识
    CASE
        WHEN sumo_distance_km IS NOT NULL THEN 'sumo'
        WHEN route_distance_km IS NOT NULL THEN 'time_backtrack'
        ELSE 'none'
    END as distance_source,

    -- 距离差异（识别绕行或数据异常）
    CASE
        WHEN sumo_distance_km IS NOT NULL AND route_distance_km IS NOT NULL THEN
            route_distance_km - sumo_distance_km
        ELSE NULL
    END as distance_diff_km,

    -- 距离差异百分比
    CASE
        WHEN sumo_distance_km IS NOT NULL AND route_distance_km IS NOT NULL AND sumo_distance_km > 0 THEN
            ROUND(((route_distance_km - sumo_distance_km) / sumo_distance_km) * 100, 2)
        ELSE NULL
    END as distance_diff_pct,

    -- ===== 通行时间指标（始终使用真实数据）=====
    avg_travel_time as actual_travel_time_min,
    estimated_free_flow_time as old_free_flow_time_min,  -- 基于方法1的估算

    -- 基于SUMO距离重新计算自由流时间
    CASE
        WHEN sumo_distance_km IS NOT NULL AND sumo_distance_km > 0 THEN
            ROUND((sumo_distance_km / 100.0) * 60, 2)  -- 假设100km/h
        ELSE estimated_free_flow_time
    END as sumo_free_flow_time_min,

    -- ===== 速度指标 =====
    -- 真实平均速度（基于SUMO距离）
    CASE
        WHEN sumo_distance_km IS NOT NULL AND avg_travel_time > 0 THEN
            ROUND(sumo_distance_km / (avg_travel_time / 60.0), 2)
        WHEN route_distance_km IS NOT NULL AND avg_travel_time > 0 THEN
            ROUND(route_distance_km / (avg_travel_time / 60.0), 2)
        ELSE NULL
    END as actual_avg_speed_kmh,

    -- 自由流速度（基于SUMO距离）
    CASE
        WHEN sumo_distance_km IS NOT NULL THEN 100.0
        ELSE 100.0
    END as free_flow_speed_kmh,

    -- ===== 拥堵指标（修正版）=====
    -- 拥堵指数（实际时间/自由流时间）
    CASE
        WHEN sumo_distance_km IS NOT NULL AND sumo_distance_km > 0 THEN
            ROUND(avg_travel_time / ((sumo_distance_km / 100.0) * 60), 2)
        WHEN route_distance_km IS NOT NULL AND estimated_free_flow_time > 0 THEN
            ROUND(avg_travel_time / estimated_free_flow_time, 2)
        ELSE NULL
    END as congestion_index,

    -- 拥堵等级
    CASE
        WHEN sumo_distance_km IS NOT NULL AND avg_travel_time > 0 THEN
            CASE
                WHEN (sumo_distance_km / (avg_travel_time / 60.0)) < 40 THEN '严重拥堵'
                WHEN (sumo_distance_km / (avg_travel_time / 60.0)) < 60 THEN '中度拥堵'
                WHEN (sumo_distance_km / (avg_travel_time / 60.0)) < 80 THEN '轻度拥堵'
                ELSE '正常'
            END
        WHEN route_distance_km IS NOT NULL AND estimated_free_flow_time > 0 THEN
            CASE
                WHEN avg_travel_time / estimated_free_flow_time > 2.0 THEN '严重拥堵'
                WHEN avg_travel_time / estimated_free_flow_time > 1.5 THEN '中度拥堵'
                WHEN avg_travel_time / estimated_free_flow_time > 1.2 THEN '轻度拥堵'
                ELSE '正常'
            END
        ELSE NULL
    END as congestion_level,

    -- ===== 延误分析 =====
    -- 非行驶时间（收费站、服务区等）
    CASE
        WHEN sumo_distance_km IS NOT NULL AND sumo_distance_km > 0 THEN
            ROUND(avg_travel_time - (sumo_distance_km / 100.0 * 60), 2)
        ELSE NULL
    END as non_driving_time_min,

    -- 非行驶时间占比
    CASE
        WHEN sumo_distance_km IS NOT NULL AND avg_travel_time > 0 THEN
            ROUND(((avg_travel_time - (sumo_distance_km / 100.0 * 60)) / avg_travel_time) * 100, 2)
        ELSE NULL
    END as non_driving_time_pct,

    -- ===== 路径细节 =====
    sumo_edge_count,
    sumo_edges,

    -- ===== 元数据 =====
    mean_flow,
    od_rank,
    baseline_batch_id,
    sumo_calculated_at,
    route_calculated_at

FROM highway.baseline_od_hourly;

COMMENT ON VIEW highway.v_od_hybrid_metrics IS 'OD混合策略综合指标视图 - 结合SUMO精确距离和真实通行时间';

-- =====================================================
-- Step 3: 创建SUMO数据导入函数
-- =====================================================

CREATE OR REPLACE FUNCTION highway.import_sumo_distances_from_json(
    p_json_file TEXT
)
RETURNS TABLE (
    imported_count INTEGER,
    updated_od_count INTEGER,
    failed_count INTEGER
) AS $$
DECLARE
    v_imported INTEGER := 0;
    v_updated INTEGER := 0;
    v_failed INTEGER := 0;
    v_json_content JSONB;
    rec RECORD;
BEGIN
    RAISE NOTICE '开始导入SUMO距离数据...';

    -- 读取JSON文件（需要管理员权限或使用COPY）
    -- 这里假设已经通过其他方式加载到临时表

    -- 从临时表导入
    FOR rec IN (
        SELECT
            origin_taz,
            dest_taz,
            duarouter_distance_km,
            duarouter_edge_count,
            duarouter_edges
        FROM temp_sumo_import
    ) LOOP
        v_imported := v_imported + 1;

        BEGIN
            -- 更新baseline_od_hourly
            UPDATE highway.baseline_od_hourly
            SET
                sumo_distance_km = rec.duarouter_distance_km,
                sumo_edge_count = rec.duarouter_edge_count,
                sumo_edges = rec.duarouter_edges,
                sumo_calculated_at = CURRENT_TIMESTAMP
            WHERE origin_id = rec.origin_taz
              AND destination_id = rec.dest_taz;

            GET DIAGNOSTICS v_updated = ROW_COUNT;

            IF v_updated > 0 THEN
                v_updated := v_updated + v_updated;
            ELSE
                v_failed := v_failed + 1;
                RAISE WARNING 'OD对未找到: % → %', rec.origin_taz, rec.dest_taz;
            END IF;

        EXCEPTION WHEN OTHERS THEN
            v_failed := v_failed + 1;
            RAISE WARNING 'OD对导入失败: % → %, 错误: %',
                rec.origin_taz, rec.dest_taz, SQLERRM;
        END;

        -- 每100条报告一次进度
        IF v_imported % 100 = 0 THEN
            RAISE NOTICE '已导入: %, 更新: %, 失败: %', v_imported, v_updated, v_failed;
        END IF;
    END LOOP;

    RAISE NOTICE 'SUMO距离导入完成！总计: %, 更新: %, 失败: %',
        v_imported, v_updated, v_failed;

    RETURN QUERY SELECT v_imported, v_updated, v_failed;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.import_sumo_distances_from_json IS '从JSON文件导入SUMO计算的距离数据';

-- =====================================================
-- Step 4: 创建分析查询函数
-- =====================================================

-- 4.1 识别高延误短途OD对
CREATE OR REPLACE FUNCTION highway.find_high_delay_short_od(
    p_max_distance NUMERIC DEFAULT 20.0,
    p_min_delay_factor NUMERIC DEFAULT 3.0,
    p_limit INTEGER DEFAULT 20
)
RETURNS TABLE (
    origin_id VARCHAR,
    destination_id VARCHAR,
    sumo_distance_km NUMERIC,
    avg_travel_time NUMERIC,
    theoretical_time_min NUMERIC,
    non_driving_time_min NUMERIC,
    delay_factor NUMERIC,
    pattern_type VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        v.origin_id,
        v.destination_id,
        v.sumo_distance,
        v.actual_travel_time_min,
        v.sumo_free_flow_time_min as theoretical_time,
        v.non_driving_time_min,
        ROUND(v.actual_travel_time_min / v.sumo_free_flow_time_min, 2) as delay_factor,
        v.pattern_type
    FROM highway.v_od_hybrid_metrics v
    WHERE v.sumo_distance IS NOT NULL
      AND v.sumo_distance < p_max_distance
      AND v.actual_travel_time_min > v.sumo_free_flow_time_min * p_min_delay_factor
    ORDER BY v.non_driving_time_min DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION highway.find_high_delay_short_od IS '识别通行时间异常高的短途OD对（疑似收费站延误）';

-- 4.2 拥堵Top-N分析
CREATE OR REPLACE FUNCTION highway.get_top_congested_od(
    p_hour INTEGER DEFAULT NULL,
    p_pattern_type VARCHAR DEFAULT NULL,
    p_limit INTEGER DEFAULT 20
)
RETURNS TABLE (
    od_rank INTEGER,
    origin_id VARCHAR,
    destination_id VARCHAR,
    sumo_distance_km NUMERIC,
    actual_avg_speed_kmh NUMERIC,
    congestion_index NUMERIC,
    congestion_level VARCHAR,
    pattern_type VARCHAR,
    hour INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        ROW_NUMBER() OVER (ORDER BY v.congestion_index DESC)::INTEGER,
        v.origin_id,
        v.destination_id,
        v.sumo_distance,
        v.actual_avg_speed_kmh,
        v.congestion_index,
        v.congestion_level,
        v.pattern_type,
        v.hour
    FROM highway.v_od_hybrid_metrics v
    WHERE v.sumo_distance IS NOT NULL
      AND (p_hour IS NULL OR v.hour = p_hour)
      AND (p_pattern_type IS NULL OR v.pattern_type = p_pattern_type)
      AND v.congestion_index > 1.0
    ORDER BY v.congestion_index DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION highway.get_top_congested_od IS '获取拥堵最严重的Top-N OD对';

-- =====================================================
-- 使用说明
-- =====================================================

-- 1. 导入SUMO计算结果（先准备临时表）
-- CREATE TEMP TABLE temp_sumo_import (
--     origin_taz VARCHAR,
--     dest_taz VARCHAR,
--     duarouter_distance_km NUMERIC,
--     duarouter_edge_count INTEGER,
--     duarouter_edges JSONB
-- );
--
-- COPY temp_sumo_import FROM 'd:/projects/homds/output/sumo_distances.csv' CSV HEADER;
--
-- SELECT * FROM highway.import_sumo_distances_from_json('dummy');

-- 2. 查询混合指标
-- SELECT * FROM highway.v_od_hybrid_metrics
-- WHERE sumo_distance IS NOT NULL
-- LIMIT 20;

-- 3. 识别高延误短途OD对
-- SELECT * FROM highway.find_high_delay_short_od(20.0, 3.0, 20);

-- 4. 查询拥堵Top-20（早高峰）
-- SELECT * FROM highway.get_top_congested_od(8, 'workday', 20);

-- 5. 距离对比分析
-- SELECT
--     distance_source,
--     COUNT(*) as count,
--     AVG(best_distance_km) as avg_distance,
--     AVG(ABS(distance_diff_pct)) as avg_diff_pct
-- FROM highway.v_od_hybrid_metrics
-- GROUP BY distance_source;

-- =====================================================
-- 脚本执行完成
-- =====================================================
DO $$
BEGIN
    RAISE NOTICE '===== OD混合策略数据库组件创建完成 =====';
    RAISE NOTICE '已扩展表: highway.baseline_od_hourly（+4个SUMO字段）';
    RAISE NOTICE '已创建视图: highway.v_od_hybrid_metrics（混合指标）';
    RAISE NOTICE '已创建函数: import_sumo_distances_from_json, find_high_delay_short_od, get_top_congested_od';
    RAISE NOTICE '下一步: 运行Python脚本批量计算SUMO距离';
END $$;
