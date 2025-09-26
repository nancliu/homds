# 多尺度评估MVP开发方案

## 1. 范围与目标（围绕“静态-动态-聚合-指标-执行”闭环）

- 路网范围：选择 `dim.multiscale_network_units`中2-3个路网单元作为试点，保证覆盖1000+结构节点。
- 多尺度对象：节点（node）/设施（facility）/路网（network）。
- MVP指标（最小集）：
  - 节点：结构类型、入/出边与车道数、500m结构密度；动态仅 `avg_speed_in/out`、`vc_in/out`。
  - 设施：设施内结构密度与拓扑分型；动态仅 `avg_travel_speed`、`peak_vc`、`duration_congested`（粗粒度）。
  - 路网：连通性与结构密度剖面；动态仅 `network_avg_speed`、`total_delay_hours`（按小时聚合）。
- 场景与时间：每路网1-2个场景（工作日高峰0.8/周末日间1.0），0.8/1.0代表OD基线的ratio，5分钟时间桶；预热15-30分钟；仿真≥2小时。

## 2. 数据与模型（混合方案）

- 数据源：SUMO edgedata.xml文件（按场景存储）
- 聚合事实表（入库存储）
  - `fact.node_aggregates(unit_id, ts, avg_speed_in, avg_speed_out, vc_in, vc_out, speed_drop_pct, duration_congested_min, network_id)`
  - `fact.facility_aggregates(facility_id, ts, avg_travel_speed, peak_vc, bottleneck_node_count, duration_congested_min, network_id)`
  - `fact.network_aggregates(network_id, ts, network_avg_speed, total_delay_hours, bottleneck_chain_count, congested_hours)`
- 维度与派生（可用视图实现）
  - `dim.multiscale_node_units`：500m结构密度、最近结构节点距离。
  - `dim.multiscale_facility_units`：设施内结构密度、进出主线拓扑分型。
  - `dim.multiscale_network_units`：按路线生成结构密度剖面（km级滑窗）。
- 参数基线：容量阈值与自由流速度（区分 `motorway`与 `motorway_link`），统一放置在 `config`或 `highway.config_*`表。
- 规范化：建dim.scenario(scenario_id, group, demand_factor, ... )

## 3. 数据采集与聚合（SUMO→聚合表）

- 仿真输出：开启 `edgeData`（5分钟），文件保存至 `output/metrics/scene=.../edgedata.xml`。
- XML解析与聚合：
  - Python：`scripts/python/parse_edgedata.py`（XML解析→边数据→聚合计算）。
  - PowerShell：`scripts/powershell/aggregate_data.ps1`（批量聚合处理）。
  - SQL：`scripts/sql/import_aggregates.sql`（聚合结果→`fact.*_aggregates`）。
- 自由流基线：使用"静态自由流速度+低负荷仿真"校准 `TT_free`。

## 4. 聚合计算流程（XML→聚合表）

- **XML解析**：`parse_edgedata_xml()`解析edgedata.xml，提取边数据（内存中）。
- **边→节点聚合**：基于方向/功能类型与 `connected_edge_ids`确定节点入口/出口边集；
  - 函数：`aggregate_edges_to_nodes(edge_data, node_mapping)`返回节点进/出均速与流量聚合。
- **节点→设施聚合**：按设施包含的节点清单聚合；
  - 函数：`aggregate_nodes_to_facilities(node_data, facility_mapping)`。
- **设施→路网聚合**：按设施归属路网聚合；
  - 函数：`aggregate_facilities_to_networks(facility_data, network_mapping)`。
- **时间对齐**：节点5分钟、设施30分钟、路网60分钟；提供对齐视图/物化视图加速报表。

## 5. 指标计算（MVP最小集）

- **节点层指标**：`avg_speed_in/out`、`vc_in/out`、简化瓶颈（速度降幅>20% 且 V/C>0.85）。
- **设施层指标**：`avg_travel_speed`、`peak_vc`、`duration_congested`、`bottleneck_node_count`。
- **路网层指标**：`network_avg_speed`、`total_delay_hours`、`bottleneck_chain_count`（可占位或相邻拥堵粗聚合）。
- **LOS计算**：复用 `user_calculate_level_of_service(volume, capacity, speed)`（`user_`前缀，类型一致）。
- **聚合策略**：所有指标在聚合计算阶段完成，直接存储到聚合表中。

## 6. 报表与导出

- **日报（CSV）**：
  - 节点：Top瓶颈（date, network_id, unit_id, vc_in/out, avg_speed_in/out, speed_drop_pct, duration_congested_min, los）。
  - 设施：动态排名（date, network_id, facility_id, avg_travel_speed, peak_vc, bottleneck_node_count, duration_congested_min, rank）。
  - 路网：KPI（date, network_id, network_avg_speed, total_delay_hours, bottleneck_chain_count, congested_hours）。
- **查询优化**：直接从聚合表查询，无需解析XML，查询性能优异。
- **SQL模板**：`scripts/sql/reports/*.sql`；批量导出脚本：`scripts/powershell/export_daily_reports.ps1`。
- **输出目录**：`output/reports/{date}/`；命名：`node|facility|network_{network}_{YYYYMMDD}.csv`。

## 7. 质量控制与鲁棒性

- **校准**：静态自由流+低负荷仿真校准 `TT_free`快照；
- **鲁棒性**：0.8/1.0需求系数对比，关注瓶颈识别稳定性；
- **数据一致性**：XML解析与聚合计算的一致性验证；
- **缓存管理**：Python内置缓存 + 文件缓存，减少重复解析；
- **查询优化**：聚合表查询加时间过滤与 `LIMIT`，避免过量上下文。

## 8. 运行与配置

- 配置：`config/database.toml`（连接、schema、场景、容量/自由流参数），`config/logging.toml`。
- 日志：`output/logs`保留作业追踪（建议 `job_run_id`）。

## 9. 交付清单

- **DDL与索引**：`sql/01_schema/`（聚合表结构）、`sql/99_maintenance/`。
- **Python脚本**：XML解析器、聚合计算函数、缓存管理。
- **PowerShell脚本**：批量处理、定时任务、导出脚本。
- **SQL函数**：LOS计算函数、查询优化函数。
- **配置**：数据库与日志配置、XML解析配置。
- **文档**：本开发方案、两份总体方案的MVP描述一致化。

## 10. 验收标准（MVP）

- **技术**：三层级日报生成成功；聚合表查询P95 < 3秒；XML解析性能满足要求。
- **业务**：节点Top瓶颈、设施排名与专家经验一致性≥80%（抽查）；KPI可解释。
- **数据**：聚合数据时间切片连续、无缺口；XML解析与聚合计算一致性验证通过。
