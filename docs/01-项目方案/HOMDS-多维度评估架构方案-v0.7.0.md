# HOMDS 多维度评估架构方案 v0.7.0

**文档版本**: v0.7.0
**创建日期**: 2025-10-04
**适用路网**: 全路网（G4202/G5/SA2/G76/S81等8条路线）
**状态**: 实施中 🚧

---

## 一、项目概述

### 1.1 项目定位

**项目名称**：高速公路运营管理决策支持系统 (Highway Operations Management Decision Support System)

**项目代号**：HOMDS

**核心理念**：基于**真实门架布设**构建多维度评估体系，抛弃依赖仿真路网拓扑的错误架构，实现灵活的、可扩展的高速公路运营分析系统。

**方法论**：门架中心 + 多维度聚合
```
真实数据源（baseline schema）
  ↓
门架层（228个真实门架）← 基础数据层
  ↓
多维度聚合（4个平行维度）
  ├─ Section维度（17个路段）
  ├─ Route维度（8条路线）
  ├─ Demonstration维度（8个示范段）
  └─ Network维度（1个全网）
  ↓
独立分析维度
  ├─ Tollsquare（151个收费广场）
  └─ OD（2400个热点OD对）
  ↓
KPI计算与决策支持
```

### 1.2 为什么重构？

**v0.6.0架构问题** ❌：
- Edge/Node层基于仿真路网拓扑，门架映射覆盖率仅8.1%
- Facility层依赖multiscale_facility_units，缺少gantry_ids字段
- G4202专项方案限制了系统扩展性
- 批次间数据不稳定（早期46门架，中期228门架，晚期又回到46门架）

**v0.7.0新架构优势** ✅：
- 100%门架覆盖率（228/228）
- 4个独立聚合维度，满足不同分析需求
- 通用路网框架，支持任意路线组合
- 数据稳定性大幅提升

---

## 二、数据源分析

### 2.1 真实数据源

#### 门架基准数据（baseline.baseflow_pattern_gantry）

**数据规模**：
- 门架数量：228个（覆盖G4202/G5/SA2/G76/S81等8条路线）
- 批次数量：14个批次
- 模式类型：workday（工作日）、weekend（周末）、holiday_nofree（节假日不免费）
- 时间粒度：小时级（24小时/天）
- 总记录数：83,931条

**路线分布**：
```
G4202:  54个门架（2个路段：G4202001, G4202002）
G5:     152个门架（7个路段）
SA2:    36个门架（1个路段：SA002002）
G76:    20个门架
S81:    3个门架
其他:   14个门架
```

**批次覆盖差异分析**：
```
早期批次（20240608）：仅46个G4202门架
中期批次（20250609-0803）：228个全路网门架 ⭐ 最完整
晚期批次（20250804-0928）：又回到46个G4202门架
```

**重要结论**：中期批次（5个）数据最完整，应作为基准建立的主要数据源。

#### 收费广场基准数据

**表**：
- `baseline.baseflow_pattern_tollsquare_on`（入口）
- `baseline.baseflow_pattern_tollsquare_off`（出口）

**数据规模**：
- 收费广场数量：151个
- 路线分布：G0005（83个）、G4201（31个）、S4202（24个）、G0076（8个）、S0081（5个）
- 模式类型：workday、weekend、holiday_nofree（3种）
- 特点：比门架数据多一种模式（holiday_nofree）

#### OD基准数据

**表**：`baseline.baseflow_pattern_od`

**数据规模**：
- OD对数量：2400个（Top-2400高流量OD）
- OD类型：gantry-gantry、tollsquare-tollsquare
- 覆盖率：20.37%（覆盖全量295,429条中的高流量部分）
- 模式类型：workday、weekend（2种）

### 2.2 空间参考数据

#### 门架空间数据（dim.point_gantry）

**用途**：提供门架的空间位置和归属关系

**关键字段**：
- `gantry_id`：门架唯一标识
- `route_code`：所属路线（如G4202、G5）
- `section_code`：所属路段（如G4202001）
- `demonstration_id`：所属示范段（如5代表G4202全线）
- `gantry_stake`：桩号
- `geom`：空间坐标（WGS84）

**统计数据**：
```sql
总门架数：279个
有route_code：271个
有section_code：17个不同路段
有demonstration_id：8个示范段
```

---

## 三、多维度评估架构

### 3.1 整体架构图

```
┌──────────────────────────────────────────────────────────────┐
│ 数据源层 (Source Layer)                                       │
│ ┌──────────────────┐  ┌──────────────────┐  ┌─────────────┐ │
│ │ 门架基准          │  │ 收费广场基准      │  │ OD基准      │ │
│ │ 228门架×14批次    │  │ 151广场×14批次   │  │ 2400对     │ │
│ └────────┬─────────┘  └────────┬─────────┘  └──────┬──────┘ │
└──────────┼─────────────────────┼────────────────────┼────────┘
           │                     │                    │
           ▼                     │                    │
┌──────────────────────┐         │                    │
│ 基础层 (Base Layer)  │         │                    │
│ Lv0: Gantry          │         │                    │
│ ───────────────────  │         │                    │
│ baseline_gantry      │         │                    │
│ 228门架×4模式×24h    │         │                    │
└──────────┬───────────┘         │                    │
           │                     │                    │
    ┌──────┼──────┬──────────┐   │                    │
    │      │      │          │   │                    │
    ▼      ▼      ▼          ▼   │                    │
┌────────┐ ┌─────────┐ ┌──────────────┐              │
│Section │ │ Route   │ │Demonstration │              │
│ 维度   │ │ 维度    │ │ 维度         │              │
│ (Lv1)  │ │ (Lv1)  │ │ (Lv1)        │              │
│────────│ │─────────│ │──────────────│              │
│17路段  │ │8条路线  │ │8个示范段     │              │
│section │ │route    │ │demo          │              │
│_hourly │ │_hourly │ │_hourly       │              │
└────────┘ └────┬────┘ └──────────────┘              │
                │                                     │
                ▼                                     │
        ┌───────────────┐                            │
        │ Network维度   │                            │
        │ (Lv2)         │                            │
        │───────────────│                            │
        │ 1个全网单元   │                            │
        │ network       │                            │
        │ _hourly       │                            │
        └───────────────┘                            │
                                                     │
        ┌────────────────────────────────────────┐   │
        │ 独立分析维度 (Independent Dimensions) │   │
        ├────────────────────────────────────────┤   │
        │ • Tollsquare: 151个收费广场进出口   │◄──┘
        │ • OD: 2400个热点OD对                    │◄──┘
        └────────────────────────────────────────┘
```

### 3.2 维度详解

#### 维度1: Section（路段维度）

**定义**：按`section_code`聚合门架数据

**聚合单元**：17个路段
```
G4202路线:
  - G4202001: 32个门架
  - G4202002: 22个门架

G5路线:
  - G0005002: 6个门架
  - G0005003: 26个门架
  - G0005005: 28个门架
  - G0005006: 42个门架
  - G0005007: 28个门架
  - G0005008: 12个门架
  - G0005009: 10个门架

SA2路线:
  - SA002002: 36个门架

其他路线: 7个路段
```

**应用场景**：
- ✅ 路段性能对比（如G4202001 vs G4202002）
- ✅ 路段级瓶颈识别
- ✅ 管理单元的自然划分

**特点**：
- 粒度适中（6-42个门架/路段）
- 部分路段可能跨多个demonstration（如G0005005跨demo1和demo8）

#### 维度2: Route（路线维度）

**定义**：按`route_code`聚合门架数据

**聚合单元**：8条路线
```
G4202:  54个门架（2个路段，1个demo）
G5:     152个门架（7个路段，4个demo）
SA2:    36个门架（1个路段，1个demo）
G76:    20个门架
S81:    3个门架
G42:    2个门架
G4215:  2个门架
G5013:  2个门架
```

**应用场景**：
- ✅ 跨路线性能对比（G4202 vs G5 vs SA2）
- ✅ 完整路线整体评估
- ✅ 用户最常关心的维度（"G4202今天堵不堵"）

**特点**：
- 符合用户认知习惯
- 一条路线可能包含多个demonstration（如G5包含demo1/2/3/8）

#### 维度3: Demonstration（示范段维度）

**定义**：按`demonstration_id`聚合门架数据

**聚合单元**：8个示范段
```
demo1: G5 (40个门架, 3个路段)
demo2: G5 (48个门架, 3个路段)
demo3: G5 (44个门架, 2个路段)
demo5: G4202 (54个门架, 2个路段)
demo6: SA2 (36个门架, 1个路段)
demo8: G5 (20个门架, 1个路段)
demo4: G76 (20个门架)
demo7: S81 (3个门架)
```

**应用场景**：
- ✅ 项目管理维度（按示范工程评估）
- ✅ 政策效果评估
- ✅ 跨项目对比分析

**特点**：
- 每个demonstration只包含一条route
- 但一条route可能分多个demonstration（如G5分为4个）

#### 维度4: Network（全网维度）

**定义**：全部门架聚合

**聚合单元**：1个（all_network）

**应用场景**：
- ✅ 整体路网运行状态
- ✅ 宏观趋势分析
- ✅ 全网KPI计算

**特点**：
- 可从Route维度聚合而来（加权平均）
- 最粗粒度

### 3.3 维度关系矩阵

|   | Section | Route | Demonstration | Network |
|---|---------|-------|---------------|---------|
| **聚合单元数** | 17 | 8 | 8 | 1 |
| **平均门架数** | 13.4 | 28.5 | 28.5 | 228 |
| **是否跨其他维度** | 可跨demo | 可跨demo | 不跨route | - |
| **管理视角** | 路段管理 | 路线运营 | 项目评估 | 全局监控 |
| **用户关注度** | 中 | 高 | 低 | 中 |

### 3.4 独立分析维度

#### Tollsquare维度（收费广场）

**定位**：补充门架数据的空白区域

**数据特点**：
- 151个收费广场进出口
- 有holiday_nofree模式（门架数据缺失）
- 直接来自收费系统，准确度高

**用途**：
- 收费站性能分析
- 入口/出口流量分析
- 不参与空间聚合，独立维度

#### OD维度

**定位**：路径级流量分析

**数据特点**：
- 2400个热点OD对
- 覆盖率20.37%（高流量部分）
- gantry-gantry和tollsquare-tollsquare两种类型

**用途**：
- 出行时间分析
- 路径流量分析
- 热点OD识别
- 不参与空间聚合，独立维度

---

## 四、数据库架构设计

### 4.1 表结构设计

#### 基础层表

**highway.baseline_gantry_hourly**（已存在）

```sql
CREATE TABLE highway.baseline_gantry_hourly (
    gantry_id VARCHAR(50) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,  -- workday/weekend/holiday_free/holiday_nofree
    hour INTEGER NOT NULL CHECK (hour BETWEEN 0 AND 23),
    baseline_batch_id VARCHAR(50) NOT NULL,

    -- 流量统计
    mean_flow NUMERIC(10, 2),
    median_flow NUMERIC(10, 2),
    p75_flow NUMERIC(10, 2),
    p85_flow NUMERIC(10, 2),
    p95_flow NUMERIC(10, 2),
    stddev_flow NUMERIC(10, 2),

    -- 车型流量（6类）
    passenger_small NUMERIC(10, 2),
    passenger_large NUMERIC(10, 2),
    truck_small NUMERIC(10, 2),
    truck_large NUMERIC(10, 2),
    special_small NUMERIC(10, 2),
    special_large NUMERIC(10, 2),
    truck_ratio NUMERIC(6, 4),

    -- 速度指标
    avg_speed NUMERIC(10, 2),
    free_flow_speed NUMERIC(10, 2),

    -- 容量估算
    estimated_capacity NUMERIC(10, 2),  -- 使用P85反推：capacity = p85 / 0.85

    -- 元数据
    sample_count INTEGER,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (gantry_id, pattern_type, hour, baseline_batch_id)
);
```

#### Section维度表

**highway.baseline_section_hourly**（新建）

```sql
CREATE TABLE highway.baseline_section_hourly (
    section_code VARCHAR(20) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,
    hour INTEGER NOT NULL,
    baseline_batch_id VARCHAR(50) NOT NULL,

    -- [相同的流量/车型/速度/容量指标]

    -- 元数据（记录该section的归属关系）
    route_code VARCHAR(20),                  -- 所属路线
    demonstration_ids INTEGER[],             -- 可能跨多个demonstration
    gantry_count INTEGER,                    -- 包含的门架数
    gantry_ids TEXT[],                       -- 门架ID列表（可追溯）

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (section_code, pattern_type, hour, baseline_batch_id)
);

CREATE INDEX idx_section_route ON highway.baseline_section_hourly(route_code);
CREATE INDEX idx_section_batch ON highway.baseline_section_hourly(baseline_batch_id);
```

#### Route维度表

**highway.baseline_route_hourly**（新建）

```sql
CREATE TABLE highway.baseline_route_hourly (
    route_code VARCHAR(20) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,
    hour INTEGER NOT NULL,
    baseline_batch_id VARCHAR(50) NOT NULL,

    -- [相同的流量/车型/速度/容量指标]

    -- 元数据
    section_count INTEGER,                   -- 包含的路段数
    demonstration_ids INTEGER[],             -- 跨多个demonstration
    gantry_count INTEGER,
    section_codes TEXT[],                    -- 路段列表

    PRIMARY KEY (route_code, pattern_type, hour, baseline_batch_id)
);

CREATE INDEX idx_route_batch ON highway.baseline_route_hourly(baseline_batch_id);
```

#### Demonstration维度表

**highway.baseline_demonstration_hourly**（新建）

```sql
CREATE TABLE highway.baseline_demonstration_hourly (
    demonstration_id INTEGER NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,
    hour INTEGER NOT NULL,
    baseline_batch_id VARCHAR(50) NOT NULL,

    -- [相同的流量/车型/速度/容量指标]

    -- 元数据
    route_code VARCHAR(20),                 -- 所属路线（每个demo只有1条route）
    section_count INTEGER,
    gantry_count INTEGER,
    section_codes TEXT[],

    PRIMARY KEY (demonstration_id, pattern_type, hour, baseline_batch_id)
);

CREATE INDEX idx_demo_route ON highway.baseline_demonstration_hourly(route_code);
CREATE INDEX idx_demo_batch ON highway.baseline_demonstration_hourly(baseline_batch_id);
```

#### Network维度表

**highway.baseline_network_hourly**（已存在，修改聚合逻辑）

### 4.2 独立维度表

**highway.baseline_tollsquare_entry_hourly**（已存在）
**highway.baseline_tollsquare_exit_hourly**（已存在）
**highway.baseline_od_hourly**（已存在）

保持现有结构不变。

---

## 五、聚合计算策略

### 5.1 聚合原则

**核心思路**：从门架层**并行聚合**到3个平行维度（Section/Route/Demo），然后从Route聚合到Network。

**聚合公式**：
- 流量指标（mean/median/p85/p95）：**加权平均**
- 车型流量：**求和**
- 速度指标：**平均**
- 容量指标：**求和**

### 5.2 聚合函数设计

#### Section聚合函数

```sql
CREATE OR REPLACE FUNCTION highway.aggregate_section_baseline(
    p_batch_id VARCHAR DEFAULT NULL
) RETURNS TEXT AS $$
DECLARE
    v_batch_id VARCHAR(50);
    v_inserted_count INT := 0;
BEGIN
    -- 确定批次ID
    IF p_batch_id IS NULL THEN
        SELECT baseline_batch_id INTO v_batch_id
        FROM highway.baseline_metadata
        ORDER BY highway_process_time DESC LIMIT 1;
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    -- 删除旧数据
    DELETE FROM highway.baseline_section_hourly
    WHERE baseline_batch_id = v_batch_id;

    -- 从Gantry聚合到Section
    INSERT INTO highway.baseline_section_hourly (
        section_code, pattern_type, hour, baseline_batch_id,
        mean_flow, median_flow, p85_flow, p95_flow, stddev_flow,
        passenger_small, passenger_large, truck_small, truck_large,
        special_small, special_large, truck_ratio,
        avg_speed, free_flow_speed, estimated_capacity,
        route_code, demonstration_ids, gantry_count, gantry_ids
    )
    SELECT
        pg.section_code,
        g.pattern_type,
        g.hour,
        g.baseline_batch_id,
        -- 流量加权平均
        ROUND(AVG(g.mean_flow), 2) AS mean_flow,
        ROUND(AVG(g.median_flow), 2) AS median_flow,
        ROUND(AVG(g.p85_flow), 2) AS p85_flow,
        ROUND(AVG(g.p95_flow), 2) AS p95_flow,
        ROUND(SQRT(AVG(g.stddev_flow * g.stddev_flow)), 2) AS stddev_flow,
        -- 车型求和
        ROUND(SUM(g.passenger_small), 2) AS passenger_small,
        ROUND(SUM(g.passenger_large), 2) AS passenger_large,
        ROUND(SUM(g.truck_small), 2) AS truck_small,
        ROUND(SUM(g.truck_large), 2) AS truck_large,
        ROUND(SUM(g.special_small), 2) AS special_small,
        ROUND(SUM(g.special_large), 2) AS special_large,
        ROUND(AVG(g.truck_ratio), 4) AS truck_ratio,
        -- 速度平均
        ROUND(AVG(g.avg_speed), 2) AS avg_speed,
        ROUND(AVG(g.free_flow_speed), 2) AS free_flow_speed,
        -- 容量求和
        ROUND(SUM(g.estimated_capacity), 2) AS estimated_capacity,
        -- 元数据
        MAX(pg.route_code) AS route_code,
        ARRAY_AGG(DISTINCT pg.demonstration_id) AS demonstration_ids,
        COUNT(DISTINCT g.gantry_id) AS gantry_count,
        ARRAY_AGG(DISTINCT g.gantry_id) AS gantry_ids
    FROM highway.baseline_gantry_hourly g
    INNER JOIN dim.point_gantry pg ON g.gantry_id = pg.gantry_id
    WHERE g.baseline_batch_id = v_batch_id
      AND pg.section_code IS NOT NULL
    GROUP BY pg.section_code, g.pattern_type, g.hour, g.baseline_batch_id;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    RETURN FORMAT('SUCCESS: Section baseline aggregated. Records: %s', v_inserted_count);
END;
$$ LANGUAGE plpgsql;
```

**类似函数**：
- `highway.aggregate_route_baseline()`
- `highway.aggregate_demonstration_baseline()`
- `highway.aggregate_network_baseline()` （从Route聚合）

### 5.3 执行脚本

```sql
-- 完整聚合执行脚本
-- 文件: sql/01_schema/05_execute_multidim_aggregation.sql

\echo '==================== Multi-Dimension Aggregation ===================='

-- Step 1: 从Gantry并行聚合到3个平行维度
\echo '[1/4] Aggregating Gantry → Section...'
SELECT highway.aggregate_section_baseline('20240608_20241108');

\echo '[2/4] Aggregating Gantry → Route...'
SELECT highway.aggregate_route_baseline('20240608_20241108');

\echo '[3/4] Aggregating Gantry → Demonstration...'
SELECT highway.aggregate_demonstration_baseline('20240608_20241108');

-- Step 2: 从Route聚合到Network
\echo '[4/4] Aggregating Route → Network...'
SELECT highway.aggregate_network_baseline('20240608_20241108');

\echo '==================== Aggregation Complete ===================='
```

---

## 六、前端展示设计

### 6.1 维度选择器

```html
<div class="dimension-selector">
    <h3>选择评估维度</h3>
    <div class="dimension-options">
        <div class="dimension-card" data-dimension="gantry">
            <div class="icon">📍</div>
            <h4>门架维度</h4>
            <p>228个门架点位</p>
            <span class="level">Lv0 - 基础层</span>
        </div>

        <div class="dimension-card" data-dimension="section">
            <div class="icon">📏</div>
            <h4>路段维度</h4>
            <p>17个路段</p>
            <span class="level">Lv1 - 聚合层</span>
        </div>

        <div class="dimension-card" data-dimension="route">
            <div class="icon">🛣️</div>
            <h4>路线维度</h4>
            <p>8条路线</p>
            <span class="level">Lv1 - 聚合层</span>
        </div>

        <div class="dimension-card" data-dimension="demonstration">
            <div class="icon">🎯</div>
            <h4>示范段维度</h4>
            <p>8个示范段</p>
            <span class="level">Lv1 - 聚合层</span>
        </div>

        <div class="dimension-card" data-dimension="network">
            <div class="icon">🌐</div>
            <h4>全网维度</h4>
            <p>1个路网</p>
            <span class="level">Lv2 - 宏观层</span>
        </div>
    </div>
</div>

<div class="independent-dimensions">
    <h3>独立分析维度</h3>
    <div class="independent-options">
        <button class="ind-dim-btn" data-dim="tollsquare">
            收费广场 (151个)
        </button>
        <button class="ind-dim-btn" data-dim="od">
            OD对 (2400个)
        </button>
    </div>
</div>
```

### 6.2 数据导出脚本

**sql/04_exports/export_multidim_trend_data.sql**

```sql
-- 导出所有维度的趋势数据

-- 1. 门架层（全部228个门架）
\o 'd:/projects/homds/web/monitoring/data_gantry_trend.js'
SELECT 'const gantryTrendData = ' || json_agg(...)::TEXT || ';'
FROM highway.baseline_gantry_hourly;

-- 2. Section层（全部17个路段）
\o 'd:/projects/homds/web/monitoring/data_section_trend.js'
SELECT 'const sectionTrendData = ' || json_agg(...)::TEXT || ';'
FROM highway.baseline_section_hourly;

-- 3. Route层（全部8条路线）
\o 'd:/projects/homds/web/monitoring/data_route_trend.js'
SELECT 'const routeTrendData = ' || json_agg(...)::TEXT || ';'
FROM highway.baseline_route_hourly;

-- 4. Demonstration层（全部8个示范段）
\o 'd:/projects/homds/web/monitoring/data_demo_trend.js'
SELECT 'const demoTrendData = ' || json_agg(...)::TEXT || ';'
FROM highway.baseline_demonstration_hourly;

-- 5. Network层（1个全网）
\o 'd:/projects/homds/web/monitoring/data_network_trend.js'
SELECT 'const networkTrendData = ' || json_agg(...)::TEXT || ';'
FROM highway.baseline_network_hourly;

-- 6. 单元列表元数据
\o 'd:/projects/homds/web/monitoring/data_unit_metadata.js'
SELECT 'const unitMetadata = {' ||
    '  gantry: ' || (SELECT json_agg(...) FROM dim.point_gantry) || ',' ||
    '  section: ' || (SELECT json_agg(...) FROM (SELECT DISTINCT section_code, route_code FROM dim.point_gantry)) || ',' ||
    '  route: ' || (SELECT json_agg(...) FROM (SELECT DISTINCT route_code FROM dim.point_gantry)) || ',' ||
    '  demonstration: ' || (SELECT json_agg(...) FROM (SELECT DISTINCT demonstration_id FROM dim.point_gantry WHERE demonstration_id IS NOT NULL)) ||
'};';
```

---

## 七、关键指标与分析

### 7.1 核心KPI

**流量指标**：
- mean_flow：平均流量（veh/h）
- p85_flow：85分位流量（接近峰值）
- p95_flow：95分位流量（极端峰值）

**容量指标**：
- estimated_capacity：估算容量（使用P85反推：capacity = p85 / 0.85）
- v_c_ratio：流量容量比（当前流量 / 估算容量）

**车型指标**：
- truck_ratio：货车占比
- 6类车型分类流量

**性能指标**：
- avg_speed：平均速度
- free_flow_speed：自由流速度

### 7.2 异常检测阈值

**基于Z-score的异常检测**：
```
Z = (当前值 - 基准均值) / 基准标准差

异常等级：
- Z > 2.0：高异常（very_high/very_low）
- 1.5 < Z ≤ 2.0：异常（high/low）
- |Z| ≤ 1.5：正常（normal）
```

**基于P85的超限检测**：
```
超限率 = (当前流量 - P85流量) / P85流量

预警等级：
- 超限率 > 30%：严重超限
- 20% < 超限率 ≤ 30%：超限
- 超限率 ≤ 20%：正常
```

---

## 八、实施路线图

### Phase 1: 数据库重构（Week 1-2）

**任务**：
1. ✅ 删除废弃的Edge/Node层表和函数
2. 创建Section/Route/Demo维度表
3. 编写聚合函数
4. 删除废弃的Facility表

**验收标准**：
- 所有表创建成功
- 聚合函数通过单元测试

### Phase 2: 数据迁移（Week 3）

**任务**：
1. 重新聚合14批次数据
2. 验证数据完整性（100%门架覆盖）
3. 生成数据质量报告

**验收标准**：
- 每个维度每个批次的记录数符合预期
- 无数据缺失

### Phase 3: 前端重构（Week 4-5）

**任务**：
1. 修改维度选择器
2. 重写数据导出脚本
3. 更新趋势分析页面
4. 批次对比功能适配

**验收标准**：
- 所有维度可正常切换
- 趋势图正确渲染

### Phase 4: 文档与归档（Week 6）

**任务**：
1. 编写新方案文档
2. 归档废弃的G4202专项方案
3. 更新README和CLAUDE.md

**验收标准**：
- 文档完整清晰
- 旧文档已归档

---

## 九、附录

### 9.1 废弃架构对比

| 项目 | v0.6.0（废弃） | v0.7.0（新架构） |
|------|---------------|-----------------|
| **基础层** | Edge层（仿真路网边） | Gantry层（真实门架） |
| **覆盖率** | 8.1%（97/1198条边） | 100%（228/228门架） |
| **聚合层** | Node→Facility→Network | Section/Route/Demo→Network |
| **维度数** | 3层（固定层级） | 4维度（平行+独立） |
| **适用范围** | G4202专项 | 全路网通用 |
| **数据稳定性** | 批次间差异巨大 | 稳定一致 |

### 9.2 数据统计

**门架分布**：
```
总门架数：228个
G4202：54个（23.7%）
G5：152个（66.7%）
SA2：36个（15.8%）
其他：26个（11.4%）
```

**聚合单元统计**：
```
Section维度：17个路段
Route维度：8条路线
Demonstration维度：8个示范段
Network维度：1个全网
Tollsquare维度：151个收费广场
OD维度：2400个热点OD对
```

### 9.3 关键SQL查询示例

**查询某路线的小时流量趋势**：
```sql
SELECT
    baseline_batch_id,
    pattern_type,
    hour,
    mean_flow,
    p85_flow
FROM highway.baseline_route_hourly
WHERE route_code = 'G4202'
  AND pattern_type = 'workday'
ORDER BY baseline_batch_id, hour;
```

**对比两个批次的路段流量差异**：
```sql
SELECT
    a.section_code,
    a.mean_flow AS batch1_flow,
    b.mean_flow AS batch2_flow,
    ROUND((b.mean_flow - a.mean_flow) / a.mean_flow * 100, 2) AS change_pct
FROM highway.baseline_section_hourly a
INNER JOIN highway.baseline_section_hourly b
    ON a.section_code = b.section_code
   AND a.pattern_type = b.pattern_type
   AND a.hour = b.hour
WHERE a.baseline_batch_id = '20240608_20241108'
  AND b.baseline_batch_id = '20250609_20250706'
  AND a.pattern_type = 'workday'
  AND a.hour = 8;
```

---

**文档结束**

**下一步**：参考《多维度聚合架构设计.md》了解详细的技术实现细节。
