-- ============================================================================
-- v0.8.0 KPI系统 - 更新历史基线（骨架）
-- ============================================================================
-- 文件: 04_update_historical_baseline.sql
-- 功能: 创建 highway.update_historical_baseline()（滚动3个月，占位实现）
-- 依赖: highway.historical_baseline, highway.batch_kpi_summary
-- ============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_proc
        WHERE proname = 'update_historical_baseline' AND pg_function_is_visible(oid)
    ) THEN
        DROP FUNCTION highway.update_historical_baseline(VARCHAR, INT);
    END IF;
END $$;

CREATE OR REPLACE FUNCTION highway.update_historical_baseline(
    p_dimension VARCHAR(20) DEFAULT 'gantry',
    p_lookback_months INT DEFAULT 3
) RETURNS VOID AS $$
BEGIN
    -- 简化占位：直接以最近p_lookback_months内产生的记录聚合
    TRUNCATE highway.historical_baseline;

    INSERT INTO highway.historical_baseline (
        dimension, entity_id, pattern_type,
        mtt_baseline_mean, mtt_baseline_std,
        speed_baseline_mean, speed_baseline_std,
        flow_baseline_mean, flow_baseline_std,
        mtt_upper_threshold, mtt_lower_threshold,
        speed_upper_threshold, speed_lower_threshold,
        flow_upper_threshold, flow_lower_threshold,
        baseline_batch_ids, baseline_batch_count,
        baseline_start_date, baseline_end_date
    )
    SELECT
        bks.dimension,
        bks.entity_id,
        bks.pattern_type,
        AVG(bks.mtt_mean), STDDEV(bks.mtt_mean),
        AVG(bks.speed_mean), STDDEV(bks.speed_mean),
        AVG(bks.flow_mean), STDDEV(bks.flow_mean),
        AVG(bks.mtt_mean) + 2 * STDDEV(bks.mtt_mean),
        AVG(bks.mtt_mean) - 2 * STDDEV(bks.mtt_mean),
        AVG(bks.speed_mean) + 2 * STDDEV(bks.speed_mean),
        AVG(bks.speed_mean) - 2 * STDDEV(bks.speed_mean),
        AVG(bks.flow_mean) + 2 * STDDEV(bks.flow_mean),
        AVG(bks.flow_mean) - 2 * STDDEV(bks.flow_mean),
        ARRAY_AGG(DISTINCT bks.batch_id ORDER BY bks.batch_id),
        COUNT(DISTINCT bks.batch_id),
        MIN(bks.created_at::DATE),
        MAX(bks.created_at::DATE)
    FROM highway.batch_kpi_summary bks
    WHERE bks.dimension = p_dimension
      AND bks.created_at >= (CURRENT_DATE - (p_lookback_months || ' months')::INTERVAL)
    GROUP BY bks.dimension, bks.entity_id, bks.pattern_type;

    RAISE NOTICE 'update_historical_baseline completed: dimension=%', p_dimension;
END;
$$ LANGUAGE plpgsql;


