-- =============================================================================
-- Phase 3A: 批次对比与异常检测系统 - 核心函数
-- =============================================================================
-- 文件: sql/01_schema/13_create_phase3_functions.sql
-- 版本: v1.0
-- 创建日期: 2025-10-03
-- 说明: 创建批次对比和异常检测核心函数
-- =============================================================================

\echo '==================== Phase 3A: Creating Functions ===================='

-- -----------------------------------------------------------------------------
-- 函数1: calculate_batch_comparison_network()
-- 用途: 计算Network层批次对比（测试用，数据量最小）
-- 参数:
--   p_current_batch: 当前批次ID
--   p_baseline_batch: 基准批次ID
-- 返回: TEXT (执行统计)
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_batch_comparison_network(
    p_current_batch VARCHAR,
    p_baseline_batch VARCHAR
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_result TEXT;
BEGIN
    RAISE NOTICE 'Starting batch comparison: % vs %', p_current_batch, p_baseline_batch;

    -- 清理旧数据
    DELETE FROM highway.batch_comparison
    WHERE current_batch_id = p_current_batch
      AND baseline_batch_id = p_baseline_batch
      AND unit_type = 'network';

    -- 计算多批次历史统计（用于Z-score）
    WITH historical_stats AS (
        SELECT
            network_id,
            pattern_type,
            hour,
            AVG(mean_flow) as hist_mean,
            STDDEV(mean_flow) as hist_stddev,
            COUNT(*) as hist_batch_count
        FROM highway.baseline_network_hourly
        WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)
        GROUP BY network_id, pattern_type, hour
    ),
    -- 当前批次数据
    current_data AS (
        SELECT
            network_id,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p85_flow,
            p95_flow
        FROM highway.baseline_network_hourly
        WHERE baseline_batch_id = p_current_batch
    ),
    -- 基准批次数据
    baseline_data AS (
        SELECT
            network_id,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p85_flow
        FROM highway.baseline_network_hourly
        WHERE baseline_batch_id = p_baseline_batch
    ),
    -- 计算对比指标
    comparisons AS (
        SELECT
            p_current_batch as current_batch_id,
            p_baseline_batch as baseline_batch_id,
            'network' as unit_type,
            c.network_id as unit_id,
            c.pattern_type,
            c.hour,

            -- 当前批次指标
            c.mean_flow as current_mean_flow,
            c.median_flow as current_p50_flow,
            c.p85_flow as current_p85_flow,
            c.p95_flow as current_p95_flow,

            -- 基准批次指标
            b.mean_flow as baseline_mean_flow,
            b.median_flow as baseline_p50_flow,
            b.p85_flow as baseline_p85_flow,

            -- 变化量
            c.mean_flow - b.mean_flow as flow_change_abs,

            -- 变化百分比
            CASE WHEN b.mean_flow > 0
                THEN (c.mean_flow - b.mean_flow) / b.mean_flow * 100
                ELSE NULL
            END as flow_change_pct,

            -- Z-score（基于历史多批次，带截断和最小阈值）
            CASE
                -- 如果历史批次数<3或标准差太小，返回NULL（不可靠）
                WHEN h.hist_batch_count < 3 OR h.hist_stddev < 0.01 THEN NULL
                -- 计算Z-score并截断到[-10, 10]范围
                WHEN h.hist_stddev > 0 THEN
                    CASE
                        WHEN (c.mean_flow - h.hist_mean) / h.hist_stddev > 10 THEN 10
                        WHEN (c.mean_flow - h.hist_mean) / h.hist_stddev < -10 THEN -10
                        ELSE (c.mean_flow - h.hist_mean) / h.hist_stddev
                    END
                ELSE NULL
            END as z_score,

            h.hist_batch_count,
            h.hist_stddev  -- 保留用于调试

        FROM current_data c
        LEFT JOIN baseline_data b USING (network_id, pattern_type, hour)
        LEFT JOIN historical_stats h USING (network_id, pattern_type, hour)
        WHERE b.mean_flow IS NOT NULL  -- 排除基准批次缺失的记录
    )
    -- 插入对比结果
    INSERT INTO highway.batch_comparison (
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,
        change_category, is_significant
    )
    SELECT
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,

        -- 5级分类（结合Z-score和绝对变化百分比）
        CASE
            WHEN z_score IS NULL THEN
                -- 如果Z-score不可靠，仅使用变化百分比
                CASE
                    WHEN flow_change_pct > 10 THEN 'very_high'
                    WHEN flow_change_pct > 5 THEN 'high'
                    WHEN flow_change_pct < -10 THEN 'very_low'
                    WHEN flow_change_pct < -5 THEN 'low'
                    ELSE 'normal'
                END
            ELSE
                -- Z-score可靠时，综合判定
                CASE
                    WHEN z_score > 2.5 AND flow_change_pct > 5 THEN 'very_high'
                    WHEN z_score > 1.5 AND flow_change_pct > 3 THEN 'high'
                    WHEN z_score > 1.5 OR flow_change_pct > 5 THEN 'high'
                    WHEN z_score < -2.5 AND flow_change_pct < -5 THEN 'very_low'
                    WHEN z_score < -1.5 AND flow_change_pct < -3 THEN 'low'
                    WHEN z_score < -1.5 OR flow_change_pct < -5 THEN 'low'
                    ELSE 'normal'
                END
        END as change_category,

        -- 显著性判定（降低阈值，增加绝对变化要求）
        (ABS(flow_change_pct) > 15 OR (z_score IS NOT NULL AND ABS(z_score) > 2.0 AND ABS(flow_change_pct) > 3)) as is_significant

    FROM comparisons;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    v_result := format('Network layer comparison completed: %s records inserted in %s seconds',
                       v_inserted_count,
                       EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);

    RAISE NOTICE '%', v_result;
    RETURN v_result;

END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_batch_comparison_network IS 'Phase 3A: 计算Network层批次对比（测试用）';

\echo '  ✓ Function created: calculate_batch_comparison_network()'

-- -----------------------------------------------------------------------------
-- 函数2: calculate_batch_comparison_edge()
-- 用途: 计算Edge层批次对比
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_batch_comparison_edge(
    p_current_batch VARCHAR,
    p_baseline_batch VARCHAR
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_result TEXT;
BEGIN
    RAISE NOTICE 'Starting batch comparison (Edge): % vs %', p_current_batch, p_baseline_batch;

    DELETE FROM highway.batch_comparison
    WHERE current_batch_id = p_current_batch
      AND baseline_batch_id = p_baseline_batch
      AND unit_type = 'edge';

    WITH historical_stats AS (
        SELECT
            edge_id,
            pattern_type,
            hour,
            AVG(mean_flow) as hist_mean,
            STDDEV(mean_flow) as hist_stddev,
            COUNT(*) as hist_batch_count
        FROM highway.baseline_edge_hourly
        WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)
        GROUP BY edge_id, pattern_type, hour
    ),
    current_data AS (
        SELECT
            edge_id,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p85_flow,
            p95_flow
        FROM highway.baseline_edge_hourly
        WHERE baseline_batch_id = p_current_batch
    ),
    baseline_data AS (
        SELECT
            edge_id,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p85_flow
        FROM highway.baseline_edge_hourly
        WHERE baseline_batch_id = p_baseline_batch
    ),
    comparisons AS (
        SELECT
            p_current_batch as current_batch_id,
            p_baseline_batch as baseline_batch_id,
            'edge' as unit_type,
            c.edge_id as unit_id,
            c.pattern_type,
            c.hour,
            c.mean_flow as current_mean_flow,
            c.median_flow as current_p50_flow,
            c.p85_flow as current_p85_flow,
            c.p95_flow as current_p95_flow,
            b.mean_flow as baseline_mean_flow,
            b.median_flow as baseline_p50_flow,
            b.p85_flow as baseline_p85_flow,
            c.mean_flow - b.mean_flow as flow_change_abs,
            CASE WHEN b.mean_flow > 0
                THEN (c.mean_flow - b.mean_flow) / b.mean_flow * 100
                ELSE NULL
            END as flow_change_pct,
            CASE
                WHEN h.hist_batch_count < 3 OR h.hist_stddev < 0.01 THEN NULL
                WHEN h.hist_stddev > 0 THEN
                    CASE
                        WHEN (c.mean_flow - h.hist_mean) / h.hist_stddev > 10 THEN 10
                        WHEN (c.mean_flow - h.hist_mean) / h.hist_stddev < -10 THEN -10
                        ELSE (c.mean_flow - h.hist_mean) / h.hist_stddev
                    END
                ELSE NULL
            END as z_score,
            h.hist_batch_count,
            h.hist_stddev
        FROM current_data c
        LEFT JOIN baseline_data b USING (edge_id, pattern_type, hour)
        LEFT JOIN historical_stats h USING (edge_id, pattern_type, hour)
        WHERE b.mean_flow IS NOT NULL
    )
    INSERT INTO highway.batch_comparison (
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,
        change_category, is_significant
    )
    SELECT
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,
        CASE
            WHEN z_score IS NULL THEN
                CASE
                    WHEN flow_change_pct > 10 THEN 'very_high'
                    WHEN flow_change_pct > 5 THEN 'high'
                    WHEN flow_change_pct < -10 THEN 'very_low'
                    WHEN flow_change_pct < -5 THEN 'low'
                    ELSE 'normal'
                END
            ELSE
                CASE
                    WHEN z_score > 2.5 AND flow_change_pct > 5 THEN 'very_high'
                    WHEN z_score > 1.5 AND flow_change_pct > 3 THEN 'high'
                    WHEN z_score > 1.5 OR flow_change_pct > 5 THEN 'high'
                    WHEN z_score < -2.5 AND flow_change_pct < -5 THEN 'very_low'
                    WHEN z_score < -1.5 AND flow_change_pct < -3 THEN 'low'
                    WHEN z_score < -1.5 OR flow_change_pct < -5 THEN 'low'
                    ELSE 'normal'
                END
        END as change_category,
        (ABS(flow_change_pct) > 15 OR (z_score IS NOT NULL AND ABS(z_score) > 2.0 AND ABS(flow_change_pct) > 3)) as is_significant
    FROM comparisons;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    v_result := format('Edge layer comparison completed: %s records inserted in %s seconds',
                       v_inserted_count,
                       EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);

    RAISE NOTICE '%', v_result;
    RETURN v_result;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_batch_comparison_edge IS 'Phase 3A: 计算Edge层批次对比';

\echo '  ✓ Function created: calculate_batch_comparison_edge()'

-- -----------------------------------------------------------------------------
-- 函数3: calculate_batch_comparison_node()
-- 用途: 计算Node层批次对比
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_batch_comparison_node(
    p_current_batch VARCHAR,
    p_baseline_batch VARCHAR
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_result TEXT;
BEGIN
    RAISE NOTICE 'Starting batch comparison (Node): % vs %', p_current_batch, p_baseline_batch;

    DELETE FROM highway.batch_comparison
    WHERE current_batch_id = p_current_batch
      AND baseline_batch_id = p_baseline_batch
      AND unit_type = 'node';

    WITH historical_stats AS (
        SELECT
            unit_id,
            pattern_type,
            hour,
            AVG(mean_flow) as hist_mean,
            STDDEV(mean_flow) as hist_stddev,
            COUNT(*) as hist_batch_count
        FROM highway.baseline_node_hourly
        WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)
        GROUP BY unit_id, pattern_type, hour
    ),
    current_data AS (
        SELECT
            unit_id,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p85_flow,
            p95_flow
        FROM highway.baseline_node_hourly
        WHERE baseline_batch_id = p_current_batch
    ),
    baseline_data AS (
        SELECT
            unit_id,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p85_flow
        FROM highway.baseline_node_hourly
        WHERE baseline_batch_id = p_baseline_batch
    ),
    comparisons AS (
        SELECT
            p_current_batch as current_batch_id,
            p_baseline_batch as baseline_batch_id,
            'node' as unit_type,
            c.unit_id,
            c.pattern_type,
            c.hour,
            c.mean_flow as current_mean_flow,
            c.median_flow as current_p50_flow,
            c.p85_flow as current_p85_flow,
            c.p95_flow as current_p95_flow,
            b.mean_flow as baseline_mean_flow,
            b.median_flow as baseline_p50_flow,
            b.p85_flow as baseline_p85_flow,
            c.mean_flow - b.mean_flow as flow_change_abs,
            CASE WHEN b.mean_flow > 0
                THEN (c.mean_flow - b.mean_flow) / b.mean_flow * 100
                ELSE NULL
            END as flow_change_pct,
            CASE
                WHEN h.hist_batch_count < 3 OR h.hist_stddev < 0.01 THEN NULL
                WHEN h.hist_stddev > 0 THEN
                    CASE
                        WHEN (c.mean_flow - h.hist_mean) / h.hist_stddev > 10 THEN 10
                        WHEN (c.mean_flow - h.hist_mean) / h.hist_stddev < -10 THEN -10
                        ELSE (c.mean_flow - h.hist_mean) / h.hist_stddev
                    END
                ELSE NULL
            END as z_score,
            h.hist_batch_count,
            h.hist_stddev
        FROM current_data c
        LEFT JOIN baseline_data b USING (unit_id, pattern_type, hour)
        LEFT JOIN historical_stats h USING (unit_id, pattern_type, hour)
        WHERE b.mean_flow IS NOT NULL
    )
    INSERT INTO highway.batch_comparison (
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,
        change_category, is_significant
    )
    SELECT
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,
        CASE
            WHEN z_score IS NULL THEN
                CASE
                    WHEN flow_change_pct > 10 THEN 'very_high'
                    WHEN flow_change_pct > 5 THEN 'high'
                    WHEN flow_change_pct < -10 THEN 'very_low'
                    WHEN flow_change_pct < -5 THEN 'low'
                    ELSE 'normal'
                END
            ELSE
                CASE
                    WHEN z_score > 2.5 AND flow_change_pct > 5 THEN 'very_high'
                    WHEN z_score > 1.5 AND flow_change_pct > 3 THEN 'high'
                    WHEN z_score > 1.5 OR flow_change_pct > 5 THEN 'high'
                    WHEN z_score < -2.5 AND flow_change_pct < -5 THEN 'very_low'
                    WHEN z_score < -1.5 AND flow_change_pct < -3 THEN 'low'
                    WHEN z_score < -1.5 OR flow_change_pct < -5 THEN 'low'
                    ELSE 'normal'
                END
        END as change_category,
        (ABS(flow_change_pct) > 15 OR (z_score IS NOT NULL AND ABS(z_score) > 2.0 AND ABS(flow_change_pct) > 3)) as is_significant
    FROM comparisons;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    v_result := format('Node layer comparison completed: %s records inserted in %s seconds',
                       v_inserted_count,
                       EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);

    RAISE NOTICE '%', v_result;
    RETURN v_result;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_batch_comparison_node IS 'Phase 3A: 计算Node层批次对比';

\echo '  ✓ Function created: calculate_batch_comparison_node()'

-- -----------------------------------------------------------------------------
-- 函数4: calculate_batch_comparison_facility()
-- 用途: 计算Facility层批次对比
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_batch_comparison_facility(
    p_current_batch VARCHAR,
    p_baseline_batch VARCHAR
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_result TEXT;
BEGIN
    RAISE NOTICE 'Starting batch comparison (Facility): % vs %', p_current_batch, p_baseline_batch;

    DELETE FROM highway.batch_comparison
    WHERE current_batch_id = p_current_batch
      AND baseline_batch_id = p_baseline_batch
      AND unit_type = 'facility';

    WITH historical_stats AS (
        SELECT
            facility_id,
            pattern_type,
            hour,
            AVG(mean_flow) as hist_mean,
            STDDEV(mean_flow) as hist_stddev,
            COUNT(*) as hist_batch_count
        FROM highway.baseline_facility_hourly
        WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)
        GROUP BY facility_id, pattern_type, hour
    ),
    current_data AS (
        SELECT
            facility_id,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p85_flow,
            p95_flow
        FROM highway.baseline_facility_hourly
        WHERE baseline_batch_id = p_current_batch
    ),
    baseline_data AS (
        SELECT
            facility_id,
            pattern_type,
            hour,
            mean_flow,
            median_flow,
            p85_flow
        FROM highway.baseline_facility_hourly
        WHERE baseline_batch_id = p_baseline_batch
    ),
    comparisons AS (
        SELECT
            p_current_batch as current_batch_id,
            p_baseline_batch as baseline_batch_id,
            'facility' as unit_type,
            c.facility_id as unit_id,
            c.pattern_type,
            c.hour,
            c.mean_flow as current_mean_flow,
            c.median_flow as current_p50_flow,
            c.p85_flow as current_p85_flow,
            c.p95_flow as current_p95_flow,
            b.mean_flow as baseline_mean_flow,
            b.median_flow as baseline_p50_flow,
            b.p85_flow as baseline_p85_flow,
            c.mean_flow - b.mean_flow as flow_change_abs,
            CASE WHEN b.mean_flow > 0
                THEN (c.mean_flow - b.mean_flow) / b.mean_flow * 100
                ELSE NULL
            END as flow_change_pct,
            CASE
                WHEN h.hist_batch_count < 3 OR h.hist_stddev < 0.01 THEN NULL
                WHEN h.hist_stddev > 0 THEN
                    CASE
                        WHEN (c.mean_flow - h.hist_mean) / h.hist_stddev > 10 THEN 10
                        WHEN (c.mean_flow - h.hist_mean) / h.hist_stddev < -10 THEN -10
                        ELSE (c.mean_flow - h.hist_mean) / h.hist_stddev
                    END
                ELSE NULL
            END as z_score,
            h.hist_batch_count,
            h.hist_stddev
        FROM current_data c
        LEFT JOIN baseline_data b USING (facility_id, pattern_type, hour)
        LEFT JOIN historical_stats h USING (facility_id, pattern_type, hour)
        WHERE b.mean_flow IS NOT NULL
    )
    INSERT INTO highway.batch_comparison (
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,
        change_category, is_significant
    )
    SELECT
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,
        CASE
            WHEN z_score IS NULL THEN
                CASE
                    WHEN flow_change_pct > 10 THEN 'very_high'
                    WHEN flow_change_pct > 5 THEN 'high'
                    WHEN flow_change_pct < -10 THEN 'very_low'
                    WHEN flow_change_pct < -5 THEN 'low'
                    ELSE 'normal'
                END
            ELSE
                CASE
                    WHEN z_score > 2.5 AND flow_change_pct > 5 THEN 'very_high'
                    WHEN z_score > 1.5 AND flow_change_pct > 3 THEN 'high'
                    WHEN z_score > 1.5 OR flow_change_pct > 5 THEN 'high'
                    WHEN z_score < -2.5 AND flow_change_pct < -5 THEN 'very_low'
                    WHEN z_score < -1.5 AND flow_change_pct < -3 THEN 'low'
                    WHEN z_score < -1.5 OR flow_change_pct < -5 THEN 'low'
                    ELSE 'normal'
                END
        END as change_category,
        (ABS(flow_change_pct) > 15 OR (z_score IS NOT NULL AND ABS(z_score) > 2.0 AND ABS(flow_change_pct) > 3)) as is_significant
    FROM comparisons;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    v_result := format('Facility layer comparison completed: %s records inserted in %s seconds',
                       v_inserted_count,
                       EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);

    RAISE NOTICE '%', v_result;
    RETURN v_result;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_batch_comparison_facility IS 'Phase 3A: 计算Facility层批次对比';

\echo '  ✓ Function created: calculate_batch_comparison_facility()'

-- -----------------------------------------------------------------------------
-- 函数5: calculate_anomaly_summary_network()
-- 用途: 汇总Network层异常状态
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_anomaly_summary_network(
    p_batch_id VARCHAR,
    p_baseline_batch VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_used_baseline VARCHAR;
    v_result TEXT;
BEGIN
    -- 自动选择前一周作为基准（如果未指定）
    IF p_baseline_batch IS NULL THEN
        SELECT baseline_batch_id INTO v_used_baseline
        FROM highway.baseline_metadata
        WHERE baseline_batch_id < p_batch_id
        ORDER BY baseline_batch_id DESC
        LIMIT 1;

        IF v_used_baseline IS NULL THEN
            RAISE EXCEPTION 'No baseline batch found before %', p_batch_id;
        END IF;
    ELSE
        v_used_baseline := p_baseline_batch;
    END IF;

    RAISE NOTICE 'Calculating anomaly summary for % using baseline %', p_batch_id, v_used_baseline;

    -- 确保已计算批次对比
    IF NOT EXISTS (
        SELECT 1 FROM highway.batch_comparison
        WHERE current_batch_id = p_batch_id
          AND baseline_batch_id = v_used_baseline
          AND unit_type = 'network'
        LIMIT 1
    ) THEN
        RAISE EXCEPTION 'Batch comparison not found. Run calculate_batch_comparison_network() first.';
    END IF;

    -- 清理旧汇总
    DELETE FROM highway.anomaly_summary
    WHERE batch_id = p_batch_id
      AND unit_type = 'network';

    -- 生成汇总
    INSERT INTO highway.anomaly_summary (
        batch_id, unit_type, unit_id, pattern_type,
        total_hours, normal_hours, low_anomaly_hours, high_anomaly_hours, severe_anomaly_hours,
        max_positive_deviation_pct, max_negative_deviation_pct,
        max_z_score, min_z_score,
        anomaly_level
    )
    SELECT
        p_batch_id,
        'network' as unit_type,
        unit_id,
        pattern_type,

        COUNT(*) as total_hours,
        COUNT(*) FILTER (WHERE change_category = 'normal') as normal_hours,
        COUNT(*) FILTER (WHERE change_category IN ('low', 'very_low')) as low_anomaly_hours,
        COUNT(*) FILTER (WHERE change_category IN ('high', 'very_high')) as high_anomaly_hours,
        COUNT(*) FILTER (WHERE ABS(z_score) > 2.5) as severe_anomaly_hours,

        MAX(flow_change_pct) FILTER (WHERE flow_change_pct > 0) as max_positive_deviation_pct,
        MIN(flow_change_pct) FILTER (WHERE flow_change_pct < 0) as max_negative_deviation_pct,
        MAX(z_score) as max_z_score,
        MIN(z_score) as min_z_score,

        -- 异常等级判定
        CASE
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.5 THEN 3
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.25 THEN 2
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.1 THEN 1
            ELSE 0
        END as anomaly_level

    FROM highway.batch_comparison
    WHERE current_batch_id = p_batch_id
      AND baseline_batch_id = v_used_baseline
      AND unit_type = 'network'
    GROUP BY unit_id, pattern_type;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    v_result := format('Anomaly summary completed: %s units analyzed, baseline=%s, time=%ss',
                       v_inserted_count,
                       v_used_baseline,
                       EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);

    RAISE NOTICE '%', v_result;
    RETURN v_result;

END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_anomaly_summary_network IS 'Phase 3A: 汇总Network层异常状态';

\echo '  ✓ Function created: calculate_anomaly_summary_network()'

-- -----------------------------------------------------------------------------
-- 函数6: calculate_anomaly_summary_edge()
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_anomaly_summary_edge(
    p_batch_id VARCHAR,
    p_baseline_batch VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_used_baseline VARCHAR;
    v_result TEXT;
BEGIN
    IF p_baseline_batch IS NULL THEN
        SELECT baseline_batch_id INTO v_used_baseline
        FROM highway.baseline_metadata
        WHERE baseline_batch_id < p_batch_id
        ORDER BY baseline_batch_id DESC LIMIT 1;
        IF v_used_baseline IS NULL THEN
            RAISE EXCEPTION 'No baseline batch found before %', p_batch_id;
        END IF;
    ELSE
        v_used_baseline := p_baseline_batch;
    END IF;

    RAISE NOTICE 'Calculating anomaly summary (Edge) for % using baseline %', p_batch_id, v_used_baseline;

    IF NOT EXISTS (
        SELECT 1 FROM highway.batch_comparison
        WHERE current_batch_id = p_batch_id
          AND baseline_batch_id = v_used_baseline
          AND unit_type = 'edge' LIMIT 1
    ) THEN
        RAISE EXCEPTION 'Batch comparison not found. Run calculate_batch_comparison_edge() first.';
    END IF;

    DELETE FROM highway.anomaly_summary
    WHERE batch_id = p_batch_id AND unit_type = 'edge';

    INSERT INTO highway.anomaly_summary (
        batch_id, unit_type, unit_id, pattern_type,
        total_hours, normal_hours, low_anomaly_hours, high_anomaly_hours, severe_anomaly_hours,
        max_positive_deviation_pct, max_negative_deviation_pct,
        max_z_score, min_z_score, anomaly_level
    )
    SELECT
        p_batch_id, 'edge', unit_id, pattern_type,
        COUNT(*),
        COUNT(*) FILTER (WHERE change_category = 'normal'),
        COUNT(*) FILTER (WHERE change_category IN ('low', 'very_low')),
        COUNT(*) FILTER (WHERE change_category IN ('high', 'very_high')),
        COUNT(*) FILTER (WHERE ABS(z_score) > 2.5),
        MAX(flow_change_pct) FILTER (WHERE flow_change_pct > 0),
        MIN(flow_change_pct) FILTER (WHERE flow_change_pct < 0),
        MAX(z_score), MIN(z_score),
        CASE
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.5 THEN 3
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.25 THEN 2
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.1 THEN 1
            ELSE 0
        END
    FROM highway.batch_comparison
    WHERE current_batch_id = p_batch_id
      AND baseline_batch_id = v_used_baseline
      AND unit_type = 'edge'
    GROUP BY unit_id, pattern_type;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    v_result := format('Anomaly summary (Edge) completed: %s units analyzed, baseline=%s, time=%ss',
                       v_inserted_count, v_used_baseline,
                       EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);
    RAISE NOTICE '%', v_result;
    RETURN v_result;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_anomaly_summary_edge IS 'Phase 3A: 汇总Edge层异常状态';

\echo '  ✓ Function created: calculate_anomaly_summary_edge()'

-- -----------------------------------------------------------------------------
-- 函数7: calculate_anomaly_summary_node()
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_anomaly_summary_node(
    p_batch_id VARCHAR,
    p_baseline_batch VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_used_baseline VARCHAR;
    v_result TEXT;
BEGIN
    IF p_baseline_batch IS NULL THEN
        SELECT baseline_batch_id INTO v_used_baseline
        FROM highway.baseline_metadata
        WHERE baseline_batch_id < p_batch_id
        ORDER BY baseline_batch_id DESC LIMIT 1;
        IF v_used_baseline IS NULL THEN
            RAISE EXCEPTION 'No baseline batch found before %', p_batch_id;
        END IF;
    ELSE
        v_used_baseline := p_baseline_batch;
    END IF;

    RAISE NOTICE 'Calculating anomaly summary (Node) for % using baseline %', p_batch_id, v_used_baseline;

    IF NOT EXISTS (
        SELECT 1 FROM highway.batch_comparison
        WHERE current_batch_id = p_batch_id
          AND baseline_batch_id = v_used_baseline
          AND unit_type = 'node' LIMIT 1
    ) THEN
        RAISE EXCEPTION 'Batch comparison not found. Run calculate_batch_comparison_node() first.';
    END IF;

    DELETE FROM highway.anomaly_summary
    WHERE batch_id = p_batch_id AND unit_type = 'node';

    INSERT INTO highway.anomaly_summary (
        batch_id, unit_type, unit_id, pattern_type,
        total_hours, normal_hours, low_anomaly_hours, high_anomaly_hours, severe_anomaly_hours,
        max_positive_deviation_pct, max_negative_deviation_pct,
        max_z_score, min_z_score, anomaly_level
    )
    SELECT
        p_batch_id, 'node', unit_id, pattern_type,
        COUNT(*),
        COUNT(*) FILTER (WHERE change_category = 'normal'),
        COUNT(*) FILTER (WHERE change_category IN ('low', 'very_low')),
        COUNT(*) FILTER (WHERE change_category IN ('high', 'very_high')),
        COUNT(*) FILTER (WHERE ABS(z_score) > 2.5),
        MAX(flow_change_pct) FILTER (WHERE flow_change_pct > 0),
        MIN(flow_change_pct) FILTER (WHERE flow_change_pct < 0),
        MAX(z_score), MIN(z_score),
        CASE
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.5 THEN 3
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.25 THEN 2
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.1 THEN 1
            ELSE 0
        END
    FROM highway.batch_comparison
    WHERE current_batch_id = p_batch_id
      AND baseline_batch_id = v_used_baseline
      AND unit_type = 'node'
    GROUP BY unit_id, pattern_type;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    v_result := format('Anomaly summary (Node) completed: %s units analyzed, baseline=%s, time=%ss',
                       v_inserted_count, v_used_baseline,
                       EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);
    RAISE NOTICE '%', v_result;
    RETURN v_result;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_anomaly_summary_node IS 'Phase 3A: 汇总Node层异常状态';

\echo '  ✓ Function created: calculate_anomaly_summary_node()'

-- -----------------------------------------------------------------------------
-- 函数8: calculate_anomaly_summary_facility()
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION highway.calculate_anomaly_summary_facility(
    p_batch_id VARCHAR,
    p_baseline_batch VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_used_baseline VARCHAR;
    v_result TEXT;
BEGIN
    IF p_baseline_batch IS NULL THEN
        SELECT baseline_batch_id INTO v_used_baseline
        FROM highway.baseline_metadata
        WHERE baseline_batch_id < p_batch_id
        ORDER BY baseline_batch_id DESC LIMIT 1;
        IF v_used_baseline IS NULL THEN
            RAISE EXCEPTION 'No baseline batch found before %', p_batch_id;
        END IF;
    ELSE
        v_used_baseline := p_baseline_batch;
    END IF;

    RAISE NOTICE 'Calculating anomaly summary (Facility) for % using baseline %', p_batch_id, v_used_baseline;

    IF NOT EXISTS (
        SELECT 1 FROM highway.batch_comparison
        WHERE current_batch_id = p_batch_id
          AND baseline_batch_id = v_used_baseline
          AND unit_type = 'facility' LIMIT 1
    ) THEN
        RAISE EXCEPTION 'Batch comparison not found. Run calculate_batch_comparison_facility() first.';
    END IF;

    DELETE FROM highway.anomaly_summary
    WHERE batch_id = p_batch_id AND unit_type = 'facility';

    INSERT INTO highway.anomaly_summary (
        batch_id, unit_type, unit_id, pattern_type,
        total_hours, normal_hours, low_anomaly_hours, high_anomaly_hours, severe_anomaly_hours,
        max_positive_deviation_pct, max_negative_deviation_pct,
        max_z_score, min_z_score, anomaly_level
    )
    SELECT
        p_batch_id, 'facility', unit_id, pattern_type,
        COUNT(*),
        COUNT(*) FILTER (WHERE change_category = 'normal'),
        COUNT(*) FILTER (WHERE change_category IN ('low', 'very_low')),
        COUNT(*) FILTER (WHERE change_category IN ('high', 'very_high')),
        COUNT(*) FILTER (WHERE ABS(z_score) > 2.5),
        MAX(flow_change_pct) FILTER (WHERE flow_change_pct > 0),
        MIN(flow_change_pct) FILTER (WHERE flow_change_pct < 0),
        MAX(z_score), MIN(z_score),
        CASE
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.5 THEN 3
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.25 THEN 2
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.1 THEN 1
            ELSE 0
        END
    FROM highway.batch_comparison
    WHERE current_batch_id = p_batch_id
      AND baseline_batch_id = v_used_baseline
      AND unit_type = 'facility'
    GROUP BY unit_id, pattern_type;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    v_result := format('Anomaly summary (Facility) completed: %s units analyzed, baseline=%s, time=%ss',
                       v_inserted_count, v_used_baseline,
                       EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);
    RAISE NOTICE '%', v_result;
    RETURN v_result;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.calculate_anomaly_summary_facility IS 'Phase 3A: 汇总Facility层异常状态';

\echo '  ✓ Function created: calculate_anomaly_summary_facility()'

-- -----------------------------------------------------------------------------
-- 测试函数
-- -----------------------------------------------------------------------------

\echo ''
\echo '==================== Testing Functions ===================='
\echo ''
\echo 'Running test: Compare 2 adjacent batches at Network layer...'
\echo ''

-- 获取两个相邻批次
DO $$
DECLARE
    v_batch1 VARCHAR;
    v_batch2 VARCHAR;
    v_result TEXT;
BEGIN
    -- 选择两个相邻批次（最新的两个）
    SELECT baseline_batch_id INTO v_batch2
    FROM highway.baseline_metadata
    ORDER BY baseline_batch_id DESC
    LIMIT 1;

    SELECT baseline_batch_id INTO v_batch1
    FROM highway.baseline_metadata
    WHERE baseline_batch_id < v_batch2
    ORDER BY baseline_batch_id DESC
    LIMIT 1;

    RAISE NOTICE 'Selected batches: % (baseline) vs % (current)', v_batch1, v_batch2;

    -- 执行对比
    SELECT highway.calculate_batch_comparison_network(v_batch2, v_batch1) INTO v_result;
    RAISE NOTICE '%', v_result;

    -- 生成异常汇总
    SELECT highway.calculate_anomaly_summary_network(v_batch2, v_batch1) INTO v_result;
    RAISE NOTICE '%', v_result;

END $$;

-- 查看结果
\echo ''
\echo 'Verification: batch_comparison sample'
SELECT
    current_batch_id,
    baseline_batch_id,
    unit_id,
    pattern_type,
    hour,
    ROUND(current_mean_flow::NUMERIC, 2) as current_flow,
    ROUND(baseline_mean_flow::NUMERIC, 2) as baseline_flow,
    ROUND(flow_change_pct::NUMERIC, 2) as change_pct,
    ROUND(z_score::NUMERIC, 2) as z_score,
    change_category,
    is_significant
FROM highway.batch_comparison
WHERE unit_type = 'network'
ORDER BY ABS(flow_change_pct) DESC NULLS LAST
LIMIT 10;

\echo ''
\echo 'Verification: anomaly_summary'
SELECT
    batch_id,
    unit_id,
    pattern_type,
    total_hours,
    normal_hours,
    high_anomaly_hours,
    low_anomaly_hours,
    ROUND(max_positive_deviation_pct::NUMERIC, 2) as max_positive_pct,
    ROUND(max_negative_deviation_pct::NUMERIC, 2) as max_negative_pct,
    anomaly_level
FROM highway.anomaly_summary
WHERE unit_type = 'network'
ORDER BY anomaly_level DESC, batch_id DESC;

\echo ''
\echo '==================== Phase 3A Functions Created Successfully ===================='
\echo ''
\echo 'Next steps:'
\echo '  1. Test functions work correctly'
\echo '  2. Expand to all 4 layers (create full version functions)'
\echo '  3. Run batch calculations for all 13 adjacent batch pairs'
\echo ''
