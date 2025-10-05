-- =====================================================================
-- Highway Schema: 收费广场基准表 (Entry & Exit)
-- =====================================================================
-- 用途：Phase 2B 收费广场进出口基准数据
-- 版本：v0.6.0
-- 创建日期：2025-10-03
-- 参考文档：docs/03-开发方案/数据源整合方案-v0.6.0.md Phase 2B
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. 收费广场入口基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_tollsquare_entry_hourly (
    square_code VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,
    hour INTEGER NOT NULL,

    -- 流量统计指标
    mean_flow NUMERIC(10, 2) NOT NULL,
    median_flow NUMERIC(10, 2),
    p75_flow NUMERIC(10, 2),
    p85_flow NUMERIC(10, 2),
    p95_flow NUMERIC(10, 2),  -- 新增P95
    stddev_flow NUMERIC(10, 2),

    -- 车型流量（6类聚合）
    passenger_small NUMERIC(12, 2),
    passenger_large NUMERIC(12, 2),
    truck_small NUMERIC(12, 2),
    truck_large NUMERIC(12, 2),
    special_small NUMERIC(12, 2),
    special_large NUMERIC(12, 2),
    truck_ratio NUMERIC(5, 4),

    -- 元数据
    sample_count INTEGER DEFAULT 0,  -- 样本数（0表示补充数据）
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (square_code, pattern_type, hour, baseline_batch_id),

    -- 约束
    CHECK (hour >= 0 AND hour <= 23),
    CHECK (pattern_type IN ('workday', 'weekend', 'holiday_free', 'holiday_nofree'))
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_tollsquare_entry_batch
    ON highway.baseline_tollsquare_entry_hourly(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_tollsquare_entry_square
    ON highway.baseline_tollsquare_entry_hourly(square_code);

CREATE INDEX IF NOT EXISTS idx_tollsquare_entry_pattern
    ON highway.baseline_tollsquare_entry_hourly(pattern_type);

-- 添加注释
COMMENT ON TABLE highway.baseline_tollsquare_entry_hourly IS
'Phase 2B: 收费广场入口基准数据（小时级），从baseline.baseflow_pattern_tollsquare_on导入';

COMMENT ON COLUMN highway.baseline_tollsquare_entry_hourly.square_code IS '收费广场编码';
COMMENT ON COLUMN highway.baseline_tollsquare_entry_hourly.pattern_type IS '模式类型：workday/weekend/holiday_free/holiday_nofree';
COMMENT ON COLUMN highway.baseline_tollsquare_entry_hourly.sample_count IS '样本数量，0表示补充的holiday_free数据';

-- =====================================================================
-- 2. 收费广场出口基准表
-- =====================================================================

CREATE TABLE IF NOT EXISTS highway.baseline_tollsquare_exit_hourly (
    square_code VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,
    hour INTEGER NOT NULL,

    -- 流量统计指标
    mean_flow NUMERIC(10, 2) NOT NULL,
    median_flow NUMERIC(10, 2),
    p75_flow NUMERIC(10, 2),
    p85_flow NUMERIC(10, 2),
    p95_flow NUMERIC(10, 2),  -- 新增P95
    stddev_flow NUMERIC(10, 2),

    -- 车型流量（6类聚合）
    passenger_small NUMERIC(12, 2),
    passenger_large NUMERIC(12, 2),
    truck_small NUMERIC(12, 2),
    truck_large NUMERIC(12, 2),
    special_small NUMERIC(12, 2),
    special_large NUMERIC(12, 2),
    truck_ratio NUMERIC(5, 4),

    -- 元数据
    sample_count INTEGER DEFAULT 0,  -- 样本数（0表示补充数据）
    baseline_batch_id VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (square_code, pattern_type, hour, baseline_batch_id),

    -- 约束
    CHECK (hour >= 0 AND hour <= 23),
    CHECK (pattern_type IN ('workday', 'weekend', 'holiday_free', 'holiday_nofree'))
);

-- 创建索引
CREATE INDEX IF NOT EXISTS idx_tollsquare_exit_batch
    ON highway.baseline_tollsquare_exit_hourly(baseline_batch_id);

CREATE INDEX IF NOT EXISTS idx_tollsquare_exit_square
    ON highway.baseline_tollsquare_exit_hourly(square_code);

CREATE INDEX IF NOT EXISTS idx_tollsquare_exit_pattern
    ON highway.baseline_tollsquare_exit_hourly(pattern_type);

-- 添加注释
COMMENT ON TABLE highway.baseline_tollsquare_exit_hourly IS
'Phase 2B: 收费广场出口基准数据（小时级），从baseline.baseflow_pattern_tollsquare_off导入';

COMMENT ON COLUMN highway.baseline_tollsquare_exit_hourly.square_code IS '收费广场编码';
COMMENT ON COLUMN highway.baseline_tollsquare_exit_hourly.pattern_type IS '模式类型：workday/weekend/holiday_free/holiday_nofree';
COMMENT ON COLUMN highway.baseline_tollsquare_exit_hourly.sample_count IS '样本数量，0表示补充的holiday_free数据';

-- =====================================================================
-- 完成提示
-- =====================================================================

DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Phase 2B 收费广场基准表创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建表：';
    RAISE NOTICE '  1. highway.baseline_tollsquare_entry_hourly';
    RAISE NOTICE '     - 收费广场入口基准（小时级）';
    RAISE NOTICE '  2. highway.baseline_tollsquare_exit_hourly';
    RAISE NOTICE '     - 收费广场出口基准（小时级）';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  执行: psql -f sql/01_schema/07_create_tollsquare_import_function.sql';
    RAISE NOTICE '========================================';
END $$;
