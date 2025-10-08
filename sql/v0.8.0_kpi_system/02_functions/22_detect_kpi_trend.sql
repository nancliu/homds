-- ============================================================================
-- v0.8.0 KPI系统 - 趋势检测主函数
-- 文件: 22_detect_kpi_trend.sql
-- 说明: 对单批次执行趋势检测，落表 highway.kpi_trend_alert
-- 依赖: highway.batch_kpi_summary, highway.historical_baseline, highway.kpi_trend_alert
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.detect_kpi_trend(
    p_new_batch VARCHAR(20),
    p_dimension VARCHAR(20) DEFAULT 'gantry'
) RETURNS TABLE (
    entity_id VARCHAR(50),
    kpi_name VARCHAR(50),
    trend VARCHAR(10),
    deviation_sigma NUMERIC,
    alert_level VARCHAR(20),
    message TEXT
) AS $$
DECLARE
    -- 仅选择在 highway.historical_baseline 中存在对应 baseline_* 列的KPI
    v_kpi_list TEXT[] := ARRAY['mtt_mean','speed_mean','flow_mean'];
    v_kpi VARCHAR(50);
    v_entity VARCHAR(50);
    v_pattern VARCHAR(20);
    v_current_val NUMERIC;
    v_baseline_mean NUMERIC;
    v_baseline_std NUMERIC;
    v_z NUMERIC;
    v_level VARCHAR(20);
    v_trend VARCHAR(10);
BEGIN
    FOR v_entity, v_pattern IN
        SELECT DISTINCT bks.entity_id, bks.pattern_type
        FROM highway.batch_kpi_summary bks
        WHERE bks.batch_id = p_new_batch AND bks.dimension = p_dimension
    LOOP
        FOREACH v_kpi IN ARRAY v_kpi_list LOOP
            EXECUTE format('
                SELECT %I FROM highway.batch_kpi_summary
                WHERE batch_id = %L AND dimension = %L
                  AND entity_id = %L AND pattern_type = %L
            ', v_kpi, p_new_batch, p_dimension, v_entity, v_pattern)
            INTO v_current_val;

            EXECUTE format('
                SELECT %I_baseline_mean, %I_baseline_std
                FROM highway.historical_baseline
                WHERE dimension = %L AND entity_id = %L AND pattern_type = %L
            ', REPLACE(v_kpi, '_mean', ''), REPLACE(v_kpi, '_mean', ''),
               p_dimension, v_entity, v_pattern)
            INTO v_baseline_mean, v_baseline_std;

            v_z := (v_current_val - v_baseline_mean) / NULLIF(v_baseline_std, 0);

            IF ABS(v_z) > 2.0 THEN
                v_level := 'critical';
                v_trend := CASE WHEN v_z > 0 THEN 'up' ELSE 'down' END;
            ELSIF ABS(v_z) > 1.5 THEN
                v_level := 'warning';
                v_trend := CASE WHEN v_z > 0 THEN 'up' ELSE 'down' END;
            ELSE
                v_level := 'normal';
                v_trend := 'stable';
            END IF;

            INSERT INTO highway.kpi_trend_alert (
                batch_id, dimension, entity_id, pattern_type, kpi_name,
                current_value, baseline_mean, baseline_std,
                deviation_value, deviation_sigma,
                trend_direction, alert_level,
                alert_message
            ) VALUES (
                p_new_batch, p_dimension, v_entity, v_pattern, v_kpi,
                v_current_val, v_baseline_mean, v_baseline_std,
                v_current_val - v_baseline_mean, v_z,
                v_trend, v_level,
                -- Postgres format() 不支持 C 风格 %.2f，这里改用 concat + round()
                concat(
                    v_kpi, '=', COALESCE(v_current_val::text, 'null'),
                    ' (baseline=', COALESCE(v_baseline_mean::text, 'null'),
                    '±', COALESCE(v_baseline_std::text, 'null'),
                    ', z=', COALESCE(round(v_z::numeric, 2)::text, 'null'), ')'
                )
            );

        END LOOP;
    END LOOP;

    RETURN QUERY
    SELECT
        ta.entity_id,
        ta.kpi_name,
        ta.trend_direction,
        ta.deviation_sigma,
        ta.alert_level,
        ta.alert_message
    FROM highway.kpi_trend_alert ta
    WHERE ta.batch_id = p_new_batch AND ta.alert_level <> 'normal'
    ORDER BY ABS(ta.deviation_sigma) DESC
    LIMIT 20;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.detect_kpi_trend(VARCHAR, VARCHAR) IS
'v0.8.0: 单批次趋势检测并落表kpi_trend_alert，返回TOP异常摘要';


