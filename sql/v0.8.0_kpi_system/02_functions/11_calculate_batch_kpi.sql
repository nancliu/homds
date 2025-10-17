-- =============================================================
-- v0.8.0 批次KPI计算 - 主函数（基于Phase0基准表字段）
-- 维度：gantry / tollsquare_entry / tollsquare_exit / od
-- 说明：
--  - 门架时间类KPI使用 distance_km/avg_speed 近似行程时间（分钟）
--  - 自由流速度采用动态阈值：mean < (flow_p95*4)*0.3
--  - 通行能力 estimated_capacity = flow_p95 * 4 （5分钟->小时）
--  - 不含天气模块
-- =============================================================

CREATE OR REPLACE FUNCTION highway.calculate_batch_kpi(
    p_batch_id VARCHAR(20),
    p_dimension VARCHAR(20)
) RETURNS VOID AS $$
DECLARE
    v_base_table TEXT;
    v_entity_col TEXT;
    v_time_expr TEXT;      -- 行程时间表达式（分钟）
    v_speed_expr TEXT;     -- 速度表达式（km/h）
    v_flow_expr TEXT;      -- 流量表达式（veh/h）
    v_batch_col TEXT;      -- 批次列名
    v_speed_agg_mean TEXT; -- 速度聚合（均值）
    v_speed_agg_std  TEXT; -- 速度聚合（标准差）
    v_speed_agg_p50  TEXT; -- 速度聚合（P50中位数）-- v0.8.1新增
    v_speed_agg_p85  TEXT; -- 速度聚合（P85 85分位数）-- v0.8.1新增
BEGIN
    -- 维度适配
    IF p_dimension = 'gantry' THEN
        v_base_table := 'baseline.baseflow_pattern_gantry';
        v_entity_col := 'gantry_id';
        -- 门架不计算时间类指标（按适用性矩阵），统一置为NULL::numeric 以便聚合
        v_time_expr := 'NULL::numeric';
        v_speed_expr := 'avg_speed';
        v_flow_expr := 'mean';
        v_batch_col := 'batch_id';
    ELSIF p_dimension = 'tollsquare_on' THEN
        v_base_table := 'baseline.baseflow_pattern_tollsquare_on';
        v_entity_col := 'square_code';
        v_time_expr := 'NULL::numeric';
        v_speed_expr := 'NULL::numeric';
        v_flow_expr := 'mean';
        v_batch_col := 'batch_id';
    ELSIF p_dimension = 'tollsquare_off' THEN
        v_base_table := 'baseline.baseflow_pattern_tollsquare_off';
        v_entity_col := 'square_code';
        v_time_expr := 'NULL::numeric';
        v_speed_expr := 'NULL::numeric';
        v_flow_expr := 'mean';
        v_batch_col := 'batch_id';
    ELSIF p_dimension = 'od' THEN
        v_base_table := 'baseline.baseflow_pattern_od';
        v_entity_col := 'CONCAT(origin_id, ''->'', destination_id)';  -- 组合键输出为entity_id
        v_time_expr := 'avg_travel_time/60.0';  -- baseline为秒，KPI统一换算为分钟
        v_speed_expr := 'NULL::numeric';
        v_flow_expr := 'mean';
        v_batch_col := 'batch_id';
    ELSE
        RAISE EXCEPTION 'Unsupported dimension: %', p_dimension;
    END IF;

    -- 仅在门架维度聚合速度，其它维度直接返回NULL，避免不必要聚合
    IF p_dimension = 'gantry' THEN
        v_speed_agg_mean := 'AVG(speed_val)';
        v_speed_agg_std  := 'STDDEV_POP(speed_val)';
        v_speed_agg_p50  := 'PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY speed_val)'; -- v0.8.1新增
        v_speed_agg_p85  := 'PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY speed_val)'; -- v0.8.1新增
    ELSE
        v_speed_agg_mean := 'NULL::numeric';
        v_speed_agg_std  := 'NULL::numeric';
        v_speed_agg_p50  := 'NULL::numeric'; -- v0.8.1新增
        v_speed_agg_p85  := 'NULL::numeric'; -- v0.8.1新增
    END IF;

    -- 清理当前批次该维度旧结果
    DELETE FROM highway.batch_kpi_summary
    WHERE batch_id = p_batch_id AND dimension = p_dimension;

    -- OD 维度采用精简路径：移除 freeflow/congest 计算与速度聚合，减少排序/聚合开销
    IF p_dimension = 'od' THEN
        EXECUTE format('
        WITH src AS (
            SELECT %1$s AS entity_id, pattern_type, hour, %2$s AS time_val, %3$s AS flow_val
            FROM %4$s
            WHERE %5$I = %6$L
        ),
        agg AS (
            SELECT
                entity_id,
                pattern_type,
                -- 时间类
                AVG(time_val)               AS mtt_mean,
                STDDEV_POP(time_val)       AS mtt_std,
                PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY time_val) AS tt50,
                PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY time_val) AS tt85,
                PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY time_val) AS tt95,

                -- 流量类
                AVG(flow_val)              AS flow_mean,
                PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY flow_val) AS flow_p50,
                PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY flow_val) AS flow_p85,
                PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY flow_val) AS flow_p95,

                -- 小时总量求和
                SUM(flow_val)              AS throughput_total,

                COUNT(*)                   AS sample_count
            FROM src
            GROUP BY entity_id, pattern_type
        )
        INSERT INTO highway.batch_kpi_summary (
            batch_id, dimension, entity_id, pattern_type,
            mtt_mean, mtt_std, tt50, tt85, tt95,
            speed_mean, speed_std, speed_p50, speed_p85, free_flow_speed,
            flow_mean, flow_p85, flow_p95,
            throughput_total, estimated_capacity, capacity_utilization, congestion_hours,
            speed_volatility_index, peak_dispersion, capacity_redundancy,
            sample_count, data_completeness
        )
        SELECT
            %6$L AS batch_id,
            %7$L AS dimension,
            a.entity_id,
            a.pattern_type,

            -- 时间类（OD）
            a.mtt_mean,
            a.mtt_std,
            a.tt50,
            a.tt85,
            a.tt95,

            -- 速度类（不适用）
            NULL::numeric AS speed_mean,
            NULL::numeric AS speed_std,
            NULL::numeric AS speed_p50,
            NULL::numeric AS speed_p85,
            NULL::numeric AS free_flow_speed,

            -- 流量类
            a.flow_mean,
            a.flow_p85,
            a.flow_p95,

            -- 通行能力与派生（estimated_capacity=flow_p95，因 mean 为小时粒度）
            a.throughput_total,
            a.flow_p95 AS estimated_capacity,
            CASE WHEN a.flow_p95 > 0 THEN (a.flow_p85 / a.flow_p95) * 100 ELSE NULL END AS capacity_utilization,
            0 AS congestion_hours,

            -- 衍生指标
            NULL::numeric AS speed_volatility_index,
            CASE WHEN a.flow_p50 IS NOT NULL AND a.flow_p50 <> 0 THEN (a.flow_p95 - a.flow_p50) / a.flow_p50 ELSE NULL END AS peak_dispersion,
            CASE WHEN a.flow_p95 > 0 THEN (a.flow_p95 - a.flow_p95) / a.flow_p95 ELSE NULL END AS capacity_redundancy,

            a.sample_count,
            100.0 AS data_completeness
        FROM agg a;
        ',
            -- %1$ = entity col, %2$ = time expr, %3$ = flow expr, %4$ = base table, %5$ = batch_col, %6$ = batch_id, %7$ = dimension
            v_entity_col, v_time_expr, v_flow_expr, v_base_table, v_batch_col, p_batch_id, p_dimension
        );
    ELSE
        -- 动态SQL：分CTE计算容量、自由流速度、拥堵时长等依赖项（非OD维度）
        EXECUTE format('
        WITH src AS (
            SELECT %1$s AS entity_id, pattern_type, hour, %2$s AS time_val, %3$s AS speed_val, %4$s AS flow_val
            FROM %5$s
            WHERE %6$I = %7$L
        ),
        agg AS (
            SELECT
                entity_id,
                pattern_type,
                -- 时间类（OD或门架近似）
                AVG(time_val)               AS mtt_mean,
                STDDEV_POP(time_val)       AS mtt_std,
                PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY time_val) AS tt50,
                PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY time_val) AS tt85,
                PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY time_val) AS tt95,

                -- 速度类（门架）
                %9$s                        AS speed_mean,
                %10$s                       AS speed_std,
                %11$s                       AS speed_p50_raw,
                %12$s                       AS speed_p85_raw,

                -- 流量类
                AVG(flow_val)              AS flow_mean,
                PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY flow_val) AS flow_p50,
                PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY flow_val) AS flow_p85,
                PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY flow_val) AS flow_p95,

                COUNT(*)                   AS sample_count,
                COUNT(speed_val) * 100.0 / NULLIF(COUNT(*),0) AS data_completeness
            FROM src
            GROUP BY entity_id, pattern_type
        ),
        cap AS (
            SELECT entity_id, pattern_type, (flow_p95 * 1.0) AS estimated_capacity
            FROM agg
        ),
        freeflow AS (
            SELECT s.entity_id, s.pattern_type,
                   PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY s.speed_val)
                   FILTER (WHERE s.flow_val < (c.estimated_capacity * 0.3)) AS free_flow_speed
            FROM src s
            JOIN cap c USING (entity_id, pattern_type)
            GROUP BY s.entity_id, s.pattern_type
        ),
        congest AS (
            SELECT s.entity_id, s.pattern_type,
                   COUNT(*) FILTER (
                       WHERE s.speed_val IS NOT NULL
                         AND f.free_flow_speed IS NOT NULL
                         AND s.speed_val < 0.6 * f.free_flow_speed
                   ) AS congestion_hours
            FROM src s
            JOIN freeflow f USING (entity_id, pattern_type)
            GROUP BY s.entity_id, s.pattern_type
        )
        INSERT INTO highway.batch_kpi_summary (
            batch_id, dimension, entity_id, pattern_type,
            mtt_mean, mtt_std, tt50, tt85, tt95,
            speed_mean, speed_std, speed_p50, speed_p85, free_flow_speed,
            flow_mean, flow_p85, flow_p95,
            throughput_total, estimated_capacity, capacity_utilization, congestion_hours,
            speed_volatility_index, peak_dispersion, capacity_redundancy,
            sample_count, data_completeness
        )
        SELECT
            %7$L AS batch_id,
            %8$L AS dimension,
            a.entity_id,
            a.pattern_type,

            -- 时间类（仅OD适用）
            CASE WHEN %8$L = ''od'' THEN a.mtt_mean ELSE NULL END,
            CASE WHEN %8$L = ''od'' THEN a.mtt_std  ELSE NULL END,
            CASE WHEN %8$L = ''od'' THEN a.tt50     ELSE NULL END,
            CASE WHEN %8$L = ''od'' THEN a.tt85     ELSE NULL END,
            CASE WHEN %8$L = ''od'' THEN a.tt95     ELSE NULL END,

            -- 速度类（仅门架）
            CASE WHEN %8$L = ''gantry'' THEN a.speed_mean ELSE NULL END,
            CASE WHEN %8$L = ''gantry'' THEN a.speed_std  ELSE NULL END,
            CASE WHEN %8$L = ''gantry'' AND a.data_completeness >= 50.0 THEN a.speed_p50_raw ELSE NULL END AS speed_p50,
            CASE WHEN %8$L = ''gantry'' AND a.data_completeness >= 50.0 THEN a.speed_p85_raw ELSE NULL END AS speed_p85,
            CASE WHEN %8$L = ''gantry'' THEN f.free_flow_speed ELSE NULL END,

            -- 流量类（全部维度）
            a.flow_mean,
            a.flow_p85,
            a.flow_p95,

            -- 通行能力与派生（throughput_total 按小时总量求和）
            (SELECT SUM(flow_val) FROM src s2 WHERE s2.entity_id = a.entity_id AND s2.pattern_type = a.pattern_type) AS throughput_total,
            c.estimated_capacity,
            CASE WHEN c.estimated_capacity > 0 THEN (a.flow_p85 / c.estimated_capacity) * 100 ELSE NULL END AS capacity_utilization,
            COALESCE(g.congestion_hours, 0) AS congestion_hours,

            -- 衍生指标
            CASE WHEN %8$L = ''gantry'' AND a.speed_mean IS NOT NULL AND a.speed_mean <> 0 THEN a.speed_std / a.speed_mean ELSE NULL END AS speed_volatility_index,
            CASE WHEN a.flow_p50 IS NOT NULL AND a.flow_p50 <> 0 THEN (a.flow_p95 - a.flow_p50) / a.flow_p50 ELSE NULL END AS peak_dispersion,
            CASE WHEN c.estimated_capacity > 0 THEN (c.estimated_capacity - a.flow_p95) / c.estimated_capacity ELSE NULL END AS capacity_redundancy,

            a.sample_count,
            CASE WHEN %8$L = ''gantry'' THEN a.data_completeness ELSE 100.0 END AS data_completeness
        FROM agg a
        LEFT JOIN cap c USING (entity_id, pattern_type)
        LEFT JOIN freeflow f USING (entity_id, pattern_type)
        LEFT JOIN congest g USING (entity_id, pattern_type);
    ',
        -- %1$ = entity col, %2$ = time expr, %3$ = speed expr, %4$ = flow expr, %5$ = base table, %6$ = batch_col, %7$ = batch_id, %8$ = dimension, %9$ = speed_agg_mean, %10$ = speed_agg_std, %11$ = speed_agg_p50, %12$ = speed_agg_p85
        v_entity_col, v_time_expr, v_speed_expr, v_flow_expr, v_base_table, v_batch_col, p_batch_id, p_dimension, v_speed_agg_mean, v_speed_agg_std, v_speed_agg_p50, v_speed_agg_p85
        );
    END IF;

    RAISE NOTICE 'Batch KPI calculation completed: batch=%, dimension=%', p_batch_id, p_dimension;
END;
$$ LANGUAGE plpgsql;

-- 用户入口函数（遵循 user_ 前缀约定）
CREATE OR REPLACE FUNCTION public.user_calculate_batch_kpi(
    p_batch_id VARCHAR(20),
    p_dimension VARCHAR(20) DEFAULT 'gantry'
) RETURNS VOID AS $$
BEGIN
    PERFORM highway.calculate_batch_kpi(p_batch_id, p_dimension);
END;
$$ LANGUAGE plpgsql;


