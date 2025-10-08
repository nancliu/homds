-- ============================================================================
-- v0.8.0 KPI系统 - 主执行脚本
-- ============================================================================
-- 文件: 01_execute_v0.8.0_upgrade.sql
-- 功能: 执行v0.8.0升级方案，修改基准表字段和生成函数，重新生成所有批次数据
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

\echo '========================================='
\echo 'HOMDS v0.8.0 升级方案执行'
\echo '========================================='
\echo '开始时间: ' || NOW()
\echo ''

-- ============================================================================
-- Step 1: 修改OD基准表结构
-- ============================================================================
\echo 'Step 1: 修改OD基准表结构...'
\i sql/v0.8.0_kpi_system/01_schema/10_modify_od_baseline_table.sql

-- ============================================================================
-- Step 2: 修改门架基准表结构
-- ============================================================================
\echo ''
\echo 'Step 2: 修改门架基准表结构...'

-- 修改门架基准表结构（添加流量统计字段）
\echo '  修改门架基准表结构...'
\i sql/v0.8.0_kpi_system/01_schema/14_modify_gantry_baseline_table.sql

-- ============================================================================
-- Step 3: 修改收费广场基准表结构
-- ============================================================================
\echo ''
\echo 'Step 3: 修改收费广场基准表结构...'

-- 修改收费广场入口基准表结构（添加流量统计字段）
\echo '  修改收费广场入口基准表结构...'
\i sql/v0.8.0_kpi_system/01_schema/15_modify_tollsquare_on_baseline_table.sql

-- 修改收费广场出口基准表结构（添加流量统计字段）
\echo '  修改收费广场出口基准表结构...'
\i sql/v0.8.0_kpi_system/01_schema/16_modify_tollsquare_off_baseline_table.sql

-- ============================================================================
-- Step 4: 更新/创建生成函数（v0.8.0版本）
-- ============================================================================
\echo ''
\echo 'Step 4: 更新/创建生成函数（v0.8.0版本）...'

-- 更新OD基准表生成函数（v0.8.0版本，支持行程时间统计）
\echo '  更新OD基准表生成函数（v0.8.0版本）...'
\i sql/v0.8.0_kpi_system/02_functions/13_generate_od_baseflow_v0.8.0.sql

-- 更新门架基准表生成函数（v0.8.0版本，支持完整流量统计）
\echo '  更新门架基准表生成函数（v0.8.0版本）...'
\i sql/v0.8.0_kpi_system/02_functions/10_generate_gantry_baseflow_v0.8.0.sql

-- 更新收费广场基准表生成函数（v0.8.0版本，支持完整流量统计）
\echo '  更新收费广场基准表生成函数（v0.8.0版本）...'
\i sql/v0.8.0_kpi_system/02_functions/12_generate_tollsquare_baseflow.sql

-- ============================================================================
-- Step 5: 重新生成所有批次数据
-- ============================================================================
\echo ''
\echo 'Step 4: 重新生成所有批次数据...'

-- 生成OD基准数据（使用现有函数）
\echo '  生成OD基准数据...'
-- 获取所有批次并逐个生成
DO $$
DECLARE
    batch_rec RECORD;
    v_batch_count INTEGER := 0;
BEGIN
    FOR batch_rec IN
        SELECT DISTINCT batch_id
        FROM dwd.dwd_od_weekly
        ORDER BY batch_id
    LOOP
        v_batch_count := v_batch_count + 1;
        RAISE NOTICE '处理OD批次 %: %', v_batch_count, batch_rec.batch_id;
        
        -- 使用现有函数生成OD基准数据
        PERFORM public.user_generate_weekly_od_baseflow(batch_rec.batch_id);
    END LOOP;
    
    RAISE NOTICE 'OD基准数据生成完成，共处理 % 个批次', v_batch_count;
END $$;

-- 生成门架基准数据（使用v0.8.0版本函数）
\echo '  生成门架基准数据...'
DO $$
DECLARE
    batch_rec RECORD;
    v_batch_count INTEGER := 0;
BEGIN
    FOR batch_rec IN
        SELECT DISTINCT batch_id
        FROM dwd.dwd_flow_gantry_weekly
        ORDER BY batch_id
    LOOP
        v_batch_count := v_batch_count + 1;
        RAISE NOTICE '处理门架批次 %: %', v_batch_count, batch_rec.batch_id;
        
        -- 使用现有函数生成门架基准数据（支持完整流量统计）
        PERFORM public.user_generate_weekly_gantry_baseflow(batch_rec.batch_id);
    END LOOP;
    
    RAISE NOTICE '门架基准数据生成完成，共处理 % 个批次', v_batch_count;
END $$;

-- 生成收费广场基准数据（使用v0.8.0版本函数）
\echo '  生成收费广场基准数据...'
DO $$
DECLARE
    batch_rec RECORD;
    v_batch_count INTEGER := 0;
BEGIN
    FOR batch_rec IN
        SELECT DISTINCT batch_id
        FROM dwd.dwd_flow_tollsquare_on_weekly
        ORDER BY batch_id
    LOOP
        v_batch_count := v_batch_count + 1;
        RAISE NOTICE '处理收费广场批次 %: %', v_batch_count, batch_rec.batch_id;
        
        -- 使用现有函数生成收费广场基准数据（支持完整流量统计）
        PERFORM public.user_generate_weekly_tollsquare_on_baseflow(batch_rec.batch_id);
        PERFORM public.user_generate_weekly_tollsquare_off_baseflow(batch_rec.batch_id);
    END LOOP;
    
    RAISE NOTICE '收费广场基准数据生成完成，共处理 % 个批次', v_batch_count;
END $$;

-- ============================================================================
-- Step 5: 数据质量验证
-- ============================================================================
\echo ''
\echo 'Step 5: 数据质量验证...'

-- 验证OD基准表数据
\echo '  验证OD基准表数据...'
SELECT 
    'OD基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count,
    COUNT(DISTINCT origin_id) as origin_count,
    COUNT(DISTINCT destination_id) as destination_count,
    -- 检查v0.8.0新增的行程时间统计字段
    COUNT(travel_time_stddev) as travel_time_stddev_count,
    COUNT(travel_time_median) as travel_time_median_count,
    COUNT(travel_time_p75) as travel_time_p75_count,
    COUNT(travel_time_p85) as travel_time_p85_count,
    COUNT(travel_time_p95) as travel_time_p95_count,
    -- 检查是否还有旧的流量统计字段（应该为0）
    COUNT(stddev) as old_stddev_count,
    COUNT(median) as old_median_count,
    COUNT(p75) as old_p75_count,
    COUNT(p85) as old_p85_count
FROM baseline.baseflow_pattern_od;

-- 验证门架基准表数据
\echo '  验证门架基准表数据...'
SELECT 
    '门架基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count,
    COUNT(DISTINCT gantry_id) as gantry_count,
    COUNT(avg_speed) as speed_records,
    ROUND(COUNT(avg_speed) * 100.0 / COUNT(*), 2) as speed_coverage_pct
FROM baseline.baseflow_pattern_gantry;

-- 验证收费广场入口基准表数据
\echo '  验证收费广场入口基准表数据...'
SELECT 
    '收费广场入口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count,
    COUNT(DISTINCT square_code) as square_count
FROM baseline.baseflow_pattern_tollsquare_on;

-- 验证收费广场出口基准表数据
\echo '  验证收费广场出口基准表数据...'
SELECT 
    '收费广场出口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count,
    COUNT(DISTINCT square_code) as square_count
FROM baseline.baseflow_pattern_tollsquare_off;

-- 验证收费广场入口基准表数据
\echo '  验证收费广场入口基准表数据...'
SELECT 
    '收费广场入口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count,
    COUNT(DISTINCT square_code) as square_count,
    -- 检查流量类KPI指标字段
    COUNT(mean) as mean_count,
    COUNT(stddev) as stddev_count,
    COUNT(median) as median_count,
    COUNT(p75) as p75_count,
    COUNT(p85) as p85_count,
    COUNT(p95) as p95_count,
    COUNT(data_points_count) as data_points_count,
    COUNT(truck_ratio) as truck_ratio_count
FROM baseline.baseflow_pattern_tollsquare_on;

-- 验证收费广场出口基准表数据
\echo '  验证收费广场出口基准表数据...'
SELECT 
    '收费广场出口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count,
    COUNT(DISTINCT square_code) as square_count,
    -- 检查流量类KPI指标字段
    COUNT(mean) as mean_count,
    COUNT(stddev) as stddev_count,
    COUNT(median) as median_count,
    COUNT(p75) as p75_count,
    COUNT(p85) as p85_count,
    COUNT(p95) as p95_count,
    COUNT(data_points_count) as data_points_count,
    COUNT(truck_ratio) as truck_ratio_count
FROM baseline.baseflow_pattern_tollsquare_off;

-- ============================================================================
-- Step 6: 生成执行报告
-- ============================================================================
\echo ''
\echo 'Step 6: 生成执行报告...'

-- 生成批次统计报告
\echo '  批次统计报告:'
SELECT 
    batch_id,
    COUNT(*) as total_records,
    COUNT(DISTINCT origin_id) as od_pairs,
    COUNT(DISTINCT gantry_id) as gantries,
    COUNT(DISTINCT square_code) as tollsquares
FROM (
    SELECT batch_id, origin_id, NULL as gantry_id, NULL as square_code FROM baseline.baseflow_pattern_od
    UNION ALL
    SELECT batch_id, NULL as origin_id, gantry_id, NULL as square_code FROM baseline.baseflow_pattern_gantry
    UNION ALL
    SELECT batch_id, NULL as origin_id, NULL as gantry_id, square_code FROM baseline.baseflow_pattern_tollsquare_on
    UNION ALL
    SELECT batch_id, NULL as origin_id, NULL as gantry_id, square_code FROM baseline.baseflow_pattern_tollsquare_off
) combined
GROUP BY batch_id
ORDER BY batch_id;

-- 生成KPI支持情况报告
\echo '  KPI支持情况报告:'
SELECT 
    '门架维度' as dimension,
    '支持' as speed_kpi,
    '支持' as flow_kpi,
    '支持' as congestion_kpi,
    '不支持' as time_kpi
UNION ALL
SELECT 
    '收费广场入口维度' as dimension,
    '不支持' as speed_kpi,
    '支持' as flow_kpi,
    '不支持' as congestion_kpi,
    '不支持' as time_kpi
UNION ALL
SELECT 
    '收费广场出口维度' as dimension,
    '不支持' as speed_kpi,
    '支持' as flow_kpi,
    '不支持' as congestion_kpi,
    '不支持' as time_kpi
UNION ALL
SELECT 
    'OD维度' as dimension,
    '不支持' as speed_kpi,
    '支持' as flow_kpi,
    '不支持' as congestion_kpi,
    '支持' as time_kpi;

\echo ''
\echo '========================================='
\echo 'HOMDS v0.8.0 升级方案执行完成！'
\echo '========================================='
\echo '结束时间: ' || NOW()
\echo ''
\echo '升级内容总结:'
\echo '1. ✅ 修改OD基准表结构，添加行程时间统计字段'
\echo '2. ✅ 创建v0.8.0生成函数，支持KPI指标计算'
\echo '3. ✅ 重新生成所有批次数据'
\echo '4. ✅ 验证数据质量和KPI支持情况'
\echo ''
\echo '下一步: 可以开始使用v0.8.0 KPI计算函数'
\echo '========================================='
