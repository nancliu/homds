# 第五阶段高速公路专项分析执行指南

## 概述

本指南详细说明如何执行第五阶段高速公路专项分析系统，该系统专门针对高速公路运营管理需求设计，提供全面的分析工具和决策支持。

## 系统架构

> 命名映射说明：本项目三尺度统一为“节点-设施-路网”。历史遗留的“路段/segment”命名仍出现在部分表名与 SQL 文件名中（如 `segment_analysis`、`05_02_segment_analysis.sql`），为兼容暂不改动对象名，但本文档中的表述均以“节点”指代原“路段”概念。

### 数据模型
- **highway.segments**: 节点基础信息（legacy 名称为 segments）
- **highway.facilities**: 高速公路设施信息
- **highway.toll_stations**: 收费站点详细信息
- **highway.service_areas**: 服务区详细信息
- **highway.interchanges**: 互通立交信息
- **highway.traffic_data**: 交通流数据
- **highway.incidents**: 事件数据
- **highway.maintenance_records**: 维护记录
- **highway.safety_facilities**: 安全设施信息

### 分析功能
1. **节点层分析**: 基于四类节点（diverging/merging/lane_increase/lane_decrease）开展效率、健康、可靠性评估
2. **设施层分析**: 收费设施、服务设施、安全设施分析
3. **路网层分析**: 连通性分析、效率分析、瓶颈识别
4. **安全风险评估**: 多维度安全风险分析和预警
5. **优化建议生成**: 基于分析结果的优化建议和实施方案

## 执行步骤

### 1. 环境准备

#### 1.1 数据库准备
```bash
# 确保PostgreSQL服务运行
psql -c "SELECT version();"

# 检查PostGIS扩展
psql -c "SELECT PostGIS_Version();"
```

#### 1.2 目录结构
```
scripts/stage5/
├── 05_01_highway_data_model.sql          # 数据模型创建
├── 05_02_segment_analysis.sql            # 路段层分析
├── 05_03_facility_analysis.sql           # 设施层分析
├── 05_04_network_analysis.sql            # 路网层分析
├── 05_05_safety_risk_analysis.sql        # 安全风险评估
├── 05_06_optimization_recommendations.sql # 优化建议生成
└── run_highway_analysis.sh               # 一键执行脚本
```

### 2. 执行方式

#### 2.1 一键执行（推荐）
```bash
# 赋予执行权限
chmod +x scripts/stage5/run_highway_analysis.sh

# 执行完整分析流程
./scripts/stage5/run_highway_analysis.sh
```

#### 2.2 分步执行
```bash
# 步骤1: 创建数据模型
psql -P pager=off -f scripts/stage5/05_01_highway_data_model.sql

# 步骤2: 节点层分析
psql -P pager=off -f sql/03_analysis/03_01_node_analysis.sql

# 步骤3: 设施层分析
psql -P pager=off -f scripts/stage5/05_03_facility_analysis.sql

# 步骤4: 路网层分析
psql -P pager=off -f scripts/stage5/05_04_network_analysis.sql

# 步骤5: 安全风险评估
psql -P pager=off -f scripts/stage5/05_05_safety_risk_analysis.sql

# 步骤6: 优化建议生成
psql -P pager=off -f scripts/stage5/05_06_optimization_recommendations.sql
```

### 3. 数据验证

#### 3.1 检查数据模型
```sql
-- 检查表创建情况
SELECT table_name, table_type 
FROM information_schema.tables 
WHERE table_schema = 'highway'
ORDER BY table_name;

-- 检查数据质量
SELECT * FROM user_check_data_quality();
```

#### 3.2 检查分析结果
```sql
-- 节点分析结果
SELECT COUNT(*) as node_analysis_count 
FROM highway.node_analysis;

-- 设施分析结果
SELECT COUNT(*) as facility_analysis_count 
FROM highway.facility_analysis;

-- 路网分析结果
SELECT COUNT(*) as network_analysis_count 
FROM highway.network_analysis;

-- 安全风险评估结果
SELECT COUNT(*) as safety_assessment_count 
FROM highway.safety_risk_assessment;

-- 优化建议结果
SELECT COUNT(*) as recommendation_count 
FROM highway.optimization_recommendations;
```

## 分析结果解读

### 1. 节点层分析结果

#### 1.1 关键指标
- **level_of_service**: 服务水平等级 (A-F)
- **vc_ratio**: V/C比，反映容量利用率
- **efficiency_score**: 效率评分 (0-100)
- **safety_score**: 安全评分 (0-100)
- **congestion_duration**: 拥堵持续时间(分钟)

#### 1.2 查询示例
```sql
-- 查看节点性能排名
SELECT * FROM user_rank_nodes_by_performance(CURRENT_DATE, 10);

-- 查看节点分析汇总
SELECT * FROM user_generate_node_summary(CURRENT_DATE);
```

### 2. 设施层分析结果

#### 2.1 关键指标
- **utilization_rate**: 设施利用率
- **service_quality_score**: 服务质量评分
- **efficiency_score**: 效率评分
- **revenue**: 收入
- **operating_cost**: 运营成本

#### 2.2 查询示例
```sql
-- 查看设施性能排名
SELECT * FROM user_rank_facilities_by_performance('toll_station', CURRENT_DATE, 10);

-- 查看设施分析汇总
SELECT * FROM user_generate_facility_summary(CURRENT_DATE);
```

### 3. 路网层分析结果

#### 3.1 关键指标
- **connectivity_index**: 连通性指数
- **capacity_utilization**: 容量利用率
- **reliability_index**: 可靠性指数
- **network_speed**: 路网平均速度

#### 3.2 查询示例
```sql
-- 查看路网性能排名
SELECT * FROM user_rank_networks_by_performance(CURRENT_DATE, 10);

-- 查看路网分析汇总
SELECT * FROM user_generate_network_summary(CURRENT_DATE);

-- 查看路网瓶颈识别
SELECT * FROM user_identify_network_bottlenecks('G5', CURRENT_DATE);
```

### 4. 安全风险评估结果

#### 4.1 关键指标
- **overall_risk_score**: 总体风险评分 (0-100)
- **risk_level**: 风险等级 (low, medium, high, critical)
- **accident_risk_score**: 事故风险评分
- **geometric_risk_score**: 几何风险评分
- **traffic_risk_score**: 交通风险评分

#### 4.2 查询示例
```sql
-- 查看安全风险汇总
SELECT * FROM user_generate_safety_summary(CURRENT_DATE);

-- 查看高风险项目
SELECT target_id, risk_level, overall_risk_score, warning_message
FROM highway.safety_risk_assessment
WHERE risk_level IN ('critical', 'high')
ORDER BY overall_risk_score DESC;
```

### 5. 优化建议结果

#### 5.1 关键指标
- **priority_level**: 优先级 (low, medium, high, critical)
- **estimated_cost**: 估算成本
- **cost_benefit_ratio**: 成本效益比
- **expected_improvement**: 预期改善程度
- **payback_period**: 投资回收期

#### 5.2 查询示例
```sql
-- 查看优化建议汇总
SELECT * FROM user_generate_optimization_summary(CURRENT_DATE);

-- 查看高价值建议排名
SELECT * FROM user_rank_recommendations_by_value(CURRENT_DATE, 10);

-- 查看按优先级分布的建议
SELECT priority_level, COUNT(*), SUM(estimated_cost), AVG(cost_benefit_ratio)
FROM highway.optimization_recommendations
WHERE recommendation_date = CURRENT_DATE
GROUP BY priority_level;
```

## 故障排除

### 1. 常见问题

#### 1.1 数据模型创建失败
```sql
-- 检查schema是否存在
SELECT schema_name FROM information_schema.schemata WHERE schema_name = 'highway';

-- 手动创建schema
CREATE SCHEMA IF NOT EXISTS highway;
```

#### 1.2 分析函数执行失败
```sql
-- 检查函数是否存在
SELECT routine_name FROM information_schema.routines 
WHERE routine_schema = 'highway' AND routine_type = 'FUNCTION';

-- 检查数据是否存在
SELECT COUNT(*) FROM highway.segments;
SELECT COUNT(*) FROM highway.facilities;
```

#### 1.3 权限问题
```sql
-- 检查用户权限
SELECT * FROM information_schema.role_table_grants 
WHERE grantee = current_user AND table_schema = 'highway';

-- 授予必要权限
GRANT ALL PRIVILEGES ON SCHEMA highway TO current_user;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA highway TO current_user;
```

### 2. 性能优化

#### 2.1 索引优化
```sql
-- 检查索引使用情况
SELECT schemaname, tablename, indexname, idx_scan, idx_tup_read, idx_tup_fetch
FROM pg_stat_user_indexes
WHERE schemaname = 'highway'
ORDER BY idx_scan DESC;
```

#### 2.2 查询优化
```sql
-- 分析查询计划
EXPLAIN ANALYZE SELECT * FROM highway.segment_analysis WHERE analysis_date = CURRENT_DATE;

-- 更新表统计信息
ANALYZE highway.segment_analysis;
ANALYZE highway.facility_analysis;
ANALYZE highway.network_analysis;
```

## 维护和更新

### 1. 定期维护

#### 1.1 数据更新
```sql
-- 更新交通流数据
INSERT INTO highway.traffic_data (segment_id, data_time, volume, speed, density, occupancy)
SELECT segment_id, CURRENT_TIMESTAMP, volume, speed, density, occupancy
FROM external_traffic_source;

-- 更新事件数据
INSERT INTO highway.incidents (incident_id, incident_type, route_code, start_time, description)
SELECT incident_id, incident_type, route_code, start_time, description
FROM external_incident_source;
```

#### 1.2 分析更新
```sql
-- 重新执行分析
DO $$
DECLARE
    segment_record RECORD;
    facility_record RECORD;
    route_record RECORD;
BEGIN
    -- 更新路段分析
    FOR segment_record IN SELECT segment_id FROM highway.segments LOOP
        PERFORM user_analyze_segment_performance(segment_record.segment_id, CURRENT_DATE);
    END LOOP;
    
    -- 更新设施分析
    FOR facility_record IN SELECT facility_id FROM highway.facilities LOOP
        PERFORM user_analyze_facility_performance(facility_record.facility_id, CURRENT_DATE);
    END LOOP;
    
    -- 更新路网分析
    FOR route_record IN SELECT DISTINCT route_code FROM highway.segments LOOP
        PERFORM user_analyze_network_performance(route_record.route_code, CURRENT_DATE);
    END LOOP;
END;
$$;
```

### 2. 系统监控

#### 2.1 性能监控
```sql
-- 监控分析结果数量
SELECT 
    'segment_analysis' as table_name,
    COUNT(*) as record_count,
    MAX(created_at) as last_update
FROM highway.segment_analysis
UNION ALL
SELECT 
    'facility_analysis' as table_name,
    COUNT(*) as record_count,
    MAX(created_at) as last_update
FROM highway.facility_analysis
UNION ALL
SELECT 
    'network_analysis' as table_name,
    COUNT(*) as record_count,
    MAX(created_at) as last_update
FROM highway.network_analysis;
```

#### 2.2 错误监控
```sql
-- 检查分析错误
SELECT 
    segment_id,
    analysis_date,
    level_of_service,
    efficiency_score,
    safety_score
FROM highway.segment_analysis
WHERE efficiency_score IS NULL OR safety_score IS NULL;
```

## 扩展功能

### 1. 自定义分析

#### 1.1 添加新的分析指标
```sql
-- 在segment_analysis表中添加新列
ALTER TABLE highway.segment_analysis 
ADD COLUMN custom_metric NUMERIC(10,4);

-- 更新分析函数
CREATE OR REPLACE FUNCTION user_calculate_custom_metric(
    segment_id VARCHAR(50)
) RETURNS NUMERIC AS $$
BEGIN
    -- 自定义计算逻辑
    RETURN 0.0;
END;
$$ LANGUAGE plpgsql;
```

#### 1.2 添加新的建议类型
```sql
-- 在optimization_recommendations表中添加新列
ALTER TABLE highway.optimization_recommendations 
ADD COLUMN custom_category VARCHAR(30);

-- 更新建议生成函数
-- 在相关函数中添加新的建议类型逻辑
```

### 2. 集成其他系统

#### 2.1 与GIS系统集成
```sql
-- 导出几何数据
SELECT segment_id, ST_AsGeoJSON(geometry) as geometry_json
FROM highway.segments
WHERE geometry IS NOT NULL;
```

#### 2.2 与监控系统集成
```sql
-- 创建监控视图
CREATE VIEW highway.monitoring_dashboard AS
SELECT 
    s.segment_id,
    s.route_code,
    sa.level_of_service,
    sa.efficiency_score,
    sa.safety_score,
    sra.overall_risk_score,
    sra.risk_level
FROM highway.segments s
LEFT JOIN highway.segment_analysis sa ON s.segment_id = sa.segment_id
LEFT JOIN highway.safety_risk_assessment sra ON s.segment_id = sra.target_id
WHERE sa.analysis_date = CURRENT_DATE;
```

## 总结

第五阶段高速公路专项分析系统提供了全面的高速公路运营管理分析功能，包括：

1. **多层级分析**: 路段、设施、路网三个层级的全面分析
2. **安全风险评估**: 多维度安全风险分析和预警
3. **优化建议生成**: 基于分析结果的科学决策支持
4. **成本效益分析**: 为投资决策提供量化依据
5. **实时监控**: 支持实时数据更新和分析

通过本系统，高速公路管理部门可以：
- 科学评估路网性能
- 识别安全隐患和瓶颈
- 制定优化改进方案
- 提高运营效率和服务质量
- 降低运营成本和风险

---

*本指南提供了完整的执行、维护和扩展说明，确保系统能够稳定运行并持续改进。*
