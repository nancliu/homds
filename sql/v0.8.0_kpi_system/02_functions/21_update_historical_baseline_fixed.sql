-- ============================================================================
-- v0.8.0 KPI系统 - 历史基线更新函数（修正版）
-- 文件: 21_update_historical_baseline_fixed.sql
-- 说明: 基于最近3个月窗口，更新 highway.historical_baseline
-- 依赖: highway.batch_kpi_summary, highway.historical_baseline
-- 修正: 修复了维度名称映射和时间窗口逻辑问题
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.update_historical_baseline(
    p_dimension VARCHAR(20) DEFAULT 'gantry',
    p_lookback_months INT DEFAULT 3
) RETURNS VOID AS $$
DECLARE
    v_cutoff_date DATE;
    v_batch_list TEXT[];
    v_dimension VARCHAR(20);
BEGIN
    -- 计算时间窗口（3个月）
    v_cutoff_date := CURRENT_DATE - INTERVAL '1 month' * p_lookback_months;
    
    -- 处理维度名称映射（tollsquare -> tollsquare_on/tollsquare_off）
    v_dimension := p_dimension;
    IF p_dimension = 'tollsquare' THEN
        -- 对于tollsquare维度，需要分别处理on和off
        RAISE NOTICE 'Processing tollsquare dimension: will update both tollsquare_on and tollsquare_off';
        PERFORM highway.update_historical_baseline('tollsquare_on', p_lookback_months);
        PERFORM highway.update_historical_baseline('tollsquare_off', p_lookback_months);
        RETURN;
    END IF;

    -- 基于批次ID筛选近3个月的有效批次列表（使用批次ID的时间顺序）
    -- 批次ID格式：YYYYMMDD_YYYYMMDD，取前8位作为开始日期进行比较
    SELECT ARRAY_AGG(DISTINCT batch_id ORDER BY batch_id)
    INTO v_batch_list
    FROM highway.batch_kpi_summary
    WHERE dimension = v_dimension
      AND LEFT(batch_id, 8) >= TO_CHAR(v_cutoff_date, 'YYYYMMDD');

    -- 重建指定维度的历史基线（先删同维度再插入）
    DELETE FROM highway.historical_baseline hb
    WHERE hb.dimension = v_dimension;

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
        v_dimension AS dimension,
        entity_id,
        pattern_type,
        AVG(mtt_mean) AS mtt_baseline_mean,
        STDDEV(mtt_mean) AS mtt_baseline_std,
        AVG(speed_mean) AS speed_baseline_mean,
        STDDEV(speed_mean) AS speed_baseline_std,
        AVG(flow_mean) AS flow_baseline_mean,
        STDDEV(flow_mean) AS flow_baseline_std,
        AVG(mtt_mean) + 2 * STDDEV(mtt_mean),
        AVG(mtt_mean) - 2 * STDDEV(mtt_mean),
        AVG(speed_mean) + 2 * STDDEV(speed_mean),
        AVG(speed_mean) - 2 * STDDEV(speed_mean),
        AVG(flow_mean) + 2 * STDDEV(flow_mean),
        AVG(flow_mean) - 2 * STDDEV(flow_mean),
        v_batch_list,
        COALESCE(ARRAY_LENGTH(v_batch_list, 1), 0),
        MIN(created_at::DATE),
        MAX(created_at::DATE)
    FROM highway.batch_kpi_summary
    WHERE dimension = v_dimension
      AND (v_batch_list IS NULL OR batch_id = ANY(v_batch_list))
    GROUP BY entity_id, pattern_type;

    RAISE NOTICE 'Historical baseline updated: dimension=%, batches=%',
        v_dimension, COALESCE(ARRAY_LENGTH(v_batch_list, 1), 0);
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.update_historical_baseline(VARCHAR, INT) IS
'v0.8.0: 基于近3个月窗口更新历史基线（按维度），支持维度名称映射和时间窗口筛选';

-- ============================================================================
-- 使用说明
-- ============================================================================
-- 1. 更新门架维度：SELECT highway.update_historical_baseline('gantry', 3);
-- 2. 更新OD维度：SELECT highway.update_historical_baseline('od', 3);
-- 3. 更新收费广场维度：SELECT highway.update_historical_baseline('tollsquare', 3);
-- 4. 更新所有维度：
--    SELECT highway.update_historical_baseline('gantry', 3);
--    SELECT highway.update_historical_baseline('od', 3);
--    SELECT highway.update_historical_baseline('tollsquare', 3);
-- ============================================================================

