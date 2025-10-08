-- ==========================================
-- 批次数据质量分析指标 v2.0
-- ==========================================
-- 功能：分析每个批次的DWD和Baseline数据质量（4类数据：门架、收费广场入口、收费广场出口、OD）
-- 作者：HOMDS Team
-- 日期：2025-10-06
-- ==========================================

\echo '=========================================='
\echo '批次质量分析 v2.0'
\echo '分析范围：门架、收费广场入口、收费广场出口、OD'
\echo '=========================================='

-- ==========================================
-- 1. 门架流量批次分析
-- ==========================================
\echo ''
\echo '【1/4】门架流量批次分析...'

DROP TABLE IF EXISTS highway.batch_analysis_gantry CASCADE;
CREATE TABLE highway.batch_analysis_gantry AS
WITH batch_ranges AS (
    SELECT DISTINCT
        batch_id,
        TO_DATE(SUBSTRING(batch_id, 1, 8), 'YYYYMMDD') as start_date,
        TO_DATE(SUBSTRING(batch_id, 10, 8), 'YYYYMMDD') as end_date
    FROM baseline.baseflow_pattern_gantry
),
dwd_stats AS (
    SELECT
        b.batch_id,
        COUNT(*) as dwd_records,
        COUNT(DISTINCT d.start_gantryid) as dwd_gantry_count,
        ROUND(AVG((k1+k2+k3+k4+h1+h2+h3+h4+h5+h6+t1+t2+t3+t4+t5+t6)::numeric), 2) as dwd_avg_flow,
        ROUND(AVG((h1+h2+h3+h4+h5+h6)::numeric / NULLIF(k1+k2+k3+k4+h1+h2+h3+h4+h5+h6+t1+t2+t3+t4+t5+t6, 0)), 4) as dwd_truck_ratio,
        ROUND(AVG(d.avg_speed), 2) as dwd_avg_speed,
        COUNT(d.avg_speed) as dwd_speed_records,
        ROUND(100.0 * COUNT(d.avg_speed) / NULLIF(COUNT(*), 0), 2) as dwd_speed_coverage_pct
    FROM batch_ranges b
    LEFT JOIN dwd.dwd_flow_gantry_weekly d ON
        d.start_time >= b.start_date
        AND d.start_time < b.end_date
    GROUP BY b.batch_id
),
baseline_stats AS (
    SELECT
        batch_id,
        COUNT(*) as baseline_records,
        COUNT(DISTINCT gantry_id) as baseline_gantry_count,
        ROUND(AVG(mean), 2) as baseline_avg_mean,
        ROUND(AVG(median), 2) as baseline_avg_median,
        ROUND(AVG(p85), 2) as baseline_avg_p85,
        ROUND(AVG(truck_ratio), 4) as baseline_truck_ratio
    FROM baseline.baseflow_pattern_gantry
    GROUP BY batch_id
)
SELECT
    ROW_NUMBER() OVER (ORDER BY d.batch_id) as batch_seq,
    d.batch_id,

    -- DWD指标
    d.dwd_records,
    d.dwd_gantry_count,
    d.dwd_avg_flow,
    d.dwd_truck_ratio,
    d.dwd_avg_speed,
    d.dwd_speed_records,
    d.dwd_speed_coverage_pct,

    -- Baseline指标
    b.baseline_records,
    b.baseline_gantry_count,
    b.baseline_avg_mean,
    b.baseline_avg_median,
    b.baseline_avg_p85,
    b.baseline_truck_ratio,

    -- 数据质量评分（门架）
    CASE
        WHEN b.baseline_gantry_count >= 220 THEN 100
        WHEN b.baseline_gantry_count >= 150 THEN 80
        WHEN b.baseline_gantry_count >= 100 THEN 60
        WHEN b.baseline_gantry_count >= 50 THEN 40
        ELSE 20
    END as quality_score,

    CURRENT_TIMESTAMP as created_at
FROM dwd_stats d
LEFT JOIN baseline_stats b ON d.batch_id = b.batch_id
ORDER BY d.batch_id;

COMMENT ON TABLE highway.batch_analysis_gantry IS '门架流量批次质量分析（DWD vs Baseline）';

-- ==========================================
-- 2. 收费广场入口批次分析
-- ==========================================
\echo '【2/4】收费广场入口批次分析...'

DROP TABLE IF EXISTS highway.batch_analysis_tollsquare_on CASCADE;
CREATE TABLE highway.batch_analysis_tollsquare_on AS
WITH batch_ranges AS (
    SELECT DISTINCT
        batch_id,
        TO_DATE(SUBSTRING(batch_id, 1, 8), 'YYYYMMDD') as start_date,
        TO_DATE(SUBSTRING(batch_id, 10, 8), 'YYYYMMDD') as end_date
    FROM baseline.baseflow_pattern_tollsquare_on
),
dwd_stats AS (
    SELECT
        b.batch_id,
        COUNT(*) as dwd_records,
        COUNT(DISTINCT d.station_code) as dwd_station_count,
        COUNT(DISTINCT d.square_code) as dwd_square_count,
        ROUND(AVG((k1+k2+k3+k4+h1+h2+h3+h4+h5+h6+t1+t2+t3+t4+t5+t6)::numeric), 2) as dwd_avg_flow,
        ROUND(AVG((h1+h2+h3+h4+h5+h6)::numeric / NULLIF(k1+k2+k3+k4+h1+h2+h3+h4+h5+h6+t1+t2+t3+t4+t5+t6, 0)), 4) as dwd_truck_ratio
    FROM batch_ranges b
    LEFT JOIN dwd.dwd_flow_onramp_weekly d ON
        d.start_time >= b.start_date
        AND d.start_time < b.end_date
    GROUP BY b.batch_id
),
baseline_stats AS (
    SELECT
        batch_id,
        COUNT(*) as baseline_records,
        COUNT(DISTINCT square_code) as baseline_square_count,
        ROUND(AVG(mean), 2) as baseline_avg_mean,
        ROUND(AVG(median), 2) as baseline_avg_median,
        ROUND(AVG(p85), 2) as baseline_avg_p85,
        ROUND(AVG(truck_ratio), 4) as baseline_truck_ratio
    FROM baseline.baseflow_pattern_tollsquare_on
    GROUP BY batch_id
)
SELECT
    ROW_NUMBER() OVER (ORDER BY d.batch_id) as batch_seq,
    d.batch_id,

    -- DWD指标
    d.dwd_records,
    d.dwd_station_count,
    d.dwd_square_count,
    d.dwd_avg_flow,
    d.dwd_truck_ratio,

    -- Baseline指标
    b.baseline_records,
    b.baseline_square_count,
    b.baseline_avg_mean,
    b.baseline_avg_median,
    b.baseline_avg_p85,
    b.baseline_truck_ratio,

    -- 数据质量评分（收费广场入口）
    CASE
        WHEN b.baseline_square_count >= 150 THEN 100
        WHEN b.baseline_square_count >= 100 THEN 80
        WHEN b.baseline_square_count >= 50 THEN 60
        WHEN b.baseline_square_count >= 30 THEN 40
        ELSE 20
    END as quality_score,

    CURRENT_TIMESTAMP as created_at
FROM dwd_stats d
LEFT JOIN baseline_stats b ON d.batch_id = b.batch_id
ORDER BY d.batch_id;

COMMENT ON TABLE highway.batch_analysis_tollsquare_on IS '收费广场入口批次质量分析（DWD vs Baseline）';

-- ==========================================
-- 3. 收费广场出口批次分析
-- ==========================================
\echo '【3/4】收费广场出口批次分析...'

DROP TABLE IF EXISTS highway.batch_analysis_tollsquare_off CASCADE;
CREATE TABLE highway.batch_analysis_tollsquare_off AS
WITH batch_ranges AS (
    SELECT DISTINCT
        batch_id,
        TO_DATE(SUBSTRING(batch_id, 1, 8), 'YYYYMMDD') as start_date,
        TO_DATE(SUBSTRING(batch_id, 10, 8), 'YYYYMMDD') as end_date
    FROM baseline.baseflow_pattern_tollsquare_off
),
dwd_stats AS (
    SELECT
        b.batch_id,
        COUNT(*) as dwd_records,
        COUNT(DISTINCT d.station_code) as dwd_station_count,
        COUNT(DISTINCT d.square_code) as dwd_square_count,
        ROUND(AVG((k1+k2+k3+k4+h1+h2+h3+h4+h5+h6+t1+t2+t3+t4+t5+t6)::numeric), 2) as dwd_avg_flow,
        ROUND(AVG((h1+h2+h3+h4+h5+h6)::numeric / NULLIF(k1+k2+k3+k4+h1+h2+h3+h4+h5+h6+t1+t2+t3+t4+t5+t6, 0)), 4) as dwd_truck_ratio
    FROM batch_ranges b
    LEFT JOIN dwd.dwd_flow_offramp_weekly d ON
        d.start_time >= b.start_date
        AND d.start_time < b.end_date
    GROUP BY b.batch_id
),
baseline_stats AS (
    SELECT
        batch_id,
        COUNT(*) as baseline_records,
        COUNT(DISTINCT square_code) as baseline_square_count,
        ROUND(AVG(mean), 2) as baseline_avg_mean,
        ROUND(AVG(median), 2) as baseline_avg_median,
        ROUND(AVG(p85), 2) as baseline_avg_p85,
        ROUND(AVG(truck_ratio), 4) as baseline_truck_ratio
    FROM baseline.baseflow_pattern_tollsquare_off
    GROUP BY batch_id
)
SELECT
    ROW_NUMBER() OVER (ORDER BY d.batch_id) as batch_seq,
    d.batch_id,

    -- DWD指标
    d.dwd_records,
    d.dwd_station_count,
    d.dwd_square_count,
    d.dwd_avg_flow,
    d.dwd_truck_ratio,

    -- Baseline指标
    b.baseline_records,
    b.baseline_square_count,
    b.baseline_avg_mean,
    b.baseline_avg_median,
    b.baseline_avg_p85,
    b.baseline_truck_ratio,

    -- 数据质量评分（收费广场出口）
    CASE
        WHEN b.baseline_square_count >= 150 THEN 100
        WHEN b.baseline_square_count >= 100 THEN 80
        WHEN b.baseline_square_count >= 50 THEN 60
        WHEN b.baseline_square_count >= 30 THEN 40
        ELSE 20
    END as quality_score,

    CURRENT_TIMESTAMP as created_at
FROM dwd_stats d
LEFT JOIN baseline_stats b ON d.batch_id = b.batch_id
ORDER BY d.batch_id;

COMMENT ON TABLE highway.batch_analysis_tollsquare_off IS '收费广场出口批次质量分析（DWD vs Baseline）';

-- ==========================================
-- 4. OD流量批次分析
-- ==========================================
\echo '【4/4】OD流量批次分析...'

DROP TABLE IF EXISTS highway.batch_analysis_od CASCADE;
CREATE TABLE highway.batch_analysis_od AS
WITH batch_ranges AS (
    SELECT DISTINCT
        batch_id,
        TO_DATE(SUBSTRING(batch_id, 1, 8), 'YYYYMMDD') as start_date,
        TO_DATE(SUBSTRING(batch_id, 10, 8), 'YYYYMMDD') as end_date
    FROM baseline.baseflow_pattern_od
),
dwd_stats AS (
    SELECT
        b.batch_id,
        COUNT(*) as dwd_records,
        0 as dwd_od_pair_count -- OD对数量计算太慢，暂时设为0
    FROM batch_ranges b
    LEFT JOIN dwd.dwd_od_weekly d ON
        d.start_time >= b.start_date
        AND d.start_time < b.end_date
    GROUP BY b.batch_id
),
baseline_stats AS (
    SELECT
        batch_id,
        COUNT(*) as baseline_records,
        COUNT(DISTINCT CONCAT(origin_id, '_', destination_id)) as baseline_od_pair_count,
        ROUND(AVG(mean), 2) as baseline_avg_mean,
        ROUND(AVG(median), 2) as baseline_avg_median,
        ROUND(AVG(p85), 2) as baseline_avg_p85,
        ROUND(AVG(avg_travel_time), 2) as baseline_avg_travel_time
    FROM baseline.baseflow_pattern_od
    GROUP BY batch_id
)
SELECT
    ROW_NUMBER() OVER (ORDER BY d.batch_id) as batch_seq,
    d.batch_id,

    -- DWD指标
    d.dwd_records,
    d.dwd_od_pair_count,

    -- Baseline指标
    b.baseline_records,
    b.baseline_od_pair_count,
    b.baseline_avg_mean,
    b.baseline_avg_median,
    b.baseline_avg_p85,
    b.baseline_avg_travel_time,

    -- 数据质量评分（OD）
    CASE
        WHEN b.baseline_od_pair_count >= 10000 THEN 100
        WHEN b.baseline_od_pair_count >= 5000 THEN 80
        WHEN b.baseline_od_pair_count >= 1000 THEN 60
        WHEN b.baseline_od_pair_count >= 500 THEN 40
        ELSE 20
    END as quality_score,

    CURRENT_TIMESTAMP as created_at
FROM dwd_stats d
LEFT JOIN baseline_stats b ON d.batch_id = b.batch_id
ORDER BY d.batch_id;

COMMENT ON TABLE highway.batch_analysis_od IS 'OD流量批次质量分析（DWD vs Baseline）';

-- ==========================================
-- 5. 综合批次质量汇总
-- ==========================================
\echo ''
\echo '【汇总】生成批次质量综合评估...'

DROP TABLE IF EXISTS highway.batch_quality_summary CASCADE;
CREATE TABLE highway.batch_quality_summary AS
SELECT
    g.batch_id,

    -- 门架指标
    g.dwd_gantry_count,
    g.baseline_gantry_count,
    g.dwd_avg_speed,
    g.dwd_speed_coverage_pct,
    g.quality_score as gantry_quality_score,

    -- 收费广场入口指标
    ton.dwd_square_count as tollsquare_on_dwd_count,
    ton.baseline_square_count as tollsquare_on_baseline_count,
    ton.quality_score as tollsquare_on_quality_score,

    -- 收费广场出口指标
    toff.dwd_square_count as tollsquare_off_dwd_count,
    toff.baseline_square_count as tollsquare_off_baseline_count,
    toff.quality_score as tollsquare_off_quality_score,

    -- OD指标
    od.dwd_od_pair_count,
    od.baseline_od_pair_count,
    od.quality_score as od_quality_score,

    -- 综合质量评分（4类数据平均）
    ROUND((g.quality_score + ton.quality_score + toff.quality_score + od.quality_score) / 4.0, 2) as overall_quality_score,

    -- 数据一致性标记
    CASE
        WHEN g.baseline_gantry_count = LAG(g.baseline_gantry_count) OVER (ORDER BY g.batch_id)
             AND ton.baseline_square_count = LAG(ton.baseline_square_count) OVER (ORDER BY g.batch_id)
             AND toff.baseline_square_count = LAG(toff.baseline_square_count) OVER (ORDER BY g.batch_id)
             AND od.baseline_od_pair_count = LAG(od.baseline_od_pair_count) OVER (ORDER BY g.batch_id)
        THEN TRUE
        ELSE FALSE
    END as is_duplicate_of_previous,

    CURRENT_TIMESTAMP as created_at
FROM highway.batch_analysis_gantry g
LEFT JOIN highway.batch_analysis_tollsquare_on ton ON g.batch_id = ton.batch_id
LEFT JOIN highway.batch_analysis_tollsquare_off toff ON g.batch_id = toff.batch_id
LEFT JOIN highway.batch_analysis_od od ON g.batch_id = od.batch_id
ORDER BY g.batch_id;

COMMENT ON TABLE highway.batch_quality_summary IS '批次质量综合汇总（4类数据：门架、收费广场入口/出口、OD）';

\echo ''
\echo '=========================================='
\echo '✓ 批次质量分析完成'
\echo '=========================================='
\echo '生成表：'
\echo '  - highway.batch_analysis_gantry          (门架流量)'
\echo '  - highway.batch_analysis_tollsquare_on   (收费广场入口)'
\echo '  - highway.batch_analysis_tollsquare_off  (收费广场出口)'
\echo '  - highway.batch_analysis_od              (OD流量)'
\echo '  - highway.batch_quality_summary          (综合汇总)'
\echo '=========================================='
