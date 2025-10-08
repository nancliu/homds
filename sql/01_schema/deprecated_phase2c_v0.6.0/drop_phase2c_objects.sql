-- =====================================================
-- drop_phase2c_objects.sql
-- 清理Phase 2C（OD与收费广场）废弃对象
-- =====================================================
-- 版本: v0.7.0
-- 执行日期: 2025-10-06
-- 警告: 此脚本将删除约859 MB数据，执行前请确认已备份
-- =====================================================

\echo '=================================================='
\echo 'Phase 2C 对象清理脚本'
\echo '警告: 将删除OD和收费广场相关的所有表、视图、函数'
\echo '数据量: ~859 MB (OD: 818MB + 收费广场: 41MB)'
\echo '=================================================='

-- =====================================================
-- Step 1: 删除视图（避免依赖冲突）
-- =====================================================

\echo ''
\echo 'Step 1: 删除OD相关视图...'

DROP VIEW IF EXISTS highway.v_od_hybrid_metrics CASCADE;
DROP VIEW IF EXISTS highway.v_od_routing_summary CASCADE;
DROP VIEW IF EXISTS highway.v_od_summary CASCADE;
DROP VIEW IF EXISTS highway.v_top3000_od_pairs CASCADE;

\echo '✓ 已删除4个OD视图'

-- =====================================================
-- Step 2: 删除OD相关函数
-- =====================================================

\echo ''
\echo 'Step 2: 删除OD相关函数...'

-- Method 1: 通行时间反推法函数
DROP FUNCTION IF EXISTS highway.calculate_od_route_distance(VARCHAR, VARCHAR) CASCADE;
DROP FUNCTION IF EXISTS highway.calculate_all_od_routes() CASCADE;

-- OD导入函数
DROP FUNCTION IF EXISTS highway.import_od_baseline_v1(VARCHAR, VARCHAR) CASCADE;
DROP FUNCTION IF EXISTS highway.import_od_baseline(VARCHAR, VARCHAR) CASCADE;

\echo '✓ 已删除4个OD函数'

-- =====================================================
-- Step 3: 删除收费广场相关函数
-- =====================================================

\echo ''
\echo 'Step 3: 删除收费广场相关函数...'

DROP FUNCTION IF EXISTS highway.import_tollsquare_baseline(VARCHAR, VARCHAR) CASCADE;
DROP FUNCTION IF EXISTS highway.import_baseline_batch() CASCADE;

\echo '✓ 已删除2个收费广场函数'

-- =====================================================
-- Step 4: 删除OD表（818 MB）
-- =====================================================

\echo ''
\echo 'Step 4: 删除OD表 (818 MB)...'

DROP TABLE IF EXISTS highway.baseline_od_hourly CASCADE;

\echo '✓ 已删除baseline_od_hourly表'

-- =====================================================
-- Step 5: 删除收费广场表（41 MB）
-- =====================================================

\echo ''
\echo 'Step 5: 删除收费广场表 (41 MB)...'

DROP TABLE IF EXISTS highway.baseline_tollsquare_entry_hourly CASCADE;
DROP TABLE IF EXISTS highway.baseline_tollsquare_exit_hourly CASCADE;
DROP TABLE IF EXISTS highway.batch_analysis_tollsquare_on CASCADE;
DROP TABLE IF EXISTS highway.batch_analysis_tollsquare_off CASCADE;

\echo '✓ 已删除4个收费广场表'

-- =====================================================
-- Step 6: 清理route_code_mapping（如果不需要）
-- =====================================================

\echo ''
\echo 'Step 6: 保留route_code_mapping表（可能在其他地方使用）'
\echo '如需删除，手动执行: DROP TABLE highway.route_code_mapping CASCADE;'

-- =====================================================
-- Step 7: 验证清理结果
-- =====================================================

\echo ''
\echo '=================================================='
\echo '清理完成! 验证结果:'
\echo '=================================================='

SELECT
    'OD相关对象' as category,
    COUNT(*) as remaining_count
FROM information_schema.tables
WHERE table_schema = 'highway'
AND (table_name LIKE '%od%')

UNION ALL

SELECT
    'Tollsquare相关对象',
    COUNT(*)
FROM information_schema.tables
WHERE table_schema = 'highway'
AND (table_name LIKE '%tollsquare%')

UNION ALL

SELECT
    'OD相关视图',
    COUNT(*)
FROM information_schema.views
WHERE table_schema = 'highway'
AND (table_name LIKE '%od%');

\echo ''
\echo '预期结果: 所有计数应为0（除route_code_mapping外）'
\echo ''
\echo '回收磁盘空间，请在数据库层级运行: VACUUM FULL;'
\echo '=================================================='
