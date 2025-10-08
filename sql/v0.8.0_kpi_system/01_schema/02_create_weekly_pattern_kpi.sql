-- ============================================================================
-- v0.8.0 KPI系统 - 周模式KPI分析表
-- ============================================================================
-- 文件: 02_create_weekly_pattern_kpi.sql
-- 功能: 创建highway.weekly_pattern_kpi表，存储周模式分析结果
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

-- 1.2.2 周模式KPI分析表
CREATE TABLE IF NOT EXISTS highway.weekly_pattern_kpi (
    -- 主键字段
    batch_id VARCHAR(20) NOT NULL,
    dimension VARCHAR(20) NOT NULL,
    entity_id VARCHAR(50) NOT NULL,

    -- 7天MTT数据
    monday_mtt NUMERIC(10,2),
    tuesday_mtt NUMERIC(10,2),
    wednesday_mtt NUMERIC(10,2),
    thursday_mtt NUMERIC(10,2),
    friday_mtt NUMERIC(10,2),
    saturday_mtt NUMERIC(10,2),
    sunday_mtt NUMERIC(10,2),

    -- 衍生指标
    weekday_avg_mtt NUMERIC(10,2),              -- 工作日平均MTT
    weekend_avg_mtt NUMERIC(10,2),              -- 周末平均MTT
    weekly_pattern_coef NUMERIC(6,4),           -- 周模式系数 = (Friday_MTT - Sunday_MTT) / WeekAvg_MTT

    -- 统计字段
    weekday_data_points INTEGER,
    weekend_data_points INTEGER,

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (batch_id, dimension, entity_id)
);

CREATE INDEX IF NOT EXISTS idx_weekly_pattern_batch ON highway.weekly_pattern_kpi(batch_id);
CREATE INDEX IF NOT EXISTS idx_weekly_pattern_coef ON highway.weekly_pattern_kpi(weekly_pattern_coef)
    WHERE weekly_pattern_coef IS NOT NULL;

COMMENT ON TABLE highway.weekly_pattern_kpi IS 'v0.8.0 周模式KPI分析表：7天MTT分布及周模式系数';
COMMENT ON COLUMN highway.weekly_pattern_kpi.weekly_pattern_coef IS '周模式系数：>0.15表明需要差异化管控';

DO $$
BEGIN
    RAISE NOTICE '✅ 表创建完成: highway.weekly_pattern_kpi';
END $$;
