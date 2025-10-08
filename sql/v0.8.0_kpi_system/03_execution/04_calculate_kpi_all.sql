-- =============================================================
-- v0.8.0 一键执行脚本：计算4维度KPI并触发周模式与货车影响
-- 说明：
--  - 遍历 highway.baseline_gantry_hourly 中的全部批次（或手动设置 v_target_batch）
--  - 依次计算 4 维度（gantry/tollsquare_entry/tollsquare_exit/od）
--  - 触发 weekly_pattern_kpi 与 truck_impact 分析
--  - 如需仅跑单个批次，设置 v_target_batch，例如 '20250609_20250615'
-- =============================================================

DO $$
DECLARE
    rec RECORD;
    v_dims TEXT[] := ARRAY['gantry','tollsquare_on','tollsquare_off','od'];
    v_dim TEXT;
    v_target_batch VARCHAR(50) := NULL;  -- 可选：指定单批次；NULL 表示全部批次
BEGIN
    FOR rec IN (
        SELECT DISTINCT batch_id
        FROM baseline.baseflow_pattern_gantry
        WHERE v_target_batch IS NULL OR batch_id = v_target_batch
        ORDER BY batch_id
    ) LOOP
        RAISE NOTICE 'Processing batch: %', rec.batch_id;

        FOREACH v_dim IN ARRAY v_dims LOOP
            RAISE NOTICE '  - Dimension: %', v_dim;

            -- 计算批次KPI
            PERFORM highway.calculate_batch_kpi(rec.batch_id, v_dim);

            -- 计算周模式KPI
            PERFORM highway.calculate_weekly_pattern_kpi(rec.batch_id, CAST(v_dim AS VARCHAR(20)));

            -- 计算货车影响
            PERFORM highway.calculate_truck_impact(rec.batch_id, CAST(v_dim AS VARCHAR(20)));
        END LOOP;
    END LOOP;

    RAISE NOTICE 'All batches processed.';
END $$;


