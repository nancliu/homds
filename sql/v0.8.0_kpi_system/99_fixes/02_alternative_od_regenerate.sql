-- ============================================================================
-- v0.8.0 KPI系统 - 替代OD基准数据生成方案
-- ============================================================================
-- 文件: 02_alternative_od_regenerate.sql
-- 功能: 如果主键修复后仍有问题，使用此替代方案
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

\echo '========================================'
\echo 'v0.8.0 KPI系统 - 替代OD基准数据生成方案'
\echo '========================================'
\echo '开始时间: ' $(date)
\echo ''

-- ============================================================================
-- Step 1: 清理现有OD数据
-- ============================================================================
\echo 'Step 1: 清理现有OD基准数据...'

-- 使用DELETE而不是TRUNCATE，避免外键约束问题
DELETE FROM baseline.baseflow_pattern_od;

\echo '✓ 现有OD基准数据已清理'

-- ============================================================================
-- Step 2: 重新生成OD基准数据（逐个批次）
-- ============================================================================
\echo ''
\echo 'Step 2: 重新生成OD基准数据...'

-- 生成OD基准数据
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
            -- 先清理该批次的旧数据
            DELETE FROM baseline.baseflow_pattern_od WHERE batch_id = v_batch_id;
            
            -- 生成新数据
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

-- 统计OD表记录数
SELECT 
    'OD基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count
FROM baseline.baseflow_pattern_od;

-- 显示各批次记录数
\echo '  各批次记录数:'
SELECT 
    batch_id,
    COUNT(*) as record_count
FROM baseline.baseflow_pattern_od
GROUP BY batch_id
ORDER BY batch_id;

\echo ''
\echo '========================================'
\echo '替代OD基准数据生成完成！'
\echo '========================================'
\echo '结束时间: ' $(date)
\echo ''
