-- ============================================================================
-- v0.8.0 KPI系统 - 趋势检测（Z-score简化版）
-- ============================================================================
-- 文件: 05_detect_kpi_trend.sql
-- 功能: 创建 highway.detect_kpi_trend()（基于Z-score的趋势检测，简化版本）
-- 依赖: highway.kpi_trend_alert, highway.historical_baseline, highway.batch_kpi_summary
-- ============================================================================

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_proc
        WHERE proname = 'detect_kpi_trend' AND pg_function_is_visible(oid)
    ) THEN
        DROP FUNCTION highway.detect_kpi_trend(VARCHAR, VARCHAR);
    END IF;
END $$;

CREATE OR REPLACE FUNCTION highway.detect_kpi_trend(
    p_new_batch VARCHAR(20),
    p_dimension VARCHAR(20) DEFAULT 'gantry'
) RETURNS VOID AS $$
DECLARE
    v_kpi_list TEXT[] := ARRAY['mtt_mean','speed_mean','flow_mean','vc_ratio'];
    v_kpi TEXT;
    v_rec RECORD;
    v_current NUMERIC;
    v_mean NUMERIC;
    v_std NUMERIC;
    v_z NUMERIC;
    v_level VARCHAR(20);
    v_trend VARCHAR(10);
BEGIN
    -- 清理该批次旧预警
    DELETE FROM highway.kpi_trend_alert
    WHERE batch_id = p_new_batch AND dimension = p_dimension;

    FOR v_rec IN (
        SELECT entity_id, pattern_type FROM highway.batch_kpi_summary
        WHERE batch_id = p_new_batch AND dimension = p_dimension
    ) LOOP
        FOREACH v_kpi IN ARRAY v_kpi_list LOOP
            -- 当前值
            EXECUTE format('SELECT %I FROM highway.batch_kpi_summary WHERE batch_id=%L AND dimension=%L AND entity_id=%L AND pattern_type=%L',
                           v_kpi, p_new_batch, p_dimension, v_rec.entity_id, v_rec.pattern_type)
            INTO v_current;

            -- 基线（字段映射：*_baseline_mean/std）
            EXECUTE format('SELECT %I_baseline_mean, %I_baseline_std FROM highway.historical_baseline WHERE dimension=%L AND entity_id=%L AND pattern_type=%L',
                           CASE WHEN v_kpi='speed_mean' THEN 'speed'
                                WHEN v_kpi='flow_mean' THEN 'flow'
                                WHEN v_kpi='mtt_mean' THEN 'mtt'
                                ELSE 'speed' END,
                           CASE WHEN v_kpi='speed_mean' THEN 'speed'
                                WHEN v_kpi='flow_mean' THEN 'flow'
                                WHEN v_kpi='mtt_mean' THEN 'mtt'
                                ELSE 'speed' END,
                           p_dimension, v_rec.entity_id, v_rec.pattern_type)
            INTO v_mean, v_std;

            v_z := (v_current - v_mean) / NULLIF(v_std, 0);

            IF v_z IS NULL OR abs(v_z) <= 1.5 THEN
                v_level := 'normal';
                v_trend := 'stable';
            ELSIF abs(v_z) <= 2.0 THEN
                v_level := 'warning';
                v_trend := CASE WHEN v_z > 0 THEN 'up' ELSE 'down' END;
            ELSE
                v_level := 'critical';
                v_trend := CASE WHEN v_z > 0 THEN 'up' ELSE 'down' END;
            END IF;

            INSERT INTO highway.kpi_trend_alert (
                batch_id, dimension, entity_id, pattern_type, kpi_name,
                current_value, baseline_mean, baseline_std,
                deviation_value, deviation_sigma,
                trend_direction, alert_level,
                t_statistic, p_value, is_significant,
                alert_message
            ) VALUES (
                p_new_batch, p_dimension, v_rec.entity_id, v_rec.pattern_type, v_kpi,
                v_current, v_mean, v_std,
                v_current - v_mean, v_z,
                v_trend, v_level,
                NULL, NULL, NULL,
                format('%s=%s baseline=%s±%s z=%.2f', v_kpi, v_current, v_mean, v_std, v_z)
            );
        END LOOP;
    END LOOP;

    RAISE NOTICE 'detect_kpi_trend completed: batch=%, dimension=%', p_new_batch, p_dimension;
END;
$$ LANGUAGE plpgsql;


