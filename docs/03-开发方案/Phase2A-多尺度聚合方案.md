# Phase 2A: 多尺度聚合实现方案

**版本**: v1.0
**创建日期**: 2025-10-02
**适用版本**: HOMDS v0.6.0
**状态**: 实施中

---

## 📋 Phase 2A 目标

**核心任务**：实现设施层和路网层基准的聚合计算，综合三类基准数据源

**输入数据源**（Phase 1/2B/2C 已完成）：
1. ✅ **门架基准** - `highway.baseline_gantry_hourly`（228门架，10,895条）
2. ✅ **收费广场基准** - `highway.baseline_tollsquare_entry/exit_hourly`（151收费广场，~13,600条）
3. ✅ **OD基准** - `highway.baseline_od_hourly`（Top-2400 OD对，114,022条）

**输出目标**：
- 🎯 **设施层基准** - `highway.baseline_facility_hourly`（聚合门架+收费广场）
- 🎯 **路网层基准** - `highway.baseline_network_hourly`（聚合设施层）
- 🎯 **holiday_free模式补充** - 为所有层级补充第4种模式

---

## 🔍 数据源分析

### 1. 门架基准（Phase 1）

**表**: `highway.baseline_gantry_hourly`

**数据特征**：
- 门架数量：228个
- 模式覆盖：workday, weekend（2种）
- 记录数：10,895条（228 × 2模式 × ~24小时）
- 缺失：holiday_free, holiday_nofree

**ID格式示例**：
- `G000551002000110010` - 门架编码
- `G420151001000110010` - G4202路段门架

**聚合用途**：
- ✅ 为设施层提供门架流量数据
- ✅ 通过门架ID前缀匹配设施单元

### 2. 收费广场基准（Phase 2B）

**表**:
- `highway.baseline_tollsquare_entry_hourly` - 入口基准（6,855条）
- `highway.baseline_tollsquare_exit_hourly` - 出口基准（6,746条）

**数据特征**：
- 收费广场数量：151个
- 模式覆盖：workday, weekend, holiday_nofree（3种）
- 缺失：holiday_free

**ID格式示例**：
- `G00055100200104010` - 收费广场编码

**聚合用途**：
- ✅ 为设施层提供收费站流量数据（比门架更直接）
- ✅ 通过 square_code 匹配 facility_id（toll_station类型）

**映射关系**：
```sql
-- 收费广场 → 设施单元映射
-- square_code: G00055100200104010
-- facility_id: toll_station_G0005001SFZ03
-- 映射规则：提取路线+路段编号（G0005001）
```

### 3. OD基准（Phase 2C）

**表**: `highway.baseline_od_hourly`

**数据特征**：
- OD对数量：2,400个（Top-2400高流量OD）
- OD组合类型：
  - `gantry-gantry`: 门架到门架
  - `tollsquare-tollsquare`: 收费广场到收费广场
- 模式覆盖：workday, weekend（2种）
- 记录数：114,022条（2,400对 × 2模式 × ~24小时）
- 覆盖率：20.37%（覆盖全量295,429条中的高流量部分）

**聚合用途**：
- 🔶 路径级分析（不直接参与设施/路网聚合）
- 🔶 可用于验证设施间流量关系

---

## 🏗️ 聚合架构设计

### 整体流程

```
┌─────────────────────────────────────────────────────────────────┐
│                    Phase 1/2B/2C 数据源                         │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │ 门架基准     │  │ 收费广场基准 │  │ OD基准       │          │
│  │ (228门架)    │  │ (151收费广场)│  │ (2400 OD对)  │          │
│  │ 2模式×24h    │  │ 3模式×24h    │  │ 2模式×24h    │          │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │
│         │                 │                 │                   │
└─────────┼─────────────────┼─────────────────┼───────────────────┘
          │                 │                 │
          ▼                 │                 │ (独立分析)
  ┌───────────────────────┐ │                 │
  │  门架→设施映射         │ │                 │
  │  基于ID前缀匹配        │◄┘                 │
  │  facility_id 包含      │                   │
  │  门架/收费广场流量     │                   │
  └───────────┬───────────┘                   │
              ▼                               ▼
    ┌─────────────────────┐         ┌─────────────────────┐
    │ Phase 2A: 设施层聚合│         │ OD分析（Phase 4+）  │
    │ ─────────────────── │         │ ─────────────────── │
    │ • 门架流量聚合       │         │ • 路径流量分析      │
    │ • 收费广场流量整合   │         │ • 出行时间分析      │
    │ • 多模式覆盖         │         │ • 热点OD识别        │
    │ • 271个设施单元      │         │ • 不参与空间聚合    │
    └───────────┬─────────┘         └─────────────────────┘
                │
                ▼
      ┌─────────────────────┐
      │ Phase 2A: 路网层聚合│
      │ ─────────────────── │
      │ • 设施→路网聚合      │
      │ • 基于facility_ids[] │
      │ • 容量利用率计算     │
      │ • 8个路网单元        │
      └───────────┬─────────┘
                  │
                  ▼
        ┌─────────────────────┐
        │ Phase 2A: 模式补充  │
        │ ─────────────────── │
        │ • holiday_free补充  │
        │ • 使用workday数据   │
        │ • 三层级全覆盖      │
        └─────────────────────┘
```

---

## 📐 设施层聚合方案

### 1. 聚合逻辑

**目标表**: `highway.baseline_facility_hourly`

**数据来源优先级**：
1. **优先使用收费广场基准**（如果设施是 toll_station）
   - 收费广场数据更准确（直接从收费系统获取）
   - 覆盖入口+出口流量
2. **补充使用门架基准**（其他设施类型）
   - service_area（服务区）
   - interchange（互通）

**聚合维度**：
- `facility_id` - 设施ID（来自 dim.multiscale_facility_units）
- `facility_type` - 设施类型（toll_station/service_area/interchange）
- `pattern_type` - 模式类型（workday/weekend/holiday_nofree）
- `hour` - 小时（0-23）

### 2. 映射关系

#### 2.1 收费站 → 收费广场映射

```sql
-- 示例：
-- facility_id: toll_station_G0005001SFZ03
-- square_code: G00055100200104010
--
-- 映射规则：
-- 1. 提取设施ID中的路线+路段：G0005001
-- 2. 匹配收费广场编码中包含该段的记录
-- 3. 区分入口/出口（entry/exit）
```

**SQL实现**：
```sql
-- 匹配收费站入口
SELECT te.square_code, te.mean_flow, te.pattern_type, te.hour
FROM highway.baseline_tollsquare_entry_hourly te
WHERE te.square_code LIKE '%' ||
      SUBSTRING('toll_station_G0005001SFZ03' FROM 'G(\d{7})') || '%'
```

#### 2.2 门架 → 设施映射

```sql
-- 示例：
-- facility_id: interchange_G4202_12
-- gantry_id: G420200100104010
--
-- 映射规则：
-- 1. 提取路线编号：G4202
-- 2. 匹配门架ID中包含该路线的记录
-- 3. 按设施单元的 node_ids 进一步过滤
```

### 3. 聚合计算方法

**流量指标（取平均）**：
- `mean_flow` = AVG(源数据.mean_flow)
- `median_flow` = AVG(源数据.median_flow)
- `p85_flow` = AVG(源数据.p85_flow)
- `stddev_flow` = SQRT(AVG(源数据.stddev_flow^2))  -- 方差平均后开方

**车型流量（求和）**：
- `passenger_small` = SUM(源数据.passenger_small)
- `truck_ratio` = 加权平均

**容量估算（求和）**：
- `estimated_capacity` = SUM(源数据.estimated_capacity)

**元数据**：
- `gantry_count` = COUNT(DISTINCT gantry_id)  -- 包含的门架数
- `tollsquare_count` = COUNT(DISTINCT square_code)  -- 包含的收费广场数

---

## 📊 路网层聚合方案

### 1. 聚合逻辑

**目标表**: `highway.baseline_network_hourly`

**数据来源**: `highway.baseline_facility_hourly`（设施层）

**聚合维度**：
- `network_id` - 路网ID（来自 dim.multiscale_network_units）
- `network_name` - 路网名称
- `pattern_type` - 模式类型
- `hour` - 小时

**映射关系**：
- 使用 `dim.multiscale_network_units.facility_ids[]` 数组
- 匹配所有属于该路网的设施

### 2. 路网单元

**8个路网单元**：
1. `G4202_region` - 成都绕城（环线区域）- 41个设施
2. `G5_corridor` - G5南段（成都-绵阳主线走廊）- 115个设施
3. `G76_corridor` - G76长距离走廊 - 27个设施
4. `SA2_region` - 第二绕城（环线区域）- 37个设施
5. `G4215_corridor_segment` - G4215路网 - 12个设施
6. `S4_corridor_segment` - S4路网 - 20个设施
7. `S57_corridor_segment` - S57路网 - 1个设施
8. `S81_corridor_segment` - S81路网 - 8个设施

### 3. 聚合计算方法

**流量指标（取平均）**：
- 反映路网平均流量水平

**车型流量（求和）**：
- 反映路网总流量

**容量指标**：
- `avg_capacity_utilization` = AVG(p85_flow) / SUM(estimated_capacity)
- `total_estimated_capacity` = SUM(estimated_capacity)

**元数据**：
- `facility_count` = COUNT(DISTINCT facility_id)
- `gantry_count` = SUM(gantry_count)

---

## 🔄 holiday_free 模式补充方案

### 1. 补充策略

**问题**：
- Baseline 数据源不提供 `holiday_free` 模式
- 仅提供 workday, weekend, holiday_nofree（3种）

**解决方案**：
- 使用 `workday` 数据作为 `holiday_free` 的初始值
- 理由：节假日免费通行时，流量模式接近工作日（出行需求高）

**实施范围**：
- 门架层：`baseline_gantry_hourly`
- 设施层：`baseline_facility_hourly`
- 路网层：`baseline_network_hourly`

### 2. 补充逻辑

```sql
-- 伪代码
INSERT INTO baseline_*_hourly (
    ..., pattern_type, ...
)
SELECT
    ..., 'holiday_free' AS pattern_type, ...
FROM baseline_*_hourly
WHERE pattern_type = 'workday'
  AND NOT EXISTS (
      -- 避免重复插入
      SELECT 1 FROM baseline_*_hourly hf
      WHERE hf.facility_id = baseline_*_hourly.facility_id
        AND hf.pattern_type = 'holiday_free'
        AND hf.hour = baseline_*_hourly.hour
  );
```

**标记补充数据**：
- `sample_count = 0` - 标记为补充数据（非实际样本）
- 元数据中记录补充信息

---

## 🛠️ 实施计划

### 实施步骤

**Step 1: 创建聚合函数**
- ✅ `highway.aggregate_facility_baseline(batch_id)`
- ✅ `highway.aggregate_network_baseline(batch_id)`
- ✅ `highway.supplement_holiday_free_baseline(batch_id)`

**Step 2: 执行聚合流程**
- ✅ `highway.execute_phase2a_aggregation(batch_id)` - 主函数

**Step 3: 数据验证**
- ✅ 检查设施层记录数
- ✅ 检查路网层记录数
- ✅ 检查模式覆盖（4种）
- ✅ 检查数据质量

### SQL脚本文件

**主脚本**: `sql/01_schema/01_create_highway_aggregation_functions.sql`

**包含函数**：
1. `aggregate_facility_baseline(batch_id)` - 设施层聚合
2. `aggregate_network_baseline(batch_id)` - 路网层聚合
3. `supplement_holiday_free_baseline(batch_id)` - 模式补充
4. `execute_phase2a_aggregation(batch_id)` - 完整流程

---

## ✅ 验收标准

### 1. 数据量检查

```sql
-- 设施层：271个设施 × 4模式 × 24小时 = ~26,000条
SELECT COUNT(*) FROM highway.baseline_facility_hourly;
-- 预期：>= 20,000条（部分设施可能缺少某些模式）

-- 路网层：8个路网 × 4模式 × 24小时 = 768条
SELECT COUNT(*) FROM highway.baseline_network_hourly;
-- 预期：>= 600条

-- 检查模式覆盖
SELECT pattern_type, COUNT(*)
FROM highway.baseline_facility_hourly
GROUP BY pattern_type;
-- 预期：4种模式（workday, weekend, holiday_free, holiday_nofree）
```

### 2. 数据质量检查

```sql
-- 检查设施层聚合来源
SELECT
    facility_type,
    COUNT(*) as total_records,
    AVG(gantry_count) as avg_gantries,
    COUNT(DISTINCT facility_id) as unique_facilities
FROM highway.baseline_facility_hourly
GROUP BY facility_type;

-- 检查路网层聚合
SELECT
    network_id,
    network_name,
    AVG(facility_count) as avg_facilities,
    AVG(gantry_count) as avg_gantries,
    AVG(avg_capacity_utilization) as avg_util
FROM highway.baseline_network_hourly
GROUP BY network_id, network_name
ORDER BY network_id;
```

### 3. 映射完整性检查

```sql
-- 检查收费站是否正确映射到收费广场
SELECT
    f.facility_id,
    f.facility_type,
    f.gantry_count,
    COUNT(*) as hour_patterns
FROM highway.baseline_facility_hourly f
WHERE f.facility_type = 'toll_station'
GROUP BY f.facility_id, f.facility_type, f.gantry_count
HAVING COUNT(*) < 90  -- 期望至少有 4模式 × 24小时 = 96条，允许部分缺失
ORDER BY hour_patterns;
```

### 4. 元数据验证

```sql
-- 检查批次元数据
SELECT * FROM highway.v_baseline_summary;

-- 预期：
-- facility_records: ~20,000+
-- network_records: ~600+
-- missing_holiday_free_count: 0（已补充）
-- data_quality_score: >= 90.0
```

---

## 📊 预期成果

### 数据层成果

**新增记录数**：
- 设施层基准：~20,000条
- 路网层基准：~600条
- holiday_free补充：~15,000条（三层级）

**数据覆盖**：
- ✅ 3种设施类型（toll_station, service_area, interchange）
- ✅ 8个路网单元（覆盖G4202、G5、G76等主要路线）
- ✅ 4种模式类型（完整覆盖）
- ✅ 24小时全天候（逐小时粒度）

### 功能层成果

**核心函数**：
- `aggregate_facility_baseline()` - 设施层聚合
- `aggregate_network_baseline()` - 路网层聚合
- `supplement_holiday_free_baseline()` - 模式补充
- `execute_phase2a_aggregation()` - 一键执行

**查询支持**：
- 支持按设施ID查询基准
- 支持按路网ID查询基准
- 支持按模式和小时过滤

---

## 🔮 后续阶段

### Phase 3: 基准更新机制
- 批次检测（检测 baseline 新批次）
- 增量更新（自动导入新批次）
- 历史版本管理

### Phase 4: 状态监测
- DWD 周流量聚合（实时数据）
- 基准对比（当前 vs 基准）
- 异常检测（Z-score方法）

### Phase 5: 可视化
- REST API 开发
- Web 仪表板
- 多尺度对比视图

---

## 📝 关键决策记录

### 决策1: 收费广场数据优先级

**问题**：收费站设施既有门架数据，又有收费广场数据，如何选择？

**决策**：优先使用收费广场数据

**理由**：
- 收费广场数据来自收费系统，更准确
- 包含入口+出口细分，信息更丰富
- 门架数据作为补充（用于其他设施类型）

### 决策2: OD数据不参与空间聚合

**问题**：OD基准是否应该参与设施/路网聚合？

**决策**：OD数据独立分析，不参与空间聚合

**理由**：
- OD数据是路径级分析（起点→终点）
- 设施/路网聚合是空间截面分析
- 两者分析维度不同，不应混合
- OD数据用于路径分析、出行时间分析（Phase 4+）

### 决策3: holiday_free 使用 workday 补充

**问题**：如何处理缺失的 holiday_free 模式？

**决策**：使用 workday 数据作为初始值

**理由**：
- 节假日免费通行时，出行需求高（类似工作日）
- 比使用 weekend 更合理（周末出行需求较低）
- 未来可基于真实数据更新

---

## 🎯 成功标准

**Phase 2A 完成标准**：
- ✅ 设施层基准覆盖 271个设施单元
- ✅ 路网层基准覆盖 8个路网单元
- ✅ 4种模式全覆盖（workday/weekend/holiday_free/holiday_nofree）
- ✅ 数据质量评分 >= 90.0
- ✅ 聚合函数全部通过测试
- ✅ 元数据正确记录

**下一步行动**：
1. 执行聚合函数
2. 验证数据质量
3. 更新文档和CHANGELOG
4. 准备 Phase 3 开发

---

**文档作者**: Claude Code
**最后更新**: 2025-10-02
**状态**: ✅ 方案完成，待实施
