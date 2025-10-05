-- =====================================================================
-- Highway Schema: 修改基准表主键以支持多批次数据
-- =====================================================================
-- 用途：将所有基准表的主键修改为包含 baseline_batch_id
-- 版本：v0.6.0
-- 创建日期：2025-10-03
-- 重要性：⚠️ 此脚本会删除并重建所有基准表数据
-- =====================================================================

-- ⚠️ 警告：执行前请确保已备份关键数据
-- 备份文件：output/reports/backup_before_pk_change_20251003.txt

DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE '开始修改基准表主键结构...';
    RAISE NOTICE '⚠️  警告：此操作将清空所有基准表数据';
    RAISE NOTICE '========================================';
END $$;

BEGIN;

-- =====================================================================
-- 1. baseline_gantry_hourly - 门架基准表
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '[1/8] Modifying baseline_gantry_hourly...';

-- 删除旧主键
ALTER TABLE highway.baseline_gantry_hourly DROP CONSTRAINT IF EXISTS baseline_gantry_hourly_pkey;

-- 清空数据（因为要修改主键）
TRUNCATE TABLE highway.baseline_gantry_hourly CASCADE;

-- 添加新主键（包含 baseline_batch_id）
ALTER TABLE highway.baseline_gantry_hourly
ADD CONSTRAINT baseline_gantry_hourly_pkey
PRIMARY KEY (gantry_id, pattern_type, hour, baseline_batch_id);

RAISE NOTICE '  ✓ baseline_gantry_hourly PK updated';

-- =====================================================================
-- 2. baseline_edge_hourly - 边基准表
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '[2/8] Modifying baseline_edge_hourly...';

ALTER TABLE highway.baseline_edge_hourly DROP CONSTRAINT IF EXISTS baseline_edge_hourly_pkey;
TRUNCATE TABLE highway.baseline_edge_hourly CASCADE;
ALTER TABLE highway.baseline_edge_hourly
ADD CONSTRAINT baseline_edge_hourly_pkey
PRIMARY KEY (edge_id, pattern_type, hour, baseline_batch_id);

RAISE NOTICE '  ✓ baseline_edge_hourly PK updated';

-- =====================================================================
-- 3. baseline_node_hourly - 节点基准表
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '[3/8] Modifying baseline_node_hourly...';

ALTER TABLE highway.baseline_node_hourly DROP CONSTRAINT IF EXISTS baseline_node_hourly_pkey;
TRUNCATE TABLE highway.baseline_node_hourly CASCADE;
ALTER TABLE highway.baseline_node_hourly
ADD CONSTRAINT baseline_node_hourly_pkey
PRIMARY KEY (unit_id, pattern_type, hour, baseline_batch_id);

RAISE NOTICE '  ✓ baseline_node_hourly PK updated';

-- =====================================================================
-- 4. baseline_facility_hourly - 设施基准表
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '[4/8] Modifying baseline_facility_hourly...';

ALTER TABLE highway.baseline_facility_hourly DROP CONSTRAINT IF EXISTS baseline_facility_hourly_pkey;
TRUNCATE TABLE highway.baseline_facility_hourly CASCADE;
ALTER TABLE highway.baseline_facility_hourly
ADD CONSTRAINT baseline_facility_hourly_pkey
PRIMARY KEY (facility_id, pattern_type, hour, baseline_batch_id);

RAISE NOTICE '  ✓ baseline_facility_hourly PK updated';

-- =====================================================================
-- 5. baseline_network_hourly - 路网基准表
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '[5/8] Modifying baseline_network_hourly...';

ALTER TABLE highway.baseline_network_hourly DROP CONSTRAINT IF EXISTS baseline_network_hourly_pkey;
TRUNCATE TABLE highway.baseline_network_hourly CASCADE;
ALTER TABLE highway.baseline_network_hourly
ADD CONSTRAINT baseline_network_hourly_pkey
PRIMARY KEY (network_id, pattern_type, hour, baseline_batch_id);

RAISE NOTICE '  ✓ baseline_network_hourly PK updated';

-- =====================================================================
-- 6. baseline_tollsquare_entry_hourly - 收费广场入口基准表
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '[6/8] Modifying baseline_tollsquare_entry_hourly...';

ALTER TABLE highway.baseline_tollsquare_entry_hourly DROP CONSTRAINT IF EXISTS baseline_tollsquare_entry_hourly_pkey;
TRUNCATE TABLE highway.baseline_tollsquare_entry_hourly CASCADE;
ALTER TABLE highway.baseline_tollsquare_entry_hourly
ADD CONSTRAINT baseline_tollsquare_entry_hourly_pkey
PRIMARY KEY (square_code, pattern_type, hour, baseline_batch_id);

RAISE NOTICE '  ✓ baseline_tollsquare_entry_hourly PK updated';

-- =====================================================================
-- 7. baseline_tollsquare_exit_hourly - 收费广场出口基准表
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '[7/8] Modifying baseline_tollsquare_exit_hourly...';

ALTER TABLE highway.baseline_tollsquare_exit_hourly DROP CONSTRAINT IF EXISTS baseline_tollsquare_exit_hourly_pkey;
TRUNCATE TABLE highway.baseline_tollsquare_exit_hourly CASCADE;
ALTER TABLE highway.baseline_tollsquare_exit_hourly
ADD CONSTRAINT baseline_tollsquare_exit_hourly_pkey
PRIMARY KEY (square_code, pattern_type, hour, baseline_batch_id);

RAISE NOTICE '  ✓ baseline_tollsquare_exit_hourly PK updated';

-- =====================================================================
-- 8. baseline_od_hourly - OD基准表
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '[8/8] Modifying baseline_od_hourly...';

ALTER TABLE highway.baseline_od_hourly DROP CONSTRAINT IF EXISTS baseline_od_hourly_pkey;
TRUNCATE TABLE highway.baseline_od_hourly CASCADE;
ALTER TABLE highway.baseline_od_hourly
ADD CONSTRAINT baseline_od_hourly_pkey
PRIMARY KEY (origin_id, destination_id, pattern_type, hour, baseline_batch_id);

RAISE NOTICE '  ✓ baseline_od_hourly PK updated';

-- =====================================================================
-- 9. 清空元数据表
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '[9/9] Resetting baseline_metadata...';

TRUNCATE TABLE highway.baseline_metadata CASCADE;

RAISE NOTICE '  ✓ baseline_metadata reset';

-- =====================================================================
-- 完成提示
-- =====================================================================
RAISE NOTICE '';
RAISE NOTICE '========================================';
RAISE NOTICE '✓ 主键修改完成！';
RAISE NOTICE '========================================';
RAISE NOTICE '已修改的表（共8张）：';
RAISE NOTICE '  1. baseline_gantry_hourly';
RAISE NOTICE '  2. baseline_edge_hourly';
RAISE NOTICE '  3. baseline_node_hourly';
RAISE NOTICE '  4. baseline_facility_hourly';
RAISE NOTICE '  5. baseline_network_hourly';
RAISE NOTICE '  6. baseline_tollsquare_entry_hourly';
RAISE NOTICE '  7. baseline_tollsquare_exit_hourly';
RAISE NOTICE '  8. baseline_od_hourly';
RAISE NOTICE '';
RAISE NOTICE '新主键结构：原主键 + baseline_batch_id';
RAISE NOTICE '';
RAISE NOTICE '⚠️  所有数据已清空，请重新导入：';
RAISE NOTICE '  步骤1: 导入当前批次';
RAISE NOTICE '    SELECT highway.import_baseline_batch_complete(''20250616_20250713'');';
RAISE NOTICE '';
RAISE NOTICE '  步骤2: 导入其他批次';
RAISE NOTICE '    SELECT highway.import_baseline_batch_complete(''20250609_20250706'');';
RAISE NOTICE '    SELECT highway.import_baseline_batch_complete(''20250714_20250720'');';
RAISE NOTICE '    SELECT highway.import_baseline_batch_complete(''20250721_20250727'');';
RAISE NOTICE '    SELECT highway.import_baseline_batch_complete(''20250728_20250803'');';
RAISE NOTICE '========================================';

COMMIT;
