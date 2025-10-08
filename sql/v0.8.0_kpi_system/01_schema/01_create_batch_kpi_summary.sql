-- ============================================================================
-- v0.8.0 KPI系统 - 批次KPI汇总表
-- ============================================================================
-- 文件: 01_create_batch_kpi_summary.sql
-- 功能: 创建highway.batch_kpi_summary表，存储批次级别的12项核心KPI
-- 依赖: baseline.baseflow_pattern_gantry (v0.7.5已完成)
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

-- 1.2.1 批次KPI汇总表（核心）
CREATE TABLE IF NOT EXISTS highway.batch_kpi_summary (
    -- 主键字段
    batch_id VARCHAR(20) NOT NULL,              -- 批次ID（如20250609_20250615）
    dimension VARCHAR(20) NOT NULL,             -- 维度（gantry/section/route/demonstration）
    entity_id VARCHAR(50) NOT NULL,             -- 实体ID（门架ID/路段ID/路线ID/示范段ID）
    pattern_type VARCHAR(20) NOT NULL,          -- 模式类型（workday/weekend/holiday_free/holiday_nofree）

    -- 时间指标（3项）
    mtt_mean NUMERIC(10,2),                     -- 平均行程时间(分钟) = distance/speed*60
    mtt_p85 NUMERIC(10,2),                      -- 85分位行程时间(分钟)
    mtt_std NUMERIC(10,2),                      -- 行程时间标准差

    -- 速度指标（3项）
    speed_mean NUMERIC(6,2),                    -- 平均速度(km/h)
    speed_p85 NUMERIC(6,2),                     -- 85分位速度(km/h)
    free_flow_speed NUMERIC(6,2),               -- 自由流速度(km/h)

    -- 流量指标（3项）
    flow_p85 NUMERIC(10,2),                     -- 85分位流量(veh/15min)
    flow_p95 NUMERIC(10,2),                     -- 95分位流量(veh/15min)
    flow_mean NUMERIC(10,2),                    -- 平均流量(veh/15min)

    -- 通行能力指标（3项）
    throughput_capacity NUMERIC(10,2),          -- 通行能力(veh/h) = flow_p95 * 4
    vc_ratio NUMERIC(5,3),                      -- 流容比 = flow_p85 / (capacity/4)
    congestion_hours NUMERIC(6,2),              -- 拥堵小时数(h)

    -- 数据质量字段（v0.8.0新增）
    speed_data_quality VARCHAR(10),             -- 速度数据质量等级（A/B/C/D）
    speed_coverage_pct NUMERIC(5,2),            -- 速度覆盖率(%)
    has_speed_gaps BOOLEAN DEFAULT FALSE,       -- 是否存在速度缺口

    -- 统计字段
    data_points_count INTEGER,                  -- 数据点数量
    distance_km NUMERIC(10,3),                  -- 距离(km)（用于MTT计算）

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键约束
    PRIMARY KEY (batch_id, dimension, entity_id, pattern_type)
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_batch_kpi_batch ON highway.batch_kpi_summary(batch_id);
CREATE INDEX IF NOT EXISTS idx_batch_kpi_dimension ON highway.batch_kpi_summary(dimension);
CREATE INDEX IF NOT EXISTS idx_batch_kpi_entity ON highway.batch_kpi_summary(entity_id);
CREATE INDEX IF NOT EXISTS idx_batch_kpi_quality ON highway.batch_kpi_summary(speed_data_quality);
CREATE INDEX IF NOT EXISTS idx_batch_kpi_vc_ratio ON highway.batch_kpi_summary(vc_ratio) WHERE vc_ratio IS NOT NULL;

-- 添加表注释
COMMENT ON TABLE highway.batch_kpi_summary IS 'v0.8.0 批次KPI汇总表：存储12项核心KPI（时间/速度/流量/通行能力）';
COMMENT ON COLUMN highway.batch_kpi_summary.batch_id IS '批次ID，格式：YYYYMMDD_YYYYMMDD';
COMMENT ON COLUMN highway.batch_kpi_summary.dimension IS '维度：gantry(门架)/section(路段)/route(路线)/demonstration(示范段)';
COMMENT ON COLUMN highway.batch_kpi_summary.entity_id IS '实体ID：对应dimension的具体ID';
COMMENT ON COLUMN highway.batch_kpi_summary.pattern_type IS '模式类型：workday/weekend/holiday_free/holiday_nofree';
COMMENT ON COLUMN highway.batch_kpi_summary.mtt_mean IS '平均行程时间(分钟)：distance_km / speed_mean * 60';
COMMENT ON COLUMN highway.batch_kpi_summary.mtt_p85 IS '85分位行程时间(分钟)：接近峰值出行时间';
COMMENT ON COLUMN highway.batch_kpi_summary.free_flow_speed IS '自由流速度(km/h)：低流量时的速度（flow < P85*0.3）';
COMMENT ON COLUMN highway.batch_kpi_summary.vc_ratio IS '流容比：flow_p85 / (capacity/4)，>0.8表明拥堵';
COMMENT ON COLUMN highway.batch_kpi_summary.speed_data_quality IS '速度数据质量等级：A(≥99.5%) B(90-99.5%) C(80-90%) D(<80%)';
COMMENT ON COLUMN highway.batch_kpi_summary.speed_coverage_pct IS '速度覆盖率：有速度数据的记录占比';

-- 输出确认信息
DO $$
BEGIN
    RAISE NOTICE '✅ 表创建完成: highway.batch_kpi_summary';
    RAISE NOTICE '   - 12项核心KPI字段';
    RAISE NOTICE '   - 3项数据质量字段';
    RAISE NOTICE '   - 5个索引（批次/维度/实体/质量/流容比）';
END $$;
