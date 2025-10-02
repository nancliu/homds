# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目概述

HOMDS（高速公路运营管理决策支持系统）是基于 PostgreSQL/PostGIS 构建的多尺度高速公路评估系统。系统在三个层级分析仿真路网数据：节点层、设施层、路网层。

**当前版本**: v0.6.0 (重构中)

## 核心架构

### 数据流 (v0.6.0)
```
真实收费站流量数据 (zngs schema)
  ↓
门架流量聚合 → 多尺度基准计算
  ↓ (15min/hourly/daily/weekly)
基准库 (P50/P85/P95 分位数统计)
  ↓
状态监测 → 异常检测 → 优化建议
```

### 数据库架构
- **zngs schema**: 真实收费站流量数据（只读；受保护）
  - `zngs.tollgate_entry_traffic` - 收费站入口流量（5分钟粒度）
  - `zngs.tollgate_exit_traffic` - 收费站出口流量（5分钟粒度）

- **dim schema**: 仿真路网基础数据（只读；受保护）
  - `dim.all_gantry_84` - 84个门架基础信息
  - `dim.multiscale_*_units` - 多尺度分析单元

- **highway schema**: 分析工作区（v0.6.0 重构中）
  - 基准表：baseline_15min, baseline_hourly, baseline_daily, baseline_weekly
  - 监测表：current_week_metrics, anomaly_detection
  - 评估表：optimization_recommendations

### 多尺度分析框架 (v0.6.0)

**时间尺度**：
1. **15分钟级** (主尺度)：96个时间片/天，捕捉高峰特征
2. **小时级**：24小时模式，日内变化分析
3. **日级**：工作日/周末/节假日模式识别
4. **周级**：季节性趋势分析

**空间尺度**：
1. **门架层**：单个收费站门架流量分析
2. **路段层**：相邻门架间路段性能评估
3. **路网层**：G4202全线整体运行状态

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

**v0.6.0 状态**：系统正在重构中，旧的分析脚本已废弃。

**新架构开发计划**：
1. Phase 1: 数据准备与验证
2. Phase 2: 基准计算实现（15min/hourly/daily/weekly）
3. Phase 3: 状态监测与异常检测
4. Phase 4: 可视化仪表板

详见：[基准评估体系重构方案-v0.6.0.md](docs/03-开发方案/基准评估体系重构方案-v0.6.0.md)

**v0.5.0 归档**：旧版SQL脚本已移至 `docs/05-执行记录/archived/v0.5.0/`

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

## 关键分析函数 (v0.6.0 规划中)

v0.6.0 将提供以下核心函数：

### 基准计算
```sql
-- 计算15分钟级基准
SELECT highway.calculate_baseline_15min('2024-01-01', '2024-03-31');

-- 计算小时级基准
SELECT highway.calculate_baseline_hourly('2024-01-01', '2024-03-31');

-- 计算日级基准
SELECT highway.calculate_baseline_daily('2024-01-01', '2024-03-31');
```

### 异常检测
```sql
-- 单个门架异常检测
SELECT * FROM highway.detect_anomaly('gantry_id', '2024-04-01 08:00');

-- 批量异常检测（本周所有门架）
SELECT * FROM highway.detect_anomaly_batch(CURRENT_DATE);
```

### 模式分析
```sql
-- 自动识别高峰时段
SELECT * FROM highway.identify_peak_hours('gantry_id');

-- 容量估算（P95反推法）
SELECT * FROM highway.estimate_capacity('gantry_id');
```

**注意**：v0.5.0 的旧函数已全部废弃，不再可用。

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
