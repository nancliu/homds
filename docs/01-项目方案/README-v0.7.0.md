# HOMDS v0.7.0 架构重构文档导航

## 📚 文档总览

v0.7.0是HOMDS项目的重大架构重构版本，**从仿真网络拓扑转向真实门架数据驱动**，解决了v0.6.0中8.1%边覆盖率和2.8%节点覆盖率的问题。

### 核心变更

- ❌ **废弃**：Edge层、Node层、Facility层（基于sim_network拓扑）
- ✅ **新增**：Gantry层、Section层、Route层、Demonstration层（基于真实门架）
- 📈 **提升**：数据覆盖率从8.1% → 100%（228个门架全覆盖）
- 🌐 **扩展**：从G4202专项 → 全部8条路线通用架构

---

## 📖 文档结构

### 1. 主方案文档 ⭐

**[HOMDS-多维度评估架构方案-v0.7.0.md](HOMDS-多维度评估架构方案-v0.7.0.md)**

- **阅读对象**：项目经理、技术负责人、业务分析师
- **核心内容**：
  - 问题背景（v0.6.0架构问题分析）
  - 解决方案（多维度并行聚合架构）
  - 数据源分析（228门架、14批次、4模式）
  - 架构设计（Gantry → Section/Route/Demo → Network）
  - 效果预期（100%覆盖率、8路线支持）

**关键要点**：
```
数据源：228个真实门架（非仿真拓扑）
聚合维度：
  - Section（17个路段，按section_code）
  - Route（8条路线，按route_code）
  - Demonstration（8个示范段，按demonstration_id）
  ↓
  - Network（1个全网）

独立维度：
  - Tollsquare（151个收费广场）
  - OD（2400个OD对）
```

---

### 2. 实施计划文档 📅

**[重构实施计划-v0.7.0.md](重构实施计划-v0.7.0.md)**

- **阅读对象**：开发团队、项目执行人员
- **核心内容**：
  - 6周实施时间线（Week 1-6）
  - 4个阶段详细任务分解
  - 风险控制与回滚策略
  - 验收标准与交付物清单

**实施阶段**：

| 阶段 | 周期 | 核心任务 | 关键产物 |
|------|------|----------|----------|
| **Phase 1** | Week 1-2 | 数据库架构重构 | 4张表、4个聚合函数 |
| **Phase 2** | Week 3 | 数据迁移与验证 | 228门架×14批次数据 |
| **Phase 3** | Week 4-5 | 前端重构 | 7个专题页面 |
| **Phase 4** | Week 6 | 文档归档 | 更新README、CLAUDE.md |

---

### 3. 技术设计文档 🔧

**[多维度聚合架构设计.md](多维度聚合架构设计.md)**

- **阅读对象**：数据库开发者、后端工程师
- **核心内容**：
  - 完整数据库表结构DDL
  - 4个聚合函数实现代码
  - 性能优化策略（索引、分区、并行）
  - 数据验证与质量检查程序

**表结构示例**：

```sql
-- Section层基准表
CREATE TABLE highway.baseline_section_hourly (
    section_code VARCHAR(20) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,
    hour INTEGER NOT NULL,
    baseline_batch_id VARCHAR(50) NOT NULL,

    -- 流量指标
    mean_flow NUMERIC(10, 2),
    p50_flow NUMERIC(10, 2),
    p85_flow NUMERIC(10, 2),

    -- 元数据
    route_code VARCHAR(20),
    demonstration_ids INTEGER[],
    gantry_count INTEGER,
    gantry_ids TEXT[],

    PRIMARY KEY (section_code, pattern_type, hour, baseline_batch_id)
);
```

**4个聚合函数**：
1. `aggregate_section_baseline()` - 路段层聚合
2. `aggregate_route_baseline()` - 路线层聚合
3. `aggregate_demonstration_baseline()` - 示范段层聚合
4. `aggregate_network_baseline()` - 路网层聚合

---

### 4. 前端设计文档 🎨

**[前端展示层设计方案-v0.7.0.md](前端展示层设计方案-v0.7.0.md)**

- **阅读对象**：前端开发者、UI/UX设计师
- **核心内容**：
  - 7个专题页面设计（门架/路段/路线/示范段/路网/收费广场/OD）
  - 交互逻辑与用户体验设计
  - 数据可视化方案（Chart.js、Leaflet、D3.js）
  - 移动端适配策略

**页面架构**：

```
index.html (主入口)
  ├── monitoring/
  │   ├── gantry_overview.html       # 门架层（228单元）
  │   ├── section_analysis.html      # 路段层（17单元）
  │   ├── route_analysis.html        # 路线层（8单元）
  │   ├── demonstration_analysis.html # 示范段层（8单元）
  │   ├── network_dashboard.html     # 路网层（1单元）
  │   ├── tollsquare_monitoring.html # 收费广场（151单元）
  │   └── od_flow_analysis.html      # OD分析（2400对）
  │
  └── baseline/
      ├── batch_history.html         # 批次历程
      └── coverage_report.html       # 覆盖率报告
```

**技术栈**：
- Chart.js - 折线图、饼图、雷达图
- Leaflet.js - 地图与PostGIS几何渲染
- DataTables - 表格交互（排序、搜索、分页）
- D3.js - 热力图（OD矩阵、时间热力）
- Bootstrap 5 - 响应式布局

---

## 🚀 快速开始

### 开发人员

1. **理解架构变更**
   - 阅读 [HOMDS-多维度评估架构方案-v0.7.0.md](HOMDS-多维度评估架构方案-v0.7.0.md)
   - 重点关注"问题分析"和"解决方案"章节

2. **数据库重构**
   - 参考 [多维度聚合架构设计.md](多维度聚合架构设计.md)
   - 执行 sql/01_schema/ 下的新建脚本（待创建）

3. **前端开发**
   - 参考 [前端展示层设计方案-v0.7.0.md](前端展示层设计方案-v0.7.0.md)
   - 开发 web/monitoring/ 下的页面

4. **执行计划**
   - 跟踪 [重构实施计划-v0.7.0.md](重构实施计划-v0.7.0.md) 的周任务

### 项目经理

1. **了解变更背景**
   - 查看 [HOMDS-多维度评估架构方案-v0.7.0.md](HOMDS-多维度评估架构方案-v0.7.0.md) 第2节"问题分析"
   - 理解v0.6.0的数据覆盖率问题（8.1% → 100%）

2. **跟踪实施进度**
   - 使用 [重构实施计划-v0.7.0.md](重构实施计划-v0.7.0.md) 的甘特图
   - 关注关键里程碑（Week 2数据库完成、Week 5前端完成）

3. **风险管理**
   - 查看实施计划第5节"风险控制"
   - 准备回滚策略（v0.6.0归档保留）

---

## 📊 版本对比

| 特性 | v0.6.0 | v0.7.0 |
|------|--------|--------|
| **核心架构** | Edge→Node→Facility→Network | Gantry→Section/Route/Demo→Network |
| **数据覆盖** | 8.1%边、2.8%节点 | 100%门架（228个） |
| **聚合层级** | 4层强制层级 | 2层（并行维度） |
| **路线支持** | G4202专项 | 全部8条路线 |
| **前端页面** | 1个仪表板 | 7个专题页面 |
| **地图渲染** | sim_network几何 | 真实门架几何 |
| **批次对比** | 不支持 | 14批次完整对比 |

---

## 🗂️ 相关文件

### 已归档文档（v0.6.0）

以下文档已废弃，移至 `deprecated_v0.6.0/` 文件夹：

- ❌ 高速公路运营管理决策支持系统项目方案-G4202专项.md
- ❌ 基准分析模块实施方案-桩号匹配优化.md
- ❌ 多尺度评估MVP开发方案.md

### SQL脚本归档

- `sql/01_schema/deprecated_edge_node_v0.6.0/` - Edge/Node层脚本
- `sql/01_schema/03_drop_edge_node_deprecated.sql` - 清理脚本（已执行）

### 待创建文件

数据库脚本（Week 1-2任务）：
- [ ] `sql/01_schema/03b_drop_facility_deprecated.sql`
- [ ] `sql/01_schema/04_create_section_baseline_table.sql`
- [ ] `sql/01_schema/04_create_route_baseline_table.sql`
- [ ] `sql/01_schema/04_create_demonstration_baseline_table.sql`
- [ ] `sql/01_schema/05_create_multidim_aggregation_functions.sql`

前端页面（Week 4-5任务）：
- [ ] `web/monitoring/gantry_overview.html`
- [ ] `web/monitoring/section_analysis.html`
- [ ] `web/monitoring/route_analysis.html`
- [ ] `web/monitoring/demonstration_analysis.html`
- [ ] `web/baseline/batch_history.html`

---

## 📞 联系与支持

- **技术问题**：查看 [多维度聚合架构设计.md](多维度聚合架构设计.md) 的常见问题章节
- **进度更新**：每周五更新 [重构实施计划-v0.7.0.md](重构实施计划-v0.7.0.md) 的完成状态
- **文档贡献**：遵循 `docs/贡献指南.md` 规范

---

**文档版本**: v0.7.0
**最后更新**: 2025-10-04
**维护**: HOMDS项目组
