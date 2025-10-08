-- ============================================================================
-- 速度数据提升方案 - 验证脚本: 速度覆盖率检查
-- ============================================================================
-- 文件: verify_speed_coverage.sql
-- 目标: 验证baseline和highway层的速度数据覆盖情况
-- 执行时间: 预计1-2分钟
-- 依赖: Step 3已完成（批次已重新生成）
-- ============================================================================

\echo '========================================='
\echo 'Speed Data Coverage Verification'
\echo '========================================='

-- 设置输出格式
\pset border 2
\pset format wrapped

-- ============================================================================
-- Part 1: Baseline层速度覆盖统计
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 1: Baseline Layer Speed Coverage'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 1.1 按批次统计
\echo ''
\echo '1.1 Coverage by Batch:'
\echo '---------------------------------------------'
SELECT
    batch_id,
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct,
    COUNT(DISTINCT gantry_id) as unique_gantries,
    CASE
        WHEN COUNT(avg_speed) = 0 THEN '❌ NO SPEED'
        WHEN COUNT(avg_speed) = COUNT(*) THEN '✅ 100%'
        ELSE '⚠️ PARTIAL'
    END as status
FROM baseline.baseflow_pattern_gantry
GROUP BY batch_id
ORDER BY batch_id;

-- 1.2 按门架统计（Top 10有速度，Top 10无速度）
\echo ''
\echo '1.2 Top 10 Gantries with Speed Data:'
\echo '---------------------------------------------'
SELECT
    gantry_id,
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(AVG(avg_speed), 2) as avg_speed_kmh,
    ROUND(AVG(free_flow_speed), 2) as avg_free_flow_kmh
FROM baseline.baseflow_pattern_gantry
WHERE avg_speed IS NOT NULL
GROUP BY gantry_id
ORDER BY COUNT(*) DESC
LIMIT 10;

\echo ''
\echo '1.3 Gantries WITHOUT Speed Data (if any):'
\echo '---------------------------------------------'
SELECT
    gantry_id,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batches,
    COUNT(DISTINCT pattern_type) as patterns
FROM baseline.baseflow_pattern_gantry
WHERE avg_speed IS NULL
GROUP BY gantry_id
ORDER BY COUNT(*) DESC
LIMIT 10;

-- 1.4 按模式统计
\echo ''
\echo '1.4 Coverage by Pattern Type:'
\echo '---------------------------------------------'
SELECT
    pattern_type,
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct,
    ROUND(AVG(avg_speed), 2) as avg_speed_kmh
FROM baseline.baseflow_pattern_gantry
GROUP BY pattern_type
ORDER BY pattern_type;

-- 1.5 速度分布统计
\echo ''
\echo '1.5 Speed Distribution Statistics:'
\echo '---------------------------------------------'
SELECT
    '平均速度 (avg_speed)' as metric,
    ROUND(MIN(avg_speed), 2) as min_value,
    ROUND(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY avg_speed), 2) as p25,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY avg_speed), 2) as median,
    ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY avg_speed), 2) as p75,
    ROUND(MAX(avg_speed), 2) as max_value,
    ROUND(AVG(avg_speed), 2) as mean,
    ROUND(STDDEV(avg_speed), 2) as stddev
FROM baseline.baseflow_pattern_gantry
WHERE avg_speed IS NOT NULL

UNION ALL

SELECT
    '自由流速度 (free_flow_speed)' as metric,
    ROUND(MIN(free_flow_speed), 2),
    ROUND(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY free_flow_speed), 2),
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY free_flow_speed), 2),
    ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY free_flow_speed), 2),
    ROUND(MAX(free_flow_speed), 2),
    ROUND(AVG(free_flow_speed), 2),
    ROUND(STDDEV(free_flow_speed), 2)
FROM baseline.baseflow_pattern_gantry
WHERE free_flow_speed IS NOT NULL;

-- ============================================================================
-- Part 2: Highway层速度覆盖统计（如果表存在）
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 2: Highway Layer Speed Coverage'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 检查highway表是否存在
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'highway' AND table_name = 'baseline_gantry_hourly'
    ) THEN
        RAISE NOTICE 'Table highway.baseline_gantry_hourly exists';
    ELSE
        RAISE NOTICE 'Table highway.baseline_gantry_hourly does NOT exist';
        RAISE NOTICE 'Skipping Highway layer verification';
    END IF;
END $$;

-- 2.1 Highway层总体统计
\echo ''
\echo '2.1 Highway Layer Overall Statistics:'
\echo '---------------------------------------------'
SELECT
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct,
    COUNT(DISTINCT gantry_id) as unique_gantries,
    COUNT(DISTINCT batch_id) as unique_batches,
    CASE
        WHEN COUNT(avg_speed) = 0 THEN '❌ NO SPEED'
        WHEN COUNT(avg_speed) = COUNT(*) THEN '✅ 100%'
        ELSE '⚠️ PARTIAL'
    END as status
FROM highway.baseline_gantry_hourly
WHERE EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'highway' AND table_name = 'baseline_gantry_hourly'
);

-- 2.2 Highway层按批次统计
\echo ''
\echo '2.2 Highway Layer Coverage by Batch:'
\echo '---------------------------------------------'
SELECT
    batch_id,
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct
FROM highway.baseline_gantry_hourly
WHERE EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'highway' AND table_name = 'baseline_gantry_hourly'
)
GROUP BY batch_id
ORDER BY batch_id;

-- ============================================================================
-- Part 3: DWD层速度覆盖统计（源数据验证）
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 3: DWD Layer Speed Coverage (Source Data)'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 3.1 DWD层总体统计
\echo ''
\echo '3.1 DWD Layer Overall Statistics:'
\echo '---------------------------------------------'
SELECT
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct,
    COUNT(DISTINCT start_gantryid) as unique_gantries,
    MIN(start_time) as earliest_time,
    MAX(start_time) as latest_time
FROM dwd.dwd_flow_gantry_weekly;

-- 3.2 DWD层按路线统计（如果有路线信息）
\echo ''
\echo '3.2 DWD Layer Coverage by Route (via gantry prefix):'
\echo '---------------------------------------------'
SELECT
    SUBSTRING(start_gantryid FROM 1 FOR 6) as route_prefix,
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct,
    COUNT(DISTINCT start_gantryid) as unique_gantries
FROM dwd.dwd_flow_gantry_weekly
GROUP BY SUBSTRING(start_gantryid FROM 1 FOR 6)
ORDER BY route_prefix;

-- ============================================================================
-- Part 4: 数据流验证（DWD → Baseline → Highway）
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 4: Data Flow Verification'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 4.1 三层速度覆盖对比
\echo ''
\echo '4.1 Speed Coverage Comparison (3 Layers):'
\echo '---------------------------------------------'
WITH dwd_stats AS (
    SELECT
        'DWD Layer' as layer,
        1 as order_num,
        COUNT(DISTINCT start_gantryid) as gantry_count,
        COUNT(*) as total_records,
        COUNT(avg_speed) as speed_records,
        ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct
    FROM dwd.dwd_flow_gantry_weekly
),
baseline_stats AS (
    SELECT
        'Baseline Layer' as layer,
        2 as order_num,
        COUNT(DISTINCT gantry_id) as gantry_count,
        COUNT(*) as total_records,
        COUNT(avg_speed) as speed_records,
        ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct
    FROM baseline.baseflow_pattern_gantry
),
highway_stats AS (
    SELECT
        'Highway Layer' as layer,
        3 as order_num,
        COUNT(DISTINCT gantry_id) as gantry_count,
        COUNT(*) as total_records,
        COUNT(avg_speed) as speed_records,
        ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct
    FROM highway.baseline_gantry_hourly
    WHERE EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'highway' AND table_name = 'baseline_gantry_hourly'
    )
)
SELECT
    layer,
    gantry_count,
    total_records,
    speed_records,
    coverage_pct || '%' as coverage,
    CASE
        WHEN coverage_pct = 100 THEN '✅ COMPLETE'
        WHEN coverage_pct >= 90 THEN '⚠️ NEARLY COMPLETE'
        WHEN coverage_pct > 0 THEN '⚠️ PARTIAL'
        ELSE '❌ NO SPEED'
    END as status
FROM (
    SELECT * FROM dwd_stats
    UNION ALL SELECT * FROM baseline_stats
    UNION ALL SELECT * FROM highway_stats
) combined
ORDER BY order_num;

-- ============================================================================
-- Part 5: 异常检测
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 5: Anomaly Detection'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 5.1 异常速度值检测（<10 km/h 或 >150 km/h）
\echo ''
\echo '5.1 Anomalous Speed Values:'
\echo '---------------------------------------------'
SELECT
    'Too Low (<10 km/h)' as anomaly_type,
    COUNT(*) as count,
    MIN(avg_speed) as min_speed,
    MAX(avg_speed) as max_speed
FROM baseline.baseflow_pattern_gantry
WHERE avg_speed < 10

UNION ALL

SELECT
    'Too High (>150 km/h)' as anomaly_type,
    COUNT(*),
    MIN(avg_speed),
    MAX(avg_speed)
FROM baseline.baseflow_pattern_gantry
WHERE avg_speed > 150

UNION ALL

SELECT
    'Normal (10-150 km/h)' as anomaly_type,
    COUNT(*),
    MIN(avg_speed),
    MAX(avg_speed)
FROM baseline.baseflow_pattern_gantry
WHERE avg_speed BETWEEN 10 AND 150;

-- 5.2 自由流速度异常检测
\echo ''
\echo '5.2 Free Flow Speed Anomalies:'
\echo '---------------------------------------------'
SELECT
    gantry_id,
    batch_id,
    ROUND(avg_speed, 2) as avg_speed,
    ROUND(free_flow_speed, 2) as free_flow_speed,
    ROUND(free_flow_speed - avg_speed, 2) as speed_diff,
    CASE
        WHEN free_flow_speed < avg_speed THEN '⚠️ FREE_FLOW < AVG'
        WHEN free_flow_speed > avg_speed * 2 THEN '⚠️ FREE_FLOW > 2×AVG'
        ELSE '✓ Normal'
    END as status
FROM baseline.baseflow_pattern_gantry
WHERE avg_speed IS NOT NULL AND free_flow_speed IS NOT NULL
    AND (free_flow_speed < avg_speed OR free_flow_speed > avg_speed * 2)
ORDER BY ABS(free_flow_speed - avg_speed) DESC
LIMIT 10;

-- ============================================================================
-- Final Summary
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'VERIFICATION SUMMARY'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

DO $$
DECLARE
    v_baseline_coverage NUMERIC;
    v_highway_coverage NUMERIC;
    v_anomaly_count INT;
BEGIN
    -- 计算Baseline覆盖率
    SELECT ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2)
    INTO v_baseline_coverage
    FROM baseline.baseflow_pattern_gantry;

    -- 计算Highway覆盖率（如果表存在）
    IF EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'highway' AND table_name = 'baseline_gantry_hourly'
    ) THEN
        SELECT ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2)
        INTO v_highway_coverage
        FROM highway.baseline_gantry_hourly;
    ELSE
        v_highway_coverage := NULL;
    END IF;

    -- 计算异常值数量
    SELECT COUNT(*)
    INTO v_anomaly_count
    FROM baseline.baseflow_pattern_gantry
    WHERE avg_speed < 10 OR avg_speed > 150;

    -- 输出汇总
    RAISE NOTICE '';
    RAISE NOTICE 'Baseline Layer Speed Coverage: %.2f%%', v_baseline_coverage;

    IF v_highway_coverage IS NOT NULL THEN
        RAISE NOTICE 'Highway Layer Speed Coverage: %.2f%%', v_highway_coverage;
    END IF;

    RAISE NOTICE 'Anomalous Speed Values: %', v_anomaly_count;
    RAISE NOTICE '';

    -- 判断验收结果
    IF v_baseline_coverage = 100 THEN
        RAISE NOTICE '✅ PASSED: Baseline layer has 100%% speed coverage';
    ELSE
        RAISE WARNING '⚠️  FAILED: Baseline layer coverage is %.2f%% (expected 100%%)', v_baseline_coverage;
    END IF;

    IF v_anomaly_count = 0 THEN
        RAISE NOTICE '✅ PASSED: No anomalous speed values detected';
    ELSE
        RAISE WARNING '⚠️  WARNING: % anomalous speed values detected (check Part 5.1)', v_anomaly_count;
    END IF;
END $$;

\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Verification complete!'
\echo 'Next: Run data_quality_report.sql for detailed analysis'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
