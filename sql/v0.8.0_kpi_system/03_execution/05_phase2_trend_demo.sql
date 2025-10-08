-- =============================================================
-- Phase 2 演示：更新历史基线 + 最新批次趋势检测（LIMIT 10）
-- 维度：gantry
-- =============================================================

-- Step 1: 更新历史基线（gantry）
SELECT highway.update_historical_baseline('gantry');

-- Step 2: 取最新批次并执行一次趋势检测（返回Top 10）
WITH latest AS (
  SELECT MAX(batch_id) AS batch_id FROM highway.batch_kpi_summary
)
SELECT *
FROM latest l
CROSS JOIN LATERAL highway.detect_kpi_trend(l.batch_id, 'gantry')
LIMIT 10;


