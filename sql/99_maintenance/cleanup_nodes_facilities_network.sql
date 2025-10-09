-- 数据库清理脚本：删除不再使用的 nodes、facilities、network 相关表和函数
-- 执行前请确保已备份重要数据
-- 注意：dim schema 中的多尺度分析单元表保留不清理

-- 1. 删除 highway schema 中的相关表
DROP TABLE IF EXISTS highway.node_analysis CASCADE;
DROP TABLE IF EXISTS highway.facility_analysis CASCADE;
DROP TABLE IF EXISTS highway.network_analysis CASCADE;
DROP TABLE IF EXISTS highway.baseline_node_aggregated CASCADE;
DROP TABLE IF EXISTS highway.baseline_facility_aggregated CASCADE;
DROP TABLE IF EXISTS highway.baseline_network_aggregated CASCADE;

-- 2. 保留 dim schema 中的多尺度分析单元表（不清理）
-- dim.multiscale_node_units - 保留
-- dim.multiscale_facility_units - 保留  
-- dim.multiscale_network_units - 保留

-- 3. 删除相关函数
DROP FUNCTION IF EXISTS highway.user_analyze_node_performance(VARCHAR, DATE) CASCADE;
DROP FUNCTION IF EXISTS highway.user_analyze_facility_performance(VARCHAR, DATE) CASCADE;
DROP FUNCTION IF EXISTS highway.user_analyze_network_performance(VARCHAR, DATE) CASCADE;
DROP FUNCTION IF EXISTS highway.user_analyze_toll_station(VARCHAR, DATE) CASCADE;
DROP FUNCTION IF EXISTS highway.user_analyze_service_area(VARCHAR, DATE) CASCADE;
DROP FUNCTION IF EXISTS highway.user_analyze_interchange(VARCHAR, DATE) CASCADE;
DROP FUNCTION IF EXISTS highway.user_analyze_network_connectivity(VARCHAR, DATE) CASCADE;
DROP FUNCTION IF EXISTS highway.user_analyze_network_efficiency(VARCHAR, DATE) CASCADE;
DROP FUNCTION IF EXISTS highway.user_analyze_network_reliability(VARCHAR, DATE) CASCADE;

-- 4. 删除相关的视图（如果存在）
DROP VIEW IF EXISTS highway.node_performance_summary CASCADE;
DROP VIEW IF EXISTS highway.facility_performance_summary CASCADE;
DROP VIEW IF EXISTS highway.network_performance_summary CASCADE;

-- 5. 清理相关的索引
-- 注意：删除表时会自动删除相关索引，这里只是示例
-- DROP INDEX IF EXISTS idx_node_analysis_node_id;
-- DROP INDEX IF EXISTS idx_facility_analysis_facility_id;
-- DROP INDEX IF EXISTS idx_network_analysis_route_code;

-- 6. 输出清理结果
SELECT 'Database cleanup completed for highway schema nodes, facilities, network analysis tables and functions' as status;
SELECT 'dim schema multiscale tables preserved' as note;
