-- ============================================================================
-- v0.8.0 KPI系统 - 天气影响分析表
-- ============================================================================
-- 文件: 04_create_weather_impact_analysis.sql
-- 功能: 创建highway.weather_impact_analysis表，存储天气影响分析结果
-- 作者: Claude Code
-- 日期: 2025-10-07
-- 备注: 当前可选模块，待天气数据接入后使用
-- ============================================================================

-- 1.2.4 天气影响分析表
CREATE TABLE IF NOT EXISTS highway.weather_impact_analysis (
    -- 主键字段
    batch_id VARCHAR(20) NOT NULL,
    dimension VARCHAR(20) NOT NULL,
    entity_id VARCHAR(50) NOT NULL,

    -- 天气日统计
    clear_days INTEGER,                         -- 晴天天数
    rainy_days INTEGER,                         -- 雨天天数
    heavy_rain_days INTEGER,                    -- 暴雨天数

    -- 晴天基准
    clear_day_throughput NUMERIC(10,2),         -- 晴天通行能力
    clear_day_mtt NUMERIC(8,2),                 -- 晴天平均MTT
    clear_day_speed NUMERIC(5,2),               -- 晴天平均速度

    -- 雨天衰减
    rainy_day_throughput NUMERIC(10,2),         -- 雨天通行能力
    rainy_day_mtt NUMERIC(8,2),                 -- 雨天平均MTT
    rainy_day_speed NUMERIC(5,2),               -- 雨天平均速度

    -- 衰减指数
    rain_decay_index NUMERIC(5,2),              -- 雨天通行能力衰减
    rain_speed_reduction NUMERIC(5,2),          -- 雨天速度降低(%)

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (batch_id, dimension, entity_id)
);

CREATE INDEX IF NOT EXISTS idx_weather_impact_batch ON highway.weather_impact_analysis(batch_id);
CREATE INDEX IF NOT EXISTS idx_weather_decay ON highway.weather_impact_analysis(rain_decay_index)
    WHERE rain_decay_index IS NOT NULL;

COMMENT ON TABLE highway.weather_impact_analysis IS 'v0.8.0 天气影响分析表：天气条件对通行能力的影响（可选模块）';
COMMENT ON COLUMN highway.weather_impact_analysis.rain_decay_index IS '雨天衰减指数：<0.7需优化恶劣天气策略';

DO $$
BEGIN
    RAISE NOTICE '✅ 表创建完成: highway.weather_impact_analysis';
END $$;
