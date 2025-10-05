# Baseline Schema 评估基准应用分析

**文档版本**: v1.0
**分析时间**: 2025-10-01
**分析师**: Claude Code
**数据范围**: 2024年6月 - 2025年9月

---

## 一、Baseline Schema 概述

### 1.1 核心功能定位

baseline schema 是 HOMDS 系统中的**历史交通流量基准数据库**，用于存储和管理从实际运营数据中提取的典型流量模式（baseflow patterns）。这些基准数据为动态评估提供了重要的对比参照。

**核心价值**：

- ✅ 提供历史流量基准值（均值、中位数、分位数）
- ✅ 区分工作日/周末/节假日流量模式
- ✅ 支持 24 小时分时段流量分析
- ✅ 包含车型结构与大车占比
- ✅ 覆盖门架、OD、收费站等多维度数据

### 1.2 数据规模统计

| 数据类别               | 表名                                | 记录数    | 覆盖对象                     | 数据量   | 状态        |
| ---------------------- | ----------------------------------- | --------- | ---------------------------- | -------- | ----------- |
| **门架基准流量** | `baseflow_pattern_gantry`         | 83,931 条 | 232 个门架                   | 25 MB    | ✅ 完整     |
| **OD 基准流量**  | `baseflow_pattern_od`             | 615 万条  | 1,886 个起点 × 1,481 个终点 | 2,038 MB | ✅ 完整     |
| **上站基准流量** | `baseflow_pattern_tollsquare_on`  | ~7,000 条 | 收费站上站                   | 15 MB    | ✅ 完整     |
| **下站基准流量** | `baseflow_pattern_tollsquare_off` | ~7,000 条 | 收费站下站                   | 14 MB    | ✅ 完整     |
| **批次统计**     | `baseflow_batch_stat`             | 14 批次  | -                            | 24 KB    | ✅ 完整     |
| **算法配置**     | `algorithm_config`                | 0 条      | -                            | 16 KB    | ⚠️ 未配置 |

**数据时间范围**：

- 最早批次：2024-06-08 至 2024-11-08
- 最新批次：2025-09-22 至 2025-09-28
- 数据更新：持续更新（14 个批次）

### 1.3 流量模式类型

系统支持 **3 种典型流量模式**：

| 模式类型                   | pattern_type       | 描述                     | 用途               |
| -------------------------- | ------------------ | ------------------------ | ------------------ |
| **工作日**           | `workday`        | 正常工作日交通流量模式   | 日常运营评估基准   |
| **周末**             | `weekend`        | 周六日交通流量模式       | 休闲出行评估基准   |
| **节假日（非免费）** | `holiday_nofree` | 非免费通行节假日流量模式 | 节假日运营评估基准 |

**注意**：当前缺少"节假日免费通行"模式（如国庆、春节），建议补充。

---

## 二、数据结构详解

### 2.1 门架基准流量表（baseflow_pattern_gantry）

#### 2.1.1 表结构

| 字段                  | 类型          | 说明                     | 用途                   |
| --------------------- | ------------- | ------------------------ | ---------------------- |
| `gantry_id`         | VARCHAR(50)   | 门架 ID（主键之一）      | 唯一标识门架           |
| `pattern_type`      | VARCHAR(50)   | 流量模式类型（主键之一） | 区分工作日/周末/节假日 |
| `hour`              | INTEGER       | 小时（0-23，主键之一）   | 分时段流量             |
| `batch_id`          | VARCHAR(20)   | 批次 ID（主键之一）      | 数据批次标识           |
| **统计指标**    |               |                          |                        |
| `mean`              | NUMERIC(10,2) | 平均流量（veh/h）        | 基准流量值             |
| `stddev`            | NUMERIC(10,2) | 标准差                   | 流量波动性             |
| `median`            | NUMERIC(10,2) | 中位数流量               | 稳健统计量             |
| `p75`               | NUMERIC(10,2) | 75 分位数                | 高流量阈值             |
| `p85`               | NUMERIC(10,2) | 85 分位数                | 拥堵判别阈值           |
| `data_points_count` | INTEGER       | 样本数量                 | 统计可靠性             |
| **车型结构**    |               |                          |                        |
| `passenger_small`   | NUMERIC(12,2) | 小型客车流量             | 车型结构分析           |
| `passenger_large`   | NUMERIC(12,2) | 大型客车流量             | 车型结构分析           |
| `truck_small`       | NUMERIC(12,2) | 小型货车流量             | 车型结构分析           |
| `truck_large`       | NUMERIC(12,2) | 大型货车流量             | 车型结构分析           |
| `special_small`     | NUMERIC(12,2) | 小型专项车流量           | 车型结构分析           |
| `special_large`     | NUMERIC(12,2) | 大型专项车流量           | 车型结构分析           |
| `truck_ratio`       | NUMERIC(6,4)  | 大车占比                 | 容量折减系数           |

#### 2.1.2 样本数据示例

**G4202 绕城高速某门架工作日流量模式**：

| 时段                 | 均值          | 中位数  | P85     | 大车占比   | 解读               |
| -------------------- | ------------- | ------- | ------- | ---------- | ------------------ |
| 凌晨 0:00            | 52 veh/h      | 53      | 61      | 26.5%      | 低流量，大车占比高 |
| 早高峰 7:00          | 197 veh/h     | 200     | 247     | 6.3%       | 小客车通勤高峰     |
| 上午峰值 8:00-9:00   | 259-305 veh/h | 260-302 | 307-346 | 3.9%-13%   | 全日最高流量       |
| 午间 12:00           | 191 veh/h     | -       | -       | 19.9%      | 流量回落           |
| 下午峰值 14:00-17:00 | 295-324 veh/h | -       | -       | 5.2%-12.8% | 第二波高峰         |
| 晚高峰 18:00         | 309 veh/h     | -       | -       | 4.1%       | 下班高峰           |

**关键洞察**：

- 🔍 双峰模式明显（早 8-9 点、下午 14-17 点）
- 🔍 早高峰更集中，下午高峰更分散
- 🔍 夜间大车占比高（26.5%），白天客车主导（3.9%）

### 2.2 OD 基准流量表（baseflow_pattern_od）

#### 2.2.1 表结构特点

- **海量数据**：615 万条记录（2.04 GB）
- **OD 对数量**：1,886 起点 × 1,481 终点 ≈ 279 万 OD 对
- **包含信息**：
  - 起终点类型（toll_station, gantry 等）
  - OD 类型组合（如 toll_to_toll, gantry_to_gantry）
  - 平均行程时间（avg_travel_time）
  - 车型结构与大车占比

#### 2.2.2 样本数据示例

**G4202 绕城高速热门 OD 对（工作日早高峰 8:00）**：

| 起点门架            | 终点门架            | 小时流量          | 行程时间（分钟） | 解读       |
| ------------------- | ------------------- | ----------------- | ---------------- | ---------- |
| G420151001001010010 | G42015100100402010  | 118,228 veh       | 3.01             | 绕城主流向 |
| G420151001001010010 | G42015100100402010  | 86,534 veh (7:00) | 2.27             | 早高峰开始 |
| G42015100100501020  | G420151001001020010 | 66,222 veh (7:00) | 4.60             | 进城方向   |

**关键洞察**：

- 🔍 早高峰 7:00-9:00 流量最大
- 🔍 行程时间随流量增加而延长（2.27 → 3.42 分钟）
- 🔍 主要 OD 对集中在绕城主线

### 2.3 批次统计表（baseflow_batch_stat）

#### 2.3.1 批次管理机制

- **批次命名规则**：`YYYYMMDD_YYYYMMDD`（起始日期_结束日期）
- **数据类型**：gantry（门架）、od（OD）、tollsquare_on/off（收费站）
- **版本管理**：`is_latest` 字段标识最新批次

#### 2.3.2 批次列表

| 批次 ID           | 数据类型 | 时间范围                | 数据量  | 是否最新 |
| ----------------- | -------- | ----------------------- | ------- | -------- |
| 20240608_20241108 | gantry   | 2024-06-08 ~ 2024-11-08 | 3,312   | ❌       |
| 20250616_20250713 | gantry   | 2025-06-16 ~ 2025-07-13 | 10,895  | ✅ 最新  |
| 20250922_20240928 | gantry   | 2025-09-22 ~ 2025-09-28 | -       | ❌       |
| 20240608_20241110 | od       | 2024-06-08 ~ 2024-11-10 | 510,275 | ❌       |

**数据增长趋势**：

- 门架数据量增长：3,312 → 10,895（230% 增长）
- 数据覆盖周期：5 个月 → 1 个月（更频繁更新）

---

## 三、与 HOMDS 多尺度单元的关联关系

### 3.1 数据映射关系

#### 3.1.1 门架 → 仿真路网边

```sql
-- 映射逻辑
baseline.baseflow_pattern_gantry (gantry_id)
    ↓ 空间关联
dim.all_gantry_84 (gantry_id, geom, route_code, stake_number)
    ↓ 空间最近匹配
dim.sim_network_edges (edge_id, geom, route_code, start_stake, end_stake)
    ↓ 拓扑关联
dim.multiscale_node_units (unit_id, connected_edge_ids)
```

**挑战**：

- ⚠️ 门架 ID 格式不同：baseline 使用 `G420151001000110010`，dim 使用不同标识
- ⚠️ 需要通过空间位置或桩号进行关联

#### 3.1.2 OD → 仿真路网节点

```sql
-- 映射逻辑
baseline.baseflow_pattern_od (origin_id, destination_id)
    ↓ ID 匹配（如果 ID 一致）
dim.all_gantry_84 / dim.all_toll_84
    ↓ 空间关联
dim.sim_network_edges
    ↓ 拓扑关联
dim.multiscale_node_units
```

### 3.2 路线覆盖分析

#### 3.2.1 当前覆盖情况

| 路线            | 多尺度单元            | Baseline 门架 | 覆盖状态             |
| --------------- | --------------------- | ------------- | -------------------- |
| **G5**    | 2,347 节点 / 126 设施 | 0 个门架      | ❌**未覆盖**   |
| **G4202** | 441 节点 / 41 设施    | 232 个门架    | ✅**完整覆盖** |
| **SA2**   | 378 节点 / 36 设施    | 0 个门架      | ❌ 未覆盖            |
| **G76**   | 444 节点 / 27 设施    | 0 个门架      | ❌ 未覆盖            |

**重要发现**：

- 🚨 **Baseline 数据仅覆盖 G4202 绕城高速**
- 🚨 G5 主线等关键路线无 baseline 数据
- 🚨 需要扩展 baseline 数据采集范围

#### 3.2.2 覆盖缺口影响

| 影响类别              | 严重程度 | 说明                           |
| --------------------- | -------- | ------------------------------ |
| **G5 走廊评估** | 🔴 高    | 无法进行历史对比，缺少基准参照 |
| **跨路网对比**  | 🔴 高    | 仅能评估 G4202，无法横向对比   |
| **场景校准**    | 🟡 中    | SUMO 仿真需求矩阵缺少 G5 基准  |
| **瓶颈验证**    | 🟡 中    | 无法验证 G5 节点是否为历史瓶颈 |

---

## 四、Baseline 数据在动态评估中的应用

### 4.1 核心应用场景

#### 4.1.1 场景 1：实际流量与基准对比

**目的**：识别异常流量与拥堵

```sql
-- 应用示例：检测流量异常
WITH current_flow AS (
    -- 当前实际流量（来自 ETC 或 SUMO 仿真）
    SELECT
        gantry_id,
        EXTRACT(HOUR FROM ts) as hour,
        AVG(flow) as actual_flow
    FROM highway.edge_aggregates  -- 假设的实时数据表
    WHERE ts BETWEEN '2025-10-01 08:00:00' AND '2025-10-01 08:59:59'
    GROUP BY gantry_id, EXTRACT(HOUR FROM ts)
),
baseline_flow AS (
    -- 历史基准流量
    SELECT
        gantry_id,
        hour,
        mean as baseline_mean,
        p85 as baseline_p85,
        stddev
    FROM baseline.baseflow_pattern_gantry
    WHERE pattern_type = 'workday'
      AND batch_id = (
          SELECT batch_id FROM baseline.baseflow_batch_stat
          WHERE data_type = 'gantry' AND is_latest = true LIMIT 1
      )
)
SELECT
    c.gantry_id,
    c.hour,
    c.actual_flow,
    b.baseline_mean,
    b.baseline_p85,
    -- 计算偏离度
    (c.actual_flow - b.baseline_mean) / b.baseline_mean * 100 as deviation_pct,
    -- 判断是否异常
    CASE
        WHEN c.actual_flow > b.baseline_p85 THEN '高于基准（拥堵）'
        WHEN c.actual_flow < b.baseline_mean * 0.5 THEN '低于基准（异常低流量）'
        ELSE '正常'
    END as status
FROM current_flow c
JOIN baseline_flow b ON c.gantry_id = b.gantry_id AND c.hour = b.hour
ORDER BY ABS((c.actual_flow - b.baseline_mean) / b.baseline_mean) DESC;
```

**输出示例**：

| 门架 ID             | 时段 | 实际流量  | 基准均值 | P85 | 偏离度 | 状态             |
| ------------------- | ---- | --------- | -------- | --- | ------ | ---------------- |
| G420151001000110010 | 8:00 | 350 veh/h | 259      | 307 | +35%   | 高于基准（拥堵） |
| G420151001000210020 | 8:00 | 180 veh/h | 220      | 270 | -18%   | 正常             |

#### 4.1.2 场景 2：瓶颈节点历史验证

**目的**：验证当前瓶颈节点是否为历史性瓶颈

```sql
-- 识别历史性瓶颈（基于 P85 超限频率）
WITH historical_bottlenecks AS (
    SELECT
        gantry_id,
        pattern_type,
        COUNT(*) FILTER (WHERE p85 > 300) as high_flow_hours,  -- 假设 300 为容量阈值
        AVG(p85) as avg_p85,
        MAX(p85) as peak_p85
    FROM baseline.baseflow_pattern_gantry
    WHERE batch_id = (SELECT batch_id FROM baseline.baseflow_batch_stat WHERE data_type = 'gantry' AND is_latest = true LIMIT 1)
    GROUP BY gantry_id, pattern_type
)
SELECT
    gantry_id,
    pattern_type,
    high_flow_hours,
    avg_p85,
    peak_p85,
    CASE
        WHEN high_flow_hours >= 8 THEN '历史性瓶颈（8+小时超容量）'
        WHEN high_flow_hours >= 4 THEN '潜在瓶颈（4-7小时超容量）'
        ELSE '非瓶颈'
    END as bottleneck_type
FROM historical_bottlenecks
WHERE high_flow_hours > 0
ORDER BY high_flow_hours DESC, avg_p85 DESC;
```

#### 4.1.3 场景 3：SUMO 仿真需求矩阵校准

**目的**：使用 baseline OD 数据校准 SUMO 仿真输入

```sql
-- 生成 SUMO 需求矩阵（基于 baseline OD 数据）
SELECT
    origin_id,
    destination_id,
    pattern_type,
    hour,
    mean as baseline_flow,
    -- 需求系数调整（0.8 = 80% 负荷）
    mean * 0.8 as scenario_flow_08,
    mean * 1.0 as scenario_flow_10,
    mean * 1.2 as scenario_flow_12,
    truck_ratio
FROM baseline.baseflow_pattern_od
WHERE pattern_type = 'workday'
  AND hour BETWEEN 7 AND 9  -- 早高峰
  AND batch_id = (SELECT batch_id FROM baseline.baseflow_batch_stat WHERE data_type = 'od' AND is_latest = true LIMIT 1)
  AND mean > 100  -- 过滤低流量 OD
ORDER BY mean DESC
LIMIT 1000;  -- 取 Top 1000 OD 对
```

**应用价值**：

- ✅ 基于真实历史数据，提高仿真真实性
- ✅ 支持多场景仿真（0.8/1.0/1.2 需求系数）
- ✅ 包含车型结构（大车占比），提高容量计算准确性

#### 4.1.4 场景 4：节点性能评级基准

**目的**：基于历史流量对节点进行性能分级

```sql
-- 节点性能评级（基于 baseline 数据）
WITH node_baseline AS (
    -- 将门架流量映射到节点（简化示例）
    SELECT
        n.unit_id,
        n.junction_id,
        n.node_type,
        AVG(b.mean) as avg_baseline_flow,
        AVG(b.p85) as avg_p85_flow,
        AVG(b.truck_ratio) as avg_truck_ratio,
        -- 计算流量变异系数（CV = stddev/mean）
        AVG(b.stddev / NULLIF(b.mean, 0)) as flow_cv
    FROM dim.multiscale_node_units n
    JOIN baseline.baseflow_pattern_gantry b ON b.gantry_id = n.unit_id  -- 假设可直接关联
    WHERE b.pattern_type = 'workday'
      AND b.batch_id = (SELECT batch_id FROM baseline.baseflow_batch_stat WHERE data_type = 'gantry' AND is_latest = true LIMIT 1)
    GROUP BY n.unit_id, n.junction_id, n.node_type
)
SELECT
    unit_id,
    node_type,
    avg_baseline_flow,
    avg_p85_flow,
    avg_truck_ratio,
    flow_cv,
    -- 性能评级
    CASE
        WHEN avg_p85_flow > 350 AND flow_cv > 0.3 THEN 'A级（高流量高波动）'
        WHEN avg_p85_flow > 350 AND flow_cv <= 0.3 THEN 'B级（高流量低波动）'
        WHEN avg_p85_flow BETWEEN 200 AND 350 THEN 'C级（中等流量）'
        ELSE 'D级（低流量）'
    END as performance_grade
FROM node_baseline
ORDER BY avg_p85_flow DESC;
```

**评级标准**：

- **A 级**：高流量 + 高波动 = 关键瓶颈节点，需重点监控
- **B 级**：高流量 + 低波动 = 稳定高负荷节点，容量接近极限
- **C 级**：中等流量 = 正常运行节点
- **D 级**：低流量 = 边缘节点或非高峰时段

### 4.2 与动态聚合表的结合

**架构设计**：

```
Baseline 基准数据（历史统计）
    ↓ 对比参照
Highway 动态聚合表（实时/仿真）
    ↓ 偏差计算
性能评估与异常告警
```

**具体实现**：

```sql
-- 创建对比视图
CREATE VIEW highway.v_performance_with_baseline AS
SELECT
    na.unit_id,
    na.ts,
    na.scenario_id,
    na.avg_speed_in,
    na.vc_in,
    -- Baseline 参照
    b.mean as baseline_flow,
    b.p85 as baseline_p85,
    b.truck_ratio as baseline_truck_ratio,
    -- 偏差计算
    (na.vc_in - (b.mean / capacity)) as vc_deviation,
    -- 异常判断
    CASE
        WHEN na.vc_in > (b.p85 / capacity) THEN '超基准P85（异常拥堵）'
        WHEN na.vc_in > (b.mean / capacity) THEN '超基准均值（高负荷）'
        ELSE '正常'
    END as baseline_status
FROM highway.node_aggregates na
LEFT JOIN baseline.baseflow_pattern_gantry b
    ON na.unit_id = b.gantry_id  -- 需要建立映射关系
    AND EXTRACT(HOUR FROM na.ts) = b.hour
    AND b.pattern_type = CASE
        WHEN EXTRACT(DOW FROM na.ts) IN (0, 6) THEN 'weekend'
        ELSE 'workday'
    END
    AND b.batch_id = (SELECT batch_id FROM baseline.baseflow_batch_stat WHERE data_type = 'gantry' AND is_latest = true LIMIT 1);
```

---

## 五、存在的问题与改进建议

### 5.1 数据覆盖缺口

#### 5.1.1 路线覆盖不足

**问题**：

- 🔴 **严重**：仅覆盖 G4202 绕城高速，G5/G76/SA2 等主要路线无数据
- 🔴 **影响**：无法对 G5 走廊进行历史对比评估

**建议**：

**优先级 P0（立即实施）**：

1. **扩展 ETC 门架数据采集**

   - 目标路线：G5（成都-绵阳）、SA2（第二绕城）
   - 数据量估算：G5 约 100 个门架，SA2 约 50 个门架
   - 实施周期：2-4 周
2. **建立门架与仿真路网的映射表**

   ```sql
   CREATE TABLE IF NOT EXISTS highway.gantry_to_edge_mapping (
       gantry_id VARCHAR(50) PRIMARY KEY,
       edge_id VARCHAR(255) NOT NULL,
       unit_id VARCHAR(50) NOT NULL,
       mapping_method VARCHAR(50),  -- 'spatial', 'stake_match', 'manual'
       confidence_score NUMERIC(3,2),
       created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
       FOREIGN KEY (edge_id) REFERENCES dim.sim_network_edges(edge_id),
       FOREIGN KEY (unit_id) REFERENCES dim.multiscale_node_units(unit_id)
   );
   ```

#### 5.1.2 流量模式不完整

**问题**：

- ⚠️ 缺少"节假日免费通行"模式（国庆、春节等）
- ⚠️ 缺少"特殊事件"模式（马拉松、大型活动等）

**建议**：

**优先级 P1（1 个月内）**：

1. 补充流量模式类型

   ```sql
   -- 新增模式
   INSERT INTO baseline.baseflow_pattern_gantry (pattern_type, ...)
   VALUES ('holiday_free', ...);  -- 免费通行节假日
   ```
2. 标注特殊事件日期

   ```sql
   CREATE TABLE IF NOT EXISTS baseline.special_events (
       event_id SERIAL PRIMARY KEY,
       event_date DATE NOT NULL,
       event_type VARCHAR(50),  -- 'marathon', 'concert', 'holiday_free'
       description TEXT,
       affected_routes VARCHAR(200)  -- ['G5', 'G4202']
   );
   ```

### 5.2 数据关联问题

#### 5.2.1 门架 ID 不一致

**问题**：

- baseline 门架 ID：`G420151001000110010`（长编码）
- dim 门架 ID：可能使用不同格式或简称

**解决方案**：

```sql
-- 方法 1：基于空间位置匹配
CREATE OR REPLACE FUNCTION highway.match_gantry_to_edge(
    p_gantry_id VARCHAR(50)
) RETURNS VARCHAR(255) AS $$
DECLARE
    v_edge_id VARCHAR(255);
    v_gantry_geom GEOMETRY;
BEGIN
    -- 获取门架几何位置
    SELECT geom INTO v_gantry_geom
    FROM dim.all_gantry_84
    WHERE gantry_id = p_gantry_id;

    -- 查找最近的仿真路网边
    SELECT edge_id INTO v_edge_id
    FROM dim.sim_network_edges
    ORDER BY ST_Distance(geom, v_gantry_geom)
    LIMIT 1;

    RETURN v_edge_id;
END;
$$ LANGUAGE plpgsql;

-- 方法 2：基于桩号匹配
CREATE OR REPLACE FUNCTION highway.match_gantry_by_stake(
    p_gantry_id VARCHAR(50)
) RETURNS VARCHAR(255) AS $$
DECLARE
    v_edge_id VARCHAR(255);
    v_route_code VARCHAR(20);
    v_stake NUMERIC(10,3);
BEGIN
    -- 获取门架桩号
    SELECT route_code, stake_number INTO v_route_code, v_stake
    FROM dim.all_gantry_84
    WHERE gantry_id = p_gantry_id;

    -- 查找桩号范围匹配的边
    SELECT edge_id INTO v_edge_id
    FROM dim.sim_network_edges
    WHERE route_code = v_route_code
      AND start_stake <= v_stake
      AND end_stake >= v_stake
    LIMIT 1;

    RETURN v_edge_id;
END;
$$ LANGUAGE plpgsql;
```

#### 5.2.2 OD 映射复杂

**问题**：

- OD 数据量巨大（615 万条），直接关联性能差
- 起终点类型多样（门架、收费站混合）

**解决方案**：

**优先级 P1（1 个月内）**：

1. 创建 OD 映射聚合表

   ```sql
   CREATE TABLE IF NOT EXISTS highway.od_baseline_aggregated (
       origin_unit_id VARCHAR(50) NOT NULL,
       destination_unit_id VARCHAR(50) NOT NULL,
       pattern_type VARCHAR(50) NOT NULL,
       hour INTEGER NOT NULL,
       avg_flow NUMERIC(10,2),
       avg_travel_time NUMERIC(10,2),
       truck_ratio NUMERIC(6,4),
       sample_count INTEGER,
       last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
       PRIMARY KEY (origin_unit_id, destination_unit_id, pattern_type, hour)
   );

   -- 从 baseline.baseflow_pattern_od 聚合
   INSERT INTO highway.od_baseline_aggregated
   SELECT
       origin_mapping.unit_id as origin_unit_id,
       destination_mapping.unit_id as destination_unit_id,
       pattern_type,
       hour,
       AVG(mean) as avg_flow,
       AVG(avg_travel_time) as avg_travel_time,
       AVG(truck_ratio) as truck_ratio,
       SUM(data_points_count) as sample_count
   FROM baseline.baseflow_pattern_od od
   JOIN highway.gantry_to_edge_mapping origin_mapping ON od.origin_id = origin_mapping.gantry_id
   JOIN highway.gantry_to_edge_mapping destination_mapping ON od.destination_id = destination_mapping.gantry_id
   GROUP BY origin_mapping.unit_id, destination_mapping.unit_id, pattern_type, hour;
   ```
2. 创建索引加速查询

   ```sql
   CREATE INDEX idx_od_agg_origin ON highway.od_baseline_aggregated(origin_unit_id);
   CREATE INDEX idx_od_agg_destination ON highway.od_baseline_aggregated(destination_unit_id);
   CREATE INDEX idx_od_agg_hour ON highway.od_baseline_aggregated(pattern_type, hour);
   ```

### 5.3 数据时效性问题

#### 5.3.1 批次更新频率不规律

**问题**：

- 批次间隔不一致：有的 5 个月，有的 1 个月
- 缺少自动更新机制

**建议**：

**优先级 P2（2 个月内）**：

1. 建立定期更新机制

   - 推荐频率：**每月更新一次**（滚动 3 个月数据）
   - 自动触发：月初第 1 个工作日凌晨 2:00
2. 开发更新脚本

   ```python
   # scripts/python/update_baseline.py
   def update_baseline_monthly():
       """每月更新 baseline 基准数据"""
       # 1. 计算时间范围（过去 3 个月）
       end_date = datetime.now()
       start_date = end_date - timedelta(days=90)

       # 2. 从 ETC 原始数据提取
       raw_data = extract_etc_data(start_date, end_date)

       # 3. 按 pattern_type 分组统计
       patterns = calculate_patterns(raw_data)

       # 4. 生成新批次
       batch_id = f"{start_date:%Y%m%d}_{end_date:%Y%m%d}"
       insert_baseline_batch(batch_id, patterns)

       # 5. 更新 is_latest 标志
       update_latest_flag(batch_id)
   ```

#### 5.3.2 历史数据保留策略

**建议**：

- 保留最近 **12 个批次**（约 1 年数据）
- 归档更早批次到冷存储
- 提供年度对比分析（同比）

---

## 六、实施建议与行动计划

### 6.1 短期行动（1-2 周）

#### 任务 1：建立门架与仿真路网映射表

**工作量**：2 天

**步骤**：

1. 执行 DDL 创建 `highway.gantry_to_edge_mapping` 表
2. 开发空间匹配脚本（Python + PostGIS）
3. 批量生成映射关系（G4202 路线 232 个门架）
4. 人工验证抽样 10% 映射准确性

**交付物**：

- 映射表（232 条记录）
- 映射准确率报告

#### 任务 2：创建 Baseline 对比查询视图

**工作量**：1 天

**步骤**：

1. 创建 `highway.v_performance_with_baseline` 视图
2. 开发 SQL 查询模板
3. 测试查询性能

**交付物**：

- SQL 视图定义
- 查询示例文档

### 6.2 中期行动（1 个月）

#### 任务 3：扩展 Baseline 数据采集（G5/SA2）

**工作量**：2 周

**步骤**：

1. 对接 ETC 数据源（G5/SA2 路线）
2. 提取 3 个月历史数据
3. 计算流量模式统计
4. 入库到 baseline 表

**预期成果**：

- G5 门架数：100 个（新增）
- SA2 门架数：50 个（新增）
- 总覆盖：382 个门架（当前 232 + 150）

#### 任务 4：开发 OD 映射聚合表

**工作量**：1 周

**步骤**：

1. 创建 `highway.od_baseline_aggregated` 表
2. 批量聚合 baseline OD 数据
3. 优化索引与查询性能

**预期成果**：

- 聚合后数据量：约 10 万条（从 615 万压缩）
- 查询性能提升：10 倍以上

### 6.3 长期行动（2-3 个月）

#### 任务 5：自动化更新机制

**工作量**：1 周

**步骤**：

1. 开发 Python 更新脚本
2. 配置定时任务（cron / APScheduler）
3. 建立数据质量监控

**预期成果**：

- 每月自动更新
- 数据质量报告

#### 任务 6：补充流量模式类型

**工作量**：3 天

**步骤**：

1. 识别免费通行节假日
2. 提取对应日期数据
3. 计算 `holiday_free` 模式

**预期成果**：

- 新增流量模式：holiday_free
- 覆盖节假日：春节、国庆等

---

## 七、预期价值评估

### 7.1 技术价值

| 改进项               | 当前状态  | 改进后             | 价值            |
| -------------------- | --------- | ------------------ | --------------- |
| **路线覆盖**   | 仅 G4202  | G5 + G4202 + SA2   | ⭐⭐⭐⭐⭐ 极高 |
| **门架数量**   | 232 个    | 382 个（+65%）     | ⭐⭐⭐⭐⭐ 极高 |
| **查询性能**   | OD 查询慢 | 聚合表查询快 10 倍 | ⭐⭐⭐⭐ 高     |
| **映射准确性** | 未映射    | 空间匹配 90%+      | ⭐⭐⭐⭐⭐ 极高 |
| **更新频率**   | 不规律    | 月度自动更新       | ⭐⭐⭐⭐ 高     |

### 7.2 业务价值

**运营管理价值**：

- ✅ **实时异常检测**：对比 baseline 识别流量异常，预警拥堵
- ✅ **历史瓶颈验证**：验证当前瓶颈是否为长期问题，指导改造
- ✅ **性能评级**：基于历史流量对节点分级，优先监控高风险节点

**规划决策价值**：

- ✅ **投资优先级**：历史性瓶颈优先改造
- ✅ **容量规划**：基于 P85 流量判断容量扩展需求
- ✅ **场景仿真**：使用 baseline OD 校准 SUMO 需求矩阵

**经济价值**：

- 💰 **减少误报**：基于 baseline 判断，避免正常流量波动被误判为拥堵
- 💰 **精准调度**：识别真实异常，优化巡逻与救援资源配置
- 💰 **降低成本**：历史数据分析，减少冗余投资

### 7.3 关键成功因素

1. **数据完整性**：扩展到 G5/SA2 路线是关键
2. **映射准确性**：门架与仿真路网映射准确率需 >90%
3. **更新及时性**：月度更新确保数据时效性
4. **查询性能**：聚合表优化确保实时查询体验

---

## 八、总结与建议

### 8.1 核心结论

1. **Baseline 数据完整且高质量** ✅

   - 232 个门架，615 万 OD 对，数据量充足
   - 包含均值、分位数、车型结构等丰富统计信息
   - 区分工作日/周末/节假日，覆盖典型场景
2. **但存在关键覆盖缺口** ⚠️

   - 仅覆盖 G4202，G5/SA2/G76 等主要路线缺失
   - 缺少与仿真路网的映射关系
   - 缺少免费通行节假日模式
3. **应用潜力巨大** 🚀

   - 可作为动态评估的重要参照基准
   - 支持 SUMO 仿真校准
   - 支持历史瓶颈验证与性能评级

### 8.2 立即行动建议

**本周行动清单**：

1. ✅ 创建 `highway.gantry_to_edge_mapping` 映射表
2. ✅ 开发空间匹配脚本，生成 G4202 映射关系
3. ✅ 创建 `highway.v_performance_with_baseline` 对比视图
4. ✅ 测试 baseline 对比查询

**下周行动清单**：

1. 对接 ETC 数据源（G5/SA2）
2. 提取 3 个月历史数据
3. 计算并入库新批次
4. 开发 OD 聚合表

### 8.3 关键建议

1. **优先扩展 G5 覆盖**：G5 是主要走廊，缺失数据影响最大
2. **建立自动更新机制**：月度更新确保数据时效性
3. **完善映射关系**：准确映射是应用的基础
4. **集成到动态评估**：与 highway.node_aggregates 结合使用

---

**文档维护**：

- 本文档将随 baseline 数据扩展持续更新
- 建议每季度更新一次
- 欢迎团队成员提出改进建议

**参考资料**：

- [系统改进建议与动态数据需求分析](./系统改进建议与动态数据需求分析.md)
- [CLAUDE.md](../CLAUDE.md)
