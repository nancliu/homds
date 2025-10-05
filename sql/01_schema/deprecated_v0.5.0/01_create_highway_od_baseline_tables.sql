-- =====================================================================
-- Highway Schema: OD Baseline Tables (Phase 2C)
-- =====================================================================
-- 用途：Top-500 热点OD基准表（支持路径分析）
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- 策略：仅导入高流量Top-500 OD对，减少存储开销
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. Top-500 热点OD基准表
-- =====================================================================

DROP TABLE IF EXISTS highway.baseline_od_top500_hourly CASCADE;

CREATE TABLE highway.baseline_od_top500_hourly (
    -- 主键字段
    origin_id VARCHAR(100) NOT NULL,               -- 起点ID
    destination_id VARCHAR(100) NOT NULL,          -- 终点ID
    od_type_combination VARCHAR(30) NOT NULL,      -- OD组合类型
    pattern_type VARCHAR(20) NOT NULL,             -- 模式类型（4种）
    hour INT NOT NULL CHECK (hour >= 0 AND hour <= 23),

    -- OD类型
    origin_type VARCHAR(20) NOT NULL,              -- 起点类型（gantry/tollsquare）
    destination_type VARCHAR(20) NOT NULL,         -- 终点类型（gantry/tollsquare）

    -- 流量统计指标
    mean_flow NUMERIC(10,2),                       -- 均值流量
    median_flow NUMERIC(10,2),                     -- 中位数流量（P50）
    p75_flow NUMERIC(10,2),                        -- 75分位数流量
    p85_flow NUMERIC(10,2),                        -- 85分位数流量
    p95_flow NUMERIC(10,2),                        -- 95分位数流量（估算）
    stddev_flow NUMERIC(10,2),                     -- 标准差

    -- 出行时间统计
    avg_travel_time NUMERIC(10,2),                 -- 平均出行时间（秒）

    -- 车型流量分布（6类聚合）
    passenger_small NUMERIC(10,2),                 -- 小型客车
    passenger_large NUMERIC(10,2),                 -- 大型客车
    truck_small NUMERIC(10,2),                     -- 小型货车
    truck_large NUMERIC(10,2),                     -- 大型货车
    special_small NUMERIC(10,2),                   -- 小型专项车
    special_large NUMERIC(10,2),                   -- 大型专项车
    truck_ratio NUMERIC(6,4),                      -- 货车占比

    -- OD排名（用于标识热点程度）
    od_rank INT,                                   -- OD流量排名（1-500）
    avg_flow_rank NUMERIC(10,2),                   -- 平均流量（用于排名）

    -- 元数据
    sample_count INT,                              -- 样本数量（数据可靠性指标）
    baseline_batch_id VARCHAR(50),                 -- 批次标识

    -- 时间戳
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- 主键
    PRIMARY KEY (origin_id, destination_id, pattern_type, hour)
);

-- 创建索引
CREATE INDEX idx_od_top500_origin ON highway.baseline_od_top500_hourly(origin_id);
CREATE INDEX idx_od_top500_destination ON highway.baseline_od_top500_hourly(destination_id);
CREATE INDEX idx_od_top500_combination ON highway.baseline_od_top500_hourly(od_type_combination);
CREATE INDEX idx_od_top500_pattern ON highway.baseline_od_top500_hourly(pattern_type);
CREATE INDEX idx_od_top500_rank ON highway.baseline_od_top500_hourly(od_rank);
CREATE INDEX idx_od_top500_batch ON highway.baseline_od_top500_hourly(baseline_batch_id);

-- 添加注释
COMMENT ON TABLE highway.baseline_od_top500_hourly IS
'Top-500 热点OD基准表（小时级）- Phase 2C - 按平均流量排序筛选';

COMMENT ON COLUMN highway.baseline_od_top500_hourly.od_type_combination IS
'OD组合类型：gantry-gantry, tollsquare-tollsquare';

COMMENT ON COLUMN highway.baseline_od_top500_hourly.avg_travel_time IS
'平均出行时间（秒）- 可用于拥堵检测';

COMMENT ON COLUMN highway.baseline_od_top500_hourly.od_rank IS
'OD流量排名（1-500，基于平均流量）';

-- =====================================================================
-- 2. 自动更新 updated_at 触发器
-- =====================================================================

CREATE TRIGGER trg_od_top500_updated_at
BEFORE UPDATE ON highway.baseline_od_top500_hourly
FOR EACH ROW
EXECUTE FUNCTION highway.update_updated_at_column();

-- =====================================================================
-- 3. 更新 baseline_metadata 表结构（新增字段）
-- =====================================================================

ALTER TABLE highway.baseline_metadata
ADD COLUMN IF NOT EXISTS od_top500_records INT DEFAULT 0;

ALTER TABLE highway.baseline_metadata
ADD COLUMN IF NOT EXISTS od_unique_pairs INT DEFAULT 0;

COMMENT ON COLUMN highway.baseline_metadata.od_top500_records IS
'Top-500 OD基准记录数';

COMMENT ON COLUMN highway.baseline_metadata.od_unique_pairs IS
'Top-500 OD唯一OD对数量';

-- =====================================================================
-- 4. 更新 v_baseline_summary 视图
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
    m.od_top500_records,
    m.od_unique_pairs,
    m.facility_records,
    m.network_records,
    (COALESCE(m.gantry_records, 0) +
     COALESCE(m.tollsquare_entry_records, 0) +
     COALESCE(m.tollsquare_exit_records, 0) +
     COALESCE(m.od_top500_records, 0) +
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
'基准数据批次汇总视图（含OD统计）';

-- =====================================================================
-- 5. OD热点分析视图
-- =====================================================================

CREATE OR REPLACE VIEW highway.v_od_top500_summary AS
SELECT
    od_type_combination,
    pattern_type,
    COUNT(DISTINCT (origin_id, destination_id)) as unique_od_pairs,
    COUNT(*) as total_records,
    ROUND(AVG(avg_flow_rank), 2) as avg_flow,
    ROUND(MIN(avg_flow_rank), 2) as min_flow,
    ROUND(MAX(avg_flow_rank), 2) as max_flow,
    ROUND(AVG(avg_travel_time), 2) as avg_travel_time_sec,
    MIN(od_rank) as best_rank,
    MAX(od_rank) as worst_rank
FROM highway.baseline_od_top500_hourly
GROUP BY od_type_combination, pattern_type
ORDER BY od_type_combination, pattern_type;

COMMENT ON VIEW highway.v_od_top500_summary IS
'Top-500 OD热点汇总视图';

-- =====================================================================
-- 完成提示
-- =====================================================================

DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Highway OD基准表创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建表：';
    RAISE NOTICE '  - highway.baseline_od_top500_hourly';
    RAISE NOTICE '';
    RAISE NOTICE '已创建视图：';
    RAISE NOTICE '  - highway.v_od_top500_summary';
    RAISE NOTICE '';
    RAISE NOTICE '已更新：';
    RAISE NOTICE '  - highway.baseline_metadata（新增2个字段）';
    RAISE NOTICE '  - highway.v_baseline_summary（新增OD统计）';
    RAISE NOTICE '';
    RAISE NOTICE '预期记录数：';
    RAISE NOTICE '  - Top-500 OD：500 OD对 × 2模式 × 24小时 = 24,000 条';
    RAISE NOTICE '  - 实际可能少于24,000（部分OD对缺少某些小时数据）';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  1. 执行扩展后的初始化函数';
    RAISE NOTICE '  2. 导入Top-500 OD基准数据';
    RAISE NOTICE '========================================';
END $$;
