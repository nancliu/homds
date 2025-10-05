-- =====================================================================
-- Highway Schema: 删除废弃的Facility层对象
-- =====================================================================
-- 用途：清理v0.6.0架构中的Facility层
-- 版本：v0.7.0
-- 创建日期：2025-10-05
-- 原因：架构重构，从仿真网络拓扑转向真实门架数据驱动
-- =====================================================================

\echo '==================== Dropping Deprecated Facility Layer Objects ===================='

-- =====================================================================
-- 1. 删除 Facility层 相关对象
-- =====================================================================

\echo ''
\echo '[1/3] Dropping Facility layer objects...'

-- 删除Facility聚合函数
DROP FUNCTION IF EXISTS highway.aggregate_facility_baseline(VARCHAR) CASCADE;
\echo '  ✓ Dropped function: aggregate_facility_baseline()'

-- 删除Facility层表
DROP TABLE IF EXISTS highway.baseline_facility_hourly CASCADE;
\echo '  ✓ Dropped table: baseline_facility_hourly'

DROP TABLE IF EXISTS highway.baseline_facility_daily CASCADE;
\echo '  ✓ Dropped table: baseline_facility_daily'

DROP TABLE IF EXISTS highway.baseline_facility_weekly CASCADE;
\echo '  ✓ Dropped table: baseline_facility_weekly'

-- =====================================================================
-- 2. 清理元数据表中的Facility字段（保留以防历史数据引用）
-- =====================================================================

\echo ''
\echo '[2/3] Cleaning metadata fields (keeping columns for history)...'

-- 将所有Facility记录数重置为0
UPDATE highway.baseline_metadata
SET facility_records = 0,
    notes = COALESCE(notes || ' ', '') ||
            '[2025-10-05] Facility layer deprecated in v0.7.0. Migrated to Gantry/Section/Route/Demonstration 4-dimension model. '
WHERE facility_records > 0;

\echo '  ✓ Reset facility_records to 0'
\echo '  ✓ Added migration note to metadata'

-- =====================================================================
-- 3. 验证清理结果
-- =====================================================================

\echo ''
\echo '[3/3] Verifying cleanup...'

DO $$
DECLARE
    v_facility_hourly_exists BOOLEAN;
    v_facility_daily_exists BOOLEAN;
    v_facility_weekly_exists BOOLEAN;
    v_facility_func_exists BOOLEAN;
BEGIN
    -- 检查表是否仍存在
    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'highway' AND table_name = 'baseline_facility_hourly'
    ) INTO v_facility_hourly_exists;

    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'highway' AND table_name = 'baseline_facility_daily'
    ) INTO v_facility_daily_exists;

    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'highway' AND table_name = 'baseline_facility_weekly'
    ) INTO v_facility_weekly_exists;

    -- 检查函数是否仍存在
    SELECT EXISTS (
        SELECT 1 FROM pg_proc p
        JOIN pg_namespace n ON p.pronamespace = n.oid
        WHERE n.nspname = 'highway' AND p.proname = 'aggregate_facility_baseline'
    ) INTO v_facility_func_exists;

    -- 报告结果
    IF NOT v_facility_hourly_exists AND NOT v_facility_daily_exists AND
       NOT v_facility_weekly_exists AND NOT v_facility_func_exists THEN
        RAISE NOTICE '  ✓ All Facility layer objects successfully removed';
    ELSE
        IF v_facility_hourly_exists THEN RAISE WARNING '  ✗ baseline_facility_hourly still exists'; END IF;
        IF v_facility_daily_exists THEN RAISE WARNING '  ✗ baseline_facility_daily still exists'; END IF;
        IF v_facility_weekly_exists THEN RAISE WARNING '  ✗ baseline_facility_weekly still exists'; END IF;
        IF v_facility_func_exists THEN RAISE WARNING '  ✗ aggregate_facility_baseline() still exists'; END IF;
    END IF;
END $$;

\echo ''
\echo '==================== Cleanup Complete ===================='
\echo ''
\echo 'Summary:'
\echo '  - Dropped: baseline_facility_hourly table'
\echo '  - Dropped: baseline_facility_daily table'
\echo '  - Dropped: baseline_facility_weekly table'
\echo '  - Dropped: aggregate_facility_baseline() function'
\echo '  - Updated: baseline_metadata with migration notes'
\echo ''
\echo 'Next steps (v0.7.0 migration):'
\echo '  1. Run: sql/01_schema/04_create_section_baseline_table.sql'
\echo '  2. Run: sql/01_schema/04_create_route_baseline_table.sql'
\echo '  3. Run: sql/01_schema/04_create_demonstration_baseline_table.sql'
\echo '  4. Run: sql/01_schema/05_create_multidim_aggregation_functions.sql'
\echo ''
