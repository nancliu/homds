-- ============================================================================
-- v0.8.0 KPI系统 - 单批次数据测试
-- ============================================================================
-- 文件: 01_test_single_batch.sql
-- 功能: 测试一个批次的数据生成和KPI指标计算
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

\echo '========================================'
\echo 'v0.8.0 KPI系统 - 单批次数据测试'
\echo '========================================'

-- ============================================================================
-- Step 1: 选择测试批次
-- ============================================================================
\echo ''
\echo 'Step 1: 选择测试批次...'

-- 选择一个有数据的批次进行测试
DO $$
DECLARE
    test_batch_id VARCHAR;
    od_count INTEGER;
    gantry_count INTEGER;
    tollsquare_on_count INTEGER;
    tollsquare_off_count INTEGER;
BEGIN
    -- 选择一个有数据的批次
    SELECT batch_id INTO test_batch_id
    FROM dwd.dwd_od_weekly
    WHERE batch_id IS NOT NULL
    ORDER BY batch_id DESC
    LIMIT 1;
    
    IF test_batch_id IS NULL THEN
        RAISE EXCEPTION '没有找到可用的测试批次';
    END IF;
    
    RAISE NOTICE '测试批次: %', test_batch_id;
    
    -- 检查各表的数据量
    SELECT COUNT(*) INTO od_count FROM dwd.dwd_od_weekly WHERE batch_id = test_batch_id;
    SELECT COUNT(*) INTO gantry_count FROM dwd.dwd_flow_gantry_weekly WHERE batch_id = test_batch_id;
    SELECT COUNT(*) INTO tollsquare_on_count FROM dwd.dwd_flow_tollsquare_on_weekly WHERE batch_id = test_batch_id;
    SELECT COUNT(*) INTO tollsquare_off_count FROM dwd.dwd_flow_tollsquare_off_weekly WHERE batch_id = test_batch_id;
    
    RAISE NOTICE 'DWD层数据量:';
    RAISE NOTICE '  OD表: % 条记录', od_count;
    RAISE NOTICE '  门架表: % 条记录', gantry_count;
    RAISE NOTICE '  收费广场入口表: % 条记录', tollsquare_on_count;
    RAISE NOTICE '  收费广场出口表: % 条记录', tollsquare_off_count;
    
    -- 存储测试批次ID供后续使用
    CREATE TEMP TABLE IF NOT EXISTS test_batch_info (batch_id VARCHAR);
    DELETE FROM test_batch_info;
    INSERT INTO test_batch_info VALUES (test_batch_id);
END $$;

-- ============================================================================
-- Step 2: 清理测试数据
-- ============================================================================
\echo ''
\echo 'Step 2: 清理测试数据...'

DO $$
DECLARE
    test_batch_id VARCHAR;
BEGIN
    SELECT batch_id INTO test_batch_id FROM test_batch_info;
    
    -- 清理baseline表中的测试数据
    DELETE FROM baseline.baseflow_pattern_od WHERE batch_id = test_batch_id;
    DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = test_batch_id;
    DELETE FROM baseline.baseflow_pattern_tollsquare_on WHERE batch_id = test_batch_id;
    DELETE FROM baseline.baseflow_pattern_tollsquare_off WHERE batch_id = test_batch_id;
    
    RAISE NOTICE '已清理测试批次 % 的baseline数据', test_batch_id;
END $$;

-- ============================================================================
-- Step 3: 生成测试数据
-- ============================================================================
\echo ''
\echo 'Step 3: 生成测试数据...'

DO $$
DECLARE
    test_batch_id VARCHAR;
    start_time TIMESTAMP;
    end_time TIMESTAMP;
BEGIN
    SELECT batch_id INTO test_batch_id FROM test_batch_info;
    
    -- 获取批次时间范围
    SELECT MIN(start_time), MAX(start_time) INTO start_time, end_time
    FROM dwd.dwd_od_weekly WHERE batch_id = test_batch_id;
    
    RAISE NOTICE '生成OD基准数据...';
    PERFORM public.user_generate_weekly_od_baseflow(test_batch_id, start_time, end_time);
    
    RAISE NOTICE '生成门架基准数据...';
    PERFORM public.user_generate_weekly_gantry_baseflow(test_batch_id, start_time, end_time);
    
    RAISE NOTICE '生成收费广场入口基准数据...';
    PERFORM public.user_generate_weekly_tollsquare_on_baseflow(test_batch_id, start_time, end_time);
    
    RAISE NOTICE '生成收费广场出口基准数据...';
    PERFORM public.user_generate_weekly_tollsquare_off_baseflow(test_batch_id, start_time, end_time);
    
    RAISE NOTICE '测试数据生成完成！';
END $$;

-- ============================================================================
-- Step 4: 验证数据质量
-- ============================================================================
\echo ''
\echo 'Step 4: 验证数据质量...'

-- 检查OD表数据
\echo '  检查OD表数据...'
SELECT 
    'OD基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT origin_id) as unique_origins,
    COUNT(DISTINCT destination_id) as unique_destinations,
    COUNT(DISTINCT pattern_type) as pattern_types,
    COUNT(DISTINCT hour) as hours,
    -- 检查行程时间统计字段
    COUNT(avg_travel_time) as avg_travel_time_count,
    COUNT(travel_time_stddev) as travel_time_stddev_count,
    COUNT(travel_time_median) as travel_time_median_count,
    COUNT(travel_time_p75) as travel_time_p75_count,
    COUNT(travel_time_p85) as travel_time_p85_count,
    COUNT(travel_time_p95) as travel_time_p95_count,
    -- 检查流量统计字段
    COUNT(mean) as mean_count,
    COUNT(data_points_count) as data_points_count_count
FROM baseline.baseflow_pattern_od
WHERE batch_id = (SELECT batch_id FROM test_batch_info);

-- 检查门架表数据
\echo '  检查门架表数据...'
SELECT 
    '门架基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT gantry_id) as unique_gantries,
    COUNT(DISTINCT pattern_type) as pattern_types,
    COUNT(DISTINCT hour) as hours,
    -- 检查流量统计字段
    COUNT(mean) as mean_count,
    COUNT(stddev) as stddev_count,
    COUNT(median) as median_count,
    COUNT(p75) as p75_count,
    COUNT(p85) as p85_count,
    COUNT(p95) as p95_count,
    COUNT(data_points_count) as data_points_count_count,
    -- 检查速度统计字段
    COUNT(avg_speed) as avg_speed_count,
    COUNT(speed_stddev) as speed_stddev_count,
    COUNT(speed_p50) as speed_p50_count,
    COUNT(speed_p85) as speed_p85_count,
    COUNT(free_flow_speed) as free_flow_speed_count
FROM baseline.baseflow_pattern_gantry
WHERE batch_id = (SELECT batch_id FROM test_batch_info);

-- 检查收费广场入口表数据
\echo '  检查收费广场入口表数据...'
SELECT 
    '收费广场入口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT square_code) as unique_squares,
    COUNT(DISTINCT pattern_type) as pattern_types,
    COUNT(DISTINCT hour) as hours,
    -- 检查流量统计字段
    COUNT(mean) as mean_count,
    COUNT(stddev) as stddev_count,
    COUNT(median) as median_count,
    COUNT(p75) as p75_count,
    COUNT(p85) as p85_count,
    COUNT(p95) as p95_count,
    COUNT(data_points_count) as data_points_count_count
FROM baseline.baseflow_pattern_tollsquare_on
WHERE batch_id = (SELECT batch_id FROM test_batch_info);

-- 检查收费广场出口表数据
\echo '  检查收费广场出口表数据...'
SELECT 
    '收费广场出口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT square_code) as unique_squares,
    COUNT(DISTINCT pattern_type) as pattern_types,
    COUNT(DISTINCT hour) as hours,
    -- 检查流量统计字段
    COUNT(mean) as mean_count,
    COUNT(stddev) as stddev_count,
    COUNT(median) as median_count,
    COUNT(p75) as p75_count,
    COUNT(p85) as p85_count,
    COUNT(p95) as p95_count,
    COUNT(data_points_count) as data_points_count_count
FROM baseline.baseflow_pattern_tollsquare_off
WHERE batch_id = (SELECT batch_id FROM test_batch_info);

-- ============================================================================
-- Step 5: 验证KPI指标计算
-- ============================================================================
\echo ''
\echo 'Step 5: 验证KPI指标计算...'

-- 验证门架表流量统计指标
\echo '  验证门架表流量统计指标...'
SELECT 
    '门架流量统计验证' as test_type,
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
    -- 验证分位数逻辑
    CASE 
        WHEN p50 <= p75 AND p75 <= p85 AND p85 <= p95 THEN '✓ 分位数递增'
        ELSE '✗ 分位数异常'
    END as percentile_check,
    -- 验证流量转换（5分钟→小时）
    CASE 
        WHEN mean > 0 THEN '✓ 流量>0'
        ELSE '✗ 流量=0'
    END as flow_check
FROM baseline.baseflow_pattern_gantry
WHERE batch_id = (SELECT batch_id FROM test_batch_info)
ORDER BY mean DESC
LIMIT 10;

-- 验证收费广场表流量统计指标
\echo '  验证收费广场表流量统计指标...'
SELECT 
    '收费广场流量统计验证' as test_type,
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
    -- 验证分位数逻辑
    CASE 
        WHEN p50 <= p75 AND p75 <= p85 AND p85 <= p95 THEN '✓ 分位数递增'
        ELSE '✗ 分位数异常'
    END as percentile_check,
    -- 验证流量转换（5分钟→小时）
    CASE 
        WHEN mean > 0 THEN '✓ 流量>0'
        ELSE '✗ 流量=0'
    END as flow_check
FROM baseline.baseflow_pattern_tollsquare_on
WHERE batch_id = (SELECT batch_id FROM test_batch_info)
ORDER BY mean DESC
LIMIT 10;

-- 验证OD表行程时间统计指标
\echo '  验证OD表行程时间统计指标...'
SELECT 
    'OD行程时间统计验证' as test_type,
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
    -- 验证行程时间分位数逻辑
    CASE 
        WHEN travel_time_median <= travel_time_p75 AND travel_time_p75 <= travel_time_p85 AND travel_time_p85 <= travel_time_p95 THEN '✓ 分位数递增'
        ELSE '✗ 分位数异常'
    END as percentile_check,
    -- 验证行程时间合理性
    CASE 
        WHEN avg_travel_time > 0 AND avg_travel_time < 3600 THEN '✓ 行程时间合理'
        ELSE '✗ 行程时间异常'
    END as travel_time_check
FROM baseline.baseflow_pattern_od
WHERE batch_id = (SELECT batch_id FROM test_batch_info)
ORDER BY avg_travel_time DESC
LIMIT 10;

-- ============================================================================
-- Step 6: 生成测试报告
-- ============================================================================
\echo ''
\echo 'Step 6: 生成测试报告...'

DO $$
DECLARE
    test_batch_id VARCHAR;
    od_records INTEGER;
    gantry_records INTEGER;
    tollsquare_on_records INTEGER;
    tollsquare_off_records INTEGER;
BEGIN
    SELECT batch_id INTO test_batch_id FROM test_batch_info;
    
    -- 统计各表记录数
    SELECT COUNT(*) INTO od_records FROM baseline.baseflow_pattern_od WHERE batch_id = test_batch_id;
    SELECT COUNT(*) INTO gantry_records FROM baseline.baseflow_pattern_gantry WHERE batch_id = test_batch_id;
    SELECT COUNT(*) INTO tollsquare_on_records FROM baseline.baseflow_pattern_tollsquare_on WHERE batch_id = test_batch_id;
    SELECT COUNT(*) INTO tollsquare_off_records FROM baseline.baseflow_pattern_tollsquare_off WHERE batch_id = test_batch_id;
    
    RAISE NOTICE '========================================';
    RAISE NOTICE 'v0.8.0 KPI系统测试报告';
    RAISE NOTICE '========================================';
    RAISE NOTICE '测试批次: %', test_batch_id;
    RAISE NOTICE '生成记录数:';
    RAISE NOTICE '  OD基准表: % 条', od_records;
    RAISE NOTICE '  门架基准表: % 条', gantry_records;
    RAISE NOTICE '  收费广场入口基准表: % 条', tollsquare_on_records;
    RAISE NOTICE '  收费广场出口基准表: % 条', tollsquare_off_records;
    RAISE NOTICE '========================================';
    RAISE NOTICE '测试完成！请检查上述数据质量验证结果。';
    RAISE NOTICE '========================================';
END $$;

-- 清理临时表
DROP TABLE IF EXISTS test_batch_info;
