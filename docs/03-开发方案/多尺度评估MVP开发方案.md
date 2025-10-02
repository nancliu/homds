# 多尺度评估MVP开发方案

## 项目概览

**项目名称**：多尺度评估MVP开发
**项目周期**：6-7周（AI辅助开发）
**团队规模**：2人 + AI助手
**目标**：实现基于SUMO仿真的多尺度路网评估系统MVP版本
**开发模式**：AI辅助编程（Vibe Coding）

---

## 一、范围与目标（围绕"静态-动态-聚合-指标-执行"闭环）

### 1.1 路网范围

- 路网范围：选择 `dim.multiscale_network_units`中2-3个路网单元作为试点，保证覆盖1000+结构节点。
- 多尺度对象：节点（node）/设施（facility）/路网（network）。

### 1.2 MVP指标（最小集）

- **节点**：结构类型、入/出边与车道数、500m结构密度；动态仅 `avg_speed_in/out`、`vc_in/out`。
- **设施**：设施内结构密度与拓扑分型；动态仅 `avg_travel_speed`、`peak_vc`、`duration_congested`（粗粒度）。
- **路网**：连通性与结构密度剖面；动态仅 `network_avg_speed`、`total_delay_hours`（按小时聚合）。

### 1.3 场景与时间

- 场景：每路网1-2个场景（工作日高峰0.8/周末日间1.0），0.8/1.0代表OD基线的ratio
- 时间桶：5分钟
- 预热：15-30分钟
- 仿真时长：≥2小时

---

## 二、数据与模型（混合方案）

### 2.1 数据源

- SUMO edgedata.xml文件（按场景存储）

### 2.2 聚合事实表（入库存储）

- `fact.node_aggregates(unit_id, ts, avg_speed_in, avg_speed_out, vc_in, vc_out, speed_drop_pct, duration_congested_min, network_id)`
- `fact.facility_aggregates(facility_id, ts, avg_travel_speed, peak_vc, bottleneck_node_count, duration_congested_min, network_id)`
- `fact.network_aggregates(network_id, ts, network_avg_speed, total_delay_hours, bottleneck_chain_count, congested_hours)`

### 2.3 维度与派生（可用视图实现）

- `dim.multiscale_node_units`：500m结构密度、最近结构节点距离。
- `dim.multiscale_facility_units`：设施内结构密度、进出主线拓扑分型。
- `dim.multiscale_network_units`：按路线生成结构密度剖面（km级滑窗）。

### 2.4 参数与配置

- 参数基线：容量阈值与自由流速度（区分 `motorway`与 `motorway_link`），统一放置在 `config`或 `highway.config_*`表。
- 规范化：建dim.scenario(scenario_id, group, demand_factor, ... )

---

## 三、数据采集与聚合（SUMO→聚合表）

### 3.1 仿真输出

- 开启 `edgeData`（5分钟），文件保存至 `output/metrics/scene=.../edgedata.xml`。

### 3.2 XML解析与聚合

- Python：`scripts/python/parse_edgedata.py`（XML解析→边数据→聚合计算）。
- PowerShell：`scripts/powershell/aggregate_data.ps1`（批量聚合处理）。
- SQL：`scripts/sql/import_aggregates.sql`（聚合结果→`fact.*_aggregates`）。

### 3.3 自由流基线

- 使用"静态自由流速度+低负荷仿真"校准 `TT_free`。

---

## 四、聚合计算流程（XML→聚合表）

### 4.1 XML解析

- `parse_edgedata_xml()`解析edgedata.xml，提取边数据（内存中）。

### 4.2 边→节点聚合

- 基于方向/功能类型与 `connected_edge_ids`确定节点入口/出口边集；
- 函数：`aggregate_edges_to_nodes(edge_data, node_mapping)`返回节点进/出均速与流量聚合。

### 4.3 节点→设施聚合

- 按设施包含的节点清单聚合；
- 函数：`aggregate_nodes_to_facilities(node_data, facility_mapping)`。

### 4.4 设施→路网聚合

- 按设施归属路网聚合；
- 函数：`aggregate_facilities_to_networks(facility_data, network_mapping)`。

### 4.5 时间对齐

- 节点5分钟、设施30分钟、路网60分钟；提供对齐视图/物化视图加速报表。

---

## 五、指标计算（MVP最小集）

### 5.1 节点层指标

- `avg_speed_in/out`、`vc_in/out`
- 简化瓶颈：速度降幅>20% 且 V/C>0.85

### 5.2 设施层指标

- `avg_travel_speed`、`peak_vc`、`duration_congested`、`bottleneck_node_count`

### 5.3 路网层指标

- `network_avg_speed`、`total_delay_hours`
- `bottleneck_chain_count`（可占位或相邻拥堵粗聚合）

### 5.4 LOS计算

- 复用 `user_calculate_level_of_service(volume, capacity, speed)`（`user_`前缀，类型一致）

### 5.5 聚合策略

- 所有指标在聚合计算阶段完成，直接存储到聚合表中

---

## 六、报表与导出

### 6.1 日报（CSV）

- **节点**：Top瓶颈（date, network_id, unit_id, vc_in/out, avg_speed_in/out, speed_drop_pct, duration_congested_min, los）
- **设施**：动态排名（date, network_id, facility_id, avg_travel_speed, peak_vc, bottleneck_node_count, duration_congested_min, rank）
- **路网**：KPI（date, network_id, network_avg_speed, total_delay_hours, bottleneck_chain_count, congested_hours）

### 6.2 查询优化

- 直接从聚合表查询，无需解析XML，查询性能优异

### 6.3 SQL模板与导出

- SQL模板：`scripts/sql/reports/*.sql`
- 批量导出脚本：`scripts/powershell/export_daily_reports.ps1`
- 输出目录：`output/reports/{date}/`
- 命名：`node|facility|network_{network}_{YYYYMMDD}.csv`

---

## 七、质量控制与鲁棒性

### 7.1 校准

- 静态自由流+低负荷仿真校准 `TT_free`快照

### 7.2 鲁棒性

- 0.8/1.0需求系数对比，关注瓶颈识别稳定性

### 7.3 数据一致性

- XML解析与聚合计算的一致性验证

### 7.4 缓存管理

- Python内置缓存 + 文件缓存，减少重复解析

### 7.5 查询优化

- 聚合表查询加时间过滤与 `LIMIT`，避免过量上下文

---

## 八、运行与配置

### 8.1 配置文件

- `config/database.toml`（连接、schema、场景、容量/自由流参数）
- `config/logging.toml`

### 8.2 日志管理

- `output/logs`保留作业追踪（建议 `job_run_id`）

---

## 九、开发时间线（AI辅助优化版）

### 第1周：基础设施与数据流搭建期

#### 第1-3天：数据库架构设计
**负责人**：开发工程师A + AI助手
**AI辅助**：自动生成DDL脚本、索引优化建议

**任务清单**：
- [ ] **聚合表架构设计** (2天 + AI加速)
  - AI生成聚合表DDL模板
  - 人工审核和优化schema设计
  - 创建 `highway` schema和聚合表结构
  - 文件：`sql/01_schema/01_create_highway_schema.sql`

- [ ] **配置系统开发** (1天 + AI加速)
  - AI生成配置模板（数据库+XML解析）
  - 人工调整参数和验证
  - 文件：`config/database.toml`, `config/logging.toml`, `config/xml_parser.toml`

#### 第4-7天：SUMO配置与XML解析器开发
**负责人**：开发工程师B + AI助手
**AI辅助**：脚本生成、配置优化

**任务清单**：
- [ ] **SUMO仿真配置优化** (2天 + AI加速)
  - AI生成SUMO配置文件模板
  - 人工调优仿真参数
  - 文件：`config/sumo_config.toml`

- [ ] **XML解析器开发** (2天 + AI加速)
  - AI生成Python XML解析器框架
  - 人工完善解析逻辑和错误处理
  - 文件：`scripts/python/parse_edgedata.py`, `scripts/python/aggregate_data.py`

**里程碑**：基础设施完成，edgedata成功输出，XML解析器可用

### 第2周：聚合计算开发期

#### 第1-4天：边到节点聚合
**负责人**：开发工程师A + AI助手
**AI辅助**：Python函数生成、算法优化

**任务清单**：
- [ ] **边到节点聚合函数** (3天 + AI加速)
  - AI生成 `aggregate_edges_to_nodes` 函数框架
  - 人工优化算法逻辑和性能
  - 实现方向/功能类型识别
  - 文件：`scripts/python/aggregate_data.py`

- [ ] **自由流基线校准** (1天 + AI加速)
  - AI生成校准脚本
  - 人工验证结果准确性
  - 文件：`scripts/python/calibrate_freeflow.py`

#### 第5-7天：多层级聚合函数
**负责人**：开发工程师B + AI助手
**AI辅助**：聚合函数生成、时间对齐逻辑

**任务清单**：
- [ ] **节点到设施聚合** (1.5天 + AI加速)
  - AI生成聚合函数模板
  - 人工调整时间对齐逻辑
  - 文件：`scripts/python/aggregate_data.py`

- [ ] **设施到路网聚合** (1.5天 + AI加速)
  - AI生成路网聚合函数
  - 人工优化性能
  - 文件：`scripts/python/aggregate_data.py`

- [ ] **数据质量检查** (1天 + AI加速)
  - AI生成质量检查脚本
  - 人工完善检查规则
  - 文件：`scripts/python/data_quality_check.py`

**里程碑**：多层级数据聚合完成

### 第3周：指标计算与缓存优化期

#### 第1-4天：指标计算集成
**负责人**：开发工程师A + AI助手
**AI辅助**：指标算法生成、性能优化建议

**任务清单**：
- [ ] **指标计算集成** (2天 + AI加速)
  - AI生成指标计算函数
  - 人工优化瓶颈识别算法
  - 集成到聚合计算流程中
  - 文件：`scripts/python/aggregate_data.py`

- [ ] **LOS计算集成** (1天 + AI加速)
  - 调用PostgreSQL中的 `user_calculate_level_of_service` 函数
  - AI生成Python调用包装
  - 文件：`scripts/python/calculate_los.py`

- [ ] **缓存优化开发** (1天 + AI加速)
  - AI生成缓存管理框架
  - 人工优化缓存策略
  - 文件：`scripts/python/cache_manager.py`

#### 第5-7天：批量处理与报表生成
**负责人**：开发工程师B + AI助手
**AI辅助**：PowerShell脚本生成、SQL模板生成

**任务清单**：
- [ ] **批量处理脚本** (1.5天 + AI加速)
  - AI生成PowerShell批量处理框架
  - 人工完善错误处理和日志
  - 文件：`scripts/powershell/aggregate_data.ps1`

- [ ] **报表SQL模板** (1天 + AI加速)
  - AI生成日报SQL模板
  - 人工优化查询性能
  - 文件：`scripts/sql/reports/*.sql`

- [ ] **报表导出脚本** (0.5天 + AI加速)
  - AI生成导出脚本
  - 文件：`scripts/powershell/export_daily_reports.ps1`

**里程碑**：端到端数据流打通，日报生成成功

### 第4周：测试与优化期

#### 第1-3天：集成测试
**负责人**：全员 + AI助手
**AI辅助**：测试用例生成、性能分析

**任务清单**：
- [ ] **端到端测试** (1.5天 + AI加速)
  - AI生成测试用例
  - 人工执行和验证结果
  - 文件：`tests/integration_test.py`

- [ ] **性能测试与优化** (1.5天 + AI加速)
  - AI分析性能瓶颈
  - 人工优化关键路径
  - 确保聚合表查询P95 < 3秒

#### 第4-7天：文档与交付
**负责人**：全员 + AI助手
**AI辅助**：文档生成、代码注释

**任务清单**：
- [ ] **代码文档完善** (1.5天 + AI加速)
  - AI生成函数文档和注释
  - 人工审核和优化

- [ ] **用户手册** (1.5天 + AI加速)
  - AI生成操作手册框架
  - 人工完善使用说明

- [ ] **技术文档更新** (1天)
  - 更新本开发方案
  - 同步两份总体方案的MVP描述

**里程碑**：MVP验收通过

---

## 十、交付清单

### 10.1 数据库

- **DDL与索引**：`sql/01_schema/`（聚合表结构）、`sql/99_maintenance/`

### 10.2 脚本

- **Python脚本**：XML解析器、聚合计算函数、缓存管理
- **PowerShell脚本**：批量处理、定时任务、导出脚本
- **SQL函数**：LOS计算函数、查询优化函数

### 10.3 配置

- 数据库与日志配置
- XML解析配置

### 10.4 文档

- 本开发方案
- 两份总体方案的MVP描述一致化

---

## 十一、验收标准（MVP）

### 11.1 技术指标

- 三层级日报生成成功
- 聚合表查询P95 < 3秒
- XML解析性能满足要求

### 11.2 业务指标

- 节点Top瓶颈、设施排名与专家经验一致性≥80%（抽查）
- KPI可解释

### 11.3 数据质量

- 聚合数据时间切片连续、无缺口
- XML解析与聚合计算一致性验证通过

---

**文档版本**：v2.0（合并版）
**更新时间**：2025-10-01
**相关文档**：
- [高速公路运营管理决策支持系统项目方案-G4202专项](../01-项目方案/高速公路运营管理决策支持系统项目方案-G4202专项.md)
- [基准分析模块实施方案-桩号匹配优化](./基准分析模块实施方案-桩号匹配优化.md)
