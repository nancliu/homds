-- ============================================================================
-- v0.8.0 KPI系统 - 收费广场出口基准表结构修改
-- ============================================================================
-- 文件: 16_modify_tollsquare_off_baseline_table.sql
-- 功能: 修改baseline.baseflow_pattern_tollsquare_off表结构，添加流量统计字段
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE '开始修改 baseline.baseflow_pattern_tollsquare_off 表结构...';
    RAISE NOTICE '========================================';

    -- 检查并添加流量统计字段
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'baseline' AND table_name = 'baseflow_pattern_tollsquare_off' AND column_name = 'stddev') THEN
        ALTER TABLE baseline.baseflow_pattern_tollsquare_off ADD COLUMN stddev NUMERIC(10,2);
        RAISE NOTICE '✓ 已添加字段: stddev';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'baseline' AND table_name = 'baseflow_pattern_tollsquare_off' AND column_name = 'median') THEN
        ALTER TABLE baseline.baseflow_pattern_tollsquare_off ADD COLUMN median NUMERIC(10,2);
        RAISE NOTICE '✓ 已添加字段: median';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'baseline' AND table_name = 'baseflow_pattern_tollsquare_off' AND column_name = 'p75') THEN
        ALTER TABLE baseline.baseflow_pattern_tollsquare_off ADD COLUMN p75 NUMERIC(10,2);
        RAISE NOTICE '✓ 已添加字段: p75';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'baseline' AND table_name = 'baseflow_pattern_tollsquare_off' AND column_name = 'p85') THEN
        ALTER TABLE baseline.baseflow_pattern_tollsquare_off ADD COLUMN p85 NUMERIC(10,2);
        RAISE NOTICE '✓ 已添加字段: p85';
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'baseline' AND table_name = 'baseflow_pattern_tollsquare_off' AND column_name = 'p95') THEN
        ALTER TABLE baseline.baseflow_pattern_tollsquare_off ADD COLUMN p95 NUMERIC(10,2);
        RAISE NOTICE '✓ 已添加字段: p95';
    END IF;

    RAISE NOTICE '✅ baseline.baseflow_pattern_tollsquare_off 表结构修改完成。';
    RAISE NOTICE '新增字段: stddev, median, p75, p85, p95 (流量统计字段)';
    RAISE NOTICE '支持KPI指标: Flow_Mean, Flow_P85, Flow_P95, Throughput_Total';
END $$;
