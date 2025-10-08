# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目概述

HOMDS（高速公路运营管理决策支持系统）是基于 PostgreSQL/PostGIS 构建的多维度高速公路评估系统。系统使用真实收费站流量数据，在四个维度进行分析：门架层、路段层、路线层、示范段层。

**当前版本**: v0.7.0 (重构中)

## 核心架构

### 数据流 (v0.7.0)
```
真实收费站流量数据 (zngs schema)
  ↓
门架流量聚合 → 多维度基准计算
  ↓ (hourly/daily/weekly时间粒度)
基准库 (P50/P85/P95 分位数统计)
  ↓ (4个维度：门架/路段/路线/示范段)
状态监测 → 异常检测 → 优化建议
```

### 数据库架构
- **dwd schema**: 数据明细层（DWD - Data Warehouse Detail）
  - `dwd.dwd_flow_gantry_weekly` - 按周分区的门架流量数据（5分钟粒度，700k+记录）
  - 包含速度数据：avg_speed字段（仅G4202路线有数据）

- **baseline schema**: 基准聚合层
  - `baseline.baseflow_pattern_gantry` - 门架基准流量（按pattern聚合）
  - `baseline.baseflow_pattern_od` - OD基准流量
  - `baseline.baseflow_pattern_tollsquare_on/off` - 收费广场基准
  - ⚠️ **当前不含速度字段** - 待数据团队补充

- **zngs schema**: 真实收费站流量数据（只读；受保护）
  - `zngs.tollgate_entry_traffic` - 收费站入口流量（5分钟粒度）
  - `zngs.tollgate_exit_traffic` - 收费站出口流量（5分钟粒度）

- **dim schema**: 基础数据与维度表（只读；受保护）
  - `dim.all_gantry_228` - 228个门架基础信息（100%覆盖率）
  - `dim.point_gantry` - 门架点位信息（279个门架）
  - `dim.dim_section` - 路段维度表
  - `dim.dim_route` - 路线维度表（8条路线）
  - `dim.dim_demonstration` - 示范段维度表
  - `dim.sim_network_edges` - 仿真路网边缘（含车道数）

- **highway schema**: 分析工作区（v0.7.0 重构中）
  - 基准表：baseline_gantry_hourly, baseline_section_hourly, baseline_route_hourly, baseline_demonstration_hourly
  - 批次表：batch_comparison, batch_metrics
  - 异常表：anomaly_summary, anomaly_details
  - ⚠️ **速度字段 (avg_speed/free_flow_speed)**: 字段存在但数据为NULL，待数据团队从baseline层补充

### 多维度评估框架 (v0.7.0)

**时间维度**：
1. **小时级** (hourly)：24小时模式，日内变化分析
2. **日级** (daily)：工作日/周末/节假日模式识别
3. **周级** (weekly)：季节性趋势分析

**空间维度**：
1. **门架层 (Gantry)**：228个门架单点流量分析（100%覆盖）
2. **路段层 (Section)**：相邻门架间路段性能评估
3. **路线层 (Route)**：8条路线整体运行状态
4. **示范段层 (Demonstration)**：重点示范路段深度分析

## 开发命令

### 数据库操作

**重要**：始终使用 `psql -P pager=off` 避免分页问题。

```bash
# 执行 SQL 脚本
psql -P pager=off -f path/to/script.sql

# 执行内联 SQL
psql -P pager=off -c "SELECT * FROM highway.segments LIMIT 5"

# 生成数据描述统计
psql -P pager=off -f sql/data_desc/sim_network_counts.sql
# 输出：output/reports/data_desc/sim_network_counts.csv
```

### 运行分析流程

**v0.7.0 状态**：重构进行中，从仿真网络拓扑转向真实门架数据驱动。

**已完成阶段**：
- Phase 2A: 多尺度基准建立（Edge/Node/Facility/Network 4层级 - v0.6.0已完成）
- Phase 2B: 收费广场基准导入（14批次 - v0.6.0已完成）
- Phase 2C: OD基准建立（Top-500热点OD - v0.6.0已完成）
- Phase 3A: 批次对比与异常检测（550k+对比记录 - v0.6.0已完成）

**重构中（v0.7.0）**：
- Phase 3B: 多维度架构重构（门架/路段/路线/示范段4维度）
- Phase 3B: 数据库架构调整（废弃Edge/Node/Facility，新增4维度表）
- Phase 3B: 前端7页面开发（门架/路段/路线/示范段/路网/批次历程）

详见：[sql/01_schema/README.md](sql/01_schema/README.md)、[docs/TODO-v0.7.0.md](docs/TODO-v0.7.0.md)

**历史归档**：
- v0.5.0：`sql/01_schema/deprecated_v0.5.0/`
- v0.6.0：`sql/01_schema/deprecated_edge_node_v0.6.0/` (重构后归档)

### Python 环境

```bash
# 使用 conda
conda env create -f environment.yml
conda activate homds

# 或使用 pip
pip install -r requirements.txt
```

依赖：pandas, geopandas, pyproj, shapely, psycopg2-binary, tomli

### 查看结果

**v0.7.0 前端系统**（开发中）：
```
web/index.html                        # 主入口导航
web/monitoring/                       # 多维度监测系统
web/baseline/batch_history.html      # 批次历程
```

**v0.6.0 历史版本**：
```
web/g4202/                            # G4202专项分析
web/archive/                          # 历史归档
```

功能特性（v0.7.0规划）：
- 四维度视图（门架/路段/路线/示范段）
- 交互式批次对比图表
- 异常检测可视化展示

## 目录结构

```
sql/
├── 00_baseline/          # 基线检查和只读视图
├── 01_schema/            # Highway Schema 创建脚本（02-14编号，详见README.md）
│   ├── README.md         # 脚本执行顺序说明
│   ├── 02-05_*.sql      # Phase 2A: 多尺度基准建立
│   ├── 06-08_*.sql      # Phase 2B: 收费广场基准
│   ├── 09-10_*.sql      # Phase 2C: OD基准
│   ├── 11-14_*.sql      # Phase 3A: 批次对比与异常检测
│   └── deprecated_v0.5.0/ # 已归档的旧版脚本（8个01_create_*.sql）
├── 02_mapping/           # 数据映射（stage4 到 highway）
├── 03_analysis/          # 分析脚本（节点/设施/路网）
├── 04_exports/           # 导出工具
├── 99_maintenance/       # 维护脚本
└── data_desc/            # 数据描述统计

web/
├── index.html            # 主入口（v0.7.0重构中）
├── monitoring/           # 多维度监测系统（v0.7.0开发中）
├── baseline/             # 批次历程页面（v0.7.0开发中）
├── g4202/                # G4202专项分析（v0.6.0稳定版）
└── archive/              # 历史版本归档（v0.5.0）

scripts/
├── powershell/           # PowerShell 自动化脚本
├── python/               # Python 工具
└── sql_runner/           # SQL 执行助手

output/
└── reports/
    ├── archived_v0.5.0/  # 已归档的旧版HTML仪表板
    └── data_desc/        # data_desc 脚本的 CSV 输出

docs/
├── 05-执行记录/          # 执行记录与历程
├── data_meta_desc/       # 数据元数据文档
└── ...                   # 其他文档

src/
├── highway/              # 高速公路分析模块
│   ├── metrics/
│   ├── recommend/
│   └── risk/
└── utils/                # 共享工具
```

## 数据质量说明

### 速度数据覆盖情况 ✅ v0.7.5已修复

**当前状态** (v0.7.5):
- ✅ **baseline层速度数据完整** - 98.23%覆盖率（177,739/180,934条记录）
- ✅ **16个批次完整** - 2025-W24至2025-W39（20250609_20250615至20250922_20250928）
- ✅ **7个速度字段已添加** - avg_speed, speed_stddev, speed_p50, speed_p85, free_flow_speed, avg_duration, distance_km
- ✅ **数据质量验证通过** - 99.33%速度在10-150 km/h合理范围内
- ✅ **highway层可用** - baseline数据自动迁移到highway层

**数据流状态** (已修复):
```
DWD层 (dwd.dwd_flow_gantry_weekly)
  ├── ✅ avg_speed字段存在
  ├── ✅ 100%数据覆盖（7.2M+记录，246门架）
  └── ✅ 覆盖2025-06-09至2025-09-28
      ↓ [v0.7.5已修复：扩展baseline表结构并修改聚合函数]
Baseline层 (baseline.baseflow_pattern_gantry)
  ├── ✅ 表结构已扩展（7个速度字段）
  ├── ✅ avg_speed, speed_p50, speed_p85, free_flow_speed等
  └── ✅ 98.23%速度覆盖（16批次，180,934条记录）
      ↓ [自动迁移到highway层]
Highway层 (highway.baseline_gantry_hourly)
  ├── ✅ avg_speed字段有数据
  └── ✅ 速度数据可用于KPI计算
```

**修复方案** (已完成):
- 方案文件夹: [sql/speed_data_upgrade/](sql/speed_data_upgrade/)
  - Step 1: 扩展baseline表结构（15_extend_baseline_speed_fields.sql）
  - Step 2: 修改聚合函数（16b_update_baseline_aggregation_fast.sql - 性能优化版）
  - Step 3: 重新生成16批次（17c_regenerate_clean_batches_fast.sql）
- 执行时间: 约50分钟（优化后）
- 详细文档: [QUICKSTART.md](sql/speed_data_upgrade/QUICKSTART.md)

**下一步**: v0.8.0将使用这些速度数据进行KPI计算（MTT, Speed_Mean, FreeFlowSpeed等）

---

## 数据库安全准则

**严重警告**：dim schema 包含生产仿真路网数据，重新生成成本极高。

### 绝对禁止
- 对 dim schema 表执行 `TRUNCATE TABLE`（尤其是 dim.sim_network_edges, dim.sim_network_junctions）
- 对 dim schema 表执行 `DROP TABLE`
- 不带 WHERE 子句对生产表执行 `DELETE FROM`

### 必须遵守
- 数据修改使用事务预览：`BEGIN; ... ROLLBACK;`
- 破坏性操作前先备份
- 在临时表上测试脚本
- 使用只读视图访问 dim schema 数据
- 危险脚本使用 `DANGER_` 前缀标记

### 受保护的核心表
- dim.sim_network_edges
- dim.sim_network_junctions
- dim.sim_network_lanes
- dim.sim_network_connections
- dim.static_to_sim_edges
- dim.network_facilities
- dim.network_multilevel_nodes

## 关键分析函数

### v0.7.0 - 多维度基准聚合（开发中）
```sql
-- 门架层基准（228个门架）
SELECT * FROM highway.baseline_gantry_hourly LIMIT 5;

-- 路段层基准
SELECT * FROM highway.baseline_section_hourly LIMIT 5;

-- 路线层基准（8条路线）
SELECT * FROM highway.baseline_route_hourly LIMIT 5;

-- 示范段层基准
SELECT * FROM highway.baseline_demonstration_hourly LIMIT 5;
```

### v0.6.0 - Phase 2A基准聚合（已废弃）
```sql
-- 以下表将在v0.7.0重构后废弃
-- Edge层：highway.baseline_edge_hourly
-- Node层：highway.baseline_node_hourly
-- Facility层：highway.baseline_facility_hourly
-- Network层：highway.baseline_network_hourly
```

### Phase 2B - 收费广场基准导入
```sql
-- 导入单批次收费广场基准（参见 sql/01_schema/07_create_tollsquare_import_function.sql）
SELECT highway.import_tollsquare_baseline('20240608', '20240614');

-- 批量导入14批次（参见 sql/01_schema/08_create_multi_batch_import_function.sql）
SELECT highway.import_baseline_batch();
```

### Phase 2C - OD基准建立
```sql
-- 导入OD基准（Top-500热点OD）（参见 sql/01_schema/10_create_od_import_function_optimized.sql）
SELECT highway.import_od_baseline('20240608', '20240614');

-- 查询OD基准
SELECT * FROM highway.baseline_od_hourly
WHERE od_pair_id = 'G42020001_G42020054'
LIMIT 5;
```

### Phase 3A - 批次对比与异常检测
```sql
-- 批量对比处理（参见 sql/01_schema/14_create_batch_processing_functions.sql）
SELECT highway.process_batch_comparison(
    reference_batch := '20240608',
    comparison_batch := '20240922'
);

-- 计算异常汇总
SELECT highway.calculate_anomaly_summary('20240922');

-- 查询异常单元
SELECT * FROM highway.anomaly_summary
WHERE anomaly_level >= 2
ORDER BY anomaly_percentage DESC
LIMIT 10;
```

**注意**：v0.5.0 的旧函数已全部废弃，详见 `sql/01_schema/deprecated_v0.5.0/`

## 关键指标 (v0.6.0)

### 基准指标
- **flow_p50**: 流量中位数（veh/15min）
- **flow_p85**: 流量85分位（接近峰值）
- **flow_p95**: 流量95分位（极端峰值）
- **estimated_capacity**: 估算容量（P95反推法）
- **free_flow_speed**: 自由流速度（km/h）

### 状态监测指标
- **deviation_level**: 偏离等级（normal/high/very_high/low/very_low）
- **z_score**: Z分数（标准差倍数）
- **pattern_type**: 模式类型（workday/weekend/holiday_free/holiday_nofree）
- **is_peak_hour**: 是否高峰时段

### 异常检测阈值
- Z-score > 2.0：高异常 (very_high/very_low)
- Z-score > 1.5：异常 (high/low)
- |Z-score| ≤ 1.5：正常 (normal)

## 版本控制

当前版本在 `VERSION` 文件中追踪。重大变更时更新 `CHANGELOG.md`。

版本格式：`v{major}.{minor}.{patch}`

变更日志示例：
```markdown
## v0.4.0

- 新增 多尺度评估静态页面
- 新增 数据描述统计脚本
- 优化 数据元描述文档结构
```

## 注意事项

- 这是 **Windows 开发环境**（PowerShell 脚本是主要自动化工具）
- PostgreSQL/PostGIS 必须配置环境变量以便 psql 访问
- 所有空间数据使用 SRID 4326 (WGS84)
- 分析结果按日期分区（使用 CURRENT_DATE 获取最新结果）
- 本项目从早期阶段（stage 1-4）分离，维护独立脚手架
