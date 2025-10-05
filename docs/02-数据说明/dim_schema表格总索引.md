# dim Schema 表格总索引

**版本**: v1.1
**最后更新**: 2025-10-03
**表格总数**: 40

---

## 概述

dim schema 是 HOMDS 系统的**核心基础数据层**，包含路网基础设施、空间地图、仿真路网、维度参考等多类数据。所有表格均为**只读数据**，禁止随意修改。

---

## 表格分类索引

### 一、全路网基础设施表 (all_* 系列) - 5张

**文档**: [全路网基础设施表_all系列.md](全路网基础设施表_all系列.md)

| 表名 | 记录数 | 用途 |
|------|--------|------|
| all_gantry_84 | 279 | G4202及周边路网全部门架信息 |
| all_toll_84 | 140 | 全路网收费站信息 |
| all_toll_square_84 | 342 | 全路网收费广场（进出口）信息 |
| all_service_84 | 40 | 全路网服务区信息 |
| all_toll_square_lane | - | 收费广场车道信息 |

**特点**:
- 包含 PostGIS geom 字段（WGS84）
- 包含组织架构信息（集团/单位/公司）
- 包含状态管理字段（is_active, change_type）
- 与 highway schema 基准分析直接关联

---

### 二、示范路网基础设施表 (point_* 系列) - 5张

**文档**: [示范路网基础设施静态数据说明.md](示范路网基础设施静态数据说明.md)

| 表名 | 用途 |
|------|------|
| point_gantry | 门架点位及基础属性 |
| point_service_zone | 服务区位置与信息 |
| point_toll_84 | 收费站点（WGS84坐标） |
| point_toll_square | 收费广场点（含方向） |
| point_sensor_g4202 | G4202传感器点位 |

**特点**:
- 轻量级，主要用于静态参考
- 包含多套坐标（lng_ori, lng_84, lng_02）
- 包含 demonstration_id 映射字段

---

### 三、仿真路网表 (sim_network_* 系列) - 4张

**文档**:
- [仿真路网基础数据说明.md](仿真路网基础数据说明.md)
- [sim_network_tables.md](sim_network_tables.md)

| 表名 | 记录数 | 用途 |
|------|--------|------|
| sim_network_edges | 20,124 | 仿真路网边（道路段），包含 `num_lanes` 车道数字段 |
| sim_network_junctions | ~2000 | 仿真路网节点（路口） |
| sim_network_lanes | ~20000 | 仿真路网车道 |
| sim_network_connections | ~15000 | 仿真路网连接（转向） |

**特点**:
- 完整的拓扑关系（边-节点-车道-连接）
- 包含路线编码、桩号、方向等属性
- `sim_network_edges.num_lanes` 通过关联 `sim_network_lanes` 自动统计生成
- 车道数范围：1-6车道，平均1.98车道
- **生产核心数据，禁止 TRUNCATE/DROP**

**维护函数**:
```sql
-- 更新 sim_network_edges 表的车道数
SELECT * FROM dim.update_edge_num_lanes();
```

---

### 四、高精地图表 (hdmap_* 系列) - 6张

**文档**: [高精地图数据_hdmap系列.md](高精地图数据_hdmap系列.md)

| 表名 | 记录数 | 用途 |
|------|--------|------|
| hdmap_lane | 10,826 | 车道级3D几何（MultiLineStringZ） |
| hdmap_inter | 498 | 交叉口几何和拓扑 |
| hdmap_road_section | 2,579 | 道路路段范围面 |
| hdmap_rid | - | 道路主表 |
| hdmap_road_object | - | 道路标识物（路牌/标线） |
| hdmap_road_object_text | - | 道路标识物文本 |

**特点**:
- 厘米级精度，包含Z值（高程）
- 车道拓扑（pre_id/suc_id）
- 用于自动驾驶仿真和精细分析

---

### 五、标准地图表 (sdmap_* 系列) - 7张

**文档**: [标准地图数据_sdmap系列.md](标准地图数据_sdmap系列.md)

| 表名 | 记录数 | 用途 |
|------|--------|------|
| sdmap_gantry_84 | - | 门架空间位置（GIS展示用） |
| sdmap_toll_84 | - | 收费站空间位置 |
| sdmap_toll_square_84 | - | 收费广场空间位置 |
| sdmap_service_84 | - | 服务区空间位置 |
| sdmap_sensor_84 | - | 传感器空间位置 |
| sdmap_control_84 | - | 控制点空间位置 |
| sdmap_Simulation_network — lines | 8,437 | 仿真路网线要素 |

**特点**:
- 米级精度，用于GIS可视化
- 包含三套坐标（lng_ori, lng_84, lng_02）
- 包含 layer 字段用于图层控制

---

### 六、维度表 (dim_* 系列) - 5张

**文档**: [维度表_dim系列.md](维度表_dim系列.md)

| 表名 | 用途 |
|------|------|
| dim_time_dimensions | 时间维度（小时到月多粒度） |
| dim_holidays | 节假日参考表（含免费通行标识） |
| dim_route_codes | 路线编码标准化 |
| dim_section_names | 路段名称标准化 |
| dim_gantry_stakes | 门架桩号参考 |

**特点**:
- 典型数据仓库维度表
- 支持时间模式分析（工作日/周末/节假日）
- 每年需更新节假日数据

---

### 七、映射配置表 - 5张

**文档**: [映射配置表.md](映射配置表.md)

| 表名 | 分类 | 用途 |
|------|------|------|
| gantry_demonstration_mapping | 映射 | 门架→演示路网映射 |
| toll_square_demonstration_mapping | 映射 | 收费广场→演示路网映射 |
| taz_demonstration_mapping | 映射 | TAZ→演示路网映射 |
| demonstration_route_ref | 参考 | 演示路线参考表 |
| gantry_distance | 辅助 | 门架间距离矩阵（231条） |

**特点**:
- 连接真实设施与仿真模型的桥梁
- 包含映射置信度字段

---

### 八、多尺度分析单元表 - 3张

**文档**: [多尺度分析单元数据说明.md](多尺度分析单元数据说明.md)

| 表名 | 用途 |
|------|------|
| multiscale_node_units | 节点层分析单元 |
| multiscale_facility_units | 设施层分析单元 |
| multiscale_network_units | 路网层分析单元 |

**特点**:
- 支持三级多尺度分析框架
- 用于节点/设施/路网层聚合评估

---

## 表格使用指南

### 1. 空间数据查询优先级

**高精度需求**（仿真/自动驾驶）:
```
hdmap_lane → sim_network_edges → sim_network_junctions
```

**标准精度需求**（GIS可视化/宏观分析）:
```
sdmap_* → all_* → point_*
```

### 2. 设施信息查询优先级

**完整业务信息**（含组织架构/状态管理）:
```
all_gantry_84 / all_toll_84 / all_service_84
```

**轻量级映射参考**:
```
point_gantry / point_toll_square
```

### 3. 时间维度分析

**标准流程**:
```sql
FROM highway.flow_data
JOIN dim.dim_time_dimensions ON ...
LEFT JOIN dim.dim_holidays ON ...
WHERE weekday_weekend = 'Workday' AND is_free_highway = false
```

### 4. 映射关系应用

**真实数据 → 仿真路网**:
```sql
FROM zngs.tollgate_entry_traffic  -- 真实流量
JOIN dim.gantry_demonstration_mapping  -- 映射
JOIN dim.sim_network_edges  -- 仿真边
```

---

## 数据安全准则

### 绝对禁止

**禁止操作**:
```sql
TRUNCATE TABLE dim.sim_network_edges;  ❌
DROP TABLE dim.all_gantry_84;  ❌
DELETE FROM dim.hdmap_lane;  ❌（无WHERE条件）
```

### 必须遵守

**安全实践**:
```sql
-- 1. 使用事务预览
BEGIN;
UPDATE dim.gantry_demonstration_mapping SET ...;
SELECT * FROM dim.gantry_demonstration_mapping LIMIT 10;
ROLLBACK;  -- 或 COMMIT

-- 2. 使用只读视图
CREATE VIEW v_gantry_info AS
SELECT * FROM dim.all_gantry_84 WHERE is_active = true;

-- 3. 带条件的更新
UPDATE dim.dim_holidays
SET is_free = true
WHERE holiday_name = '春节';
```

---

## 核心依赖关系

```
zngs schema (真实流量数据)
    ↓
dim.all_gantry_84 (门架基础信息)
    ↓
dim.gantry_demonstration_mapping (映射关系)
    ↓
dim.sim_network_edges (仿真路网)
    ↓
highway schema (基准计算/状态监测)
```

**关键连接点**:
- `all_gantry_84.GANTRYID` ↔ `gantry_demonstration_mapping.gantry_id`
- `gantry_demonstration_mapping.demonstration_id` ↔ `sim_network_edges.demonstration_id`

---

## 性能优化建议

### 空间查询
```sql
-- ✅ 使用 ST_DWithin（利用空间索引）
WHERE ST_DWithin(geom::geography, point::geography, 5000)

-- ❌ 避免 ST_Distance（全表扫描）
WHERE ST_Distance(geom::geography, point::geography) < 5000
```

### 时间维度连接
```sql
-- ✅ 时间截断后连接
JOIN dim.dim_time_dimensions td
  ON DATE_TRUNC('hour', ft.timestamp) = td.hour

-- ❌ 避免函数包裹维度表字段
WHERE EXTRACT(HOUR FROM td.hour) = EXTRACT(HOUR FROM ft.timestamp)
```

### 映射表查询
```sql
-- ✅ 使用索引字段
WHERE gantry_id = 'G420151001000110010'

-- ✅ 置信度过滤
WHERE confidence > 0.7
```

---

## 数据更新周期

| 表格类型 | 更新频率 | 维护责任 |
|---------|---------|---------|
| all_* / point_* | 基础设施变更时 | 基础数据管理员 |
| sim_network_* | 路网调整时（季度） | 仿真建模团队 |
| hdmap_* / sdmap_* | 地图更新时（半年） | GIS数据团队 |
| dim_holidays | 每年12月 | 系统管理员 |
| dim_time_dimensions | 节假日更新后 | 自动生成脚本 |
| *_mapping | 映射规则变更时 | 数据集成团队 |

---

## 快速查询示例

### 1. 查看所有表格及记录数
```sql
SELECT schemaname, tablename,
       (xpath('/row/cnt/text()',
              query_to_xml(format('SELECT COUNT(*) AS cnt FROM %I.%I',
                                  schemaname, tablename), false, true, '')))[1]::text::int AS row_count
FROM pg_tables
WHERE schemaname = 'dim'
ORDER BY tablename;
```

### 2. 查看表格存储大小
```sql
SELECT tablename,
       pg_size_pretty(pg_total_relation_size('dim.' || tablename)) AS total_size,
       pg_size_pretty(pg_relation_size('dim.' || tablename)) AS data_size,
       pg_size_pretty(pg_indexes_size('dim.' || tablename)) AS index_size
FROM pg_tables
WHERE schemaname = 'dim'
ORDER BY pg_total_relation_size('dim.' || tablename) DESC;
```

### 3. 查看表格字段数
```sql
SELECT table_name, COUNT(*) as column_count
FROM information_schema.columns
WHERE table_schema = 'dim'
GROUP BY table_name
ORDER BY column_count DESC;
```

---

## 相关文档

- **数据源整合方案**: [../03-开发方案/扩展数据源整合方案-v3.1.md](../03-开发方案/扩展数据源整合方案-v3.1.md)
- **基准评估体系**: [../03-开发方案/基准评估体系重构方案-v0.6.0.md](../03-开发方案/基准评估体系重构方案-v0.6.0.md)
- **DWD四表结构**: [DWD_四表结构说明.md](DWD_四表结构说明.md)
- **执行指南**: [../执行指南.md](../执行指南.md)

---

## 技术支持

**问题反馈**: HOMDS 项目组
**文档更新**: 跟随 dim schema 表结构变更同步更新
**版本控制**: 重大变更记录到 `CHANGELOG.md`

---

**重要提示**: dim schema 是 HOMDS 系统的数据基础，任何修改操作必须经过严格审批流程，并在测试环境充分验证后方可在生产环境执行。
