-- =============================================================================
-- Phase 3A: 批次对比与异常检测系统 - 表结构创建
-- =============================================================================
-- 文件: sql/01_schema/11_create_phase3_tables.sql
-- 版本: v1.0
-- 创建日期: 2025-10-03
-- 说明: 创建批次对比和异常汇总表
-- =============================================================================

\echo '==================== Phase 3A: Creating Tables ===================='

-- -----------------------------------------------------------------------------
-- 表1: highway.batch_comparison（批次对比结果）
-- 用途: 存储任意两批次间的对比分析结果
-- 预估数据量: ~5M条（13对相邻批次×4层×约180单元×3模式×24小时）
-- -----------------------------------------------------------------------------

DROP TABLE IF EXISTS highway.batch_comparison CASCADE;

CREATE TABLE highway.batch_comparison (
    comparison_id BIGSERIAL PRIMARY KEY,

    -- 批次信息
    current_batch_id VARCHAR(50) NOT NULL,
    baseline_batch_id VARCHAR(50) NOT NULL,  -- 参考批次（通常为前一周）

    -- 空间维度（4层空间层级）
    unit_type VARCHAR(20) NOT NULL,  -- edge/node/facility/network/tollsquare/od
    unit_id VARCHAR(100) NOT NULL,   -- Edge层包含门架级数据（gantry是edge的子集）

    -- 时间维度
    pattern_type VARCHAR(20) NOT NULL,  -- workday/weekend/holiday_free/holiday_nofree
    hour INTEGER NOT NULL CHECK (hour BETWEEN 0 AND 23),

    -- 当前批次指标
    current_mean_flow NUMERIC(10,2),
    current_p50_flow NUMERIC(10,2),
    current_p85_flow NUMERIC(10,2),
    current_p95_flow NUMERIC(10,2),

    -- 基准批次指标
    baseline_mean_flow NUMERIC(10,2),
    baseline_p50_flow NUMERIC(10,2),
    baseline_p85_flow NUMERIC(10,2),

    -- 对比指标
    flow_change_pct NUMERIC(8,2),  -- (current - baseline) / baseline * 100
    flow_change_abs NUMERIC(10,2),  -- current - baseline
    z_score NUMERIC(6,2),  -- 基于多批次历史计算

    -- 分类
    change_category VARCHAR(20),  -- very_low/low/normal/high/very_high
    is_significant BOOLEAN,  -- |change_pct| > 15% OR |z_score| > 2.0

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour)
);

-- 索引优化
CREATE INDEX idx_batch_comparison_unit ON highway.batch_comparison(unit_type, unit_id);
CREATE INDEX idx_batch_comparison_batch ON highway.batch_comparison(current_batch_id, baseline_batch_id);
CREATE INDEX idx_batch_comparison_significant ON highway.batch_comparison(is_significant) WHERE is_significant = TRUE;
CREATE INDEX idx_batch_comparison_category ON highway.batch_comparison(change_category) WHERE change_category IN ('very_high', 'very_low');

-- 注释
COMMENT ON TABLE highway.batch_comparison IS 'Phase 3A: 批次对比结果表，存储Week-over-Week流量变化分析';
COMMENT ON COLUMN highway.batch_comparison.unit_type IS '空间层级类型: edge/node/facility/network/tollsquare/od';
COMMENT ON COLUMN highway.batch_comparison.z_score IS 'Z-score标准化偏离度，基于14+批次历史计算';
COMMENT ON COLUMN highway.batch_comparison.change_category IS '5级分类: very_low/low/normal/high/very_high';
COMMENT ON COLUMN highway.batch_comparison.is_significant IS '显著变化标记: |change_pct|>15% OR |z_score|>2.0';

\echo '  ✓ Table created: highway.batch_comparison'

-- -----------------------------------------------------------------------------
-- 表2: highway.anomaly_summary（异常汇总表）
-- 用途: 汇总每个批次每个单元的异常状态
-- 预估数据量: ~56k条（14批次×4层×约180单元×4模式）
-- -----------------------------------------------------------------------------

DROP TABLE IF EXISTS highway.anomaly_summary CASCADE;

CREATE TABLE highway.anomaly_summary (
    summary_id BIGSERIAL PRIMARY KEY,

    -- 批次与单元
    batch_id VARCHAR(50) NOT NULL,
    unit_type VARCHAR(20) NOT NULL,
    unit_id VARCHAR(100) NOT NULL,

    -- 统计周期
    pattern_type VARCHAR(20),  -- NULL表示全模式汇总

    -- 异常统计
    total_hours INTEGER,  -- 总小时数（24或72/96）
    normal_hours INTEGER,  -- 正常小时数
    low_anomaly_hours INTEGER,  -- 偏低异常小时数
    high_anomaly_hours INTEGER,  -- 偏高异常小时数
    severe_anomaly_hours INTEGER,  -- 严重异常小时数（|z|>2.5）

    -- 关键指标
    max_positive_deviation_pct NUMERIC(8,2),  -- 最大正偏离
    max_negative_deviation_pct NUMERIC(8,2),  -- 最大负偏离
    max_z_score NUMERIC(6,2),
    min_z_score NUMERIC(6,2),

    -- 异常等级
    anomaly_level INTEGER CHECK (anomaly_level BETWEEN 0 AND 3),
    /*
     0 = 正常（异常小时数 < 10%）
     1 = 轻微异常（10%-25%）
     2 = 中度异常（25%-50%）
     3 = 严重异常（>50%）
    */

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (batch_id, unit_type, unit_id, pattern_type)
);

-- 索引优化
CREATE INDEX idx_anomaly_summary_batch ON highway.anomaly_summary(batch_id);
CREATE INDEX idx_anomaly_summary_unit ON highway.anomaly_summary(unit_type, unit_id);
CREATE INDEX idx_anomaly_summary_level ON highway.anomaly_summary(anomaly_level) WHERE anomaly_level >= 2;

-- 注释
COMMENT ON TABLE highway.anomaly_summary IS 'Phase 3A: 异常汇总表，按批次/单元汇总异常状态';
COMMENT ON COLUMN highway.anomaly_summary.anomaly_level IS '异常等级: 0=正常, 1=轻微, 2=中度, 3=严重';
COMMENT ON COLUMN highway.anomaly_summary.severe_anomaly_hours IS '严重异常小时数（Z-score>2.5）';

\echo '  ✓ Table created: highway.anomaly_summary'

-- -----------------------------------------------------------------------------
-- 数据完整性验证
-- -----------------------------------------------------------------------------

\echo ''
\echo '==================== Verification ===================='

-- 验证表存在
SELECT
    schemaname,
    tablename,
    tableowner
FROM pg_tables
WHERE schemaname = 'highway'
  AND tablename IN ('batch_comparison', 'anomaly_summary')
ORDER BY tablename;

-- 验证索引创建
SELECT
    schemaname,
    tablename,
    indexname,
    indexdef
FROM pg_indexes
WHERE schemaname = 'highway'
  AND tablename IN ('batch_comparison', 'anomaly_summary')
ORDER BY tablename, indexname;

\echo ''
\echo '==================== Phase 3A Tables Created Successfully ===================='
\echo ''
\echo 'Next steps:'
\echo '  1. Run: psql -P pager=off -f sql/01_schema/12_create_phase3_views.sql'
\echo '  2. Then: psql -P pager=off -f sql/01_schema/13_create_phase3_functions.sql'
\echo ''
