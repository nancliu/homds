-- ============================================
-- 填充缺失的速度数据 v2
-- ============================================
-- 问题: weekend/holiday_free/holiday_nofree模式缺失速度数据
-- 解决: 使用相同门架+时段的workday平均速度填充
-- 限制: 只填充那些在workday中有速度数据的门架
-- ============================================

\echo '========================================='
\echo '开始填充缺失的速度数据 (v2)...'
\echo '========================================='

-- Step 1: 查看当前速度数据覆盖率
\echo 'Step 1: 当前速度数据覆盖率'
SELECT
    pattern_type,
    COUNT(*) AS total_records,
    COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) AS with_speed,
    ROUND(100.0 * COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) / COUNT(*), 2) AS coverage_pct
FROM highway.baseline_gantry_hourly
GROUP BY pattern_type
ORDER BY pattern_type;

-- Step 2: 创建临时表存储workday速度参考值
\echo 'Step 2: 创建workday速度参考值表'
DROP TABLE IF EXISTS temp_workday_speed_reference;
CREATE TEMP TABLE temp_workday_speed_reference AS
SELECT
    gantry_id,
    hour,
    AVG(avg_speed) AS ref_avg_speed,
    AVG(free_flow_speed) AS ref_free_flow_speed,
    COUNT(*) AS ref_count
FROM highway.baseline_gantry_hourly
WHERE pattern_type = 'workday'
  AND avg_speed IS NOT NULL
  AND avg_speed > 0
GROUP BY gantry_id, hour;

SELECT COUNT(*) AS reference_records FROM temp_workday_speed_reference;

-- Step 3: 更新weekend的速度数据
\echo 'Step 3: 更新weekend速度数据'
WITH updated AS (
    UPDATE highway.baseline_gantry_hourly bg
    SET
        avg_speed = ref.ref_avg_speed,
        free_flow_speed = ref.ref_free_flow_speed
    FROM temp_workday_speed_reference ref
    WHERE bg.gantry_id = ref.gantry_id
      AND bg.hour = ref.hour
      AND bg.pattern_type = 'weekend'
      AND (bg.avg_speed IS NULL OR bg.avg_speed = 0)
    RETURNING bg.gantry_id
)
SELECT COUNT(*) AS updated_records FROM updated;

-- Step 4: 更新holiday_free的速度数据
\echo 'Step 4: 更新holiday_free速度数据'
WITH updated AS (
    UPDATE highway.baseline_gantry_hourly bg
    SET
        avg_speed = ref.ref_avg_speed,
        free_flow_speed = ref.ref_free_flow_speed
    FROM temp_workday_speed_reference ref
    WHERE bg.gantry_id = ref.gantry_id
      AND bg.hour = ref.hour
      AND bg.pattern_type = 'holiday_free'
      AND (bg.avg_speed IS NULL OR bg.avg_speed = 0)
    RETURNING bg.gantry_id
)
SELECT COUNT(*) AS updated_records FROM updated;

-- Step 5: 更新holiday_nofree的速度数据
\echo 'Step 5: 更新holiday_nofree速度数据'
WITH updated AS (
    UPDATE highway.baseline_gantry_hourly bg
    SET
        avg_speed = ref.ref_avg_speed,
        free_flow_speed = ref.ref_free_flow_speed
    FROM temp_workday_speed_reference ref
    WHERE bg.gantry_id = ref.gantry_id
      AND bg.hour = ref.hour
      AND bg.pattern_type = 'holiday_nofree'
      AND (bg.avg_speed IS NULL OR bg.avg_speed = 0)
    RETURNING bg.gantry_id
)
SELECT COUNT(*) AS updated_records FROM updated;

-- Step 6: 查看更新后的覆盖率
\echo '========================================='
\echo 'Step 6: 更新后的速度数据覆盖率'
\echo '========================================='
SELECT
    pattern_type,
    COUNT(*) AS total_records,
    COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) AS with_speed,
    ROUND(100.0 * COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) / COUNT(*), 2) AS coverage_pct
FROM highway.baseline_gantry_hourly
GROUP BY pattern_type
ORDER BY pattern_type;

-- Step 7: 按门架路线统计覆盖率
\echo 'Step 7: 按路线统计速度数据覆盖率'
SELECT
    pg.route_code,
    COUNT(DISTINCT bg.gantry_id) AS total_gantries,
    COUNT(DISTINCT CASE WHEN bg.avg_speed IS NOT NULL AND bg.avg_speed > 0 THEN bg.gantry_id END) AS gantries_with_speed,
    ROUND(100.0 * COUNT(DISTINCT CASE WHEN bg.avg_speed IS NOT NULL AND bg.avg_speed > 0 THEN bg.gantry_id END) / COUNT(DISTINCT bg.gantry_id), 2) AS coverage_pct
FROM highway.baseline_gantry_hourly bg
JOIN dim.point_gantry pg ON bg.gantry_id = pg.gantry_id
WHERE bg.pattern_type = 'workday'
GROUP BY pg.route_code
ORDER BY coverage_pct DESC;

-- 清理
DROP TABLE IF EXISTS temp_workday_speed_reference;

\echo '========================================='
\echo '速度数据填充完成！'
\echo '========================================='
