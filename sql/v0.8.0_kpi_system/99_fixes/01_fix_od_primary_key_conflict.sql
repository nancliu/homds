-- ============================================================================
-- v0.8.0 KPI系统 - 修复OD基准表主键冲突问题
-- ============================================================================
-- 文件: 01_fix_od_primary_key_conflict.sql
-- 功能: 修复baseline.baseflow_pattern_od表主键冲突问题
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

\echo '========================================'
\echo 'v0.8.0 KPI系统 - 修复OD基准表主键冲突问题'
\echo '========================================'
\echo '开始时间: ' $(date)
\echo ''

-- ============================================================================
-- Step 1: 检查当前主键约束
-- ============================================================================
\echo 'Step 1: 检查当前主键约束...'

-- 检查baseline.baseflow_pattern_od表的主键约束
SELECT 
    tc.constraint_name,
    tc.constraint_type,
    kcu.column_name,
    kcu.ordinal_position
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage kcu 
    ON tc.constraint_name = kcu.constraint_name
    AND tc.table_schema = kcu.table_schema
WHERE tc.table_schema = 'baseline'
    AND tc.table_name = 'baseflow_pattern_od'
    AND tc.constraint_type = 'PRIMARY KEY'
ORDER BY kcu.ordinal_position;

-- ============================================================================
-- Step 2: 修复主键约束（添加batch_id）
-- ============================================================================
\echo ''
\echo 'Step 2: 修复主键约束...'

-- 删除现有主键约束
ALTER TABLE baseline.baseflow_pattern_od 
DROP CONSTRAINT IF EXISTS baseflow_pattern_od_pkey CASCADE;

-- 添加新的主键约束（包含batch_id）
ALTER TABLE baseline.baseflow_pattern_od
ADD CONSTRAINT baseflow_pattern_od_pkey
PRIMARY KEY (origin_id, destination_id, pattern_type, hour, batch_id);

\echo '✓ 主键约束已更新为包含batch_id'

-- ============================================================================
-- Step 3: 验证修复结果
-- ============================================================================
\echo ''
\echo 'Step 3: 验证修复结果...'

-- 检查新的主键约束
SELECT 
    tc.constraint_name,
    tc.constraint_type,
    kcu.column_name,
    kcu.ordinal_position
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage kcu 
    ON tc.constraint_name = kcu.constraint_name
    AND tc.table_schema = kcu.table_schema
WHERE tc.table_schema = 'baseline'
    AND tc.table_name = 'baseflow_pattern_od'
    AND tc.constraint_type = 'PRIMARY KEY'
ORDER BY kcu.ordinal_position;

-- 检查表结构
\echo '  表结构信息:'
\d baseline.baseflow_pattern_od

\echo ''
\echo '========================================'
\echo 'OD基准表主键冲突修复完成！'
\echo '========================================'
\echo '结束时间: ' $(date)
\echo ''
\echo '现在可以重新运行03_quick_regenerate.sql脚本'
\echo ''
