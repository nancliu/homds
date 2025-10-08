-- ============================================================================
-- v0.8.0 KPI系统 - KPI指标计算验证
-- ============================================================================
-- 文件: 02_validate_kpi_calculations.sql
-- 功能: 验证KPI指标计算的合理性和正确性
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

\echo '========================================'
\echo 'v0.8.0 KPI系统 - KPI指标计算验证'
\echo '========================================'

-- ============================================================================
-- 验证1: 门架表流量统计指标
-- ============================================================================
\echo ''
\echo '验证1: 门架表流量统计指标...'

SELECT 
    '门架表流量统计验证' as validation_type,
    COUNT(*) as total_records,
    COUNT(CASE WHEN mean > 0 THEN 1 END) as positive_flow_records,
    COUNT(CASE WHEN stddev >= 0 THEN 1 END) as valid_stddev_records,
    COUNT(CASE WHEN median > 0 THEN 1 END) as positive_median_records,
    COUNT(CASE WHEN p75 > 0 THEN 1 END) as positive_p75_records,
    COUNT(CASE WHEN p85 > 0 THEN 1 END) as positive_p85_records,
    COUNT(CASE WHEN p95 > 0 THEN 1 END) as positive_p95_records,
    -- 验证分位数递增逻辑
    COUNT(CASE WHEN p50 <= p75 AND p75 <= p85 AND p85 <= p95 THEN 1 END) as valid_percentile_order,
    -- 验证流量转换合理性（5分钟→小时，应该>0）
    COUNT(CASE WHEN mean > 0 AND mean < 10000 THEN 1 END) as reasonable_flow_range,
    -- 验证数据点数量
    COUNT(CASE WHEN data_points_count >= 3 THEN 1 END) as sufficient_samples
FROM baseline.baseflow_pattern_gantry
WHERE batch_id IS NOT NULL;

-- 显示门架表流量统计示例
\echo '  门架表流量统计示例（前10条）:'
SELECT 
    gantry_id,
    pattern_type,
    hour,
    mean,
    stddev,
    median,
    p75,
    p85,
    p95,
    data_points_count,
    -- 计算分位数递增验证
    CASE 
        WHEN p50 <= p75 AND p75 <= p85 AND p85 <= p95 THEN '✓'
        ELSE '✗'
    END as percentile_order_ok
FROM baseline.baseflow_pattern_gantry
WHERE batch_id IS NOT NULL
ORDER BY mean DESC
LIMIT 10;

-- ============================================================================
-- 验证2: 收费广场表流量统计指标
-- ============================================================================
\echo ''
\echo '验证2: 收费广场表流量统计指标...'

SELECT 
    '收费广场入口表流量统计验证' as validation_type,
    COUNT(*) as total_records,
    COUNT(CASE WHEN mean > 0 THEN 1 END) as positive_flow_records,
    COUNT(CASE WHEN stddev >= 0 THEN 1 END) as valid_stddev_records,
    COUNT(CASE WHEN median > 0 THEN 1 END) as positive_median_records,
    COUNT(CASE WHEN p75 > 0 THEN 1 END) as positive_p75_records,
    COUNT(CASE WHEN p85 > 0 THEN 1 END) as positive_p85_records,
    COUNT(CASE WHEN p95 > 0 THEN 1 END) as positive_p95_records,
    -- 验证分位数递增逻辑
    COUNT(CASE WHEN p50 <= p75 AND p75 <= p85 AND p85 <= p95 THEN 1 END) as valid_percentile_order,
    -- 验证流量转换合理性（5分钟→小时，应该>0）
    COUNT(CASE WHEN mean > 0 AND mean < 10000 THEN 1 END) as reasonable_flow_range,
    -- 验证数据点数量
    COUNT(CASE WHEN data_points_count >= 3 THEN 1 END) as sufficient_samples
FROM baseline.baseflow_pattern_tollsquare_on
WHERE batch_id IS NOT NULL;

-- 显示收费广场入口表流量统计示例
\echo '  收费广场入口表流量统计示例（前10条）:'
SELECT 
    square_code,
    pattern_type,
    hour,
    mean,
    stddev,
    median,
    p75,
    p85,
    p95,
    data_points_count,
    -- 计算分位数递增验证
    CASE 
        WHEN p50 <= p75 AND p75 <= p85 AND p85 <= p95 THEN '✓'
        ELSE '✗'
    END as percentile_order_ok
FROM baseline.baseflow_pattern_tollsquare_on
WHERE batch_id IS NOT NULL
ORDER BY mean DESC
LIMIT 10;

-- ============================================================================
-- 验证3: OD表行程时间统计指标
-- ============================================================================
\echo ''
\echo '验证3: OD表行程时间统计指标...'

SELECT 
    'OD表行程时间统计验证' as validation_type,
    COUNT(*) as total_records,
    COUNT(CASE WHEN avg_travel_time > 0 THEN 1 END) as positive_travel_time_records,
    COUNT(CASE WHEN travel_time_stddev >= 0 THEN 1 END) as valid_stddev_records,
    COUNT(CASE WHEN travel_time_median > 0 THEN 1 END) as positive_median_records,
    COUNT(CASE WHEN travel_time_p75 > 0 THEN 1 END) as positive_p75_records,
    COUNT(CASE WHEN travel_time_p85 > 0 THEN 1 END) as positive_p85_records,
    COUNT(CASE WHEN travel_time_p95 > 0 THEN 1 END) as positive_p95_records,
    -- 验证分位数递增逻辑
    COUNT(CASE WHEN travel_time_median <= travel_time_p75 AND travel_time_p75 <= travel_time_p85 AND travel_time_p85 <= travel_time_p95 THEN 1 END) as valid_percentile_order,
    -- 验证行程时间合理性（0-3600秒）
    COUNT(CASE WHEN avg_travel_time > 0 AND avg_travel_time < 3600 THEN 1 END) as reasonable_travel_time_range,
    -- 验证数据点数量
    COUNT(CASE WHEN data_points_count >= 3 THEN 1 END) as sufficient_samples
FROM baseline.baseflow_pattern_od
WHERE batch_id IS NOT NULL;

-- 显示OD表行程时间统计示例
\echo '  OD表行程时间统计示例（前10条）:'
SELECT 
    origin_id,
    destination_id,
    pattern_type,
    hour,
    mean as flow_mean,
    avg_travel_time,
    travel_time_stddev,
    travel_time_median,
    travel_time_p75,
    travel_time_p85,
    travel_time_p95,
    data_points_count,
    -- 计算分位数递增验证
    CASE 
        WHEN travel_time_median <= travel_time_p75 AND travel_time_p75 <= travel_time_p85 AND travel_time_p85 <= travel_time_p95 THEN '✓'
        ELSE '✗'
    END as percentile_order_ok
FROM baseline.baseflow_pattern_od
WHERE batch_id IS NOT NULL
ORDER BY avg_travel_time DESC
LIMIT 10;

-- ============================================================================
-- 验证4: KPI指标计算逻辑验证
-- ============================================================================
\echo ''
\echo '验证4: KPI指标计算逻辑验证...'

-- 验证门架表KPI指标
\echo '  门架表KPI指标验证:'
SELECT 
    '门架表KPI指标' as kpi_type,
    COUNT(*) as total_records,
    -- Flow_Mean (流量均值)
    COUNT(CASE WHEN mean > 0 THEN 1 END) as flow_mean_available,
    -- Flow_P85 (流量85分位数)
    COUNT(CASE WHEN p85 > 0 THEN 1 END) as flow_p85_available,
    -- Flow_P95 (流量95分位数)
    COUNT(CASE WHEN p95 > 0 THEN 1 END) as flow_p95_available,
    -- Throughput_Total (总通行量 = mean * data_points_count)
    COUNT(CASE WHEN mean > 0 AND data_points_count > 0 THEN 1 END) as throughput_total_available,
    -- Speed_Mean (速度均值)
    COUNT(CASE WHEN avg_speed > 0 THEN 1 END) as speed_mean_available,
    -- Speed_P85 (速度85分位数)
    COUNT(CASE WHEN speed_p85 > 0 THEN 1 END) as speed_p85_available
FROM baseline.baseflow_pattern_gantry
WHERE batch_id IS NOT NULL;

-- 验证收费广场表KPI指标
\echo '  收费广场表KPI指标验证:'
SELECT 
    '收费广场表KPI指标' as kpi_type,
    COUNT(*) as total_records,
    -- Flow_Mean (流量均值)
    COUNT(CASE WHEN mean > 0 THEN 1 END) as flow_mean_available,
    -- Flow_P85 (流量85分位数)
    COUNT(CASE WHEN p85 > 0 THEN 1 END) as flow_p85_available,
    -- Flow_P95 (流量95分位数)
    COUNT(CASE WHEN p95 > 0 THEN 1 END) as flow_p95_available,
    -- Throughput_Total (总通行量 = mean * data_points_count)
    COUNT(CASE WHEN mean > 0 AND data_points_count > 0 THEN 1 END) as throughput_total_available
FROM baseline.baseflow_pattern_tollsquare_on
WHERE batch_id IS NOT NULL;

-- 验证OD表KPI指标
\echo '  OD表KPI指标验证:'
SELECT 
    'OD表KPI指标' as kpi_type,
    COUNT(*) as total_records,
    -- Flow_Mean (流量均值)
    COUNT(CASE WHEN mean > 0 THEN 1 END) as flow_mean_available,
    -- Travel_Time_Mean (行程时间均值)
    COUNT(CASE WHEN avg_travel_time > 0 THEN 1 END) as travel_time_mean_available,
    -- Travel_Time_P85 (行程时间85分位数)
    COUNT(CASE WHEN travel_time_p85 > 0 THEN 1 END) as travel_time_p85_available,
    -- Travel_Time_P95 (行程时间95分位数)
    COUNT(CASE WHEN travel_time_p95 > 0 THEN 1 END) as travel_time_p95_available
FROM baseline.baseflow_pattern_od
WHERE batch_id IS NOT NULL;

-- ============================================================================
-- 验证5: 数据质量检查
-- ============================================================================
\echo ''
\echo '验证5: 数据质量检查...'

-- 检查异常值
\echo '  异常值检查:'
SELECT 
    '异常值检查' as check_type,
    -- 门架表异常值
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_gantry WHERE mean > 50000) as gantry_high_flow,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_gantry WHERE avg_speed > 200) as gantry_high_speed,
    -- 收费广场表异常值
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_tollsquare_on WHERE mean > 50000) as tollsquare_on_high_flow,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_tollsquare_off WHERE mean > 50000) as tollsquare_off_high_flow,
    -- OD表异常值
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_od WHERE mean > 10000) as od_high_flow,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_od WHERE avg_travel_time > 3600) as od_high_travel_time;

-- 检查缺失值
\echo '  缺失值检查:'
SELECT 
    '缺失值检查' as check_type,
    -- 门架表缺失值
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_gantry WHERE mean IS NULL) as gantry_null_mean,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_gantry WHERE avg_speed IS NULL) as gantry_null_speed,
    -- 收费广场表缺失值
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_tollsquare_on WHERE mean IS NULL) as tollsquare_on_null_mean,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_tollsquare_off WHERE mean IS NULL) as tollsquare_off_null_mean,
    -- OD表缺失值
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_od WHERE mean IS NULL) as od_null_mean,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_od WHERE avg_travel_time IS NULL) as od_null_travel_time;

\echo ''
\echo '========================================'
\echo 'KPI指标计算验证完成！'
\echo '========================================'
