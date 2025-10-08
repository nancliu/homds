-- ============================================================================
-- v0.8.0 KPI系统 - 快速重新生成所有批次基准数据
-- ============================================================================
-- 文件: 03_quick_regenerate.sql
-- 功能: 快速重新生成所有批次的基准数据（简化版）
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

\echo '========================================'
\echo 'v0.8.0 KPI系统 - 快速重新生成所有批次基准数据'
\echo '========================================'
\echo '开始时间:'
SELECT NOW();
\echo ''

-- ============================================================================
-- Step 1: 清理现有数据
-- ============================================================================
\echo 'Step 1: 清理现有基准数据...'

TRUNCATE TABLE baseline.baseflow_pattern_od;
TRUNCATE TABLE baseline.baseflow_pattern_gantry;
TRUNCATE TABLE baseline.baseflow_pattern_tollsquare_on;
TRUNCATE TABLE baseline.baseflow_pattern_tollsquare_off;

-- 注意：批次统计表不存在，跳过清理

\echo '✓ 现有基准数据已清理'

-- ============================================================================
-- Step 2: 重新生成所有批次数据
-- ============================================================================
\echo ''
\echo 'Step 2: 重新生成所有批次数据...'

-- 生成门架基准数据
\echo '  生成门架基准数据...'
DO $$
DECLARE
    batch_rec RECORD;
    v_batch_count INTEGER := 0;
    v_success_count INTEGER := 0;
    v_failed_count INTEGER := 0;
    v_record_count INTEGER;
    v_batch_id VARCHAR;
BEGIN
    -- 按整周生成批次，周一到周日
    FOR batch_rec IN
        SELECT 
            DATE_TRUNC('week', start_time) as week_start,
            DATE_TRUNC('week', start_time) + INTERVAL '6 days' as week_end,
            MIN(start_time) as actual_start,
            MAX(start_time) as actual_end
        FROM dwd.dwd_flow_gantry_weekly
        WHERE start_time IS NOT NULL
        GROUP BY DATE_TRUNC('week', start_time)
        ORDER BY week_start
    LOOP
        v_batch_count := v_batch_count + 1;
        -- 生成批次ID：YYYYMMDD_YYYYMMDD格式（周一到周日）
        v_batch_id := TO_CHAR(batch_rec.week_start, 'YYYYMMDD') || '_' || TO_CHAR(batch_rec.week_end, 'YYYYMMDD');
        
        RAISE NOTICE '处理门架批次 %: % (时间范围: % 到 %)', v_batch_count, v_batch_id, batch_rec.actual_start, batch_rec.actual_end;
        
        BEGIN
            PERFORM public.user_generate_weekly_gantry_baseflow(v_batch_id, batch_rec.actual_start, batch_rec.actual_end);
            
            -- 统计生成的记录数
            SELECT COUNT(*) INTO v_record_count 
            FROM baseline.baseflow_pattern_gantry 
            WHERE batch_id = v_batch_id;
            
            v_success_count := v_success_count + 1;
            RAISE NOTICE '  门架批次 % 完成，生成 % 条记录', v_batch_id, v_record_count;
        EXCEPTION
            WHEN OTHERS THEN
                v_failed_count := v_failed_count + 1;
                RAISE WARNING '门架批次 % 失败: %', v_batch_id, SQLERRM;
        END;
    END LOOP;
    
    RAISE NOTICE '门架基准数据生成完成: 成功 %, 失败 %', v_success_count, v_failed_count;
END $$;

-- 生成收费广场入口基准数据
\echo '  生成收费广场入口基准数据...'
DO $$
DECLARE
    batch_rec RECORD;
    v_batch_count INTEGER := 0;
    v_success_count INTEGER := 0;
    v_failed_count INTEGER := 0;
    v_record_count INTEGER;
    v_batch_id VARCHAR;
BEGIN
    -- 使用与门架相同的时间范围生成批次
    FOR batch_rec IN
        SELECT 
            DATE_TRUNC('week', start_time) as week_start,
            DATE_TRUNC('week', start_time) + INTERVAL '6 days' as week_end,
            MIN(start_time) as actual_start,
            MAX(start_time) as actual_end
        FROM dwd.dwd_flow_gantry_weekly
        WHERE start_time IS NOT NULL
        GROUP BY DATE_TRUNC('week', start_time)
        ORDER BY week_start
    LOOP
        v_batch_count := v_batch_count + 1;
        -- 生成批次ID：YYYYMMDD_YYYYMMDD格式（周一到周日）
        v_batch_id := TO_CHAR(batch_rec.week_start, 'YYYYMMDD') || '_' || TO_CHAR(batch_rec.week_end, 'YYYYMMDD');
        
        RAISE NOTICE '处理收费广场入口批次 %: % (时间范围: % 到 %)', v_batch_count, v_batch_id, batch_rec.actual_start, batch_rec.actual_end;
        
        BEGIN
            PERFORM public.user_generate_weekly_tollsquare_on_baseflow(v_batch_id, batch_rec.actual_start, batch_rec.actual_end);
            
            -- 统计生成的记录数
            SELECT COUNT(*) INTO v_record_count 
            FROM baseline.baseflow_pattern_tollsquare_on 
            WHERE batch_id = v_batch_id;
            
            v_success_count := v_success_count + 1;
            RAISE NOTICE '  收费广场入口批次 % 完成，生成 % 条记录', v_batch_id, v_record_count;
        EXCEPTION
            WHEN OTHERS THEN
                v_failed_count := v_failed_count + 1;
                RAISE WARNING '收费广场入口批次 % 失败: %', v_batch_id, SQLERRM;
        END;
    END LOOP;
    
    RAISE NOTICE '收费广场入口基准数据生成完成: 成功 %, 失败 %', v_success_count, v_failed_count;
END $$;

-- 生成收费广场出口基准数据
\echo '  生成收费广场出口基准数据...'
DO $$
DECLARE
    batch_rec RECORD;
    v_batch_count INTEGER := 0;
    v_success_count INTEGER := 0;
    v_failed_count INTEGER := 0;
    v_record_count INTEGER;
    v_batch_id VARCHAR;
BEGIN
    -- 使用与门架相同的时间范围生成批次
    FOR batch_rec IN
        SELECT 
            DATE_TRUNC('week', start_time) as week_start,
            DATE_TRUNC('week', start_time) + INTERVAL '6 days' as week_end,
            MIN(start_time) as actual_start,
            MAX(start_time) as actual_end
        FROM dwd.dwd_flow_gantry_weekly
        WHERE start_time IS NOT NULL
        GROUP BY DATE_TRUNC('week', start_time)
        ORDER BY week_start
    LOOP
        v_batch_count := v_batch_count + 1;
        -- 生成批次ID：YYYYMMDD_YYYYMMDD格式（周一到周日）
        v_batch_id := TO_CHAR(batch_rec.week_start, 'YYYYMMDD') || '_' || TO_CHAR(batch_rec.week_end, 'YYYYMMDD');
        
        RAISE NOTICE '处理收费广场出口批次 %: % (时间范围: % 到 %)', v_batch_count, v_batch_id, batch_rec.actual_start, batch_rec.actual_end;
        
        BEGIN
            PERFORM public.user_generate_weekly_tollsquare_off_baseflow(v_batch_id, batch_rec.actual_start, batch_rec.actual_end);
            
            -- 统计生成的记录数
            SELECT COUNT(*) INTO v_record_count 
            FROM baseline.baseflow_pattern_tollsquare_off 
            WHERE batch_id = v_batch_id;
            
            v_success_count := v_success_count + 1;
            RAISE NOTICE '  收费广场出口批次 % 完成，生成 % 条记录', v_batch_id, v_record_count;
        EXCEPTION
            WHEN OTHERS THEN
                v_failed_count := v_failed_count + 1;
                RAISE WARNING '收费广场出口批次 % 失败: %', v_batch_id, SQLERRM;
        END;
    END LOOP;
    
    RAISE NOTICE '收费广场出口基准数据生成完成: 成功 %, 失败 %', v_success_count, v_failed_count;
END $$;

-- 生成OD基准数据
\echo '  生成OD基准数据...'
DO $$
DECLARE
    batch_rec RECORD;
    v_batch_count INTEGER := 0;
    v_success_count INTEGER := 0;
    v_failed_count INTEGER := 0;
    v_record_count INTEGER;
    v_batch_id VARCHAR;
BEGIN
    -- 使用与门架相同的时间范围生成批次
    FOR batch_rec IN
        SELECT 
            DATE_TRUNC('week', start_time) as week_start,
            DATE_TRUNC('week', start_time) + INTERVAL '6 days' as week_end,
            MIN(start_time) as actual_start,
            MAX(start_time) as actual_end
        FROM dwd.dwd_od_weekly
        WHERE start_time IS NOT NULL
        GROUP BY DATE_TRUNC('week', start_time)
        ORDER BY week_start
    LOOP
        v_batch_count := v_batch_count + 1;
        -- 生成批次ID：YYYYMMDD_YYYYMMDD格式（周一到周日）
        v_batch_id := TO_CHAR(batch_rec.week_start, 'YYYYMMDD') || '_' || TO_CHAR(batch_rec.week_end, 'YYYYMMDD');
        
        RAISE NOTICE '处理OD批次 %: % (时间范围: % 到 %)', v_batch_count, v_batch_id, batch_rec.actual_start, batch_rec.actual_end;
        
        BEGIN
            PERFORM public.user_generate_weekly_od_baseflow(v_batch_id, batch_rec.actual_start, batch_rec.actual_end);
            
            -- 统计生成的记录数
            SELECT COUNT(*) INTO v_record_count 
            FROM baseline.baseflow_pattern_od 
            WHERE batch_id = v_batch_id;
            
            v_success_count := v_success_count + 1;
            RAISE NOTICE '  OD批次 % 完成，生成 % 条记录', v_batch_id, v_record_count;
        EXCEPTION
            WHEN OTHERS THEN
                v_failed_count := v_failed_count + 1;
                RAISE WARNING 'OD批次 % 失败: %', v_batch_id, SQLERRM;
        END;
    END LOOP;
    
    RAISE NOTICE 'OD基准数据生成完成: 成功 %, 失败 %', v_success_count, v_failed_count;
END $$;

-- ============================================================================
-- Step 3: 验证生成结果
-- ============================================================================
\echo ''
\echo 'Step 3: 验证生成结果...'

-- 统计各表记录数
SELECT 
    'OD基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count
FROM baseline.baseflow_pattern_od;

SELECT 
    '门架基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count
FROM baseline.baseflow_pattern_gantry;

SELECT 
    '收费广场入口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count
FROM baseline.baseflow_pattern_tollsquare_on;

SELECT 
    '收费广场出口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count
FROM baseline.baseflow_pattern_tollsquare_off;

-- 注意：批次统计表不存在，跳过统计

\echo ''
\echo '========================================'
\echo 'v0.8.0 KPI系统 - 快速重新生成完成！'
\echo '========================================'
\echo '结束时间:'
SELECT NOW();
\echo ''
