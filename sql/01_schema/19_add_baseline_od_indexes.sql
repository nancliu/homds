-- =============================================================
-- v0.8.0 Baseline OD 索引补充（性能优化 - KPI/OD 计算）
-- 目标表：baseline.baseflow_pattern_od
-- 说明：为批次/模式/实体与批次/模式/小时过滤加速
-- 注意：如需在线无锁创建，可手动改为 CONCURRENTLY（需在非事务块执行）
-- =============================================================

-- 组合键：批次 + 模式 + OD实体
CREATE INDEX IF NOT EXISTS idx_od_batch_pat_entity
  ON baseline.baseflow_pattern_od (batch_id, pattern_type, origin_id, destination_id);

-- 组合键：批次 + 模式 + 小时
CREATE INDEX IF NOT EXISTS idx_od_batch_pat_hour
  ON baseline.baseflow_pattern_od (batch_id, pattern_type, hour);


