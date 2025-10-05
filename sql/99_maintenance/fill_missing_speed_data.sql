-- ============================================
-- 填充缺失的速度数据
-- ============================================
-- 问题: weekend/holiday_free/holiday_nofree模式缺失速度数据
-- 解决: 使用相同门架+时段的workday平均速度填充
-- ============================================

\echo '========================================='
\echo '开始填充缺失的速度数据...'
\echo '========================================='

-- Step 1: 创建临时表存储workday速度参考值
DROP TABLE IF EXISTS temp_workday_speed_reference;
CREATE TEMP TABLE temp_workday_speed_reference AS
SELECT
    gantry_id,
    hour,
    AVG(avg_speed) AS ref_avg_speed,
    AVG(free_flow_speed) AS ref_free_flow_speed
FROM highway.baseline_gantry_hourly
WHERE pattern_type = 'workday'
  AND avg_speed IS NOT NULL
  AND avg_speed > 0
GROUP BY gantry_id, hour;

\echo 'Step 1: Workday速度参考值已创建'
SELECT COUNT(*) AS reference_records FROM temp_workday_speed_reference;

-- Step 2: 更新门架基准表（baseline_gantry_hourly）
UPDATE highway.baseline_gantry_hourly bg
SET
    avg_speed = ref.ref_avg_speed,
    free_flow_speed = ref.ref_free_flow_speed
FROM temp_workday_speed_reference ref
WHERE bg.gantry_id = ref.gantry_id
  AND bg.hour = ref.hour
  AND bg.pattern_type IN ('weekend', 'holiday_free', 'holiday_nofree')
  AND (bg.avg_speed IS NULL OR bg.avg_speed = 0);

\echo 'Step 2: 门架基准速度已更新'

-- Step 3: 统计更新结果
\echo '========================================='
\echo '更新结果统计:'
\echo '========================================='

SELECT
    pattern_type,
    COUNT(*) AS total_records,
    COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) AS with_speed,
    ROUND(100.0 * COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) / COUNT(*), 2) AS coverage_pct
FROM highway.baseline_gantry_hourly
GROUP BY pattern_type
ORDER BY pattern_type;

-- Step 4: 更新路段基准表（baseline_section_hourly）
\echo '========================================='
\echo '更新路段基准速度数据...'
\echo '========================================='

DROP TABLE IF EXISTS temp_section_workday_speed;
CREATE TEMP TABLE temp_section_workday_speed AS
SELECT
    section_code,
    hour,
    AVG(avg_speed) AS ref_avg_speed
FROM highway.baseline_section_hourly
WHERE pattern_type = 'workday'
  AND avg_speed IS NOT NULL
  AND avg_speed > 0
GROUP BY section_code, hour;

UPDATE highway.baseline_section_hourly bs
SET avg_speed = ref.ref_avg_speed
FROM temp_section_workday_speed ref
WHERE bs.section_code = ref.section_code
  AND bs.hour = ref.hour
  AND bs.pattern_type IN ('weekend', 'holiday_free', 'holiday_nofree')
  AND (bs.avg_speed IS NULL OR bs.avg_speed = 0);

\echo 'Step 4: 路段基准速度已更新'

-- Step 5: 更新路线基准表（baseline_route_hourly）
\echo '========================================='
\echo '更新路线基准速度数据...'
\echo '========================================='

DROP TABLE IF EXISTS temp_route_workday_speed;
CREATE TEMP TABLE temp_route_workday_speed AS
SELECT
    route_code,
    hour,
    AVG(avg_speed) AS ref_avg_speed
FROM highway.baseline_route_hourly
WHERE pattern_type = 'workday'
  AND avg_speed IS NOT NULL
  AND avg_speed > 0
GROUP BY route_code, hour;

UPDATE highway.baseline_route_hourly br
SET avg_speed = ref.ref_avg_speed
FROM temp_route_workday_speed ref
WHERE br.route_code = ref.section_code
  AND br.hour = ref.hour
  AND br.pattern_type IN ('weekend', 'holiday_free', 'holiday_nofree')
  AND (br.avg_speed IS NULL OR br.avg_speed = 0);

\echo 'Step 5: 路线基准速度已更新'

-- Step 6: 更新示范段基准表（baseline_demonstration_hourly）
\echo '========================================='
\echo '更新示范段基准速度数据...'
\echo '========================================='

DROP TABLE IF EXISTS temp_demonstration_workday_speed;
CREATE TEMP TABLE temp_demonstration_workday_speed AS
SELECT
    demonstration_id,
    hour,
    AVG(avg_speed) AS ref_avg_speed
FROM highway.baseline_demonstration_hourly
WHERE pattern_type = 'workday'
  AND avg_speed IS NOT NULL
  AND avg_speed > 0
GROUP BY demonstration_id, hour;

UPDATE highway.baseline_demonstration_hourly bd
SET avg_speed = ref.ref_avg_speed
FROM temp_demonstration_workday_speed ref
WHERE bd.demonstration_id = ref.demonstration_id
  AND bd.hour = ref.hour
  AND bd.pattern_type IN ('weekend', 'holiday_free', 'holiday_nofree')
  AND (bd.avg_speed IS NULL OR bd.avg_speed = 0);

\echo 'Step 6: 示范段基准速度已更新'

-- 清理临时表
DROP TABLE IF EXISTS temp_workday_speed_reference;
DROP TABLE IF EXISTS temp_section_workday_speed;
DROP TABLE IF EXISTS temp_route_workday_speed;
DROP TABLE IF EXISTS temp_demonstration_workday_speed;

\echo '========================================='
\echo '速度数据填充完成！'
\echo '========================================='

-- 最终验证
\echo '最终数据覆盖率验证:'
SELECT
    'Gantry' AS dimension,
    pattern_type,
    COUNT(*) AS total,
    COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) AS with_speed,
    ROUND(100.0 * COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) / COUNT(*), 2) AS coverage_pct
FROM highway.baseline_gantry_hourly
GROUP BY pattern_type
UNION ALL
SELECT
    'Section' AS dimension,
    pattern_type,
    COUNT(*) AS total,
    COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) AS with_speed,
    ROUND(100.0 * COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) / COUNT(*), 2) AS coverage_pct
FROM highway.baseline_section_hourly
GROUP BY pattern_type
UNION ALL
SELECT
    'Route' AS dimension,
    pattern_type,
    COUNT(*) AS total,
    COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) AS with_speed,
    ROUND(100.0 * COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) / COUNT(*), 2) AS coverage_pct
FROM highway.baseline_route_hourly
GROUP BY pattern_type
UNION ALL
SELECT
    'Demonstration' AS dimension,
    pattern_type,
    COUNT(*) AS total,
    COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) AS with_speed,
    ROUND(100.0 * COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) / COUNT(*), 2) AS coverage_pct
FROM highway.baseline_demonstration_hourly
GROUP BY pattern_type
ORDER BY dimension, pattern_type;
