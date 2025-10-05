-- =====================================================================
-- Highway Schema: 修改基准表主键以支持多批次数据 (简化版)
-- =====================================================================
-- 用途：将所有基准表的主键修改为包含 baseline_batch_id
-- 版本：v0.6.0
-- 创建日期：2025-10-03
-- ⚠️ 此脚本会删除并重建所有基准表数据
-- =====================================================================

-- 1. baseline_gantry_hourly
ALTER TABLE highway.baseline_gantry_hourly DROP CONSTRAINT IF EXISTS baseline_gantry_hourly_pkey CASCADE;
TRUNCATE TABLE highway.baseline_gantry_hourly CASCADE;
ALTER TABLE highway.baseline_gantry_hourly
ADD CONSTRAINT baseline_gantry_hourly_pkey
PRIMARY KEY (gantry_id, pattern_type, hour, baseline_batch_id);

-- 2. baseline_edge_hourly
ALTER TABLE highway.baseline_edge_hourly DROP CONSTRAINT IF EXISTS baseline_edge_hourly_pkey CASCADE;
TRUNCATE TABLE highway.baseline_edge_hourly CASCADE;
ALTER TABLE highway.baseline_edge_hourly
ADD CONSTRAINT baseline_edge_hourly_pkey
PRIMARY KEY (edge_id, pattern_type, hour, baseline_batch_id);

-- 3. baseline_node_hourly
ALTER TABLE highway.baseline_node_hourly DROP CONSTRAINT IF EXISTS baseline_node_hourly_pkey CASCADE;
TRUNCATE TABLE highway.baseline_node_hourly CASCADE;
ALTER TABLE highway.baseline_node_hourly
ADD CONSTRAINT baseline_node_hourly_pkey
PRIMARY KEY (unit_id, pattern_type, hour, baseline_batch_id);

-- 4. baseline_facility_hourly
ALTER TABLE highway.baseline_facility_hourly DROP CONSTRAINT IF EXISTS baseline_facility_hourly_pkey CASCADE;
TRUNCATE TABLE highway.baseline_facility_hourly CASCADE;
ALTER TABLE highway.baseline_facility_hourly
ADD CONSTRAINT baseline_facility_hourly_pkey
PRIMARY KEY (facility_id, pattern_type, hour, baseline_batch_id);

-- 5. baseline_network_hourly
ALTER TABLE highway.baseline_network_hourly DROP CONSTRAINT IF EXISTS baseline_network_hourly_pkey CASCADE;
TRUNCATE TABLE highway.baseline_network_hourly CASCADE;
ALTER TABLE highway.baseline_network_hourly
ADD CONSTRAINT baseline_network_hourly_pkey
PRIMARY KEY (network_id, pattern_type, hour, baseline_batch_id);

-- 6. baseline_tollsquare_entry_hourly
ALTER TABLE highway.baseline_tollsquare_entry_hourly DROP CONSTRAINT IF EXISTS baseline_tollsquare_entry_hourly_pkey CASCADE;
TRUNCATE TABLE highway.baseline_tollsquare_entry_hourly CASCADE;
ALTER TABLE highway.baseline_tollsquare_entry_hourly
ADD CONSTRAINT baseline_tollsquare_entry_hourly_pkey
PRIMARY KEY (square_code, pattern_type, hour, baseline_batch_id);

-- 7. baseline_tollsquare_exit_hourly
ALTER TABLE highway.baseline_tollsquare_exit_hourly DROP CONSTRAINT IF EXISTS baseline_tollsquare_exit_hourly_pkey CASCADE;
TRUNCATE TABLE highway.baseline_tollsquare_exit_hourly CASCADE;
ALTER TABLE highway.baseline_tollsquare_exit_hourly
ADD CONSTRAINT baseline_tollsquare_exit_hourly_pkey
PRIMARY KEY (square_code, pattern_type, hour, baseline_batch_id);

-- 8. baseline_od_hourly
ALTER TABLE highway.baseline_od_hourly DROP CONSTRAINT IF EXISTS baseline_od_top500_hourly_pkey CASCADE;
TRUNCATE TABLE highway.baseline_od_hourly CASCADE;
ALTER TABLE highway.baseline_od_hourly
ADD CONSTRAINT baseline_od_hourly_pkey
PRIMARY KEY (origin_id, destination_id, pattern_type, hour, baseline_batch_id);

-- 9. Reset metadata
TRUNCATE TABLE highway.baseline_metadata CASCADE;

-- 完成提示
DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE '✓ 主键修改完成！已清空所有表数据';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已修改8张表的主键，新结构：原主键 + baseline_batch_id';
    RAISE NOTICE '';
    RAISE NOTICE '请重新导入数据：';
    RAISE NOTICE '  SELECT highway.import_baseline_batch_complete(''20250616_20250713'');';
    RAISE NOTICE '  SELECT highway.import_baseline_batch_complete(''20250609_20250706'');';
    RAISE NOTICE '  SELECT highway.import_baseline_batch_complete(''20250714_20250720'');';
    RAISE NOTICE '  SELECT highway.import_baseline_batch_complete(''20250721_20250727'');';
    RAISE NOTICE '  SELECT highway.import_baseline_batch_complete(''20250728_20250803'');';
    RAISE NOTICE '========================================';
END $$;
