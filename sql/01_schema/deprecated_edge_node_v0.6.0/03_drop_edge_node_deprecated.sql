-- =====================================================================
-- Highway Schema: 删除废弃的Edge/Node层对象
-- =====================================================================
-- 用途：清理v0.6.0错误架构中的Edge/Node层
-- 版本：v0.6.1
-- 创建日期：2025-10-04
-- 原因：架构错配，门架数据强行映射到仿真路网导致覆盖率极低
-- =====================================================================

\echo '==================== Dropping Deprecated Edge/Node Layer Objects ===================='

-- =====================================================================
-- 1. 删除 Edge层 相关对象
-- =====================================================================

\echo ''
\echo '[1/4] Dropping Edge layer objects...'

-- 删除视图
DROP VIEW IF EXISTS highway.v_gantry_edge_mapping CASCADE;
\echo '  ✓ Dropped view: v_gantry_edge_mapping'

-- 删除Edge聚合函数
DROP FUNCTION IF EXISTS highway.aggregate_edge_baseline(VARCHAR) CASCADE;
\echo '  ✓ Dropped function: aggregate_edge_baseline()'

-- 删除Edge层表
DROP TABLE IF EXISTS highway.baseline_edge_hourly CASCADE;
\echo '  ✓ Dropped table: baseline_edge_hourly'

-- =====================================================================
-- 2. 删除 Node层 相关对象
-- =====================================================================

\echo ''
\echo '[2/4] Dropping Node layer objects...'

-- 删除Node聚合函数
DROP FUNCTION IF EXISTS highway.aggregate_node_baseline(VARCHAR) CASCADE;
\echo '  ✓ Dropped function: aggregate_node_baseline()'

-- 删除Node层表
DROP TABLE IF EXISTS highway.baseline_node_hourly CASCADE;
\echo '  ✓ Dropped table: baseline_node_hourly'

-- =====================================================================
-- 3. 清理元数据表中的Edge/Node字段（保留以防历史数据引用）
-- =====================================================================

\echo ''
\echo '[3/4] Cleaning metadata fields (keeping columns for history)...'

-- 将所有Edge/Node记录数重置为0
UPDATE highway.baseline_metadata
SET edge_records = 0,
    node_records = 0,
    notes = COALESCE(notes || ' ', '') ||
            '[2025-10-04] Edge/Node layers deprecated. Migrated to Gantry-Facility-Network 3-layer model. '
WHERE edge_records > 0 OR node_records > 0;

\echo '  ✓ Reset edge_records and node_records to 0'
\echo '  ✓ Added migration note to metadata'

-- =====================================================================
-- 4. 验证清理结果
-- =====================================================================

\echo ''
\echo '[4/4] Verifying cleanup...'

DO $$
DECLARE
    v_edge_table_exists BOOLEAN;
    v_node_table_exists BOOLEAN;
    v_edge_func_exists BOOLEAN;
    v_node_func_exists BOOLEAN;
    v_mapping_view_exists BOOLEAN;
BEGIN
    -- 检查表是否仍存在
    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'highway' AND table_name = 'baseline_edge_hourly'
    ) INTO v_edge_table_exists;

    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'highway' AND table_name = 'baseline_node_hourly'
    ) INTO v_node_table_exists;

    -- 检查函数是否仍存在
    SELECT EXISTS (
        SELECT 1 FROM pg_proc p
        JOIN pg_namespace n ON p.pronamespace = n.oid
        WHERE n.nspname = 'highway' AND p.proname = 'aggregate_edge_baseline'
    ) INTO v_edge_func_exists;

    SELECT EXISTS (
        SELECT 1 FROM pg_proc p
        JOIN pg_namespace n ON p.pronamespace = n.oid
        WHERE n.nspname = 'highway' AND p.proname = 'aggregate_node_baseline'
    ) INTO v_node_func_exists;

    -- 检查视图是否仍存在
    SELECT EXISTS (
        SELECT 1 FROM information_schema.views
        WHERE table_schema = 'highway' AND table_name = 'v_gantry_edge_mapping'
    ) INTO v_mapping_view_exists;

    -- 报告结果
    IF NOT v_edge_table_exists AND NOT v_node_table_exists AND
       NOT v_edge_func_exists AND NOT v_node_func_exists AND
       NOT v_mapping_view_exists THEN
        RAISE NOTICE '  ✓ All Edge/Node layer objects successfully removed';
    ELSE
        IF v_edge_table_exists THEN RAISE WARNING '  ✗ baseline_edge_hourly still exists'; END IF;
        IF v_node_table_exists THEN RAISE WARNING '  ✗ baseline_node_hourly still exists'; END IF;
        IF v_edge_func_exists THEN RAISE WARNING '  ✗ aggregate_edge_baseline() still exists'; END IF;
        IF v_node_func_exists THEN RAISE WARNING '  ✗ aggregate_node_baseline() still exists'; END IF;
        IF v_mapping_view_exists THEN RAISE WARNING '  ✗ v_gantry_edge_mapping still exists'; END IF;
    END IF;
END $$;

\echo ''
\echo '==================== Cleanup Complete ===================='
\echo ''
\echo 'Summary:'
\echo '  - Dropped: baseline_edge_hourly table'
\echo '  - Dropped: baseline_node_hourly table'
\echo '  - Dropped: aggregate_edge_baseline() function'
\echo '  - Dropped: aggregate_node_baseline() function'
\echo '  - Dropped: v_gantry_edge_mapping view'
\echo '  - Updated: baseline_metadata with migration notes'
\echo ''
\echo 'Next steps:'
\echo '  1. Run: sql/01_schema/04_create_two_scale_aggregation_functions.sql'
\echo '  2. Run: sql/01_schema/05_execute_phase2a_two_scale.sql'
\echo '  3. Re-aggregate Facility and Network layers'
\echo ''
