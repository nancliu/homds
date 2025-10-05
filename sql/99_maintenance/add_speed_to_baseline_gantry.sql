-- =====================================================================
-- 补丁: 为baseline_gantry_hourly添加速度数据
-- =====================================================================
-- 问题: 当前所有avg_speed字段为NULL
-- 原因: 导入函数未从baseline.baseflow_pattern_gantry获取速度数据
-- 解决: 从baseline表重新计算并更新速度数据
-- =====================================================================

\timing

-- 检查baseline.baseflow_pattern_gantry是否有速度字段
\echo 'Checking if baseline.baseflow_pattern_gantry has speed data...'
SELECT
    COUNT(*) as total_records,
    COUNT(avg_speed) as records_with_speed,
    MIN(avg_speed) as min_speed,
    MAX(avg_speed) as max_speed,
    ROUND(AVG(avg_speed), 2) as avg_speed
FROM baseline.baseflow_pattern_gantry
WHERE avg_speed IS NOT NULL;

-- 如果baseline表也没有速度数据，则从源数据zngs.flow_gantry计算
\echo ''
\echo 'Calculating speed from zngs.flow_gantry and updating baseline_gantry_hourly...'

-- 创建临时聚合表
DROP TABLE IF EXISTS temp_gantry_speed_agg;
CREATE TEMP TABLE temp_gantry_speed_agg AS
WITH hourly_speed AS (
    SELECT
        fg.gantry_id,
        EXTRACT(HOUR FROM fg.start_time) as hour,
        -- 判断时间模式
        CASE
            WHEN EXTRACT(DOW FROM fg.start_time) IN (0, 6) THEN 'weekend'
            ELSE 'workday'
        END as pattern_type,
        fg.avg_speed,
        fg.total_traffic
    FROM zngs.flow_gantry fg
    WHERE fg.avg_speed > 0  -- 过滤无效速度
        AND fg.total_traffic > 0
)
SELECT
    gantry_id,
    pattern_type,
    hour,
    ROUND(AVG(avg_speed)::numeric, 2) as avg_speed,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY avg_speed)::numeric, 2) as median_speed,
    ROUND(PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY avg_speed)::numeric, 2) as p85_speed,
    ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY avg_speed)::numeric, 2) as p95_speed,
    COUNT(*) as speed_sample_count
FROM hourly_speed
GROUP BY gantry_id, pattern_type, hour;

-- 创建索引加速更新
CREATE INDEX idx_temp_gantry_speed_lookup
ON temp_gantry_speed_agg(gantry_id, pattern_type, hour);

ANALYZE temp_gantry_speed_agg;

\echo ''
\echo 'Updating baseline_gantry_hourly with speed data...'

-- 更新baseline_gantry_hourly表
UPDATE highway.baseline_gantry_hourly bg
SET
    avg_speed = COALESCE(tgs.avg_speed, 0),
    free_flow_speed = COALESCE(tgs.p95_speed, 0),
    updated_at = CURRENT_TIMESTAMP
FROM temp_gantry_speed_agg tgs
WHERE bg.gantry_id = tgs.gantry_id
    AND bg.pattern_type = tgs.pattern_type
    AND bg.hour = tgs.hour;

-- 统计更新结果
\echo ''
\echo '========================================='
\echo 'Speed data update complete!'
\echo '========================================='

SELECT
    COUNT(*) as total_records,
    COUNT(*) FILTER (WHERE avg_speed > 0) as records_with_speed,
    COUNT(*) FILTER (WHERE avg_speed = 0) as records_no_speed,
    ROUND(AVG(avg_speed), 2) as avg_speed,
    MIN(avg_speed) as min_speed,
    MAX(avg_speed) as max_speed
FROM highway.baseline_gantry_hourly;

\echo ''
\echo 'Speed data by pattern type:'
SELECT
    pattern_type,
    COUNT(*) as total,
    COUNT(*) FILTER (WHERE avg_speed > 0) as with_speed,
    ROUND(AVG(avg_speed), 2) as avg_speed,
    ROUND(MIN(avg_speed), 2) as min_speed,
    ROUND(MAX(avg_speed), 2) as max_speed
FROM highway.baseline_gantry_hourly
GROUP BY pattern_type
ORDER BY pattern_type;

-- 清理临时表
DROP TABLE IF EXISTS temp_gantry_speed_agg;

\echo ''
\echo '✓ Speed data patch applied successfully!'
