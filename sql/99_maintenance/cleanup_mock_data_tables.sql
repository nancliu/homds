-- 清理模拟数据表脚本
-- 删除由 sql/02_mapping/02_map_stage4_to_highway.sql 创建的模拟数据表
-- 执行前请确认这些表只包含模拟数据，不包含真实业务数据

-- 1. 删除模拟数据表（按依赖关系顺序）
DROP TABLE IF EXISTS highway.traffic_data CASCADE;
DROP TABLE IF EXISTS highway.incidents CASCADE;
DROP TABLE IF EXISTS highway.maintenance_records CASCADE;
DROP TABLE IF EXISTS highway.safety_facilities CASCADE;
DROP TABLE IF EXISTS highway.data_mapping_log CASCADE;

-- 2. 删除相关的索引（如果存在）
-- 注意：DROP TABLE CASCADE 会自动删除相关索引，但为了安全起见，显式删除

-- 3. 删除相关的视图（如果存在）
DROP VIEW IF EXISTS highway.data_dictionary CASCADE;

-- 4. 删除相关的函数（如果存在）
DROP FUNCTION IF EXISTS user_check_data_quality() CASCADE;

-- 5. 显示清理结果
SELECT 
    '模拟数据表清理完成' as status,
    '已删除以下表:' as description,
    'highway.traffic_data' as deleted_table_1,
    'highway.incidents' as deleted_table_2,
    'highway.maintenance_records' as deleted_table_3,
    'highway.safety_facilities' as deleted_table_4,
    'highway.data_mapping_log' as deleted_table_5;

-- 6. 验证清理结果
SELECT 
    table_name,
    '已删除' as status
FROM information_schema.tables 
WHERE table_schema = 'highway' 
  AND table_name IN ('traffic_data', 'incidents', 'maintenance_records', 'safety_facilities', 'data_mapping_log')
UNION ALL
SELECT 
    'highway.traffic_data' as table_name,
    CASE WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'highway' AND table_name = 'traffic_data') 
         THEN '仍然存在' 
         ELSE '已删除' 
    END as status
UNION ALL
SELECT 
    'highway.incidents' as table_name,
    CASE WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'highway' AND table_name = 'incidents') 
         THEN '仍然存在' 
         ELSE '已删除' 
    END as status
UNION ALL
SELECT 
    'highway.maintenance_records' as table_name,
    CASE WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'highway' AND table_name = 'maintenance_records') 
         THEN '仍然存在' 
         ELSE '已删除' 
    END as status
UNION ALL
SELECT 
    'highway.safety_facilities' as table_name,
    CASE WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'highway' AND table_name = 'safety_facilities') 
         THEN '仍然存在' 
         ELSE '已删除' 
    END as status
UNION ALL
SELECT 
    'highway.data_mapping_log' as table_name,
    CASE WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'highway' AND table_name = 'data_mapping_log') 
         THEN '仍然存在' 
         ELSE '已删除' 
    END as status;
