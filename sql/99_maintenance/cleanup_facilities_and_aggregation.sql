-- 清理facilities相关数据表和API端点脚本
-- 删除由 api/routes/facilities.py 和 sql/01_schema/05_create_multidim_aggregation_functions.sql 创建的对象
-- 执行前请确认这些对象不再被使用

-- 1. 删除聚合函数（按依赖关系顺序）
DROP FUNCTION IF EXISTS highway.aggregate_demonstration_baseline(VARCHAR) CASCADE;
DROP FUNCTION IF EXISTS highway.aggregate_route_baseline(VARCHAR) CASCADE;
DROP FUNCTION IF EXISTS highway.aggregate_section_baseline(VARCHAR) CASCADE;

-- 2. 删除facilities相关的表（如果存在）
-- 注意：这些表可能在其他地方被使用，请谨慎删除
-- DROP TABLE IF EXISTS highway.baseline_facility_aggregated CASCADE;

-- 3. 显示清理结果
SELECT 
    '聚合函数清理完成' as status,
    '已删除以下函数:' as description,
    'highway.aggregate_section_baseline' as deleted_function_1,
    'highway.aggregate_route_baseline' as deleted_function_2,
    'highway.aggregate_demonstration_baseline' as deleted_function_3;

-- 4. 验证清理结果
SELECT 
    routine_name,
    '已删除' as status
FROM information_schema.routines 
WHERE routine_schema = 'highway' 
  AND routine_name IN ('aggregate_section_baseline', 'aggregate_route_baseline', 'aggregate_demonstration_baseline')
UNION ALL
SELECT 
    'highway.aggregate_section_baseline' as routine_name,
    CASE WHEN EXISTS (SELECT 1 FROM information_schema.routines WHERE routine_schema = 'highway' AND routine_name = 'aggregate_section_baseline') 
         THEN '仍然存在' 
         ELSE '已删除' 
    END as status
UNION ALL
SELECT 
    'highway.aggregate_route_baseline' as routine_name,
    CASE WHEN EXISTS (SELECT 1 FROM information_schema.routines WHERE routine_schema = 'highway' AND routine_name = 'aggregate_route_baseline') 
         THEN '仍然存在' 
         ELSE '已删除' 
    END as status
UNION ALL
SELECT 
    'highway.aggregate_demonstration_baseline' as routine_name,
    CASE WHEN EXISTS (SELECT 1 FROM information_schema.routines WHERE routine_schema = 'highway' AND routine_name = 'aggregate_demonstration_baseline') 
         THEN '仍然存在' 
         ELSE '已删除' 
    END as status;
