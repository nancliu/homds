-- ============================================
-- 清理错误的速度数据
-- ============================================
-- 原因: avg_speed数据来源不正确（来自zngs.flow_gantry测试数据）
-- 操作: 将所有速度相关字段设为NULL，等待数据团队提供正确数据
-- 影响: highway.baseline_gantry_hourly表中的速度字段
-- ============================================

\echo '========================================='
\echo '清理错误的速度数据...'
\echo '========================================='

-- Step 1: 检查当前速度数据分布
\echo 'Step 1: 当前速度数据分布'
SELECT
    'Before Cleanup' AS status,
    pattern_type,
    COUNT(*) AS total_records,
    COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) AS with_speed,
    ROUND(100.0 * COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL AND avg_speed > 0) / COUNT(*), 2) AS coverage_pct
FROM highway.baseline_gantry_hourly
GROUP BY pattern_type
ORDER BY pattern_type;

-- Step 2: 清除avg_speed和free_flow_speed
\echo 'Step 2: 清除速度字段数据'
UPDATE highway.baseline_gantry_hourly
SET
    avg_speed = NULL,
    free_flow_speed = NULL
WHERE avg_speed IS NOT NULL OR free_flow_speed IS NOT NULL;

-- Step 3: 验证清理结果
\echo 'Step 3: 清理后验证'
SELECT
    'After Cleanup' AS status,
    pattern_type,
    COUNT(*) AS total_records,
    COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL) AS with_speed,
    ROUND(100.0 * COUNT(avg_speed) FILTER (WHERE avg_speed IS NOT NULL) / COUNT(*), 2) AS coverage_pct
FROM highway.baseline_gantry_hourly
GROUP BY pattern_type
ORDER BY pattern_type;

\echo '========================================='
\echo '速度数据已清理完成'
\echo '========================================='
\echo '说明:'
\echo '1. avg_speed和free_flow_speed字段已设为NULL'
\echo '2. 字段结构保留，等待数据团队提供正确数据'
\echo '3. 正确的数据来源应该是: baseline.baseflow_pattern_gantry'
\echo '   （需要先修改baseline层表结构添加速度字段）'
\echo '========================================='
