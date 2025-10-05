# 高精地图数据 (hdmap_* 系列)

**分类**: 空间数据 - 高精度地图

**数据源**: dim schema

**坐标系**: WGS84 (SRID 4326)

**几何类型**: MultiPolygon, MultiLineStringZ

**总表数**: 6

---

## 概述

hdmap_* 系列表格存储**高精度地图**（HD Map）数据，主要用于自动驾驶仿真、精确路径规划和车道级分析。这些表格提供了比标准地图更精细的道路几何信息，包括车道线、交叉口拓扑、道路标识物等。

**与 sdmap_* 系列的区别**:
- **hdmap_***: 高精度（厘米级），包含3D几何（MultiLineStringZ）、车道级细节、交叉口拓扑
- **sdmap_***: 标准精度（米级），用于宏观路网分析和可视化

---

## 表格清单

### 1. hdmap_lane
**用途**: 车道级几何数据（10,826 条记录）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | varchar | 车道唯一标识 |
| geom | geometry(MultiLineStringZ,4326) | 3D车道中心线（包含高程Z） |
| r_s_id | varchar(32) | 所属路段ID |
| rid | varchar(32) | 所属道路ID |
| category | bigint | 车道分类 |
| type | bigint | 车道类型（行车道/加速车道/减速车道等） |
| jun_id | varchar(32) | 关联交叉口ID |
| lane_no | varchar(32) | 车道编号 |
| pre_id | varchar(254) | 前驱车道ID列表（逗号分隔） |
| suc_id | varchar(254) | 后继车道ID列表（逗号分隔） |
| l_boun_id | varchar(32) | 左边界线ID |
| r_boun_id | varchar(32) | 右边界线ID |
| width | double precision | 车道宽度（米） |
| min_speed | bigint | 最低限速（km/h） |
| max_speed | bigint | 最高限速（km/h） |
| turn_list | varchar(32) | 转向列表（左转/直行/右转） |
| hd_data_ve | varchar(128) | 数据版本 |

**拓扑关系**:
- `pre_id` / `suc_id`: 构成车道连接网络
- `jun_id`: 关联到 hdmap_inter 交叉口

**样例查询**:
```sql
-- 查询某条车道的前后连接关系
SELECT id, lane_no, pre_id, suc_id, turn_list, max_speed
FROM dim.hdmap_lane
WHERE id = 'lane_id_example';

-- 统计车道类型分布
SELECT type, COUNT(*) as lane_count
FROM dim.hdmap_lane
GROUP BY type
ORDER BY lane_count DESC;
```

---

### 2. hdmap_inter
**用途**: 交叉口（路口）几何和拓扑信息（498 条记录）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | varchar | 交叉口唯一标识 |
| geom | geometry(MultiPolygon,4326) | 交叉口范围多边形 |
| jun_name | varchar(75) | 交叉口名称 |
| lng | numeric | 中心点经度 |
| lat | numeric | 中心点纬度 |
| is_signal | integer | 是否有信号灯（0=无, 1=有） |
| jun_f_type | integer | 交叉口功能类型 |
| jun_type | integer | 交叉口类型（十字/T型/环岛等） |
| ent_nub | integer | 入口数量 |
| is_corner | integer | 是否拐角 |
| hd_data_ve | varchar(128) | 数据版本 |

**用途**:
- 交通信号灯布局规划
- 交叉口通行能力分析
- 自动驾驶路径规划

**样例查询**:
```sql
-- 查询有信号灯的交叉口
SELECT id, jun_name, jun_type, ent_nub
FROM dim.hdmap_inter
WHERE is_signal = 1
ORDER BY ent_nub DESC;

-- 按交叉口类型统计
SELECT jun_type, COUNT(*) as intersection_count
FROM dim.hdmap_inter
GROUP BY jun_type;
```

---

### 3. hdmap_road_section
**用途**: 道路路段范围面（2,579 条记录）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | varchar | 路段唯一标识 |
| geom | geometry(MultiPolygon,4326) | 路段范围多边形 |
| s_id | varchar(16) | 路段短ID |
| rid | varchar(32) | 所属道路ID |
| lane_array | varchar(254) | 包含的车道ID列表 |
| z_order | numeric | 渲染层级（用于地图可视化） |
| hd_data_ve | varchar(128) | 数据版本 |

**与车道表关联**:
```sql
-- 查询某路段包含的所有车道
SELECT rs.id as section_id,
       rs.lane_array,
       COUNT(l.id) as lane_count
FROM dim.hdmap_road_section rs
LEFT JOIN dim.hdmap_lane l
  ON l.r_s_id = rs.s_id
WHERE rs.id = 'section_id_example'
GROUP BY rs.id, rs.lane_array;
```

---

### 4. hdmap_rid
**用途**: 道路（Road ID）主表

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | varchar | 道路唯一标识 |
| geom | geometry(MultiPolygon,4326) | 道路范围多边形 |
| seg_name | varchar(83) | 道路段名称 |
| width | numeric | 道路宽度（米） |
| level | varchar(16) | 道路等级 |
| type_no | integer | 道路类型编号 |
| func_no | integer | 功能等级 |
| pass_no | integer | 通行类型 |
| overlap | integer | 是否立交 |
| median | integer | 是否有中央隔离带 |
| walkway | integer | 是否有人行道 |
| fork | integer | 是否分叉 |
| lane_cnt | integer | 车道数 |
| lane_cnt_s | integer | 起点车道数 |
| lane_cnt_e | integer | 终点车道数 |
| max_speed | integer | 最高限速 |
| min_speed | integer | 最低限速 |
| start_o_id | varchar(32) | 起点对象ID |
| start_o_tp | varchar(16) | 起点对象类型 |
| end_o_id | varchar(32) | 终点对象ID |
| end_o_tp | varchar(16) | 终点对象类型 |
| p_start_ju | varchar(32) | 起点交叉口 |
| p_end_jun | varchar(32) | 终点交叉口 |

**用途**:
- 道路等级划分
- 限速管理
- 道路拓扑分析

---

### 5. hdmap_road_object
**用途**: 道路标识物（路牌、标志、标线等）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | varchar | 标识物唯一ID |
| geom | geometry | 空间位置 |
| object_type | varchar | 标识物类型（路牌/标线/信号灯等） |
| rid | varchar(32) | 所属道路ID |
| lane_id | varchar(32) | 所属车道ID |

**用途**: 交通标志识别、自动驾驶感知训练

---

### 6. hdmap_road_object_text
**用途**: 道路标识物文本信息（路牌文字、方向指示等）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| id | varchar | 文本标识物ID |
| object_id | varchar | 关联 hdmap_road_object.id |
| text_content | varchar | 文本内容 |
| language | varchar | 语言（中文/英文） |

**关联查询**:
```sql
-- 查询路牌及其文字内容
SELECT o.id, o.object_type,
       t.text_content, t.language
FROM dim.hdmap_road_object o
LEFT JOIN dim.hdmap_road_object_text t
  ON o.id = t.object_id
WHERE o.object_type = 'sign_board';
```

---

## 数据拓扑关系

```
hdmap_rid (道路)
    ↓ rid
hdmap_road_section (路段)
    ↓ s_id
hdmap_lane (车道)
    ↓ jun_id
hdmap_inter (交叉口)

hdmap_lane (车道)
    ↓ pre_id / suc_id
hdmap_lane (前后继车道)
```

**核心关联**:
1. **道路→路段→车道**: `hdmap_rid.id` → `hdmap_road_section.rid` → `hdmap_lane.r_s_id`
2. **车道拓扑**: `hdmap_lane.pre_id` / `suc_id` 构成有向图
3. **交叉口连接**: `hdmap_lane.jun_id` → `hdmap_inter.id`

---

## 使用场景

### 1. 车道级路径规划
```sql
-- 使用车道连接关系进行路径搜索（需递归CTE）
WITH RECURSIVE lane_path AS (
  -- 起点车道
  SELECT id, suc_id, 1 as depth, ARRAY[id] as path
  FROM dim.hdmap_lane
  WHERE id = 'start_lane_id'

  UNION ALL

  -- 递归查找后继车道
  SELECT l.id, l.suc_id, p.depth + 1,
         p.path || l.id
  FROM dim.hdmap_lane l
  JOIN lane_path p
    ON l.id = ANY(string_to_array(p.suc_id, ','))
  WHERE l.id <> ALL(p.path) AND p.depth < 10
)
SELECT * FROM lane_path;
```

### 2. 交叉口通行能力分析
```sql
-- 统计各交叉口的进出车道数
SELECT i.id, i.jun_name, i.jun_type,
       COUNT(DISTINCT l.id) as total_lanes,
       COUNT(DISTINCT CASE WHEN l.turn_list LIKE '%左转%' THEN l.id END) as left_turn_lanes,
       COUNT(DISTINCT CASE WHEN l.turn_list LIKE '%直行%' THEN l.id END) as straight_lanes,
       COUNT(DISTINCT CASE WHEN l.turn_list LIKE '%右转%' THEN l.id END) as right_turn_lanes
FROM dim.hdmap_inter i
LEFT JOIN dim.hdmap_lane l ON l.jun_id = i.id
GROUP BY i.id, i.jun_name, i.jun_type
ORDER BY total_lanes DESC;
```

### 3. 限速区域分析
```sql
-- 按限速等级统计车道长度
SELECT max_speed,
       COUNT(*) as lane_count,
       SUM(ST_Length(geom::geography)) / 1000 as total_length_km
FROM dim.hdmap_lane
WHERE max_speed IS NOT NULL
GROUP BY max_speed
ORDER BY max_speed;
```

### 4. 3D车道高程分析
```sql
-- 提取车道Z值（高程）范围
SELECT id, lane_no,
       ST_ZMin(geom) as min_elevation_m,
       ST_ZMax(geom) as max_elevation_m,
       ST_ZMax(geom) - ST_ZMin(geom) as elevation_change_m
FROM dim.hdmap_lane
WHERE ST_ZMax(geom) - ST_ZMin(geom) > 10  -- 高程变化 > 10米
ORDER BY elevation_change_m DESC;
```

---

## 数据质量要求

1. **空间精度**: 厘米级（±0.1米）
2. **拓扑完整性**:
   - 车道 pre_id/suc_id 必须形成连通图
   - jun_id 必须指向有效的 hdmap_inter.id
3. **几何有效性**:
   - 使用 `ST_IsValid(geom)` 检查
   - MultiLineStringZ 必须包含Z值
4. **版本一致性**: 同一批数据的 hd_data_ve 应相同

---

## 与仿真路网集成

高精地图数据可与 dim.sim_network_* 仿真路网映射：

```sql
-- 示例：将高精地图车道映射到仿真边
SELECT hl.id as hd_lane_id,
       hl.lane_no,
       se.edge_id as sim_edge_id,
       ST_Distance(hl.geom::geography, se.geom::geography) as distance_m
FROM dim.hdmap_lane hl
CROSS JOIN LATERAL (
  SELECT edge_id, geom
  FROM dim.sim_network_edges
  ORDER BY hl.geom <-> geom
  LIMIT 1
) se
WHERE ST_DWithin(hl.geom::geography, se.geom::geography, 50);
```

---

## 注意事项

**性能优化**:
- 空间查询优先使用 `<->` 距离排序算子
- 大范围查询使用 ST_DWithin 而非 ST_Distance
- 递归车道路径查询建议限制深度（depth < 20）

**数据安全**:
- 只读数据，禁止修改
- 高精地图数据可能包含商业敏感信息

**应用限制**:
- 主要用于仿真和分析，不直接用于生产导航
- Z值（高程）数据可能不完整，使用前需验证

---

**文档版本**: v1.0
**最后更新**: 2025-10-03
**维护者**: HOMDS 项目组
