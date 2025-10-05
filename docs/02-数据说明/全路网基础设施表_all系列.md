# 全路网基础设施表 (all_* 系列)

**分类**: 基础设施 - 全路网级别

**数据源**: dim schema

**更新频率**: 静态数据（基础设施变更时更新）

**总表数**: 5

---

## 概述

all_* 系列表格是 dim schema 中整合的**全路网级别**基础设施数据，覆盖四川省高速公路网的门架、收费站、收费广场、服务区等设施。这些表格是从原始 point_* 系列表派生并补充而来，增加了 PostGIS 几何字段、组织架构信息和状态管理字段。

与 point_* 系列的区别：
- **all_*** 表：包含 geom 字段（PostGIS 几何）、组织架构字段、状态管理字段（is_active, change_type）
- **point_*** 表：轻量级，主要用于静态参考和映射

---

## 1. all_gantry_84

**用途**: G4202 及周边路网全部门架基础信息（279 条记录）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | PostGIS 空间点（WGS84） |
| GANTRYID | varchar | 门架唯一标识（如 G420151001000110010） |
| GANTRYNAME | varchar | 门架名称 |
| GANTRY_STAKE | double precision | 门架桩号（公里） |
| ROUTE_CODE | varchar | 路线编码（如 G4202, G5） |
| ROUTE_NAME | varchar | 路线名称 |
| SECTION_CODE | varchar | 路段编码 |
| SECTION_NAME | varchar | 路段名称 |
| GROUP_NAME | varchar | 集团名称 |
| UNIT_NAME | varchar | 单位名称 |
| COMPANY_NAME | varchar | 公司名称 |
| GANTRY_POS | integer | 上/下行标识（1=上行, 2=下行） |
| GANTRY_POS_DESC | varchar | 上行/下行文本 |
| DEMONSTRATION_ID | integer | 演示路网映射ID |
| DEMONSTRATION_ROUTE_CODE | varchar | 演示路线编码 |
| is_active | boolean | 是否有效（true=运营中） |
| change_type | varchar | 变更类型（DELETED/MODIFIED/NEW） |
| create_time | timestamp | 创建时间 |
| update_time | timestamp | 更新时间 |

**样例查询**:
```sql
-- 查询 G4202 绕城高速所有有效门架
SELECT GANTRYID, GANTRYNAME, GANTRY_STAKE, GANTRY_POS_DESC
FROM dim.all_gantry_84
WHERE ROUTE_CODE = 'G4202' AND is_active = true
ORDER BY GANTRY_STAKE;
```

**记录数**: 279

---

## 2. all_toll_84

**用途**: 全路网收费站基础信息（140 条记录）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | PostGIS 空间点 |
| TOLLGATEID | varchar | 收费站唯一标识 |
| STATION_NAME | varchar | 收费站名称 |
| STATION_CODE | varchar | 收费站标准编码 |
| STATION_CODE_JS | varchar | 收费站结算系统编码 |
| TGM_STAKE | double precision | 收费站桩号 |
| ROUTE_CODE | varchar | 路线编码 |
| ROUTE_NAME | varchar | 路线名称 |
| SECTION_CODE | varchar | 路段编码 |
| GROUP_NAME | varchar | 集团名称 |
| UNIT_NAME | varchar | 单位名称 |
| COMPANY_NAME | varchar | 公司名称 |
| DEMONSTRATION_ID | integer | 演示路网映射ID |
| is_active | boolean | 是否有效 |
| create_time | timestamp | 创建时间 |
| update_time | timestamp | 更新时间 |

**样例查询**:
```sql
-- 按路线统计收费站数量
SELECT ROUTE_CODE, ROUTE_NAME, COUNT(*) as station_count
FROM dim.all_toll_84
WHERE is_active = true
GROUP BY ROUTE_CODE, ROUTE_NAME
ORDER BY station_count DESC;
```

**记录数**: 140

---

## 3. all_toll_square_84

**用途**: 全路网收费广场（进出口）信息（342 条记录）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | PostGIS 空间点 |
| SQUARE_CODE | varchar | 收费广场唯一编码 |
| SQUARE_NAME | varchar | 收费广场名称 |
| STATION_CODE | varchar | 所属收费站编码 |
| STATION_CODE_JS | varchar | 收费站结算系统编码 |
| STATION_NAME | varchar | 收费站名称 |
| DIRECTION | varchar | 方向（entrance/exit/bidir） |
| SQUARE_STAKE | double precision | 广场桩号 |
| ROUTE_CODE | varchar | 路线编码 |
| SECTION_CODE | varchar | 路段编码 |
| DEMONSTRATION_ID | integer | 演示路网映射ID |
| is_active | boolean | 是否有效 |
| create_time | timestamp | 创建时间 |
| update_time | timestamp | 更新时间 |

**与 all_toll_84 关联**:
```sql
-- 查询收费站及其所有进出口广场
SELECT t.STATION_CODE, t.STATION_NAME,
       s.SQUARE_CODE, s.SQUARE_NAME, s.DIRECTION
FROM dim.all_toll_84 t
LEFT JOIN dim.all_toll_square_84 s
  ON t.STATION_CODE = s.STATION_CODE
WHERE t.is_active = true
ORDER BY t.STATION_NAME, s.DIRECTION;
```

**记录数**: 342

---

## 4. all_service_84

**用途**: 全路网服务区信息（40 条记录）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | PostGIS 空间点 |
| SERVICE_AREA_CODE | varchar | 服务区唯一编码 |
| SERVICE_AREA_NAME | varchar | 服务区名称 |
| SZM_STAKE | double precision | 服务区桩号 |
| ROUTE_CODE | varchar | 路线编码 |
| ROUTE_NAME | varchar | 路线名称 |
| SECTION_NAME | varchar | 路段名称 |
| COMPANY_NAME | varchar | 运营公司 |
| DEMONSTRATION_ID | integer | 演示路网映射ID |
| is_active | boolean | 是否有效 |
| create_time | timestamp | 创建时间 |
| update_time | timestamp | 更新时间 |

**样例查询**:
```sql
-- 查询 G4202 沿线服务区
SELECT SERVICE_AREA_CODE, SERVICE_AREA_NAME, SZM_STAKE
FROM dim.all_service_84
WHERE ROUTE_CODE = 'G4202' AND is_active = true
ORDER BY SZM_STAKE;
```

**记录数**: 40

---

## 5. all_toll_square_lane

**用途**: 收费广场车道信息

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| SQUARE_CODE | varchar | 所属收费广场编码 |
| LANE_ID | varchar | 车道唯一标识 |
| LANE_NO | integer | 车道编号 |
| LANE_TYPE | varchar | 车道类型（ETC/MTC/混合） |
| is_active | boolean | 是否有效 |
| create_time | timestamp | 创建时间 |
| update_time | timestamp | 更新时间 |

**用途**: 支持车道级流量分析和 ETC/MTC 分流统计

---

## 表间关系

```
all_toll_84 (收费站)
    ↓ STATION_CODE
all_toll_square_84 (收费广场)
    ↓ SQUARE_CODE
all_toll_square_lane (车道)
```

**关联示例**:
```sql
-- 统计各收费站的车道数量
SELECT t.STATION_NAME,
       s.SQUARE_NAME,
       s.DIRECTION,
       COUNT(l.LANE_ID) as lane_count
FROM dim.all_toll_84 t
JOIN dim.all_toll_square_84 s ON t.STATION_CODE = s.STATION_CODE
LEFT JOIN dim.all_toll_square_lane l ON s.SQUARE_CODE = l.SQUARE_CODE
WHERE t.is_active = true
GROUP BY t.STATION_NAME, s.SQUARE_NAME, s.DIRECTION
ORDER BY t.STATION_NAME;
```

---

## 数据质量要求

1. **空间精度**: 所有 geom 字段使用 WGS84 (SRID 4326)，精度 ±5米
2. **唯一性约束**:
   - GANTRYID（门架）
   - STATION_CODE（收费站）
   - SQUARE_CODE（收费广场）
3. **状态管理**:
   - is_active = true: 当前运营中的设施
   - change_type: DELETED/MODIFIED/NEW 标识变更类型
4. **映射完整性**: 所有设施应有 DEMONSTRATION_ID 关联到演示路网

---

## 使用场景

### 1. 全路网设施统计
```sql
SELECT
  '门架' as facility_type, COUNT(*) as count FROM dim.all_gantry_84 WHERE is_active = true
UNION ALL
SELECT '收费站', COUNT(*) FROM dim.all_toll_84 WHERE is_active = true
UNION ALL
SELECT '收费广场', COUNT(*) FROM dim.all_toll_square_84 WHERE is_active = true
UNION ALL
SELECT '服务区', COUNT(*) FROM dim.all_service_84 WHERE is_active = true;
```

### 2. 空间范围查询
```sql
-- 查找成都市中心 50km 范围内的所有设施
SELECT 'gantry' as type, GANTRYNAME as name,
       ST_Distance(geom::geography, ST_SetSRID(ST_MakePoint(104.066, 30.572), 4326)::geography) as distance_m
FROM dim.all_gantry_84
WHERE ST_DWithin(geom::geography, ST_SetSRID(ST_MakePoint(104.066, 30.572), 4326)::geography, 50000)
  AND is_active = true
ORDER BY distance_m
LIMIT 10;
```

### 3. 组织架构统计
```sql
-- 按运营公司统计设施数量
SELECT COMPANY_NAME,
       COUNT(DISTINCT GANTRYID) as gantry_count,
       COUNT(DISTINCT STATION_CODE) as station_count
FROM (
  SELECT COMPANY_NAME, GANTRYID, NULL::varchar as STATION_CODE FROM dim.all_gantry_84 WHERE is_active = true
  UNION ALL
  SELECT COMPANY_NAME, NULL, STATION_CODE FROM dim.all_toll_84 WHERE is_active = true
) u
GROUP BY COMPANY_NAME
ORDER BY gantry_count DESC;
```

---

## 与 highway schema 集成

这些表格是 highway schema 基准分析的核心数据源：

```sql
-- highway.baseline_tollsquare 依赖 all_toll_square_84
-- highway.baseline_gantry_15min 依赖 all_gantry_84

-- 示例：门架流量基准计算
SELECT ag.GANTRYID, ag.GANTRYNAME,
       b.time_slot_15min,
       b.flow_p50, b.flow_p85, b.flow_p95
FROM dim.all_gantry_84 ag
JOIN highway.baseline_gantry_15min b
  ON ag.GANTRYID = b.gantry_id
WHERE ag.ROUTE_CODE = 'G4202'
  AND ag.is_active = true
  AND b.pattern_type = 'workday'
ORDER BY ag.GANTRY_STAKE, b.time_slot_15min;
```

---

## 注意事项

**重要安全提示**:
- 这些表格为只读基础数据，**禁止执行以下操作**：
  - `TRUNCATE TABLE`
  - `DROP TABLE`
  - 无 WHERE 条件的 `DELETE`
- 数据修改需通过数据管理流程审批
- 查询时优先使用 is_active = true 过滤有效记录

**性能优化建议**:
- geom 字段已建立空间索引
- 常用查询字段建议：ROUTE_CODE, DEMONSTRATION_ID, is_active
- 大范围空间查询使用 ST_DWithin 而非 ST_Distance

---

**文档版本**: v1.0
**最后更新**: 2025-10-03
**维护者**: HOMDS 项目组
