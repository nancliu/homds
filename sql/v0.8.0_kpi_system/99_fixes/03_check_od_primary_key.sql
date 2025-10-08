-- ============================================================================
-- 检查OD基准表主键结构
-- ============================================================================

\echo '========================================'
\echo '检查baseline.baseflow_pattern_od表主键结构'
\echo '========================================'

-- 1. 查看主键约束
\echo '1. 主键约束信息:'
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

-- 2. 查看表结构
\echo ''
\echo '2. 表结构信息:'
\d baseline.baseflow_pattern_od

-- 3. 查看索引信息
\echo ''
\echo '3. 索引信息:'
SELECT 
    indexname,
    indexdef
FROM pg_indexes 
WHERE schemaname = 'baseline' 
    AND tablename = 'baseflow_pattern_od';

-- 4. 查看约束信息
\echo ''
\echo '4. 约束信息:'
SELECT 
    conname as constraint_name,
    contype as constraint_type,
    pg_get_constraintdef(oid) as constraint_definition
FROM pg_constraint 
WHERE conrelid = 'baseline.baseflow_pattern_od'::regclass;

\echo ''
\echo '========================================'
\echo '主键结构检查完成'
\echo '========================================'
