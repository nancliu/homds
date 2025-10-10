-- =============================================================
-- 执行入口：创建首页轻量聚合视图
-- 说明：只读视图创建，无数据修改；可重复执行。
-- =============================================================

\echo 'Creating KPI overview views...'

\set ON_ERROR_STOP on

\i sql/v0.8.0_kpi_system/01_schema/07_create_kpi_overview_view.sql

\echo 'Done: KPI overview views created.'


