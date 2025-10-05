# 标准地图数据 (sdmap_* 系列)

**分类**: 空间数据 - 标准地图

**数据源**: dim schema

**坐标系**: WGS84 (SRID 4326)

**几何类型**: Point, LineString

**总表数**: 7

---

## 概述

sdmap_* 系列表格存储**标准精度地图**（Standard Map）数据，用于GIS可视化、宏观路网分析和基础设施位置查询。这些表格提供米级精度的空间数据，适合大范围路网分析和地图展示。

**与 hdmap_* 系列的区别**:
- **sdmap_***: 标准精度（米级），Point/LineString几何，用于宏观分析
- **hdmap_***: 高精度（厘米级），包含3D几何和车道级细节，用于仿真

**与 all_* 系列的关系**:
- **sdmap_***: 纯空间数据层，轻量级
- **all_***: 完整业务数据，包含组织架构、状态管理等字段

---

## 表格清单

### 1. sdmap_gantry_84
**用途**: G4202 及周边路网门架空间位置数据

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | PostGIS 空间点 |
| route_code | varchar | 路线编码 |
| route_name | varchar | 路线名称 |
| section_name | varchar | 路段名称 |
| gantry_ID | varchar | 门架ID |
| gantry_name | varchar | 门架名称 |
| lng_ori | double precision | 原始经度 |
| lat_ori | double precision | 原始纬度 |
| lng_84 | double precision | WGS84经度 |
| lat_84 | double precision | WGS84纬度 |
| lng_02 | double precision | GCJ02经度（火星坐标） |
| lat_02 | double precision | GCJ02纬度 |
| company_name | varchar | 运营公司 |
| gantry_stake | double precision | 桩号 |
| layer | varchar | 地图图层标识 |

**用途**:
- GIS 地图门架标注
- 空间查询和缓冲区分析
- 路线可视化

---

### 2. sdmap_toll_84
**用途**: 收费站空间位置数据

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | 空间点 |
| station_code | varchar | 收费站编码 |
| station_name | varchar | 收费站名称 |
| route_code | varchar | 路线编码 |
| lng_84 | double precision | WGS84经度 |
| lat_84 | double precision | WGS84纬度 |
| tgm_stake | double precision | 桩号 |
| layer | varchar | 地图图层 |

**与 all_toll_84 的关联**:
```sql
-- 通过 station_code 关联获取完整信息
SELECT s.geom, s.station_name,
       a.GROUP_NAME, a.UNIT_NAME, a.is_active
FROM dim.sdmap_toll_84 s
LEFT JOIN dim.all_toll_84 a
  ON s.station_code = a.STATION_CODE;
```

---

### 3. sdmap_toll_square_84
**用途**: 收费广场（进出口）空间位置数据

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | 空间点 |
| square_code | varchar | 收费广场编码 |
| square_name | varchar | 收费广场名称 |
| station_code | varchar | 所属收费站编码 |
| direction | varchar | 方向（entrance/exit） |
| lng_84 | double precision | WGS84经度 |
| lat_84 | double precision | WGS84纬度 |
| layer | varchar | 地图图层 |

**用途**: OD分析起终点标注、进出口流量可视化

---

### 4. sdmap_service_84
**用途**: 服务区空间位置数据

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | 空间点 |
| service_area_code | varchar | 服务区编码 |
| service_area_name | varchar | 服务区名称 |
| route_code | varchar | 路线编码 |
| lng_84 | double precision | WGS84经度 |
| lat_84 | double precision | WGS84纬度 |
| szm_stake | double precision | 桩号 |
| layer | varchar | 地图图层 |

**用途**: 服务区分布分析、设施覆盖评估

---

### 5. sdmap_sensor_84
**用途**: 传感器（检测器）空间位置数据

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | 空间点 |
| sensor_id | varchar | 传感器ID |
| sensor_type | varchar | 传感器类型（流量/速度/气象等） |
| route_code | varchar | 路线编码 |
| lng_84 | double precision | WGS84经度 |
| lat_84 | double precision | WGS84纬度 |
| layer | varchar | 地图图层 |

**用途**: 传感器覆盖分析、监测网络规划

---

### 6. sdmap_control_84
**用途**: 控制点（信号灯、可变情报板等）空间位置数据

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(Point,4326) | 空间点 |
| control_id | varchar | 控制点ID |
| control_type | varchar | 控制类型 |
| route_code | varchar | 路线编码 |
| lng_84 | double precision | WGS84经度 |
| lat_84 | double precision | WGS84纬度 |
| layer | varchar | 地图图层 |

**用途**: 交通管控设施布局、智能交通系统规划

---

### 7. sdmap_Simulation_network — lines
**用途**: 仿真路网线要素（8,437 条记录）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | integer | 主键 |
| geom | geometry(LineString,4326) | 路网线几何 |
| edge_id | varchar | 仿真边ID |
| route_code | varchar | 路线编码 |
| section_code | varchar | 路段编码 |
| length | double precision | 长度（米） |
| from_junction | varchar | 起点路口 |
| to_junction | varchar | 终点路口 |
| type | varchar | 边类型 |
| layer | varchar | 地图图层 |

**与 sim_network_edges 的关系**:
- **sdmap_Simulation_network — lines**: 用于地图可视化的线要素
- **sim_network_edges**: 完整的仿真路网拓扑数据（包含lanes、priority等）

**样例查询**:
```sql
-- 查询 G4202 路网线要素
SELECT edge_id, route_code, length,
       from_junction, to_junction
FROM "dim"."sdmap_Simulation_network — lines"
WHERE route_code = 'G4202'
ORDER BY edge_id;

-- 统计各路线的路网长度
SELECT route_code,
       COUNT(*) as edge_count,
       SUM(length) / 1000 as total_length_km
FROM "dim"."sdmap_Simulation_network — lines"
GROUP BY route_code
ORDER BY total_length_km DESC;
```

---

## 使用场景

### 1. GIS 可视化
```sql
-- 生成 GeoJSON 用于地图展示
SELECT jsonb_build_object(
  'type', 'FeatureCollection',
  'features', jsonb_agg(
    jsonb_build_object(
      'type', 'Feature',
      'geometry', ST_AsGeoJSON(geom)::jsonb,
      'properties', jsonb_build_object(
        'gantry_id', gantry_ID,
        'gantry_name', gantry_name,
        'route_code', route_code
      )
    )
  )
) as geojson
FROM dim.sdmap_gantry_84
WHERE route_code = 'G4202';
```

### 2. 空间缓冲区分析
```sql
-- 查找某个门架 5km 范围内的所有收费站
SELECT t.station_name,
       ST_Distance(t.geom::geography, g.geom::geography) as distance_m
FROM dim.sdmap_toll_84 t
CROSS JOIN (
  SELECT geom FROM dim.sdmap_gantry_84 WHERE gantry_ID = 'G420151001000110010'
) g
WHERE ST_DWithin(t.geom::geography, g.geom::geography, 5000)
ORDER BY distance_m;
```

### 3. 多设施联合展示
```sql
-- 合并所有设施类型为统一图层
SELECT 'gantry' as facility_type, gantry_ID as facility_id, gantry_name as name, geom
FROM dim.sdmap_gantry_84
UNION ALL
SELECT 'toll_station', station_code, station_name, geom
FROM dim.sdmap_toll_84
UNION ALL
SELECT 'service_area', service_area_code, service_area_name, geom
FROM dim.sdmap_service_84
UNION ALL
SELECT 'sensor', sensor_id, sensor_type::varchar, geom
FROM dim.sdmap_sensor_84;
```

### 4. 路网密度分析
```sql
-- 计算每个路段的路网密度（单位面积的边数）
WITH grid AS (
  SELECT (ST_SquareGrid(0.01, ST_SetSRID(ST_MakeEnvelope(103.5, 30.3, 104.5, 31.0), 4326))).*
)
SELECT grid.geom,
       COUNT(l.id) as edge_count,
       SUM(l.length) / 1000 as total_length_km
FROM grid
LEFT JOIN "dim"."sdmap_Simulation_network — lines" l
  ON ST_Intersects(grid.geom, l.geom)
GROUP BY grid.geom
HAVING COUNT(l.id) > 0;
```

---

## 坐标系统说明

sdmap_* 表格提供三种坐标系统：

| 坐标字段 | 坐标系 | 说明 |
|---------|-------|------|
| lng_ori / lat_ori | 原始坐标 | 数据源原始坐标（可能是GCJ02或其他） |
| lng_84 / lat_84 | WGS84 | GPS标准坐标，PostGIS geom 使用此坐标 |
| lng_02 / lat_02 | GCJ02 | 火星坐标系（用于国内地图API） |

**使用建议**:
- PostgreSQL 空间查询：使用 `geom` 字段（WGS84）
- 高德/腾讯地图展示：使用 `lng_02/lat_02` （GCJ02）
- Google Maps/OpenStreetMap：使用 `lng_84/lat_84` （WGS84）

**坐标转换示例**:
```sql
-- WGS84 → GCJ02 (需要转换函数)
-- 注意：PostgreSQL 需安装坐标转换扩展或使用应用层转换
SELECT gantry_ID,
       lng_84, lat_84,  -- WGS84
       lng_02, lat_02   -- GCJ02（已预转换）
FROM dim.sdmap_gantry_84;
```

---

## 与其他 schema 集成

### 1. 与 all_* 系列关联
```sql
-- 获取门架空间位置 + 完整业务信息
SELECT s.geom, s.gantry_ID,
       a.GANTRYNAME, a.ROUTE_CODE, a.DEMONSTRATION_ID, a.is_active
FROM dim.sdmap_gantry_84 s
LEFT JOIN dim.all_gantry_84 a
  ON s.gantry_ID = a.GANTRYID;
```

### 2. 与 sim_network_* 关联
```sql
-- 将地图线要素关联到仿真边
SELECT sl.edge_id, sl.geom as map_geom,
       se.from_junction, se.to_junction, se.priority
FROM "dim"."sdmap_Simulation_network — lines" sl
LEFT JOIN dim.sim_network_edges se
  ON sl.edge_id = se.edge_id;
```

### 3. 与 highway schema 流量数据关联
```sql
-- 在地图上展示门架流量基准
SELECT sg.geom, sg.gantry_ID, sg.gantry_name,
       hb.time_slot_15min, hb.flow_p85, hb.flow_p95
FROM dim.sdmap_gantry_84 sg
JOIN highway.baseline_gantry_15min hb
  ON sg.gantry_ID = hb.gantry_id
WHERE hb.pattern_type = 'workday'
  AND hb.time_slot_15min BETWEEN '08:00' AND '09:00'
ORDER BY hb.flow_p95 DESC;
```

---

## 图层管理

sdmap_* 表格包含 `layer` 字段用于地图图层控制：

**典型图层值**:
- `gantry_layer` - 门架图层
- `toll_station_layer` - 收费站图层
- `service_area_layer` - 服务区图层
- `network_layer` - 路网图层

**图层过滤示例**:
```sql
-- 按图层查询
SELECT * FROM dim.sdmap_gantry_84
WHERE layer = 'gantry_layer';

-- 多图层联合查询
SELECT facility_type, COUNT(*)
FROM (
  SELECT 'gantry' as facility_type, layer FROM dim.sdmap_gantry_84
  UNION ALL
  SELECT 'toll', layer FROM dim.sdmap_toll_84
  UNION ALL
  SELECT 'service', layer FROM dim.sdmap_service_84
) u
GROUP BY facility_type;
```

---

## 数据质量要求

1. **空间精度**: 米级（±5米）
2. **坐标一致性**:
   - geom 字段必须使用 lng_84/lat_84 构建
   - 坐标转换准确性误差 < 10米
3. **几何有效性**: 使用 `ST_IsValid(geom)` 验证
4. **编码唯一性**: gantry_ID, station_code 等应唯一

---

## 注意事项

**性能优化**:
- 所有 geom 字段已建立空间索引（GIST）
- 大范围查询使用 `ST_DWithin` 而非 `ST_Distance`
- 图层字段建议建立 B-tree 索引

**数据更新**:
- sdmap_* 为静态空间数据，随基础设施变更更新
- 更新频率：季度或半年度

**坐标系注意**:
- 不要混用不同坐标系的经纬度
- 国内地图服务（高德/腾讯）需要使用 GCJ02
- GPS设备和国际地图使用 WGS84

---

**文档版本**: v1.0
**最后更新**: 2025-10-03
**维护者**: HOMDS 项目组
