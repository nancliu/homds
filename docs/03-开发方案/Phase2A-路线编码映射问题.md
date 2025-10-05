# Phase 2A 开发问题：路线编码映射不一致

**问题发现日期**: 2025-10-02
**状态**: 🔴 阻塞 Phase 2A 聚合

---

## 问题描述

在执行 Phase 2A 设施层聚合时，发现 `dim` schema 和 `baseline` schema 中的路线编码格式不一致，导致无法正确匹配门架、收费广场和设施单元数据。

### 聚合执行结果

```
Toll stations aggregated: 0 records
Other facilities aggregated: 0 records
Total facility baseline aggregated: 0 records for 0 facilities
```

---

## 编码格式对比

### DIM Schema（设施单元）

**来源**: `dim.multiscale_facility_units`, `dim.point_gantry`, `dim.point_toll_square`

| DIM route_code | 路线名称 | 设施数量 |
|----------------|----------|----------|
| **G5** | 京昆高速 | 126个 |
| **G76** | 厦蓉高速 | 27个 |
| **G4202** | 成都绕城 | 41个 |
| **SA2** | 成都第二绕城 | 36个 |
| **S81** | 德会高速 | 8个 |
| **G4215** | 蓉遵高速 | 12个 |
| **S4** | - | 20个 |
| **G5013** | - | 少量 |
| **G42** | 沪蓉高速 | 少量 |

### Baseline Schema（门架/收费广场基准）

**来源**: `highway.baseline_gantry_hourly`, `highway.baseline_tollsquare_entry_hourly`

| Baseline ID 前缀 | 推测对应DIM | 数据类型 | 记录数 |
|-----------------|-------------|----------|--------|
| **G0005** | G5 | 门架+收费广场 | 6,626 (门架) + 3,682 (收费广场) |
| **G0076** | G76 | 门架+收费广场 | 861 (门架) + 384 (收费广场) |
| **G4201** | G4202？ | 门架 | 2,112 |
| **S4202** | G4202？SA2？ | 收费广场 | 1,062 |
| **S0081** | S81 | 门架+收费广场 | 48 (门架) + 239 (收费广场) |

### 编码转换规则（推测）

| DIM → Baseline | 转换规则 | 确定性 |
|----------------|----------|--------|
| G5 → G0005 | 零填充到5位 | ✅ 确定 |
| G76 → G0076 | 零填充到5位 | ✅ 确定 |
| S81 → S0081 | 零填充到5位 | ✅ 确定 |
| G4202 → G4201 / S4202 | ❓ 不明确 | ❌ 需确认 |
| SA2 → ? | ❓ 无对应数据 | ❌ 需确认 |
| G4215 → ? | ❓ 无对应数据 | ❌ 需确认 |
| S4 → ? | ❓ 无对应数据 | ❌ 需确认 |

---

## 示例数据

### 设施单元 (DIM)

```sql
SELECT facility_id, route_code FROM dim.multiscale_facility_units LIMIT 3;
```

| facility_id | route_code |
|-------------|------------|
| toll_station_G4202001SFZ01 | G4202 |
| toll_station_G0005001SFZ03 | G5 |
| interchange_G76_12 | G76 |

### 门架ID (Baseline)

```sql
SELECT DISTINCT SUBSTRING(gantry_id, 1, 5) FROM highway.baseline_gantry_hourly;
```

| 前缀 | 数量 |
|------|------|
| G0005 | 6,626 |
| G0076 | 861 |
| G4201 | 2,112 |
| S0081 | 48 |
| S4202 | 1,248 |

### 收费广场编码 (Baseline)

```sql
SELECT DISTINCT SUBSTRING(square_code, 1, 5) FROM highway.baseline_tollsquare_entry_hourly;
```

| 前缀 | 数量 |
|------|------|
| G0005 | 3,682 |
| G0076 | 384 |
| G4201 | 1,488 |
| S0081 | 239 |
| S4202 | 1,062 |

---

## 问题分析

### 1. G4202 的映射歧义

**问题**：
- DIM 中：`G4202`（成都绕城高速）
- Baseline 中：同时存在 `G4201` 和 `S4202`

**可能原因**：
- `G4201` 可能是 G4202 的旧编码
- `S4202` 可能是省道编码（四川省道4202）
- 需要查看 baseline 元数据确认

### 2. SA2 无对应数据

**问题**：
- DIM 中：`SA2`（成都第二绕城）36个设施
- Baseline 中：无 SA2 或 SA002 开头的数据

**影响**：
- SA2 路网的 36 个设施无法聚合基准数据

### 3. 其他路线缺失

类似问题：
- `G4215`（蓉遵高速）12个设施 - Baseline 中无数据
- `S4`（省道4）20个设施 - Baseline 中无数据
- `G5013` - Baseline 中无数据

---

## 解决方案

### 方案 A：创建编码映射表（推荐）⭐

**步骤**：
1. 查询 `baseline.baseflow_batch_stat` 或相关元数据表
2. 确认准确的路线编码映射关系
3. 创建映射表 `highway.route_code_mapping`
4. 修改聚合函数使用映射表

**优点**：
- 准确、可维护
- 支持多对多映射（如 G4202 → [G4201, S4202]）
- 易于扩展

**实施SQL**：
```sql
CREATE TABLE highway.route_code_mapping (
    dim_route_code VARCHAR(20) NOT NULL,
    baseline_code_prefix VARCHAR(10) NOT NULL,
    mapping_type VARCHAR(20),  -- exact/alias/legacy
    notes TEXT,
    PRIMARY KEY (dim_route_code, baseline_code_prefix)
);

-- 插入已知映射
INSERT INTO highway.route_code_mapping VALUES
('G5', 'G0005', 'exact', '京昆高速'),
('G76', 'G0076', 'exact', '厦蓉高速'),
('S81', 'S0081', 'exact', '德会高速'),
('G4202', 'G4201', 'alias', '成都绕城 - 待确认'),
('G4202', 'S4202', 'alias', '成都绕城 - 待确认');
```

### 方案 B：查询 dim.point_* 表交叉验证

**步骤**：
1. 检查 `dim.point_gantry` 的 `gantry_id` 和 `route_code`
2. 提取映射规则
3. 应用到聚合逻辑

**SQL**：
```sql
-- 从 dim 中查找映射关系
SELECT DISTINCT
    route_code AS dim_code,
    SUBSTRING(gantry_id, 1, 5) AS baseline_prefix
FROM dim.point_gantry
WHERE route_code IN ('G5', 'G76', 'G4202', 'S81', 'SA2')
ORDER BY route_code;
```

### 方案 C：使用正则表达式模糊匹配（不推荐）

**缺点**：
- 不准确
- 维护困难
- 可能误匹配

---

## 下一步行动

### 立即行动（今天完成）

1. ✅ **验证映射关系**
   ```sql
   -- 检查 dim.point_gantry 中的映射
   SELECT route_code, SUBSTRING(gantry_id, 1, 7) AS prefix, COUNT(*)
   FROM dim.point_gantry
   GROUP BY route_code, prefix
   ORDER BY route_code;
   ```

2. ✅ **创建映射表**
   - 执行方案 A 的 SQL
   - 填充已知映射关系

3. ✅ **修改聚合函数**
   - 添加 JOIN `highway.route_code_mapping`
   - 更新匹配逻辑

4. ✅ **重新测试聚合**
   - 执行 `highway.execute_phase2a_aggregation()`
   - 验证数据量

### 后续完善（本周完成）

1. 📋 **补充缺失路线数据**
   - 确认 SA2, G4215, S4 是否有 baseline 数据
   - 如无数据，文档标记为"无基准数据"

2. 📋 **更新 Phase 2A 方案文档**
   - 添加编码映射章节
   - 说明数据覆盖范围

3. 📋 **数据质量报告**
   - 统计各路线的基准数据覆盖率
   - 生成缺失数据清单

---

## 影响评估

### 当前影响

- 🔴 **Phase 2A 完全阻塞**：设施层和路网层聚合无法执行
- 🔴 **数据验证无法进行**：无法评估聚合结果质量

### 后续影响

- Phase 3（基准更新）- 依赖 Phase 2A 完成
- Phase 4（状态监测）- 依赖 Phase 2A 完成
- v0.6.0 整体进度延迟

### 工作量估算

- 验证映射关系：1小时
- 创建并填充映射表：30分钟
- 修改聚合函数：1小时
- 测试验证：1小时
- **总计**：约3.5小时

---

## 文档更新

完成后需要更新的文档：
1. `Phase2A-多尺度聚合方案.md` - 添加编码映射章节
2. `数据源整合方案-v0.6.0.md` - 补充映射说明
3. `CHANGELOG.md` - 记录解决方案

---

**状态跟踪**：
- 问题发现：2025-10-02 22:30
- 预计解决：2025-10-02 23:59
- 责任人：Claude Code

