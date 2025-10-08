# Changelog

## v0.7.0 (开发中)

**多维度评估架构重构** - 从仿真网络拓扑转向真实门架数据驱动

### 🎯 核心变更

**架构重大调整**：
- ❌ 废弃：Edge/Node/Facility 三层架构（仿真网络拓扑驱动）
- ✅ 新增：Gantry/Section/Route/Demonstration 四维度架构（真实门架数据驱动）
- 📈 覆盖率提升：8.1% → 100%（228个门架覆盖全部8条路线）
- 🎯 核心转变：从仿真拓扑分析 → 真实业务场景分析

**四维度评估框架**：
1. **门架层 (Gantry)**：228个门架单点流量分析
2. **路段层 (Section)**：相邻门架间路段性能评估
3. **路线层 (Route)**：8条路线整体运行状态
4. **示范段层 (Demonstration)**：重点示范路段深度分析

### 📊 数据架构重构

**废弃表**（v0.6.0）：
- `highway.baseline_edge_hourly` / `baseline_edge_daily` / `baseline_edge_weekly`
- `highway.baseline_node_hourly` / `baseline_node_daily` / `baseline_node_weekly`
- `highway.baseline_facility_hourly` / `baseline_facility_daily` / `baseline_facility_weekly`

**新增表**（v0.7.0）：
- `highway.baseline_gantry_*` - 门架层基准（228个门架×3时间粒度）
- `highway.baseline_section_*` - 路段层基准
- `highway.baseline_route_*` - 路线层基准（8条路线）
- `highway.baseline_demonstration_*` - 示范段层基准

**新增维度表**：
- `dim.dim_section` - 路段维度表
- `dim.dim_route` - 路线维度表
- `dim.dim_demonstration` - 示范段维度表

### 🚀 新增功能

**4个多维度聚合函数**：
- `aggregate_gantry_baseline()` - 门架层基准聚合
- `aggregate_section_baseline()` - 路段层基准聚合
- `aggregate_route_baseline()` - 路线层基准聚合
- `aggregate_demonstration_baseline()` - 示范段层基准聚合

**7个前端专题页面**：
- `web/monitoring/gantry_overview.html` - 门架层监测
- `web/monitoring/section_analysis.html` - 路段层分析
- `web/monitoring/route_analysis.html` - 路线层分析
- `web/monitoring/demonstration_analysis.html` - 示范段分析
- `web/monitoring/network_dashboard.html` - 路网层仪表板
- `web/baseline/batch_history.html` - 批次历程页面
- `web/monitoring/index.html` - 4维度卡片导航

### 📁 文档更新

**新增文档**：
- `docs/01-项目方案/HOMDS-多维度评估架构方案-v0.7.0.md`
- `docs/01-项目方案/重构实施计划-v0.7.0.md`
- `docs/01-项目方案/多维度聚合架构设计.md`
- `docs/01-项目方案/前端展示层设计方案-v0.7.0.md`
- `docs/TODO-v0.7.0.md` - 22项任务清单

**归档文档**：
- `docs/03-开发方案/deprecated_v0.6.0/` - v0.6.0文档归档
- `sql/01_schema/deprecated_edge_node_v0.6.0/` - Edge/Node/Facility脚本归档（重构后）

### 🔄 实施计划

**Phase 1**：文档归档与版本更新 ✅
**Phase 2**：数据库架构重构（6项任务）
**Phase 3**：前端开发（8项任务）
**Phase 4**：测试与文档（3项任务）

---

## v0.6.0 (已完成)

**基准评估体系重构** - 重新定义 Baseline，建立完整四尺度空间聚合架构

### 🎯 核心变更

**需求重新理解**：
- ❌ 不再使用 SUMO 动态仿真
- 📅 数据接入模式：历史数据周更新（每周一次）
- 🎯 核心目标：建立评价基准 + 状态监测
- ⏱️ 多时间尺度：15分钟级（主）、小时级、日级、周级

**Baseline 概念重新定义**：
- ❌ 旧：简单平均所有历史数据 → 稀释高峰特征，V/C比过低
- ✅ 新：正常运行模式的统计描述（分位数法 P50/P85/P95）

### 📊 新增数据架构

**6 张新表**：
- `highway.baseline_15min` - 15分钟粒度基准（96个时间片/天）
- `highway.baseline_hourly` - 小时粒度基准
- `highway.baseline_daily` - 日粒度基准
- `highway.baseline_weekly` - 周粒度基准
- `highway.anomaly_detection_log` - 异常检测日志
- `highway.alerts` - 告警记录

**8 个新函数**：
- `calculate_baseline_15min()` - 15分钟基准计算
- `calculate_baseline_hourly()` - 小时基准计算
- `calculate_baseline_daily()` - 日基准计算
- `identify_peak_hours()` - 高峰时段自动识别
- `estimate_capacity()` - 容量估算（P95反推法）
- `detect_anomaly()` - 异常检测（5级分类）
- `detect_anomaly_batch()` - 批量异常检测
- `evaluate_facility_status()` - 设施状态评估

### 🔬 新方法论

1. **分位数法**（替代平均值）
   - P50（中位数）：常态基准
   - P85：高流量基准
   - P95：极端情况基准，用于容量估算

2. **容量估算新方法**
   - P95 反推法：估算容量 = P95流量 / 0.85
   - 解决历史数据未达到真实容量的问题

3. **高峰时段自动识别**
   - 从数据中自动识别早晚高峰
   - 不再依赖固定时间段假设

4. **状态监测与异常检测**
   - 当前周 vs 基准对比
   - 5级异常分类（正常/偏高/异常高/偏低/异常低）
   - Z-score 量化偏离程度

### 📚 文档

- 新增 `docs/03-开发方案/基准评估体系重构方案-v0.6.0.md`
  - 完整的技术方案（60+ 页）
  - 实施计划（4个Phase，5周工期）
  - 数据架构、算法详解、验收标准

### ✅ Phase 2A: 完整四尺度聚合实现 (2025-10-02 完成)

**核心成果**：
- ✅ 实现完整四尺度空间聚合架构：Gantry → Edge → Node → Facility → Network
- ✅ 创建4张新基准表：`baseline_edge_hourly`, `baseline_node_hourly` + 已有的Facility/Network层
- ✅ 创建路线编码映射表：`route_code_mapping`（9条已验证映射）
- ✅ 实现6个核心聚合函数 + 1个主执行函数

**数据成果**：
- Edge层：20,298条记录（423条边，2种模式）
- Node层：33,108条记录（690个节点，2种模式）
- Facility层：6,984条记录（97个设施，3种模式）
- Network层：360条记录（5个路网，3种模式）
- 数据质量评分：75.0/100

**技术亮点**：
1. **精确的门架→Edge映射**
   - 桩号优先匹配（262个门架 → 294条边）
   - 经纬度补充匹配（118个门架 → 237条边，<100m）
   - 创建 `v_gantry_edge_mapping` 视图封装复杂逻辑

2. **路线编码自动验证**
   - 从 `dim.point_gantry` 提取实际映射关系
   - 关键发现：SA2 → S4202（非SA002）
   - 9条路线编码全部验证通过

3. **高效数组聚合**
   - 使用 PostgreSQL `= ANY(array_column)` 语法
   - Node层：通过 `connected_edge_ids` 聚合Edge
   - Facility层：通过 `node_ids` 聚合Node（toll_station除外）
   - Network层：通过 `facility_ids` 聚合Facility

**数据覆盖说明**：
- ✅ **toll_station**: 100%覆盖（97个，使用收费广场专门数据）
- ⚠️ **service_area/interchange**: 覆盖较少（取决于门架部署）
  - 门架主要部署在收费站和主要路段
  - 服务区/互通附近门架较少（非关键监测点）
  - 这是**数据源客观限制**，符合实际部署策略
- ✅ **所有层级模式完整**: 5个层级均包含3种模式（workday/weekend/holiday_free）

**交付物**：
- SQL脚本：5个（02-05系列，含主执行函数）
- 文档：2个（路线编码映射问题.md + 执行总结.md）
- 函数：7个（4个聚合函数 + 1个补充 + 1个主执行 + 1个旧版保留）

**详细报告**：
- [Phase 2A执行总结](docs/05-执行记录/Phase2A-执行总结-20251002.md)
- [路线编码映射问题](docs/03-开发方案/Phase2A-路线编码映射问题.md)

### ✅ Phase 2A+: 补充Edge/Node层holiday_free模式 (2025-10-03 完成)

**核心成果**：
- ✅ 扩展 `supplement_holiday_free_baseline()` 函数支持Edge和Node层
- ✅ 完成所有5个层级的3种模式覆盖（workday/weekend/holiday_free）

**新增数据**：
- Edge层 holiday_free: 10,152条记录 (423条边 × 24小时)
- Node层 holiday_free: 16,560条记录 (690个节点 × 24小时)
- **总计**: 87,462条基准记录（5层 × 3模式）

**最终数据统计**：
| 层级 | 单元数 | 模式数 | 总记录数 | 状态 |
|------|--------|--------|----------|------|
| Edge | 423 | 3 | 30,450 | ✅ 完整 |
| Node | 690 | 3 | 49,668 | ✅ 完整 |
| Facility | 97 | 3 | 6,984 | ✅ 完整 |
| Network | 5 | 3 | 360 | ✅ 完整 |

**技术实现**：
- 使用 workday 数据作为 holiday_free 初始值（假设：节假日免费通行流量接近工作日）
- 所有补充记录的 `sample_count = 0` 标记为补充数据
- 支持幂等执行（NOT EXISTS检查，避免重复插入）

**Phase 2A 系列完结**：Phase 2A 和 Phase 2A+ 均已完成，四尺度聚合架构全面建立。

### ✅ Phase 2B: 收费广场基准导入 (2025-10-03 完成)

**核心成果**：
- ✅ 创建收费广场入口/出口基准表
- ✅ 导入收费广场进出口基准数据
- ✅ 自动补充 holiday_free 模式

**新增数据**：
- 入口基准: 2,976条记录 (31个收费广场 × 4模式 × ~24小时)
- 出口基准: 2,785条记录 (30个收费广场 × 4模式 × ~24小时)
- **总计**: 5,761条收费广场基准记录

**数据统计**：
| 方向 | 收费广场数 | 模式数 | 总记录数 | 模式列表 |
|------|-----------|--------|----------|----------|
| Entry | 31 | 4 | 2,976 | workday, weekend, holiday_nofree, holiday_free |
| Exit | 30 | 4 | 2,785 | workday, weekend, holiday_nofree, holiday_free |

**技术实现**：
- 从 `baseline.baseflow_pattern_tollsquare_on/off` 导入
- 添加 P95 指标（估算 = P85 × 1.15）
- 使用 workday 数据补充 holiday_free 模式
- 收费广场编码为车道级别（18位编码，前13位为收费站编码）

**交付物**：
- 表：`baseline_tollsquare_entry_hourly`, `baseline_tollsquare_exit_hourly`
- 函数：`import_tollsquare_baseline(source_batch, target_batch)`
- SQL脚本：06, 07

**说明**：
- 收费广场数据为车道级粒度，可支持更细粒度分析
- 编码结构：G420151001001XXYYZZ (路网+路段+收费站+车道+方向)
- 与Facility层toll_station数据互补，Facility层提供收费站聚合视图

### ✅ Phase 2 多批次导入完成 (2025-10-03) ⭐

**重大架构升级**：
- ✅ **主键重构**：8张基准表全部修改PK，包含 `baseline_batch_id`
- ✅ **多批次支持**：真正实现时间序列基准比对能力
- ✅ **完整导入函数**：`import_baseline_batch_complete()` 编排5步导入流程

**数据成果**：
- **导入批次数**：5个连续周（2025-06-09 ~ 2025-08-03）
- **总记录数**：243,211条（跨5个空间层）
- **时间覆盖**：Week -1, Week 0 (Current), Week +1, +2, +3

**批次详情**：
```
| 批次ID            | 周编号  | 门架数 | 总记录  | 平均流量趋势      |
|------------------|--------|--------|---------|-----------------|
| 20250609_20250706 | Week -1 | 228   | 103,796 | 83.13 (baseline)|
| 20250616_20250713 | Week 0  | 228   | 103,806 | 84.17 (+1.25%)  |
| 20250714_20250720 | Week +1 | 225   | 103,437 | 88.70 (+5.38%)  |
| 20250721_20250727 | Week +2 | 226   | 103,386 | 89.89 (+1.34%)  |
| 20250728_20250803 | Week +3 | 225   | 81,387  | 91.51 (+1.80%)  |
```

**关键发现**：
- ✅ Week -1 ~ +2 数据完整，覆盖5个空间层
- ⚠️ Week +3 设施层数据异常（仅17个设施 vs 97个）
- 📈 流量呈现持续增长趋势（10.08% over 5 weeks）
- 🏖️ 夏季出行高峰特征明显

**技术实现**：
- 修改脚本：`sql/99_maintenance/modify_baseline_tables_pk_for_multibatch_v2.sql`
- 导入函数：`sql/01_schema/08_create_multi_batch_import_function.sql`
- 处理时间：~35分钟（5批次完整导入+聚合）

**交付物**：
- 多批次分析仪表板：`output/reports/multibatch_analysis_dashboard.html`
- 数据备份记录：`output/reports/backup_before_pk_change_20251003.txt`
- 统计报告：`output/reports/multibatch_gantry_summary.txt`
- 统计报告：`output/reports/multibatch_all_layers_summary.txt`

**后续计划**：
- 验证 Week +3 源数据质量
- ~~实现 Phase 2C OD 导入函数~~ **✅ 已完成**
- 启动 Phase 3：基于多周基准的状态监测

### ✅ Phase 2C: OD基准导入完成 (2025-10-03) 🎯

**核心成果**：
- ✅ **OD导入函数**：`import_od_baseline_optimized()` 高性能实现
- ✅ **5批次全导入**：848,137条OD基准记录
- ✅ **性能优化**：从超时→6.8秒/批次（99%性能提升）
- ✅ **完整集成**：更新 `import_baseline_batch_complete()` 函数

**数据成果**：
```
| 批次ID            | OD对数 | 记录数  | 模式数 | 平均流量（工作日）|
|------------------|-------|---------|--------|-----------------|
| 20250609_20250706 | 2,400 | 171,929 | 3      | 439.60 veh/h   |
| 20250616_20250713 | 2,400 | 171,905 | 3      | 441.86 veh/h   |
| 20250714_20250720 | 2,400 | 167,902 | 3      | 114.05 veh/h   |
| 20250721_20250727 | 2,400 | 168,889 | 3      | 111.45 veh/h   |
| 20250728_20250803 | 2,400 | 167,512 | 3      | 532.54 veh/h   |
| **总计**         | 2,400 | **848,137** | 3  | -              |
```

**技术亮点**：
1. **批次ID映射**：自动处理源批次与目标批次不一致（20250720→20250721）
2. **Top-N筛选**：基于日总流量排序，筛选Top-2400 OD对
3. **临时表优化**：使用临时表+索引，避免复杂窗口函数
4. **性能突破**：
   - 原函数：超时（>10分钟）
   - 优化版：6.8-10.6秒/批次
   - 提升：**99%性能改进**

**模式覆盖**：
- ✅ workday：基于日总流量排序导入
- ✅ weekend：独立Top-2400排序导入
- ✅ holiday_free：从workday数据补充

**数据质量发现**：
- Week -1, 0: 原点233个，终点226个（高质量）
- Week +1, +2: 略有下降但仍完整
- Week +3: 原点仅91个（与设施层异常一致）

**交付物**：
- OD导入函数（标准版）：`sql/01_schema/09_create_od_import_function.sql`
- OD导入函数（优化版）：`sql/01_schema/10_create_od_import_function_optimized.sql`
- 集成主函数：`sql/01_schema/08_create_multi_batch_import_function.sql` (已更新)

**Phase 2 全部完成** 🎉：
- ✅ Phase 2A: 四尺度聚合
- ✅ Phase 2A+: holiday_free补充
- ✅ Phase 2B: 收费广场基准
- ✅ Phase 2 Multi-Batch: 多批次架构
- ✅ **Phase 2C: OD基准导入** ← 刚完成

**Phase 2 总数据量**：
- Gantry: 81,211条
- Edge: 151,056条
- Node: 247,542条
- Facility: 35,844条
- Network: 1,776条
- Tollsquare: ~68,000条
- **OD: 848,137条**
- **总计**: **~1,433,566条基准记录** 🚀

### 🎯 Phase 3A: 批次对比与异常检测方案优化 (2025-10-03)

**核心变更**：
- 📋 创建 Phase 3 v3.0 精简版方案（基于用户反馈"baseline有3个月数据可用"）
- ✂️ 范围调整：v2.0实时监测+预测+ML → v3.0批次对比+异常检测（聚焦现有数据）
- ⏱️ 工期优化：7周 → 2周（Phase 3A MVP）
- 🎨 技术简化：无需API服务器/React/ML → 纯SQL+HTML+ECharts

**新方案架构**：
- ✅ 数据基础：14+批次×9表×1.43M记录（2025-06-09 ~ 08-03）
- ✅ 空间层级：4层（Edge/Node/Facility/Network）+ 2专项（Tollsquare/OD）
  - 说明：Gantry门架是Edge的子集，门架级数据已聚合到Edge层
- ✅ 新增2张表：`batch_comparison`（批次对比结果）、`anomaly_summary`（异常汇总）
- ✅ 新增4个视图：多批次趋势、对比摘要、异常热点、批次元数据
- ✅ 新增3个函数：`calculate_batch_comparison()`、`calculate_anomaly_summary()`、`calculate_all_batch_comparisons()`

**3个可视化页面**：
1. `phase3_batch_trends.html` - 14批次时间序列+热力图
2. `phase3_batch_comparison.html` - 多尺度下钻+异常热点排名
3. `phase3_anomaly_dashboard.html` - 异常监控+地图可视化

**核心算法**：
- 批次对比：Week-over-Week 变化率 + Z-score标准化（基于14批次历史）
- 异常检测：5级分类（very_low/low/normal/high/very_high）
- 趋势识别：线性回归 + 变异系数

**预估数据量**：
- batch_comparison: ~5M条（13对相邻批次×4层×约180单元×3模式×24小时）
- anomaly_summary: ~56k条（14批次×4层×约180单元×4模式）

**交付物**：
- 方案文档：[Phase3-状态监测与异常检测方案-v3.0-简化版.md](docs/03-开发方案/Phase3-状态监测与异常检测方案-v3.0-简化版.md)
- 旧方案保留：[Phase3-状态监测与异常检测方案.md](docs/03-开发方案/Phase3-状态监测与异常检测方案.md)（v2.0，用于Phase 3B+扩展参考）

**后续路线图**：
- Phase 3A (2周): 批次对比 + 异常检测 ← 当前
- Phase 3B (4周): 实时监测接入（需5分钟级数据流）
- Phase 3C (6周): 预测分析（ARIMA + 模式匹配）
- Phase 3D (4周): 决策支持（优化建议生成）

**状态**: ✅ 方案优化完成，准备实施

---

### ⚠️ 破坏性变更 (2025-10-02 已执行)

**已清理对象**：

**数据库清理**：
- ✅ 删除整个 highway schema（包含24个对象）
  - 6个废弃表：baseline_*_aggregated (3), *_aggregates (3)
  - 20个废弃函数：分析、排名、识别瓶颈、生成报告函数
  - 2个废弃视图：性能监控视图
- ✅ 重建空的 highway schema，准备 v0.6.0 实现

**文件清理**：
- ✅ 删除4个废弃SQL脚本：
  - `sql/03_analysis/03_01_baseline_analysis.sql`
  - `sql/03_analysis/03_02_node_analysis.sql`
  - `sql/03_analysis/03_03_facility_network_analysis.sql`
  - `sql/03_analysis/03_04_decision_support.sql`

**文档归档**：
- ✅ 归档3个文档到 `docs/05-执行记录/archived/v0.5.0/`：
  - 系统启动流程说明-v0.5.0.md
  - G4202系统快速开始指南.md
  - G4202系统测试完成报告.md

**项目配置更新**：
- ✅ 更新 [CLAUDE.md](CLAUDE.md) 到 v0.6.0 架构说明
- ✅ 更新 [init.bat](init.bat) 标记为重构中
- ✅ 更新 [scripts/powershell/run_all.ps1](scripts/powershell/run_all.ps1) 标记为重构中

**清理原因**：
- 基于 SUMO 仿真数据的架构已废弃
- 简单平均法无法捕捉高峰特征
- 与 v0.6.0 真实数据架构不兼容

---

## v0.5.0 (2025-10-02)

**整合与规范化版本** - 消除技术债务，统一架构

### ✨ 新增功能
- **统一仪表板入口**: `web/dashboard.html`
  - Tab切换：系统概览 | G4202专项 | 多尺度评估 | 文档中心
  - 集成所有仪表板，提供一站式访问体验
  - 现代化UI设计，支持响应式布局

### 🔧 架构优化
- **SQL模块重组**:
  - 旧版通用SQL迁移至 `sql/legacy/`（保留供参考）
  - G4202模块规范化命名（去除 `_module` 后缀）：
    - `03_01_baseline_analysis.sql` - 基准分析
    - `03_02_node_analysis.sql` - 节点分析
    - `03_03_facility_network_analysis.sql` - 设施与路网分析
    - `03_04_decision_support.sql` - 决策支持
  - 新增 `sql/legacy/README.md` 说明文档

- **PowerShell脚本更新**:
  - `scripts/powershell/run_all.ps1` 适配新SQL路径
  - 添加版本注释（v0.5.0+）

### 📚 文档完善
- 新增 `docs/05-执行记录/开发进度报告-v0.5.0规划.md`
  - 完整的版本规划路线图（v0.5.0 → v1.0.0）
  - 技术债务清单与优先级
  - 详细的任务清单与时间估算
- 更新 `README.md`：反映v0.5.0架构变更
- 更新 `CHANGELOG.md`：完整的版本变更记录

### 🔄 API层说明
- API层已连接真实数据库（不再使用静态JSON）
- 示例：`api/routes/overview.py` 已实现真实查询
- 支持统计API：系统概览、详细统计、LOS分布、风险分布

### 📊 技术指标
- **代码整合**: 6个旧版SQL → `sql/legacy/`，4个G4202模块规范化
- **前端统一**: 3个独立仪表板 → 1个统一入口
- **文档完善**: 新增2个文档，更新4个文档

---

## v0.4.0 (2025-10-01)

**G4202系统开发完成**

- 新增 G4202专项系统（API + 前端 + 测试）
- 新增 多尺度评估静态页面：`output/reports/multiscale_evaluation_dashboard.html`
  - 节点评估：点击表格行联动趋势图；支持入/出速度与入/出V/C两类时间趋势
  - 时间轴：近2小时、5分钟采样；显示开始/结束时间（HH:MM）
- 新增 数据描述统计脚本：`sql/data_desc/sim_network_counts.sql`（psql直接执行，输出到 `output/reports/data_desc/`）
- 优化 `docs/data_meta_desc/仿真路网基础数据-模板化数据项说明.md`
  - 结构化字段表格、psql检查指引、更新频率与目录结构
- 调整 `.cursor/rules/data-meta-desc.mdc` 匹配范围，仅对 `docs/data_meta_desc/*.md` 生效
- 测试：100%通过率（11项测试）

## v0.8.0 (进行中)

### ⚠️ 破坏性变更（2025-10-08）

- 删除 `highway.kpi_od_summary` 与 `highway.kpi_tollsquare_summary`，统一由 `highway.batch_kpi_summary` 提供各维度KPI。
- 清理执行入口与批量脚本中对 `calculate_kpi_od`、`calculate_kpi_tollsquare` 的调用与两表建表脚本，防止被重新创建。
- 文档同步：`docs/02-数据说明/highway_schema数据说明.md` 表状态矩阵标注两表“已删除”。

### 📌 迁移指引

- 原查询两表的SQL请改为查询 `highway.batch_kpi_summary`，维度通过 `dimension` 字段区分（`od`/`tollsquare_on`/`tollsquare_off`）。
- 如需日/周模式拆分，请联接 `highway.weekly_pattern_kpi`；货车影响请使用 `highway.truck_impact_analysis`。


