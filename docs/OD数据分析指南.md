# OD数据分析指南

**版本**: v0.7.0
**创建日期**: 2025-10-06
**状态**: ✅ 生产就绪

---

## 📋 目录

1. [快速开始](#快速开始)
2. [数据架构](#数据架构)
3. [核心概念](#核心概念)
4. [常用分析查询](#常用分析查询)
5. [SUMO vs 通行时间法](#sumo-vs-通行时间法)
6. [性能优化建议](#性能优化建议)
7. [故障排查](#故障排查)

---

## 快速开始

### 查看Top-20 OD对

```sql
SELECT
    priority_rank,
    origin_id,
    destination_id,
    ROUND(total_flow, 0) as total_flow,
    distance_km,
    distance_source,
    ROUND(avg_travel_time, 1) as avg_time_min
FROM highway.v_od_analysis_full
ORDER BY priority_rank
LIMIT 20;
```

### 检查数据覆盖情况

```sql
SELECT
    COUNT(*) as total_od_pairs,
    COUNT(CASE WHEN distance_km IS NOT NULL THEN 1 END) as with_distance,
    COUNT(CASE WHEN sumo_distance_km IS NOT NULL THEN 1 END) as with_sumo_distance,
    ROUND(COUNT(CASE WHEN distance_km IS NOT NULL THEN 1 END) * 100.0 / COUNT(*), 1) || '%' as distance_coverage
FROM highway.od_route_distance;
```

**当前状态**（2025-10-06）：
- 总OD对：3,000
- 有距离数据：3,000 (100%)
- 有SUMO精确距离：2,659 (88.6%)

---

## 数据架构

### 数据流图

```
baseline.baseflow_pattern_od (6.1M记录, 51,988个唯一OD对)
  ↓ 按SUM(mean)降序排序
highway.v_top3000_od_pairs (3,000个OD对, 95.7%流量覆盖)
  ↓ 提取OD对
highway.od_route_distance (3,000条记录, 1.1 MB)
  ├─ sumo_distance_km (SUMO精确距离)
  └─ time_based_distance_km (通行时间反推距离)
  ↓ JOIN组合
highway.v_od_analysis_full (完整分析视图)
```

### 核心对象

#### 1. 数据源：baseline.baseflow_pattern_od

**描述**: 从数据仓库导入的OD流量基准数据

**规模**: 6,154,606条记录，51,988个唯一OD对

**主键**: (origin_id, destination_id, pattern_type, hour, batch_id)

**关键字段**:
```sql
- origin_id, destination_id  -- OD对标识
- pattern_type               -- workday/weekend/holiday_nofree
- hour                       -- 0-23小时
- batch_id                   -- 批次标识（14个批次）
- mean                       -- 平均流量
- avg_travel_time            -- 平均通行时间（分钟）
```

**注意**:
- 同一OD对可能有多个`od_type_combination`（如tollsquare-gantry vs gantry-gantry）
- 筛选Top-3000时已使用DISTINCT ON去重，保留流量最高的类型

#### 2. 筛选视图：highway.v_top3000_od_pairs

**用途**: 从51,988个OD对中筛选Top-3000

**筛选逻辑**:
```sql
-- 1. 按类型聚合流量
GROUP BY origin_id, destination_id, od_type_combination

-- 2. 每个OD对选择流量最高的类型（去重）
SELECT DISTINCT ON (origin_id, destination_id)
    ...
ORDER BY origin_id, destination_id, total_flow DESC

-- 3. 按总流量排序
ROW_NUMBER() OVER (ORDER BY total_flow DESC) as priority_rank

-- 4. 取前3000
WHERE flow_rank <= 3000
```

**关键指标**:
- `total_flow = SUM(mean)` - 所有pattern×hour×batch的累加流量
- `priority_rank` - 流量排名（1=最高）
- `avg_travel_time` - 平均通行时间（跨所有批次和pattern）

#### 3. 距离表：highway.od_route_distance

**用途**: 存储Top-3000 OD对的距离信息（轻量级，仅3000条）

**字段说明**:
```sql
-- OD标识
origin_id, destination_id, priority_rank

-- SUMO精确距离（基于路网拓扑）
sumo_distance_km        -- Dijkstra最短路径距离
sumo_edge_count         -- 路径包含的边缘数
sumo_edges             -- 完整边缘序列（JSONB）
sumo_calculated_at     -- 计算时间

-- 通行时间反推距离（包含延误）
time_based_distance_km  -- (avg_travel_time/60) × 100km/h
time_based_calculated_at

-- 元数据
is_top_3000            -- 是否在Top-3000
```

**当前数据量**: 3,000条，1.1 MB

#### 4. 混合策略视图：highway.v_od_distance_hybrid

**用途**: 优先使用SUMO距离，回退到通行时间法

```sql
COALESCE(sumo_distance_km, time_based_distance_km) as best_distance_km
```

**distance_source字段**:
- `'sumo'` - 使用SUMO精确距离
- `'time_based'` - 使用通行时间反推距离
- `'none'` - 无距离数据

#### 5. 完整分析视图：highway.v_od_analysis_full

**用途**: 整合流量统计、距离信息、拥堵指数

**关键计算字段**:
```sql
-- 距离（混合策略）
distance_km = COALESCE(sumo_distance_km, time_based_distance_km)

-- 实际平均速度（仅当有SUMO距离时）
actual_avg_speed_kmh = sumo_distance_km / (avg_travel_time / 60)

-- 拥堵指数 = 实际通行时间 / 自由流通行时间
congestion_index = avg_travel_time / ((sumo_distance_km / 100) × 60)
```

**拥堵指数（Congestion Index）详细说明**:

**公式解析**:
- **分子**: `avg_travel_time` - 实际平均通行时间（分钟）
- **分母**: `(sumo_distance_km / 100) × 60` - 自由流通行时间（分钟）
  - `sumo_distance_km / 100` = 按100 km/h计算的小时数
  - `× 60` = 转换为分钟
- **结果**: 拥堵指数 = 实际时间是自由流时间的倍数

**判断标准与实际速度**:
| 拥堵指数 | 状态 | 实际速度范围 | 说明 |
|---------|------|-------------|------|
| < 1.0 | 数据异常 | > 100 km/h | 实际速度超过假设的自由流速度 |
| 1.0 - 1.2 | 正常/轻微拥堵 | 83 - 100 km/h | 接近自由流状态 |
| 1.2 - 1.5 | 中度拥堵 | 67 - 83 km/h | 速度下降17-33% |
| 1.5 - 2.0 | 严重拥堵 | 50 - 67 km/h | 速度下降33-50% |
| > 2.0 | 极度拥堵 | < 50 km/h | 速度下降50%以上 |

**计算示例**:
```sql
-- 案例1: 中度拥堵
SUMO距离: 30 km
实际通行时间: 25 分钟
自由流时间: (30/100) × 60 = 18 分钟
拥堵指数: 25 / 18 = 1.39
实际速度: 30 / (25/60) = 72 km/h

-- 案例2: 严重拥堵
SUMO距离: 50 km
实际通行时间: 60 分钟
自由流时间: (50/100) × 60 = 30 分钟
拥堵指数: 60 / 30 = 2.0
实际速度: 50 / (60/60) = 50 km/h
```

**重要限制**:
- ⚠️ **仅2659个OD对有拥堵指数**: 需要SUMO距离数据（88.6%覆盖率）
- ⚠️ **自由流速度假设100 km/h**: 城市路段、山区路段可能不适用
- ⚠️ **包含所有延误**: 收费站、服务区、实际拥堵均计入

---

## 核心概念

### 1. 什么是Top-3000？

**定义**: 按总流量（`SUM(mean)`）降序排序的前3000个OD对

**计算逻辑**:
```sql
total_flow = SUM(mean)  -- 累加所有记录的mean值

其中每条记录代表：
mean = 该OD对在(pattern_type, hour, batch_id)组合下的平均流量
```

**示例（排名#1的OD对）**:
```
OD对: G42015100100501020 → G420151001001020010
记录数: 912条 (3种pattern × 24小时 × 14批次 - 部分缺失)

分解：
├─ workday:      24小时 × 14批次 ≈ 8,766,368
├─ weekend:      24小时 × 14批次 ≈ 3,414,562
└─ holiday_nofree: 24小时 × 14批次 ≈ 1,244,680
                          总计 (total_flow) = 13,425,610
```

**为什么是3000个？**
- 51,988个OD对太多，无法全部计算SUMO距离
- Top-3000覆盖95.70%的总流量（高价值筛选）
- 仅占5.77%的OD对，但涵盖绝大部分流量

### 2. SUM(mean)是什么？

**mean字段**: baseline.baseflow_pattern_od表中的平均流量字段

**SUM(mean)**: 对某OD对所有记录的mean值求和

**不是实际车流量**: total_flow是一个综合指标，用于相对排序，反映：
- 不同时段（24小时）
- 不同模式（工作日/周末/节假日）
- 多个批次（14个观测周期）

的累计平均流量。

**如何理解真实流量**？查看特定场景：
```sql
SELECT
    pattern_type,
    hour,
    AVG(mean) as avg_flow,
    AVG(p85) as p85_flow
FROM baseline.baseflow_pattern_od
WHERE origin_id = 'XXX' AND destination_id = 'YYY'
GROUP BY pattern_type, hour
ORDER BY pattern_type, hour;
```

### 3. 距离计算方法对比

#### 方法1: 通行时间反推法（time_based）

**公式**: `distance_km = (avg_travel_time / 60) × 100`

**假设**:
- 平均速度100 km/h
- 通行时间包含所有延误

**优点**:
- ✅ 99.5%成功率（2986/3000有avg_travel_time），作为SUMO失败时的有效回退方案
- ✅ 反映实际运营状况（含拥堵）

**缺点**:
- ❌ 距离有一定高估（SUMO失败OD对平均48.85 km，比全量SUMO平均27.21 km高79.5%）
- ❌ 包含非行驶时间（收费站、服务区）

**适用场景**:
- 作为备选方案（SUMO无法计算时）
- 拥堵时间分析（结合SUMO距离计算拥堵指数）

#### 方法4: SUMO duarouter（sumo）

**原理**: 基于SUMO路网文件，使用Dijkstra算法计算最短路径

**数据源**:
- 路网文件: `input/sichuan202508v7.net.xml` (21,106条边缘)
- TAZ文件: `input/TAZ_6.add.xml` (536个TAZ)

**优点**:
- ✅ 精确几何距离（基于路网拓扑）
- ✅ 提供完整路径（边缘序列）
- ✅ 可在SUMO-GUI中可视化验证

**缺点**:
- ⚠️ 需要TAZ映射（成功率88.6%，2659/3000）
- ⚠️ 计算耗时（3000个OD约1小时，29批次）
- ⚠️ 仅提供最短路径（可能与实际不符）

**适用场景**:
- 精确路径分析
- 拥堵指数计算（SUMO距离 + 实际通行时间）
- 路网验证

#### 混合策略（推荐）

```sql
best_distance_km = COALESCE(sumo_distance_km, time_based_distance_km)
```

**逻辑**: 优先使用SUMO精确距离，无SUMO时回退到通行时间法

**实际对比（Top-3000统计数据）**:
| 指标 | SUMO (2659个) | 通行时间法 (341个) | 说明 |
|------|------|-----------|------|
| 平均距离 | 27.21 km | 48.85 km | 时间法高估79.5% |
| 最小值 | 0.14 km | 9.60 km | - |
| 最大值 | 532.52 km | 140.47 km | - |
| 成功率 | 88.6% | 11.4%(回退) | 混合策略100%覆盖 |

**关键发现**: 时间法作为SUMO失败时的回退方案（11.4%的OD对），原因是通行时间包含：
- 收费站排队时间
- 服务区停留时间
- 其他非行驶延误

---

## 常用分析查询

### 1. 流量分析

#### Top-N高流量OD对

```sql
SELECT * FROM highway.v_od_analysis_full
ORDER BY total_flow DESC
LIMIT 50;
```

#### 流量分布统计

```sql
WITH flow_ranges AS (
    SELECT
        CASE
            WHEN total_flow >= 10000000 THEN '>=1000万'
            WHEN total_flow >= 5000000 THEN '500-1000万'
            WHEN total_flow >= 1000000 THEN '100-500万'
            WHEN total_flow >= 100000 THEN '10-100万'
            ELSE '<10万'
        END as flow_range,
        COUNT(*) as od_count
    FROM highway.v_od_analysis_full
    GROUP BY flow_range
)
SELECT * FROM flow_ranges
ORDER BY
    CASE flow_range
        WHEN '>=1000万' THEN 1
        WHEN '500-1000万' THEN 2
        WHEN '100-500万' THEN 3
        WHEN '10-100万' THEN 4
        ELSE 5
    END;
```

### 2. 距离分析

#### 长距离OD对（>50km）

```sql
SELECT * FROM highway.v_od_analysis_full
WHERE distance_km > 50
ORDER BY distance_km DESC;
```

#### 距离分段统计

```sql
SELECT
    CASE
        WHEN distance_km < 5 THEN '0-5km'
        WHEN distance_km < 10 THEN '5-10km'
        WHEN distance_km < 20 THEN '10-20km'
        WHEN distance_km < 50 THEN '20-50km'
        ELSE '>50km'
    END as distance_range,
    COUNT(*) as od_count,
    ROUND(AVG(total_flow), 0) as avg_flow
FROM highway.v_od_analysis_full
WHERE distance_km IS NOT NULL
GROUP BY distance_range
ORDER BY
    CASE distance_range
        WHEN '0-5km' THEN 1
        WHEN '5-10km' THEN 2
        WHEN '10-20km' THEN 3
        WHEN '20-50km' THEN 4
        ELSE 5
    END;
```

### 3. 拥堵分析

#### 最拥堵的OD对

```sql
SELECT
    priority_rank,
    origin_id,
    destination_id,
    distance_km,
    ROUND(avg_travel_time, 1) as avg_time_min,
    ROUND(actual_avg_speed_kmh, 1) as actual_speed,
    ROUND(congestion_index, 2) as congestion_idx
FROM highway.v_od_analysis_full
WHERE congestion_index IS NOT NULL
ORDER BY congestion_index DESC
LIMIT 30;
```

#### 拥堵程度分布

```sql
SELECT
    CASE
        WHEN congestion_index < 1.0 THEN '异常（超速）'
        WHEN congestion_index < 1.2 THEN '正常/轻微拥堵'
        WHEN congestion_index < 1.5 THEN '中度拥堵'
        ELSE '严重拥堵'
    END as congestion_level,
    COUNT(*) as od_count,
    ROUND(AVG(actual_avg_speed_kmh), 1) as avg_speed
FROM highway.v_od_analysis_full
WHERE congestion_index IS NOT NULL
GROUP BY congestion_level
ORDER BY
    CASE congestion_level
        WHEN '异常（超速）' THEN 1
        WHEN '正常/轻微拥堵' THEN 2
        WHEN '中度拥堵' THEN 3
        ELSE 4
    END;
```

### 4. 组合条件筛选

#### 高流量+长距离+拥堵

```sql
SELECT
    priority_rank,
    origin_id,
    destination_id,
    ROUND(total_flow, 0) as flow,
    ROUND(distance_km, 1) as dist_km,
    ROUND(avg_travel_time, 1) as time_min,
    ROUND(congestion_index, 2) as cong_idx
FROM highway.v_od_analysis_full
WHERE total_flow > 1000000      -- 流量>100万
  AND distance_km > 20          -- 距离>20km
  AND congestion_index > 1.2    -- 中度以上拥堵
ORDER BY total_flow DESC;
```

#### 短途高频OD对

```sql
SELECT * FROM highway.v_od_analysis_full
WHERE distance_km < 10          -- 短途<10km
  AND total_flow > 500000       -- 高流量>50万
ORDER BY total_flow DESC;
```

### 5. SUMO路径分析

#### 查看SUMO路径详情

```sql
SELECT
    origin_id,
    destination_id,
    sumo_distance_km,
    sumo_edge_count,
    sumo_edges  -- JSONB数组，包含完整边缘序列
FROM highway.od_route_distance
WHERE sumo_distance_km IS NOT NULL
  AND priority_rank <= 10
ORDER BY priority_rank;
```

#### SUMO vs 通行时间法对比

```sql
SELECT
    priority_rank,
    origin_id,
    destination_id,
    sumo_distance_km,
    time_based_distance_km,
    ROUND((time_based_distance_km - sumo_distance_km) / NULLIF(sumo_distance_km, 0) * 100, 1) as diff_pct,
    distance_source
FROM highway.od_route_distance
WHERE sumo_distance_km IS NOT NULL
  AND time_based_distance_km IS NOT NULL
ORDER BY ABS((time_based_distance_km - sumo_distance_km) / NULLIF(sumo_distance_km, 0)) DESC
LIMIT 20;
```

### 6. 时空特征分析

#### 按时段查看流量模式

```sql
SELECT
    hour,
    pattern_type,
    COUNT(DISTINCT origin_id || '_' || destination_id) as od_count,
    ROUND(AVG(mean), 2) as avg_flow,
    ROUND(AVG(p85), 2) as p85_flow
FROM baseline.baseflow_pattern_od
WHERE (origin_id, destination_id) IN (
    SELECT origin_id, destination_id
    FROM highway.v_top3000_od_pairs
    WHERE priority_rank <= 100
)
GROUP BY hour, pattern_type
ORDER BY pattern_type, hour;
```

#### 工作日vs周末对比

```sql
WITH workday AS (
    SELECT origin_id, destination_id, AVG(mean) as avg_flow
    FROM baseline.baseflow_pattern_od
    WHERE pattern_type = 'workday'
    GROUP BY origin_id, destination_id
),
weekend AS (
    SELECT origin_id, destination_id, AVG(mean) as avg_flow
    FROM baseline.baseflow_pattern_od
    WHERE pattern_type = 'weekend'
    GROUP BY origin_id, destination_id
)
SELECT
    w.origin_id,
    w.destination_id,
    ROUND(w.avg_flow, 0) as workday_flow,
    ROUND(we.avg_flow, 0) as weekend_flow,
    ROUND((w.avg_flow - we.avg_flow) / NULLIF(we.avg_flow, 0) * 100, 1) as diff_pct
FROM workday w
JOIN weekend we ON w.origin_id = we.origin_id AND w.destination_id = we.destination_id
WHERE (w.origin_id, w.destination_id) IN (
    SELECT origin_id, destination_id
    FROM highway.v_top3000_od_pairs
    WHERE priority_rank <= 50
)
ORDER BY ABS((w.avg_flow - we.avg_flow) / NULLIF(we.avg_flow, 0)) DESC
LIMIT 20;
```

---
## SUMO vs 通行时间法

### 对比总结（基于Top-3000实测数据）

| 维度 | SUMO duarouter | 通行时间反推法 |
|------|----------------|---------------|
| **平均距离** | 27.21 km | 48.85 km (仅341个回退值) |
| **计算原理** | Dijkstra最短路径 | (时间/60)×100 |
| **成功率** | 88.6% (2659/3000) | 11.4% (341/3000, 回退) |
| **精确度** | 高（路网拓扑） | 中（作为回退方案） |
| **计算时间** | ~1小时/3000对 (29批次) | 即时 |
| **包含因素** | 纯几何距离 | 行驶+延误时间 |

### 典型案例对比

#### 案例1: 短途高估（排名#1）
```
OD对: G42015100100501020 → G420151001001020010
SUMO距离: 4.40 km
通行时间距离: 8.03 km
差异: +82.5%
实际速度: 54.8 km/h（基于SUMO距离）

分析: 通行时间4.82分钟包含收费站延误
```

#### 案例2: 极端高估（排名#2）
```
OD对: G000551005003720010 → G420151001001020010
SUMO距离: 8.09 km
通行时间距离: 17.32 km
差异: +114.1%
实际速度: 46.7 km/h

分析: 通行时间10.39分钟，可能包含服务区停留
```

#### 案例3: 相对准确（排名#5）
```
OD对: G420151002000320010 → G000551005003710010
SUMO距离: 16.05 km
通行时间距离: 15.82 km
差异: -1.4%
实际速度: 101.5 km/h

分析: 高速路段，通行顺畅，时间法相对准确
```

### 使用建议

**使用SUMO距离**（优先）:
- ✅ 精确路径分析
- ✅ 拥堵指数计算（SUMO距离 + 实际通行时间）
- ✅ 路网验证和可视化

**使用通行时间法**（备选）:
- ✅ SUMO无法计算时的备选方案
- ✅ 快速估算（无需SUMO计算）
- ⚠️ 理解其包含延误，不是纯距离

**混合策略**（推荐）:
```sql
-- 优先SUMO，回退到通行时间法
SELECT
    COALESCE(sumo_distance_km, time_based_distance_km) as best_distance_km,
    CASE
        WHEN sumo_distance_km IS NOT NULL THEN 'sumo'
        ELSE 'time_based'
    END as distance_source
FROM highway.v_od_distance_hybrid;
```

---

## 性能优化建议

### 1. 使用视图而非直接JOIN

❌ **避免**:
```sql
SELECT *
FROM highway.od_route_distance ord
JOIN baseline.baseflow_pattern_od bfp
  ON ord.origin_id = bfp.origin_id
  AND ord.destination_id = bfp.destination_id;
```

✅ **推荐**:
```sql
-- 使用已优化的视图
SELECT * FROM highway.v_od_analysis_full;
```

### 2. 限制结果集

❌ **避免全表扫描**:
```sql
SELECT * FROM highway.v_od_analysis_full;  -- 3000行
```

✅ **使用LIMIT或WHERE**:
```sql
-- 利用priority_rank索引
SELECT * FROM highway.v_od_analysis_full
WHERE priority_rank <= 100;

-- 或使用LIMIT
SELECT * FROM highway.v_od_analysis_full
ORDER BY total_flow DESC
LIMIT 50;
```

### 3. 利用已有索引

**现有索引**:
```sql
-- highway.od_route_distance
- PRIMARY KEY (origin_id, destination_id)
- idx_od_distance_top3000 ON (priority_rank) WHERE is_top_3000 = TRUE
- idx_od_distance_sumo WHERE sumo_distance_km IS NOT NULL
```

**优化示例**:
```sql
-- ✅ 使用priority_rank索引
WHERE priority_rank <= 100

-- ✅ 使用SUMO索引
WHERE sumo_distance_km IS NOT NULL

-- ❌ 避免函数包装索引列
WHERE ROUND(priority_rank, 0) <= 100  -- 无法使用索引
```

### 4. 分批处理大量数据

```sql
-- 分批查询（每次1000个OD对）
DO $$
DECLARE
    batch_size INT := 1000;
    offset_val INT := 0;
BEGIN
    LOOP
        -- 处理批次
        PERFORM * FROM highway.v_od_analysis_full
        ORDER BY priority_rank
        LIMIT batch_size OFFSET offset_val;

        EXIT WHEN NOT FOUND;
        offset_val := offset_val + batch_size;
    END LOOP;
END $$;
```

---

## 故障排查

### Q1: 视图返回空结果

**症状**:
```sql
SELECT COUNT(*) FROM highway.v_od_analysis_full;
-- 返回: 0
```

**排查步骤**:
```sql
-- 1. 检查基础表
SELECT COUNT(*) FROM highway.od_route_distance;
SELECT COUNT(*) FROM highway.v_top3000_od_pairs;

-- 2. 检查数据源
SELECT COUNT(*) FROM baseline.baseflow_pattern_od;
```

**解决方案**:
```bash
# 重新初始化
cd d:/projects/homds
psql -P pager=off -f sql/01_schema/20_initialize_top3000_od.sql
```

### Q2: distance_km全部为NULL

**症状**:
```sql
SELECT COUNT(distance_km) FROM highway.v_od_analysis_full;
-- 返回: 0
```

**排查步骤**:
```sql
-- 检查通行时间数据
SELECT
    COUNT(*) as total,
    COUNT(avg_travel_time) as with_time,
    COUNT(CASE WHEN avg_travel_time > 0 THEN 1 END) as with_valid_time
FROM highway.v_top3000_od_pairs;
```

**原因**: avg_travel_time缺失或为0

**解决方案**: 检查baseline.baseflow_pattern_od数据质量

### Q3: SUMO计算失败

**症状**:
```bash
python scripts/python/batch_calculate_sumo_routes.py --top 10
# 错误: TAZ not found
```

**常见原因**:
1. TAZ ID不存在于TAZ_6.add.xml
2. duarouter未安装
3. 网络文件路径错误

**排查步骤**:
```bash
# 1. 确认SUMO已安装
duarouter --version

# 2. 检查文件存在
ls input/sichuan202508v7.net.xml
ls input/TAZ_6.add.xml

# 3. 测试单个OD对
python scripts/python/batch_calculate_sumo_routes.py --top 1 --verbose
```

### Q4: 拥堵指数为NULL

**症状**:
```sql
SELECT COUNT(congestion_index) FROM highway.v_od_analysis_full;
-- 返回: 0
```

**原因**: 拥堵指数需要SUMO距离

**公式**:
```sql
congestion_index = avg_travel_time / ((sumo_distance_km / 100) × 60)
```

**解决方案**:
```bash
# 计算SUMO距离
python scripts/python/batch_calculate_sumo_routes.py --top 100
```

### Q5: 重复OD对

**症状**:
```sql
SELECT origin_id, destination_id, COUNT(*)
FROM highway.v_top3000_od_pairs
GROUP BY origin_id, destination_id
HAVING COUNT(*) > 1;
-- 返回: 有重复
```

**原因**: 视图未正确去重（v0.7.0已修复）

**解决方案**:
```bash
# 使用修复后的脚本重新创建视图
psql -P pager=off -f sql/01_schema/19_create_od_baseline_v2.sql
```

---

## 附录

### A. 相关文件清单

**SQL脚本**:
- [sql/01_schema/19_create_od_baseline_v2.sql](../sql/01_schema/19_create_od_baseline_v2.sql) - 表和视图创建
- [sql/01_schema/20_initialize_top3000_od.sql](../sql/01_schema/20_initialize_top3000_od.sql) - 数据初始化

**Python脚本**:
- [scripts/python/batch_calculate_sumo_routes.py](../scripts/python/batch_calculate_sumo_routes.py) - SUMO批量计算

**文档**:
- [docs/05-执行记录/OD基准表v2实施方案-20251006.md](05-执行记录/OD基准表v2实施方案-20251006.md)
- [docs/05-执行记录/OD基准表v2创建完成-20251006.md](05-执行记录/OD基准表v2创建完成-20251006.md)
- [sql/01_schema/README_OD_BASELINE_V2.md](../sql/01_schema/README_OD_BASELINE_V2.md)

### B. 快速参考

**查看数据状态**:
```sql
\dt highway.*od*    -- 查看OD相关表
\dv highway.*od*    -- 查看OD相关视图
```

**核心查询模板**:
```sql
-- Top-N OD对
SELECT * FROM highway.v_od_analysis_full
ORDER BY priority_rank LIMIT N;

-- 流量筛选
SELECT * FROM highway.v_od_analysis_full
WHERE total_flow > 阈值
ORDER BY total_flow DESC;

-- 距离筛选
SELECT * FROM highway.v_od_analysis_full
WHERE distance_km BETWEEN 下限 AND 上限
ORDER BY distance_km;

-- 拥堵分析
SELECT * FROM highway.v_od_analysis_full
WHERE congestion_index > 阈值
ORDER BY congestion_index DESC;
```

### C. 版本历史

| 版本 | 日期 | 变更 |
|------|------|------|
| v0.7.0 | 2025-10-06 | 初始版本，创建OD基准表v2 |

---

**维护者**: HOMDS Development Team
**最后更新**: 2025-10-06
**反馈**: 如有问题请在项目issue中反馈
