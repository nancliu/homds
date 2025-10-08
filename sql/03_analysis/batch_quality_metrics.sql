-- ==========================================
-- 批次数据质量分析指标
-- ==========================================
-- 功能：分析每个批次的dwd和baseline数据质量
-- 作者：HOMDS Team
-- 日期：2025-10-05
-- ==========================================

-- 1. DWD批次数据概览（5分钟粒度）
-- ==========================================
DROP TABLE IF EXISTS highway.batch_dwd_overview CASCADE;
CREATE TABLE highway.batch_dwd_overview AS
WITH batch_stats AS (
    SELECT
        -- 从时间戳提取批次信息（dwd表没有batch_id字段）
        TO_CHAR(start_time, 'YYYYMMDD') as date_key,
        DATE_TRUNC('week', start_time) as week_start,

        -- 基本统计
        COUNT(*) as total_records,
        COUNT(DISTINCT start_gantryid) as gantry_count,
        MIN(start_time) as earliest_time,
        MAX(start_time) as latest_time,

        -- 流量统计（k1-k4客车，h1-h6货车，t1-t6特种）
        SUM(k1+k2+k3+k4) as total_passenger,
        SUM(h1+h2+h3+h4+h5+h6) as total_truck,
        SUM(t1+t2+t3+t4+t5+t6) as total_special,

        -- 速度统计
        COUNT(avg_speed) as speed_records,
        AVG(avg_speed) as avg_speed,
        STDDEV(avg_speed) as stddev_speed,

        -- 数据质量
        COUNT(*) FILTER (WHERE k1+k2+k3+k4+h1+h2+h3+h4+h5+h6+t1+t2+t3+t4+t5+t6 = 0) as zero_flow_records,
        COUNT(*) FILTER (WHERE avg_speed IS NULL) as null_speed_records

    FROM dwd.dwd_flow_gantry_weekly
    GROUP BY DATE_TRUNC('week', start_time), TO_CHAR(start_time, 'YYYYMMDD')
)
SELECT
    ROW_NUMBER() OVER (ORDER BY week_start) as batch_seq,
    date_key,
    week_start,
    total_records,
    gantry_count,
    earliest_time,
    latest_time,
    EXTRACT(EPOCH FROM (latest_time - earliest_time))/86400.0 as duration_days,

    -- 流量指标
    total_passenger + total_truck + total_special as total_flow,
    total_passenger,
    total_truck,
    total_special,
    ROUND(total_truck::numeric / NULLIF(total_passenger + total_truck + total_special, 0), 4) as truck_ratio,

    -- 速度指标
    speed_records,
    ROUND(avg_speed, 2) as avg_speed,
    ROUND(stddev_speed, 2) as stddev_speed,
    ROUND(100.0 * speed_records / NULLIF(total_records, 0), 2) as speed_coverage_pct,

    -- 质量指标
    zero_flow_records,
    null_speed_records,
    ROUND(100.0 * zero_flow_records / NULLIF(total_records, 0), 2) as zero_flow_pct,
    ROUND(100.0 * null_speed_records / NULLIF(total_records, 0), 2) as null_speed_pct,

    CURRENT_TIMESTAMP as created_at
FROM batch_stats
ORDER BY week_start;

CREATE INDEX idx_batch_dwd_overview_date ON highway.batch_dwd_overview(date_key);
COMMENT ON TABLE highway.batch_dwd_overview IS 'DWD批次数据概览（5分钟粒度，按周聚合）';


-- 2. Baseline批次数据概览（1小时粒度）
-- ==========================================
DROP TABLE IF EXISTS highway.batch_baseline_overview CASCADE;
CREATE TABLE highway.batch_baseline_overview AS
SELECT
    ROW_NUMBER() OVER (ORDER BY batch_id) as batch_seq,
    batch_id,

    -- 基本统计
    COUNT(*) as total_records,
    COUNT(DISTINCT gantry_id) as gantry_count,
    COUNT(DISTINCT pattern_type) as pattern_count,
    MIN(update_time) as earliest_time,
    MAX(update_time) as latest_time,

    -- 流量统计（已聚合为小时均值）
    SUM(mean) as total_mean_flow,
    AVG(mean) as avg_mean_flow,
    AVG(median) as avg_median_flow,
    AVG(p85) as avg_p85_flow,

    -- 车型统计
    SUM(passenger_small + passenger_large) as total_passenger,
    SUM(truck_small + truck_large) as total_truck,
    SUM(special_small + special_large) as total_special,
    AVG(truck_ratio) as avg_truck_ratio,

    -- 数据质量
    COUNT(*) FILTER (WHERE mean = 0) as zero_mean_records,
    COUNT(*) FILTER (WHERE stddev IS NULL OR stddev = 0) as zero_stddev_records,
    COUNT(*) FILTER (WHERE data_points_count < 10) as low_sample_records,

    -- 质量百分比
    ROUND(100.0 * COUNT(*) FILTER (WHERE mean = 0) / NULLIF(COUNT(*), 0), 2) as zero_mean_pct,
    ROUND(100.0 * COUNT(*) FILTER (WHERE data_points_count < 10) / NULLIF(COUNT(*), 0), 2) as low_sample_pct,

    CURRENT_TIMESTAMP as created_at

FROM baseline.baseflow_pattern_gantry
GROUP BY batch_id
ORDER BY batch_id;

CREATE INDEX idx_batch_baseline_overview_batch ON highway.batch_baseline_overview(batch_id);
COMMENT ON TABLE highway.batch_baseline_overview IS 'Baseline批次数据概览（1小时粒度，按批次聚合）';


-- 3. 批次对比分析（DWD vs Baseline）
-- ==========================================
-- 注意：由于dwd没有batch_id，需要通过时间范围匹配
DROP TABLE IF EXISTS highway.batch_comparison_dwd_baseline CASCADE;
CREATE TABLE highway.batch_comparison_dwd_baseline AS
WITH baseline_info AS (
    SELECT
        batch_id,
        gantry_count,
        total_records as baseline_records,
        avg_mean_flow,
        avg_truck_ratio as baseline_truck_ratio
    FROM highway.batch_baseline_overview
),
dwd_aggregated AS (
    -- 从baseline batch_id提取日期范围，聚合dwd_flow_gantry_weekly数据
    SELECT
        b.batch_id,
        COUNT(*) as dwd_records,
        COUNT(DISTINCT d.start_gantryid) as dwd_gantry_count,
        AVG((k1+k2+k3+k4+h1+h2+h3+h4+h5+h6+t1+t2+t3+t4+t5+t6)::numeric) as dwd_avg_flow,
        AVG((h1+h2+h3+h4+h5+h6)::numeric / NULLIF(k1+k2+k3+k4+h1+h2+h3+h4+h5+h6+t1+t2+t3+t4+t5+t6, 0)) as dwd_truck_ratio
    FROM baseline_info b
    LEFT JOIN dwd.dwd_flow_gantry_weekly d ON
        d.start_time >= TO_DATE(SUBSTRING(b.batch_id, 1, 8), 'YYYYMMDD')
        AND d.start_time < TO_DATE(SUBSTRING(b.batch_id, 10, 8), 'YYYYMMDD')
    GROUP BY b.batch_id
)
SELECT
    b.batch_id,
    b.gantry_count as baseline_gantries,
    d.dwd_gantry_count,
    b.baseline_records,
    d.dwd_records,

    -- 数据量比较（期望dwd是baseline的288倍：24小时*12个5分钟）
    ROUND(d.dwd_records::numeric / NULLIF(b.baseline_records, 0), 2) as dwd_baseline_ratio,
    CASE
        WHEN d.dwd_records::numeric / NULLIF(b.baseline_records, 0) BETWEEN 250 AND 320 THEN 'normal'
        ELSE 'abnormal'
    END as ratio_status,

    -- 流量比较
    ROUND(b.avg_mean_flow, 2) as baseline_avg_flow,
    ROUND(d.dwd_avg_flow, 2) as dwd_avg_flow,
    ROUND((d.dwd_avg_flow - b.avg_mean_flow) / NULLIF(b.avg_mean_flow, 0) * 100, 2) as flow_diff_pct,

    -- 货车比例比较
    ROUND(b.baseline_truck_ratio::numeric, 4) as baseline_truck_ratio,
    ROUND(d.dwd_truck_ratio::numeric, 4) as dwd_truck_ratio,
    ROUND((d.dwd_truck_ratio - b.baseline_truck_ratio) * 100, 2) as truck_ratio_diff_pct,

    CURRENT_TIMESTAMP as created_at

FROM baseline_info b
LEFT JOIN dwd_aggregated d ON b.batch_id = d.batch_id
ORDER BY b.batch_id;

COMMENT ON TABLE highway.batch_comparison_dwd_baseline IS '批次DWD与Baseline对比分析';


-- 4. 批次时间序列趋势分析
-- ==========================================
DROP TABLE IF EXISTS highway.batch_trends CASCADE;
CREATE TABLE highway.batch_trends AS
WITH batch_series AS (
    SELECT
        batch_seq,
        batch_id,
        gantry_count,
        avg_mean_flow as flow,
        avg_truck_ratio as truck_ratio,
        zero_mean_pct,
        low_sample_pct
    FROM highway.batch_baseline_overview
),
trends AS (
    SELECT
        batch_id,
        batch_seq,
        gantry_count,
        flow,
        truck_ratio,

        -- 环比增长率
        LAG(flow) OVER (ORDER BY batch_seq) as prev_flow,
        ROUND((flow - LAG(flow) OVER (ORDER BY batch_seq)) / NULLIF(LAG(flow) OVER (ORDER BY batch_seq), 0) * 100, 2) as flow_change_pct,

        LAG(truck_ratio) OVER (ORDER BY batch_seq) as prev_truck_ratio,
        ROUND((truck_ratio - LAG(truck_ratio) OVER (ORDER BY batch_seq)) * 100, 2) as truck_ratio_change_pct,

        -- 移动平均（3批次）
        AVG(flow) OVER (ORDER BY batch_seq ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) as flow_ma3,
        AVG(truck_ratio) OVER (ORDER BY batch_seq ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) as truck_ratio_ma3,

        zero_mean_pct,
        low_sample_pct

    FROM batch_series
)
SELECT
    *,
    CASE
        WHEN ABS(flow_change_pct) > 20 THEN 'high_volatility'
        WHEN ABS(flow_change_pct) > 10 THEN 'medium_volatility'
        ELSE 'stable'
    END as flow_volatility_level,

    CURRENT_TIMESTAMP as created_at
FROM trends
ORDER BY batch_seq;

COMMENT ON TABLE highway.batch_trends IS '批次时间序列趋势分析（环比、移动平均）';


-- 5. 批次质量评分
-- ==========================================
DROP TABLE IF EXISTS highway.batch_quality_score CASCADE;
CREATE TABLE highway.batch_quality_score AS
WITH scores AS (
    SELECT
        bo.batch_id,
        bo.batch_seq,

        -- 数据完整性得分（40分）
        CASE
            WHEN bo.gantry_count >= 220 THEN 40
            WHEN bo.gantry_count >= 200 THEN 35
            WHEN bo.gantry_count >= 150 THEN 30
            WHEN bo.gantry_count >= 100 THEN 20
            ELSE 10
        END as completeness_score,

        -- 数据质量得分（30分）
        CASE
            WHEN bo.zero_mean_pct < 1 AND bo.low_sample_pct < 5 THEN 30
            WHEN bo.zero_mean_pct < 3 AND bo.low_sample_pct < 10 THEN 25
            WHEN bo.zero_mean_pct < 5 AND bo.low_sample_pct < 15 THEN 20
            ELSE 10
        END as quality_score,

        -- 数据稳定性得分（30分）
        CASE
            WHEN bt.flow_volatility_level = 'stable' THEN 30
            WHEN bt.flow_volatility_level = 'medium_volatility' THEN 20
            ELSE 10
        END as stability_score,

        bo.gantry_count,
        bo.avg_mean_flow,
        bo.zero_mean_pct,
        bo.low_sample_pct,
        bt.flow_change_pct,
        bt.flow_volatility_level

    FROM highway.batch_baseline_overview bo
    LEFT JOIN highway.batch_trends bt ON bo.batch_id = bt.batch_id
)
SELECT
    *,
    completeness_score + quality_score + stability_score as total_score,
    CASE
        WHEN completeness_score + quality_score + stability_score >= 85 THEN 'excellent'
        WHEN completeness_score + quality_score + stability_score >= 70 THEN 'good'
        WHEN completeness_score + quality_score + stability_score >= 50 THEN 'fair'
        ELSE 'poor'
    END as quality_grade,

    CURRENT_TIMESTAMP as created_at
FROM scores
ORDER BY batch_seq;

COMMENT ON TABLE highway.batch_quality_score IS '批次质量综合评分（完整性40+质量30+稳定性30）';


-- ==========================================
-- 执行统计
-- ==========================================
SELECT
    'batch_dwd_overview' as table_name,
    COUNT(*) as records
FROM highway.batch_dwd_overview

UNION ALL

SELECT
    'batch_baseline_overview' as table_name,
    COUNT(*) as records
FROM highway.batch_baseline_overview

UNION ALL

SELECT
    'batch_comparison_dwd_baseline' as table_name,
    COUNT(*) as records
FROM highway.batch_comparison_dwd_baseline

UNION ALL

SELECT
    'batch_trends' as table_name,
    COUNT(*) as records
FROM highway.batch_trends

UNION ALL

SELECT
    'batch_quality_score' as table_name,
    COUNT(*) as records
FROM highway.batch_quality_score;

-- 显示质量评分总览
SELECT
    batch_id,
    gantry_count,
    ROUND(avg_mean_flow, 2) as avg_flow,
    completeness_score,
    quality_score,
    stability_score,
    total_score,
    quality_grade
FROM highway.batch_quality_score
ORDER BY batch_seq;
