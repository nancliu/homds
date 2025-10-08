-- ============================================================================
-- v0.8.0 KPI系统 - 历史基线表
-- ============================================================================
-- 文件: 05_create_historical_baseline.sql
-- 功能: 创建highway.historical_baseline表，存储3个月滚动窗口的历史基线
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

-- 2.1.1 历史基线表（趋势监测核心）
CREATE TABLE IF NOT EXISTS highway.historical_baseline (
    -- 主键字段
    dimension VARCHAR(20) NOT NULL,
    entity_id VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,

    -- 统计基线（基于3个月历史）
    mtt_baseline_mean NUMERIC(8,2),
    mtt_baseline_std NUMERIC(8,2),
    speed_baseline_mean NUMERIC(5,2),
    speed_baseline_std NUMERIC(5,2),
    flow_baseline_mean NUMERIC(8,2),
    flow_baseline_std NUMERIC(8,2),

    -- 统计阈值（μ ± 2σ）
    mtt_upper_threshold NUMERIC(8,2),          -- 均值 + 2σ
    mtt_lower_threshold NUMERIC(8,2),          -- 均值 - 2σ
    speed_upper_threshold NUMERIC(5,2),
    speed_lower_threshold NUMERIC(5,2),
    flow_upper_threshold NUMERIC(8,2),
    flow_lower_threshold NUMERIC(8,2),

    -- 元数据
    baseline_batch_ids TEXT[],                  -- 基线批次列表
    baseline_batch_count INTEGER,               -- 基线批次数量
    baseline_start_date DATE,
    baseline_end_date DATE,
    baseline_updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (dimension, entity_id, pattern_type)
);

CREATE INDEX IF NOT EXISTS idx_baseline_dimension ON highway.historical_baseline(dimension);
CREATE INDEX IF NOT EXISTS idx_baseline_updated ON highway.historical_baseline(baseline_updated_at);

COMMENT ON TABLE highway.historical_baseline IS 'v0.8.0 历史基线表：3个月滚动窗口统计基线，用于趋势监测';
COMMENT ON COLUMN highway.historical_baseline.baseline_batch_ids IS '基线批次列表：用于追溯基线来源';
COMMENT ON COLUMN highway.historical_baseline.mtt_upper_threshold IS '上控制限：均值+2σ，超过此值为异常';

DO $$
BEGIN
    RAISE NOTICE '✅ 表创建完成: highway.historical_baseline';
END $$;
