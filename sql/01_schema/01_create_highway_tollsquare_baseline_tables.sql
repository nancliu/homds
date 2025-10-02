-- =====================================================================
-- Highway Schema: Tollsquare Baseline Tables (Phase 2B)
-- =====================================================================
-- 用途：收费广场入口/出口基准表（支持收费站级分析）
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. 收费广场入口基准表
-- =====================================================================

DROP TABLE IF EXISTS highway.baseline_tollsquare_entry_hourly CASCADE;

CREATE TABLE highway.baseline_tollsquare_entry_hourly (
    -- 主键字段
    square_code VARCHAR(50) NOT NULL,              -- 收费广场编码
    pattern_type VARCHAR(20) NOT NULL,             -- 模式类型（4种）
    hour INT NOT NULL CHECK (hour >= 0 AND hour <= 23),

    -- 流量统计指标
    mean_flow NUMERIC(10,2),                       -- 均值流量
    median_flow NUMERIC(10,2),                     -- 中位数流量（P50）
    p75_flow NUMERIC(10,2),                        -- 75分位数流量
    p85_flow NUMERIC(10,2),                        -- 85分位数流量
    p95_flow NUMERIC(10,2),                        -- 95分位数流量（估算）
    stddev_flow NUMERIC(10,2),                     -- 标准差

    -- 车型流量分布（6类聚合）
    passenger_small NUMERIC(10,2),                 -- 小型客车
    passenger_large NUMERIC(10,2),                 -- 大型客车
    truck_small NUMERIC(10,2),                     -- 小型货车
    truck_large NUMERIC(10,2),                     -- 大型货车
    special_small NUMERIC(10,2),                   -- 小型专项车
    special_large NUMERIC(10,2),                   -- 大型专项车
    truck_ratio NUMERIC(6,4),                      -- 货车占比

    -- 元数据
    sample_count INT,                              -- 样本数量（数据可靠性指标）
    baseline_batch_id VARCHAR(50),                 -- 批次标识

    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (square_code, pattern_type, hour)
);

-- 创建索引
CREATE INDEX idx_tollsquare_entry_square ON highway.baseline_tollsquare_entry_hourly(square_code);
CREATE INDEX idx_tollsquare_entry_pattern ON highway.baseline_tollsquare_entry_hourly(pattern_type);
CREATE INDEX idx_tollsquare_entry_batch ON highway.baseline_tollsquare_entry_hourly(baseline_batch_id);

-- 添加注释
COMMENT ON TABLE highway.baseline_tollsquare_entry_hourly IS
'收费广场入口基准表（小时级）- Phase 2B';

COMMENT ON COLUMN highway.baseline_tollsquare_entry_hourly.square_code IS
'收费广场编码（对应 baseline.baseflow_pattern_tollsquare_on）';

COMMENT ON COLUMN highway.baseline_tollsquare_entry_hourly.pattern_type IS
'模式类型：workday, weekend, holiday_free, holiday_nofree';

COMMENT ON COLUMN highway.baseline_tollsquare_entry_hourly.p95_flow IS
'95分位数流量（由 p85 * 1.1 估算）';

-- =====================================================================
-- 2. 收费广场出口基准表
-- =====================================================================

DROP TABLE IF EXISTS highway.baseline_tollsquare_exit_hourly CASCADE;

CREATE TABLE highway.baseline_tollsquare_exit_hourly (
    -- 主键字段
    square_code VARCHAR(50) NOT NULL,              -- 收费广场编码
    pattern_type VARCHAR(20) NOT NULL,             -- 模式类型（4种）
    hour INT NOT NULL CHECK (hour >= 0 AND hour <= 23),

    -- 流量统计指标
    mean_flow NUMERIC(10,2),                       -- 均值流量
    median_flow NUMERIC(10,2),                     -- 中位数流量（P50）
    p75_flow NUMERIC(10,2),                        -- 75分位数流量
    p85_flow NUMERIC(10,2),                        -- 85分位数流量
    p95_flow NUMERIC(10,2),                        -- 95分位数流量（估算）
    stddev_flow NUMERIC(10,2),                     -- 标准差

    -- 车型流量分布（6类聚合）
    passenger_small NUMERIC(10,2),                 -- 小型客车
    passenger_large NUMERIC(10,2),                 -- 大型客车
    truck_small NUMERIC(10,2),                     -- 小型货车
    truck_large NUMERIC(10,2),                     -- 大型货车
    special_small NUMERIC(10,2),                   -- 小型专项车
    special_large NUMERIC(10,2),                   -- 大型专项车
    truck_ratio NUMERIC(6,4),                      -- 货车占比

    -- 元数据
    sample_count INT,                              -- 样本数量（数据可靠性指标）
    baseline_batch_id VARCHAR(50),                 -- 批次标识

    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (square_code, pattern_type, hour)
);

-- 创建索引
CREATE INDEX idx_tollsquare_exit_square ON highway.baseline_tollsquare_exit_hourly(square_code);
CREATE INDEX idx_tollsquare_exit_pattern ON highway.baseline_tollsquare_exit_hourly(pattern_type);
CREATE INDEX idx_tollsquare_exit_batch ON highway.baseline_tollsquare_exit_hourly(baseline_batch_id);

-- 添加注释
COMMENT ON TABLE highway.baseline_tollsquare_exit_hourly IS
'收费广场出口基准表（小时级）- Phase 2B';

COMMENT ON COLUMN highway.baseline_tollsquare_exit_hourly.square_code IS
'收费广场编码（对应 baseline.baseflow_pattern_tollsquare_off）';

-- =====================================================================
-- 3. 自动更新 updated_at 触发器
-- =====================================================================

-- 收费广场入口触发器
CREATE TRIGGER trg_tollsquare_entry_updated_at
BEFORE UPDATE ON highway.baseline_tollsquare_entry_hourly
FOR EACH ROW
EXECUTE FUNCTION highway.update_updated_at_column();

-- 收费广场出口触发器
CREATE TRIGGER trg_tollsquare_exit_updated_at
BEFORE UPDATE ON highway.baseline_tollsquare_exit_hourly
FOR EACH ROW
EXECUTE FUNCTION highway.update_updated_at_column();

-- =====================================================================
-- 4. 更新 baseline_metadata 表结构（新增字段）
-- =====================================================================

-- 新增收费广场记录数字段
ALTER TABLE highway.baseline_metadata
ADD COLUMN IF NOT EXISTS tollsquare_entry_records INT DEFAULT 0;

ALTER TABLE highway.baseline_metadata
ADD COLUMN IF NOT EXISTS tollsquare_exit_records INT DEFAULT 0;

COMMENT ON COLUMN highway.baseline_metadata.tollsquare_entry_records IS
'收费广场入口基准记录数';

COMMENT ON COLUMN highway.baseline_metadata.tollsquare_exit_records IS
'收费广场出口基准记录数';

-- =====================================================================
-- 5. 更新 v_baseline_summary 视图
-- =====================================================================

DROP VIEW IF EXISTS highway.v_baseline_summary CASCADE;

CREATE VIEW highway.v_baseline_summary AS
SELECT
    m.baseline_batch_id,
    m.baseline_start_time,
    m.baseline_end_time,
    m.highway_process_time,
    m.highway_process_status,
    m.gantry_records,
    m.tollsquare_entry_records,
    m.tollsquare_exit_records,
    m.facility_records,
    m.network_records,
    (COALESCE(m.gantry_records, 0) +
     COALESCE(m.tollsquare_entry_records, 0) +
     COALESCE(m.tollsquare_exit_records, 0) +
     COALESCE(m.facility_records, 0) +
     COALESCE(m.network_records, 0)) AS total_records,
    m.data_quality_score,
    m.missing_holiday_free_count,
    b.is_latest AS is_latest_batch,
    m.created_at,
    m.updated_at
FROM highway.baseline_metadata m
LEFT JOIN baseline.baseflow_batch_stat b
    ON m.baseline_batch_id = b.batch_id
   AND b.data_type = 'gantry';

COMMENT ON VIEW highway.v_baseline_summary IS
'基准数据批次汇总视图（含收费广场统计）';

-- =====================================================================
-- 完成提示
-- =====================================================================

DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Highway 收费广场基准表创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建表：';
    RAISE NOTICE '  - highway.baseline_tollsquare_entry_hourly';
    RAISE NOTICE '  - highway.baseline_tollsquare_exit_hourly';
    RAISE NOTICE '';
    RAISE NOTICE '已更新：';
    RAISE NOTICE '  - highway.baseline_metadata（新增2个字段）';
    RAISE NOTICE '  - highway.v_baseline_summary（新增收费广场统计）';
    RAISE NOTICE '';
    RAISE NOTICE '预期记录数：';
    RAISE NOTICE '  - 收费广场入口：151 × 4模式 × 24小时 = 14,496 条';
    RAISE NOTICE '  - 收费广场出口：~14,000 条';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  1. 执行扩展后的初始化函数';
    RAISE NOTICE '  2. 导入收费广场基准数据';
    RAISE NOTICE '========================================';
END $$;
