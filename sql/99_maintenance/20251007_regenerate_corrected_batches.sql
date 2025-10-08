-- ============================================================================
-- 维护脚本: 重新生成修正后的批次基准数据
-- ============================================================================
-- 文件: 20251007_regenerate_corrected_batches.sql
-- 功能: 针对之前因批次号年份错误而清理的数据，使用正确的日期重新生成
--       gantry, tollsquare (on/off), 和 OD 四种类型的 baseline 数据。
-- 用法: psql -f sql/99_maintenance/20251007_regenerate_corrected_batches.sql
-- ============================================================================

\echo '============================================================'
\echo '开始重新生成3个修正批次的Baseline数据...'
\echo '============================================================'
\echo ''

-- ----------------------------------------------------------------------------
-- 批次 1: 20250825_20250831
-- ----------------------------------------------------------------------------
\echo '批次 1/3: 正在生成 20250825_20250831...'
\echo '  -> Gantry...'
SELECT public.user_generate_weekly_gantry_baseflow(p_start_time := '2025-08-25', p_end_time := '2025-08-31');
\echo '  -> Tollsquare ON...'
SELECT public.user_generate_weekly_tollsquare_on_baseflow(p_start_time := '2025-08-25', p_end_time := '2025-08-31');
\echo '  -> Tollsquare OFF...'
SELECT public.user_generate_weekly_tollsquare_off_baseflow(p_start_time := '2025-08-25', p_end_time := '2025-08-31');
\echo '  -> OD...'
SELECT public.user_generate_weekly_od_baseflow(p_start_time := '2025-08-25', p_end_time := '2025-08-31');
\echo '✓ 批次 1/3 完成。'
\echo ''

-- ----------------------------------------------------------------------------
-- 批次 2: 20250915_20250921
-- ----------------------------------------------------------------------------
\echo '批次 2/3: 正在生成 20250915_20250921...'
\echo '  -> Gantry...'
SELECT public.user_generate_weekly_gantry_baseflow(p_start_time := '2025-09-15', p_end_time := '2025-09-21');
\echo '  -> Tollsquare ON...'
SELECT public.user_generate_weekly_tollsquare_on_baseflow(p_start_time := '2025-09-15', p_end_time := '2025-09-21');
\echo '  -> Tollsquare OFF...'
SELECT public.user_generate_weekly_tollsquare_off_baseflow(p_start_time := '2025-09-15', p_end_time := '2025-09-21');
\echo '  -> OD...'
SELECT public.user_generate_weekly_od_baseflow(p_start_time := '2025-09-15', p_end_time := '2025-09-21');
\echo '✓ 批次 2/3 完成。'
\echo ''

-- ----------------------------------------------------------------------------
-- 批次 3: 20250922_20250928
-- ----------------------------------------------------------------------------
\echo '批次 3/3: 正在生成 20250922_20250928...'
\echo '  -> Gantry...'
SELECT public.user_generate_weekly_gantry_baseflow(p_start_time := '2025-09-22', p_end_time := '2025-09-28');
\echo '  -> Tollsquare ON...'
SELECT public.user_generate_weekly_tollsquare_on_baseflow(p_start_time := '2025-09-22', p_end_time := '2025-09-28');
\echo '  -> Tollsquare OFF...'
SELECT public.user_generate_weekly_tollsquare_off_baseflow(p_start_time := '2025-09-22', p_end_time := '2025-09-28');
\echo '  -> OD...'
SELECT public.user_generate_weekly_od_baseflow(p_start_time := '2025-09-22', p_end_time := '2025-09-28');
\echo '✓ 批次 3/3 完成。'
\echo ''

\echo '============================================================'
\echo '✓ 所有修正批次的数据已全部重新生成。'
\echo '============================================================'
