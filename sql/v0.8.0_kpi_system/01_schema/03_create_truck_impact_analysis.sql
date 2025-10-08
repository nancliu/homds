-- ============================================================================
-- v0.8.0 KPI系统 - 货车影响分析表
-- ============================================================================
-- 文件: 03_create_truck_impact_analysis.sql
-- 功能: 创建highway.truck_impact_analysis表，存储货车影响量化分析结果
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

-- 1.2.3 货车影响分析表
CREATE TABLE IF NOT EXISTS highway.truck_impact_analysis (
    -- 主键字段
    batch_id VARCHAR(20) NOT NULL,
    dimension VARCHAR(20) NOT NULL,
    entity_id VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,

    -- 货车比例统计
    truck_ratio_mean NUMERIC(5,2),              -- 平均货车比例(%)
    truck_ratio_std NUMERIC(5,2),               -- 货车比例标准差
    truck_ratio_peak NUMERIC(5,2),              -- 高峰时段货车比例

    -- 货车影响量化
    truck_mtt_contribution NUMERIC(5,2),        -- 货车对MTT的贡献度(%)
    truck_speed_penalty NUMERIC(5,2),           -- 货车速度损失(km/h)

    -- 协方差分析
    cov_truck_mtt NUMERIC(10,4),                -- Cov(truck_ratio, MTT)
    corr_truck_mtt NUMERIC(5,4),                -- 相关系数

    -- 统计字段
    data_points_count INTEGER,

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (batch_id, dimension, entity_id, pattern_type)
);

CREATE INDEX IF NOT EXISTS idx_truck_impact_batch ON highway.truck_impact_analysis(batch_id);
CREATE INDEX IF NOT EXISTS idx_truck_impact_contribution ON highway.truck_impact_analysis(truck_mtt_contribution)
    WHERE truck_mtt_contribution IS NOT NULL;

COMMENT ON TABLE highway.truck_impact_analysis IS 'v0.8.0 货车影响分析表：货车比例与MTT关联分析';
COMMENT ON COLUMN highway.truck_impact_analysis.truck_mtt_contribution IS '货车对MTT的贡献度：>40%表明货车主导延误';
COMMENT ON COLUMN highway.truck_impact_analysis.cov_truck_mtt IS '货车比例与MTT的协方差';

DO $$
BEGIN
    RAISE NOTICE '✅ 表创建完成: highway.truck_impact_analysis';
END $$;
