-- ============================================================================
-- 速度数据提升方案 - Step 1: 扩展Baseline表结构
-- ============================================================================
-- 文件: 15_extend_baseline_speed_fields.sql
-- 目标: 为baseline.baseflow_pattern_gantry添加速度相关字段
-- 执行时间: 预计5分钟
-- 依赖: baseline.baseflow_pattern_gantry表存在
-- ============================================================================

\echo '========================================='
\echo 'Speed Data Upgrade - Step 1'
\echo 'Extending baseline.baseflow_pattern_gantry table structure'
\echo '========================================='

-- 检查当前表结构
\echo ''
\echo 'Current table structure (before):'
SELECT
    column_name,
    data_type,
    character_maximum_length,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'baseline'
    AND table_name = 'baseflow_pattern_gantry'
ORDER BY ordinal_position;

-- 添加速度相关字段
\echo ''
\echo 'Adding speed-related fields...'

ALTER TABLE baseline.baseflow_pattern_gantry
ADD COLUMN IF NOT EXISTS avg_speed NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS speed_stddev NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS speed_p50 NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS speed_p85 NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS free_flow_speed NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS avg_duration NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS distance_km NUMERIC(10,3);

-- 添加字段注释
COMMENT ON COLUMN baseline.baseflow_pattern_gantry.avg_speed IS
'平均速度(km/h) - 从dwd.dwd_flow_gantry_weekly聚合，覆盖全部228门架（5条路线：G0005/G4201/S4202/G0076/S0081）';

COMMENT ON COLUMN baseline.baseflow_pattern_gantry.speed_stddev IS
'速度标准差(km/h) - 反映速度波动程度';

COMMENT ON COLUMN baseline.baseflow_pattern_gantry.speed_p50 IS
'速度中位数(km/h) - 50分位速度';

COMMENT ON COLUMN baseline.baseflow_pattern_gantry.speed_p85 IS
'速度85分位(km/h) - 接近峰值速度';

COMMENT ON COLUMN baseline.baseflow_pattern_gantry.free_flow_speed IS
'自由流速度(km/h) - 低流量时段（flow<P85×0.3）的85分位速度，作为该路段理论最高速度基准';

COMMENT ON COLUMN baseline.baseflow_pattern_gantry.avg_duration IS
'平均通行时长(秒) - 车辆通过该路段的平均耗时';

COMMENT ON COLUMN baseline.baseflow_pattern_gantry.distance_km IS
'路段距离(km) - 该门架到下一门架的距离';

-- 验证新增字段
\echo ''
\echo 'Updated table structure (after):'
SELECT
    column_name,
    data_type,
    character_maximum_length,
    is_nullable,
    CASE WHEN column_name IN (
        'avg_speed', 'speed_stddev', 'speed_p50', 'speed_p85',
        'free_flow_speed', 'avg_duration', 'distance_km'
    ) THEN '✅ NEW' ELSE '' END as status
FROM information_schema.columns
WHERE table_schema = 'baseline'
    AND table_name = 'baseflow_pattern_gantry'
ORDER BY ordinal_position;

-- 统计信息
\echo ''
\echo 'Table statistics:'
SELECT
    COUNT(*) as total_records,
    COUNT(DISTINCT gantry_id) as unique_gantries,
    COUNT(DISTINCT batch_id) as unique_batches,
    COUNT(mean) as flow_records,
    COUNT(avg_speed) as speed_records_before
FROM baseline.baseflow_pattern_gantry;

\echo ''
\echo '✅ Step 1 completed successfully!'
\echo 'Added 7 speed-related fields to baseline.baseflow_pattern_gantry'
\echo ''
\echo 'Next step: Run 16_update_baseline_aggregation.sql'
\echo '========================================='
