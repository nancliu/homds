# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目概述

HOMDS（高速公路运营管理决策支持系统）是基于 PostgreSQL/PostGIS 构建的多尺度高速公路评估系统。系统在三个层级分析仿真路网数据：节点层、设施层、路网层。

**当前版本**: v0.4.0

## 核心架构

### 数据流
```
仿真路网数据 (dim schema)
  ↓ (只读视图)
highway.segments, highway.facilities 等
  ↓ (分析函数)
节点分析 → 设施分析 → 路网分析
  ↓
安全风险评估 → 优化建议生成
```

### 数据库架构
- **dim schema**: 源仿真路网数据（只读；受保护）
  - `dim.sim_network_junctions` - 9,491 个路网节点（POINT 几何）
  - `dim.sim_network_edges` - 20,124 条道路边（LINESTRING 几何）
  - `dim.sim_network_lanes` - 39,904 条车道（LINESTRING 几何）
  - `dim.sim_network_connections` - 42,476 个连接（无几何）

- **highway schema**: 分析工作区
  - 核心表：segments, facilities, traffic_data, incidents, maintenance_records
  - 分析表：node_analysis, facility_analysis, network_analysis
  - 评估表：safety_risk_assessment, optimization_recommendations

### 三尺度分析层级

**历史说明**：遗留代码在表名/文件名中使用"segment"（路段）术语，但文档现在统一使用"node"（节点）。两者指代同一概念。

1. **节点层**：分析四类节点
   - diverging（分流节点）
   - merging（合流节点）
   - lane_increase（车道增加节点）
   - lane_decrease（车道减少节点）

2. **设施层**：高速公路设施
   - 收费站（toll_station）
   - 服务区（service_area）
   - 互通立交（interchange）

3. **路网层**：整体路网
   - 连通性分析
   - 瓶颈识别
   - 路网性能指标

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

**完整流程**（推荐）：
```powershell
# PowerShell (Windows)
.\scripts\powershell\run_all.ps1
```

**分步执行**：
```bash
# 1. 创建 schema 和数据模型
psql -P pager=off -f sql/01_schema/01_create_highway_schema.sql

# 2. 映射 stage4 数据到 highway schema
psql -P pager=off -f sql/02_mapping/02_map_stage4_to_highway.sql

# 3. 节点层分析（四类节点）
psql -P pager=off -f sql/03_analysis/03_01_node_analysis.sql

# 4. 设施层分析
psql -P pager=off -f sql/03_analysis/03_02_facility_analysis.sql

# 5. 路网层分析
psql -P pager=off -f sql/03_analysis/03_03_network_analysis.sql

# 6. 安全风险评估
psql -P pager=off -f sql/03_analysis/03_04_safety_risk_analysis.sql

# 7. 优化建议生成
psql -P pager=off -f sql/03_analysis/03_05_optimization_recommendations.sql
```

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

打开多尺度评估仪表板：
```
output/reports/multiscale_evaluation_dashboard.html
```

功能特性：
- 三级视图（节点/设施/路网）
- 交互式时间序列图表（2小时窗口，5分钟采样）
- 点击表格行联动速度与 V/C 比趋势图

## 目录结构

```
sql/
├── 00_baseline/          # 基线检查和只读视图
├── 01_schema/            # Schema 创建（highway schema）
├── 02_mapping/           # 数据映射（stage4 到 highway）
├── 03_analysis/          # 分析脚本（节点/设施/路网）
├── 04_exports/           # 导出工具
├── 99_maintenance/       # 维护脚本
└── data_desc/            # 数据描述统计

scripts/
├── powershell/           # PowerShell 自动化脚本
├── python/               # Python 工具
└── sql_runner/           # SQL 执行助手

output/
└── reports/
    ├── multiscale_evaluation_dashboard.html
    └── data_desc/        # data_desc 脚本的 CSV 输出

docs/
├── 执行指南.md            # 执行指南（详细）
├── data_meta_desc/       # 数据元数据文档
└── ...                   # 其他文档

src/
├── highway/              # 高速公路分析模块
│   ├── metrics/
│   ├── recommend/
│   └── risk/
└── utils/                # 共享工具
```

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

所有面向用户的函数以 `user_` 前缀标识。

### 节点分析
```sql
-- 分析特定节点性能
SELECT * FROM user_analyze_segment_performance('node_id', CURRENT_DATE);

-- 节点性能排名
SELECT * FROM user_rank_nodes_by_performance(CURRENT_DATE, 10);

-- 生成节点汇总
SELECT * FROM user_generate_node_summary(CURRENT_DATE);
```

### 设施分析
```sql
-- 分析设施性能
SELECT * FROM user_analyze_facility_performance('facility_id', CURRENT_DATE);

-- 按类型对设施排名
SELECT * FROM user_rank_facilities_by_performance('toll_station', CURRENT_DATE, 10);

-- 生成设施汇总
SELECT * FROM user_generate_facility_summary(CURRENT_DATE);
```

### 路网分析
```sql
-- 分析路网性能
SELECT * FROM user_analyze_network_performance('G5', CURRENT_DATE);

-- 识别瓶颈
SELECT * FROM user_identify_network_bottlenecks('G5', CURRENT_DATE);

-- 路网汇总
SELECT * FROM user_generate_network_summary(CURRENT_DATE);
```

### 安全与优化
```sql
-- 安全风险汇总
SELECT * FROM user_generate_safety_summary(CURRENT_DATE);

-- 优化建议汇总
SELECT * FROM user_generate_optimization_summary(CURRENT_DATE);

-- 按价值对建议排名
SELECT * FROM user_rank_recommendations_by_value(CURRENT_DATE, 10);
```

## 关键指标

### 节点层
- **level_of_service**: 服务水平（A-F）
- **vc_ratio**: V/C 比（交通量/容量比）
- **efficiency_score**: 效率评分（0-100）
- **safety_score**: 安全评分（0-100）
- **congestion_duration**: 拥堵持续时间（分钟）

### 设施层
- **utilization_rate**: 设施利用率
- **service_quality_score**: 服务质量评分
- **efficiency_score**: 效率评分
- **revenue/operating_cost**: 财务指标

### 路网层
- **connectivity_index**: 连通性指数
- **capacity_utilization**: 容量利用率
- **reliability_index**: 可靠性指数
- **network_speed**: 路网平均速度

### 风险与优化
- **risk_level**: 风险等级（low, medium, high, critical）
- **priority_level**: 建议优先级
- **cost_benefit_ratio**: 成本效益比
- **payback_period**: 投资回收期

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
