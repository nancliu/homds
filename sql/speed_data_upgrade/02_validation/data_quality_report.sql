-- ============================================================================
-- 速度数据提升方案 - 验证脚本: 数据质量报告
-- ============================================================================
-- 文件: data_quality_report.sql
-- 目标: 生成完整的数据质量报告（CSV格式导出）
-- 执行时间: 预计2-3分钟
-- 依赖: Step 3已完成，verify_speed_coverage.sql已运行
-- 输出: output/reports/speed_data_quality_report.csv
-- ============================================================================

\echo '========================================='
\echo 'Data Quality Report Generation'
\echo '========================================='

-- 创建输出目录（如果不存在）
\! mkdir -p output/reports

-- 设置输出格式
\pset border 2
\pset format wrapped

-- ============================================================================
-- Part 1: 总体质量评分
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 1: Overall Quality Score'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

DROP TABLE IF EXISTS temp_quality_score;
CREATE TEMP TABLE temp_quality_score AS
WITH metrics AS (
    SELECT
        -- 完整性指标
        COUNT(*) as total_records,
        COUNT(avg_speed) as speed_records,
        COUNT(DISTINCT gantry_id) as unique_gantries,
        COUNT(DISTINCT batch_id) as unique_batches,

        -- 覆盖率
        ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as speed_coverage_pct,
        ROUND(COUNT(free_flow_speed)*100.0/COUNT(*), 2) as ffs_coverage_pct,

        -- 速度合理性
        COUNT(*) FILTER (WHERE avg_speed BETWEEN 10 AND 150) as reasonable_speed_count,
        COUNT(*) FILTER (WHERE avg_speed < 10 OR avg_speed > 150) as anomalous_speed_count,

        -- 自由流速度合理性
        COUNT(*) FILTER (WHERE free_flow_speed >= avg_speed AND free_flow_speed <= avg_speed * 2) as reasonable_ffs_count,
        COUNT(*) FILTER (WHERE free_flow_speed < avg_speed OR free_flow_speed > avg_speed * 2) as anomalous_ffs_count

    FROM baseline.baseflow_pattern_gantry
)
SELECT
    -- 基础指标
    total_records,
    speed_records,
    unique_gantries,
    unique_batches,
    speed_coverage_pct,
    ffs_coverage_pct,
    reasonable_speed_count,
    anomalous_speed_count,
    reasonable_ffs_count,
    anomalous_ffs_count,

    -- 计算质量分数（0-100）
    LEAST(100, GREATEST(0,
        speed_coverage_pct * 0.4 +  -- 速度覆盖率权重40%
        ffs_coverage_pct * 0.2 +     -- 自由流覆盖率权重20%
        (reasonable_speed_count::NUMERIC / NULLIF(speed_records, 0) * 100) * 0.3 +  -- 速度合理性权重30%
        (reasonable_ffs_count::NUMERIC / NULLIF(COUNT(*) FILTER (WHERE free_flow_speed IS NOT NULL), 0) * 100) * 0.1  -- 自由流合理性权重10%
    )) as quality_score,

    -- 评级
    CASE
        WHEN speed_coverage_pct >= 95 AND
             (reasonable_speed_count::NUMERIC / NULLIF(speed_records, 0) * 100) >= 95
        THEN 'A - Excellent'
        WHEN speed_coverage_pct >= 90 THEN 'B - Good'
        WHEN speed_coverage_pct >= 80 THEN 'C - Fair'
        WHEN speed_coverage_pct >= 70 THEN 'D - Poor'
        ELSE 'F - Failed'
    END as quality_grade

FROM metrics;

-- 显示质量评分
SELECT * FROM temp_quality_score;

-- ============================================================================
-- Part 2: 按批次的质量报告
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 2: Quality Report by Batch'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

DROP TABLE IF EXISTS temp_batch_quality;
CREATE TEMP TABLE temp_batch_quality AS
SELECT
    batch_id,
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as speed_coverage_pct,
    COUNT(DISTINCT gantry_id) as unique_gantries,

    -- 速度统计
    ROUND(MIN(avg_speed), 2) as min_speed,
    ROUND(MAX(avg_speed), 2) as max_speed,
    ROUND(AVG(avg_speed), 2) as mean_speed,
    ROUND(STDDEV(avg_speed), 2) as stddev_speed,

    -- 自由流速度统计
    ROUND(AVG(free_flow_speed), 2) as mean_free_flow_speed,

    -- 异常计数
    COUNT(*) FILTER (WHERE avg_speed < 10) as too_low_count,
    COUNT(*) FILTER (WHERE avg_speed > 150) as too_high_count,
    COUNT(*) FILTER (WHERE free_flow_speed < avg_speed) as ffs_anomaly_count,

    -- 质量评级
    CASE
        WHEN COUNT(avg_speed)*100.0/COUNT(*) >= 95 THEN '✅ Excellent'
        WHEN COUNT(avg_speed)*100.0/COUNT(*) >= 90 THEN '✓ Good'
        WHEN COUNT(avg_speed)*100.0/COUNT(*) >= 80 THEN '⚠️ Fair'
        ELSE '❌ Poor'
    END as quality_status

FROM baseline.baseflow_pattern_gantry
GROUP BY batch_id
ORDER BY batch_id;

-- 显示批次质量报告
SELECT * FROM temp_batch_quality;

-- ============================================================================
-- Part 3: 按门架的质量报告
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 3: Quality Report by Gantry'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

DROP TABLE IF EXISTS temp_gantry_quality;
CREATE TEMP TABLE temp_gantry_quality AS
SELECT
    gantry_id,
    SUBSTRING(gantry_id FROM 1 FOR 6) as route_prefix,
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as speed_coverage_pct,
    COUNT(DISTINCT batch_id) as batches_covered,

    -- 速度统计
    ROUND(AVG(avg_speed), 2) as mean_speed,
    ROUND(AVG(free_flow_speed), 2) as mean_free_flow_speed,
    ROUND(AVG(speed_stddev), 2) as avg_speed_stddev,

    -- 流量统计（用于验证）
    ROUND(AVG(mean), 2) as mean_flow,

    -- 质量标记
    CASE
        WHEN COUNT(avg_speed) = 0 THEN '❌ NO SPEED'
        WHEN COUNT(avg_speed) = COUNT(*) THEN '✅ COMPLETE'
        ELSE '⚠️ PARTIAL'
    END as data_status

FROM baseline.baseflow_pattern_gantry
GROUP BY gantry_id
ORDER BY gantry_id;

-- 显示门架质量报告（Top 20 + Bottom 20）
\echo 'Top 20 Gantries (by record count):'
SELECT * FROM temp_gantry_quality
ORDER BY total_records DESC
LIMIT 20;

\echo ''
\echo 'Gantries with Missing Speed Data (if any):'
SELECT * FROM temp_gantry_quality
WHERE data_status != '✅ COMPLETE'
ORDER BY speed_coverage_pct ASC, gantry_id
LIMIT 20;

-- ============================================================================
-- Part 4: 按路线的质量报告
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 4: Quality Report by Route'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

DROP TABLE IF EXISTS temp_route_quality;
CREATE TEMP TABLE temp_route_quality AS
SELECT
    SUBSTRING(gantry_id FROM 1 FOR 6) as route_prefix,
    COUNT(DISTINCT gantry_id) as gantry_count,
    COUNT(*) as total_records,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as speed_coverage_pct,

    -- 速度统计
    ROUND(AVG(avg_speed), 2) as mean_speed,
    ROUND(AVG(free_flow_speed), 2) as mean_free_flow_speed,

    -- 按路线映射名称
    CASE SUBSTRING(gantry_id FROM 1 FOR 6)
        WHEN 'G00050' THEN 'G0005'
        WHEN 'G42010' THEN 'G4201'
        WHEN 'G42020' THEN 'G4202'
        WHEN 'G00760' THEN 'G0076'
        WHEN 'S42020' THEN 'S4202'
        WHEN 'S00810' THEN 'S0081'
        ELSE SUBSTRING(gantry_id FROM 1 FOR 6)
    END as route_name

FROM baseline.baseflow_pattern_gantry
GROUP BY SUBSTRING(gantry_id FROM 1 FOR 6)
ORDER BY route_prefix;

-- 显示路线质量报告
SELECT
    route_name,
    route_prefix,
    gantry_count,
    total_records,
    speed_records,
    speed_coverage_pct || '%' as coverage,
    mean_speed || ' km/h' as avg_speed,
    mean_free_flow_speed || ' km/h' as avg_free_flow
FROM temp_route_quality
ORDER BY route_name;

-- ============================================================================
-- Part 5: 数据流一致性检查
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 5: Data Flow Consistency Check'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 5.1 检查DWD → Baseline数据一致性（抽样）
\echo ''
\echo '5.1 Sample Consistency Check (DWD → Baseline):'
DROP TABLE IF EXISTS temp_consistency_check;
CREATE TEMP TABLE temp_consistency_check AS
WITH sample_gantries AS (
    -- 抽样5个门架
    SELECT DISTINCT start_gantryid as gantry_id
    FROM dwd.dwd_flow_gantry_weekly
    LIMIT 5
),
dwd_agg AS (
    SELECT
        d.start_gantryid as gantry_id,
        'workday' as pattern_type,  -- 假设工作日模式
        EXTRACT(HOUR FROM d.start_time)::INT as hour,
        ROUND(AVG(d.avg_speed), 2) as dwd_avg_speed,
        COUNT(*) as dwd_sample_count
    FROM dwd.dwd_flow_gantry_weekly d
    WHERE d.start_gantryid IN (SELECT gantry_id FROM sample_gantries)
        AND EXTRACT(DOW FROM d.start_time) BETWEEN 1 AND 5  -- 工作日
    GROUP BY d.start_gantryid, EXTRACT(HOUR FROM d.start_time)
),
baseline_agg AS (
    SELECT
        b.gantry_id,
        b.pattern_type,
        b.hour,
        ROUND(AVG(b.avg_speed), 2) as baseline_avg_speed,
        COUNT(*) as baseline_batch_count
    FROM baseline.baseflow_pattern_gantry b
    WHERE b.gantry_id IN (SELECT gantry_id FROM sample_gantries)
        AND b.pattern_type = 'workday'
    GROUP BY b.gantry_id, b.pattern_type, b.hour
)
SELECT
    d.gantry_id,
    d.hour,
    d.dwd_avg_speed,
    d.dwd_sample_count,
    b.baseline_avg_speed,
    b.baseline_batch_count,
    ROUND(ABS(d.dwd_avg_speed - b.baseline_avg_speed), 2) as speed_diff,
    CASE
        WHEN ABS(d.dwd_avg_speed - b.baseline_avg_speed) <= 5 THEN '✅ Consistent'
        WHEN ABS(d.dwd_avg_speed - b.baseline_avg_speed) <= 10 THEN '⚠️ Minor Diff'
        ELSE '❌ Large Diff'
    END as consistency_status
FROM dwd_agg d
LEFT JOIN baseline_agg b USING (gantry_id, hour)
ORDER BY d.gantry_id, d.hour;

-- 显示一致性检查结果
SELECT * FROM temp_consistency_check;

-- ============================================================================
-- Part 6: 导出CSV报告
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'Part 6: Exporting CSV Reports'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 6.1 总体质量评分
\echo ''
\echo 'Exporting: overall_quality_score.csv'
\copy temp_quality_score TO 'output/reports/speed_overall_quality_score.csv' CSV HEADER

-- 6.2 批次质量报告
\echo 'Exporting: batch_quality_report.csv'
\copy temp_batch_quality TO 'output/reports/speed_batch_quality_report.csv' CSV HEADER

-- 6.3 门架质量报告
\echo 'Exporting: gantry_quality_report.csv'
\copy temp_gantry_quality TO 'output/reports/speed_gantry_quality_report.csv' CSV HEADER

-- 6.4 路线质量报告
\echo 'Exporting: route_quality_report.csv'
\copy temp_route_quality TO 'output/reports/speed_route_quality_report.csv' CSV HEADER

-- 6.5 一致性检查
\echo 'Exporting: consistency_check.csv'
\copy temp_consistency_check TO 'output/reports/speed_consistency_check.csv' CSV HEADER

-- ============================================================================
-- Final Summary
-- ============================================================================
\echo ''
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo 'DATA QUALITY REPORT SUMMARY'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

DO $$
DECLARE
    v_quality_score NUMERIC;
    v_quality_grade TEXT;
    v_speed_coverage NUMERIC;
    v_anomaly_count INT;
    v_batch_count INT;
    v_gantry_count INT;
BEGIN
    -- 获取质量指标
    SELECT quality_score, quality_grade, speed_coverage_pct, anomalous_speed_count
    INTO v_quality_score, v_quality_grade, v_speed_coverage, v_anomaly_count
    FROM temp_quality_score;

    -- 获取批次和门架数
    SELECT COUNT(DISTINCT batch_id), COUNT(DISTINCT gantry_id)
    INTO v_batch_count, v_gantry_count
    FROM baseline.baseflow_pattern_gantry;

    -- 输出汇总
    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════';
    RAISE NOTICE 'Overall Quality Score: %.2f / 100', v_quality_score;
    RAISE NOTICE 'Quality Grade: %', v_quality_grade;
    RAISE NOTICE '═══════════════════════════════════════════';
    RAISE NOTICE '';
    RAISE NOTICE 'Key Metrics:';
    RAISE NOTICE '  - Speed Coverage: %.2f%%', v_speed_coverage;
    RAISE NOTICE '  - Total Batches: %', v_batch_count;
    RAISE NOTICE '  - Total Gantries: %', v_gantry_count;
    RAISE NOTICE '  - Anomalous Values: %', v_anomaly_count;
    RAISE NOTICE '';

    -- 判断验收结果
    IF v_speed_coverage >= 95 AND v_anomaly_count < 100 THEN
        RAISE NOTICE '✅ PASSED: Data quality meets requirements';
        RAISE NOTICE '';
        RAISE NOTICE 'All CSV reports exported to output/reports/:';
        RAISE NOTICE '  - speed_overall_quality_score.csv';
        RAISE NOTICE '  - speed_batch_quality_report.csv';
        RAISE NOTICE '  - speed_gantry_quality_report.csv';
        RAISE NOTICE '  - speed_route_quality_report.csv';
        RAISE NOTICE '  - speed_consistency_check.csv';
    ELSE
        RAISE WARNING '⚠️  WARNING: Data quality issues detected';
        RAISE WARNING '  - Speed coverage: %.2f%% (target: ≥95%%)', v_speed_coverage;
        RAISE WARNING '  - Anomalous values: % (target: <100)', v_anomaly_count;
        RAISE WARNING 'Review detailed reports in output/reports/';
    END IF;

    RAISE NOTICE '';
    RAISE NOTICE '═══════════════════════════════════════════';
END $$;

\echo ''
\echo 'Report generation complete!'
\echo 'Check output/reports/ for CSV files'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
