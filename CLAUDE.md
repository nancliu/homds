# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目概述

HOMDS（高速公路运营管理决策支持系统）是基于 PostgreSQL/PostGIS 构建的多维度高速公路评估系统。系统使用真实收费站流量数据，在四个维度进行分析：门架层、路段层、路线层、示范段层。

**当前版本**: v0.8.1 (已完成 - 速度百分位KPI增强)

## 核心架构

### 数据流 (v0.8.0)
```
真实收费站流量数据 (zngs schema)
  ↓ [DWD层]
门架流量数据 (dwd.dwd_flow_gantry_weekly) - 5分钟粒度，7.2M+记录
  ↓ [Baseline层聚合]
基准流量库 (baseline schema) - 按模式类型聚合（P50/P85/P95分位数）
  ├── baseflow_pattern_gantry - 门架基准（246门架×4模式）
  ├── baseflow_pattern_od - OD基准（Top-3000 OD对）
  └── baseflow_pattern_tollsquare_on/off - 收费广场基准
  ↓ [Highway层分析]
批次分析系统 (highway schema) - 16批次历史数据
  ├── 批次质量分析 (batch_quality_summary) - 数据完整性评估
  ├── 批次趋势分析 (batch_trends) - 时序变化监测
  ├── 批次KPI汇总 (batch_kpi_summary) - 多维度KPI指标
  └── 异常检测 (anomaly_summary) - 异常识别与预警
  ↓ [前端展示层]
交互式Web系统 - 10个专题页面，实时API驱动
```

### 数据库架构
- **dwd schema**: 数据明细层（DWD - Data Warehouse Detail）
  - `dwd.dwd_flow_gantry_weekly` - 按周分区的门架流量数据（5分钟粒度，700k+记录）
  - 包含速度数据：avg_speed字段（仅G4202路线有数据）

- **baseline schema**: 基准聚合层（只读；由数据团队维护）
  - `baseline.baseflow_pattern_gantry` - 门架基准流量（180,934条记录，98.23%速度覆盖率）
    - 字段：flow_p50/p85/p95, avg_speed, speed_p50/p85, free_flow_speed
    - 模式：workday/weekend/holiday_free/holiday_nofree
    - 时间粒度：hour_of_day (0-23)
  - `baseline.baseflow_pattern_od` - OD基准流量（Top-3000 OD对，95.7%总流量覆盖）
  - `baseline.baseflow_pattern_tollsquare_on/off` - 收费广场基准（14个收费站）
  - ✅ **速度数据已完整** - v0.7.5修复完成，7个速度字段可用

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

- **highway schema**: 分析工作区（v0.8.0 已完成）
  - **批次历史分析表** (16批次，2025-W24至2025-W39)：
    - `batch_quality_summary` - 批次数据质量评估（16×4维度）
    - `batch_trends` - 批次趋势分析（流量/速度/距离/时间变化）
    - `batch_kpi_summary` - 批次KPI汇总（多维度KPI指标）
    - `batch_analysis_gantry/od/tollsquare_*` - 分维度批次分析
  - **历史基准表**：
    - `historical_baseline` - 历史批次基准快照（支持批次对比）
  - **辅助表**：
    - `od_route_distance` - OD路径距离表（Top-3000，混合SUMO+时间反推）
    - `entity_distance` - 实体距离表（门架/收费站间距）
    - `route_code_mapping` - 路线编码映射
  - **KPI分析表**：
    - `weekly_pattern_kpi` - 周模式KPI（工作日/周末/节假日）
    - `kpi_trend_alert` - KPI趋势预警
    - `truck_impact_analysis` - 货车影响分析
  - ✅ **速度数据完整可用** - 所有速度KPI已可计算

### 多维度评估框架 (v0.8.0)

**分析维度**：
1. **门架维度 (Gantry)**：246个门架单点流量分析（baseline层覆盖）
2. **OD维度 (OD)**：Top-3000 OD对出行分析（95.7%流量覆盖）
3. **收费广场维度 (TollSquare)**：14个收费站进出口流量分析
4. **路线维度 (Route)**：8条路线整体运行状态（dim.dim_route）

**时间模式**：
1. **工作日** (workday)：常态化工作日流量模式
2. **周末** (weekend)：周末出行模式
3. **节假日免费** (holiday_free)：春节/国庆等免费通行期间
4. **节假日收费** (holiday_nofree)：元旦/清明/端午等假期

**时间粒度**：
1. **小时级** (hour_of_day)：24小时模式，日内变化分析（0-23）
2. **批次级** (batch)：周批次时序分析（16批次历史数据）
3. **趋势级** (trend)：跨批次变化趋势监测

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

### 运行Flask API服务

**v0.8.0 状态**：后端API系统已完成，支持10个专题页面的数据查询。

```bash
# 启动开发服务器（支持热重载）
python api/app.py

# 或使用 Uvicorn（生产环境推荐）
uvicorn api.asgi:app --host 0.0.0.0 --port 5000 --reload

# 查看API端点
# http://localhost:5000/api/kpi/dashboard
# http://localhost:5000/api/kpi/trend
# http://localhost:5000/api/kpi/batches
# http://localhost:5000/api/trend/multi_dimension
```

**API端点清单**：
- `/api/kpi/dashboard` - KPI总览（支持4维度×4模式）
- `/api/kpi/trend` - KPI趋势分析（16批次历史数据）
- `/api/kpi/batches` - 可用批次列表
- `/api/kpi/comparison` - 批次对比分析
- `/api/trend/multi_dimension` - 多维度趋势
- `/api/trend/weekly_pattern` - 周模式分析
- `/api/overview/quality` - 数据质量总览
- `/api/risk/assessment` - 风险评估
- `/api/recommendations/optimize` - 优化建议

**环境配置**：
- 数据库连接：环境变量 `DATABASE_URL` 或 `.env` 文件
- 默认端口：5000
- CORS已启用：支持前端跨域请求

详见：[docs/API集成完成报告.md](docs/API集成完成报告.md)、[docs/环境变量配置说明.md](docs/环境变量配置说明.md)

**历史归档**：
- v0.5.0：`sql/01_schema/deprecated_v0.5.0/`
- v0.6.0：`sql/01_schema/deprecated_edge_node_v0.6.0/`, `docs/05-执行记录/archived_v0.5.0_v0.6.0/`
- v0.7.0中间版本：`docs/05-执行记录/archived_v0.7.0_intermediate/`

### Python 环境

```bash
# 使用 conda
conda env create -f environment.yml
conda activate homds

# 或使用 pip
pip install -r requirements.txt
```

依赖：pandas, geopandas, pyproj, shapely, psycopg2-binary, tomli, flask, flask-cors

### 前端系统访问

**v0.8.0 前端系统**（已完成）：
```bash
# 方式1：使用http-server（推荐）
npx http-server web/ -p 8080 -c-1

# 方式2：使用Python内置服务器
python -m http.server 8080 -d web/

# 访问主入口
# http://localhost:8080/monitoring/index.html
```

**10个专题页面**：
```
web/monitoring/
├── index.html                 # 系统导航总入口
├── kpi_dashboard.html         # KPI总览（4维度×4模式×24小时）
├── kpi_trend.html             # KPI趋势分析（16批次历史）
├── kpi_comparison.html        # 批次对比分析
├── weekly_pattern.html        # 周模式分析
├── driver_analysis.html       # 驱动因素分析
├── data_quality.html          # 数据质量监测
├── risk_assessment.html       # 风险评估
└── api_test.html              # API调试工具
    api_test_real.html         # 真实数据测试

web/js/
├── api-client.js              # API客户端封装
├── chart-utils.js             # Chart.js图表工具
└── shared/                    # 共享组件
    ├── filter-panel.js        # 统一筛选器
    └── batch-selector.js      # 批次选择器
```

**功能特性**：
- ✅ 四维度视图（门架/OD/收费广场/路线）
- ✅ 交互式批次对比图表（16批次可选）
- ✅ 实时KPI趋势监测（8类KPI指标）
- ✅ 统一筛选器（维度/模式/批次/时间）
- ✅ 响应式设计（支持移动端）

**技术栈**：
- Bootstrap 5.3 - UI框架
- Chart.js 3.9.1 - 图表库
- Font Awesome 6.4 - 图标库
- 原生JavaScript - 无框架依赖

### FilterPanel 使用指南

**重要**：FilterPanel 是一个统一筛选组件 ([web/js/shared/filter-panel.js](web/js/shared/filter-panel.js))，但**不是所有页面都适合使用它**。请根据页面类型选择合适的筛选方式。

#### ✅ 何时使用 FilterPanel

**适用场景**：**单维度展示页面** - 用户需要在不同维度间切换查看数据

**典型页面**：
- [kpi_trend.html](web/monitoring/kpi_trend.html) - KPI趋势分析（用户选择一个维度查看其趋势）
- [data_quality.html](web/monitoring/data_quality.html) - 数据质量监测（按维度查看质量指标）
- [risk_assessment.html](web/monitoring/risk_assessment.html) - 风险评估（按维度评估风险）

**使用示例**（正确）：
```html
<!-- Step 1: 引入 FilterPanel 脚本 -->
<script src="../js/shared/filter-panel.js"></script>

<!-- Step 2: 添加容器 div -->
<div id="filter-panel"></div>

<!-- Step 3: 初始化 FilterPanel -->
<script>
let filterPanelInstance = null;

async function initializeFilterPanel() {
    filterPanelInstance = new FilterPanel({
        containerId: 'filter-panel',
        defaultDimension: 'gantry',  // 默认维度
        defaultPattern: 'workday',
        onChange: onFilterChange
    });

    await filterPanelInstance.init();
}

function onFilterChange(filters) {
    // 当用户切换维度/模式时，重新加载单一维度的数据
    const dimension = filters.dimension;  // 'gantry', 'od', 'tollsquare_on', 'tollsquare_off'
    const pattern = filters.pattern_type;

    loadDataForSingleDimension(dimension, pattern);
}
</script>
```

**为什么适用**：单维度页面一次只显示一个维度的数据，用户需要通过筛选器**切换**到其他维度。

#### ❌ 何时**不使用** FilterPanel

**不适用场景**：**多维度总览页面** - 同时展示所有维度的数据对比

**典型页面**：
- **[kpi_dashboard.html](web/monitoring/kpi_dashboard.html) ✅ 正确实现** - KPI总览（同时显示4个维度卡片）
- [index.html](web/monitoring/index.html) - 系统导航（不需要筛选）

**错误示例**（❌ 不要这样做）：
```html
<!-- ❌ 错误：在 kpi_dashboard.html 使用 FilterPanel -->
<div id="filter-panel"></div>  <!-- 这会隐藏其他3个维度 -->

<div id="kpi-cards-container">
    <!-- 本应显示 4 个维度卡片，但 FilterPanel 会过滤掉 3 个 -->
    <div class="dimension-card">门架</div>
    <div class="dimension-card">收费广场入口</div>
    <div class="dimension-card">收费广场出口</div>
    <div class="dimension-card">OD对</div>
</div>
```

**正确替代方案**（✅ kpi_dashboard.html 当前实现）：
```html
<!-- ✅ 正确：使用页面级控制器（模式切换/批次对比） -->
<div class="pattern-toggle-container">
    <button class="pattern-btn active" data-pattern="workday">工作日</button>
    <button class="pattern-btn" data-pattern="weekend">周末</button>
    <button class="pattern-btn" data-pattern="holiday_free">节假日（免费）</button>
    <button class="pattern-btn" data-pattern="holiday_nofree">节假日（收费）</button>
</div>

<div class="info-bar">
    <span id="current-info">门架、收费广场入口、收费广场出口、OD对 + 工作日</span>
    <select id="comparison-batch">
        <option value="">选择对比批次</option>
        <!-- 批次选项 -->
    </select>
</div>

<div id="kpi-cards-container">
    <!-- 始终显示所有 4 个维度，不进行维度筛选 -->
</div>

<script>
// 模式切换：影响所有维度
document.querySelectorAll('.pattern-btn').forEach(btn => {
    btn.addEventListener('click', function() {
        const pattern = this.dataset.pattern;
        loadAllDimensions(pattern);  // 加载所有4个维度的数据
    });
});

// 渲染函数：显示所有维度
function renderKPICards() {
    currentOverviewData.forEach(dimensionData => {
        // 显示每个维度的卡片（门架、OD、收费广场）
        createDimensionCard(dimensionData);
    });
}
</script>
```

**为什么不适用**：多维度总览页面的价值在于**对比**所有维度。如果使用 FilterPanel 进行维度筛选，会破坏这个核心功能。

#### 决策流程图

```
开始
  ↓
页面是否同时展示多个维度？
  ├── 是 → ❌ 不使用 FilterPanel
  │         → 使用页面级控制器（模式/批次切换）
  │         → 示例: kpi_dashboard.html
  │
  └── 否 → 页面是否需要在维度间切换？
            ├── 是 → ✅ 使用 FilterPanel
            │         → 示例: kpi_trend.html, data_quality.html
            │
            └── 否 → ❌ 不使用 FilterPanel
                      → 示例: index.html (导航页)
```

#### 最佳实践

1. **单一职责原则**：
   - FilterPanel 的职责是**维度切换**
   - 如果页面不需要维度切换，就不要使用它

2. **用户体验优先**：
   - 多维度页面：让用户一次看到所有维度（更快的对比）
   - 单维度页面：让用户选择一个维度深入分析（更专注）

3. **代码示例参考**：
   - ✅ **正确使用**：参考 [kpi_trend.html](web/monitoring/kpi_trend.html)
   - ❌ **错误使用（已修复）**：kpi_dashboard.html v0.8.0之前的版本
   - ✅ **正确替代**：参考当前 [kpi_dashboard.html](web/monitoring/kpi_dashboard.html)（已移除FilterPanel）

## 目录结构

```
sql/
├── 01_schema/            # Highway Schema 创建脚本（详见README.md）
│   ├── README.md         # 脚本执行顺序说明
│   ├── 02_create_route_code_mapping.sql          # 路线编码映射
│   ├── 06-08_*.sql                               # 收费广场基准导入
│   ├── 10-14_*.sql                               # OD基准与批次分析
│   ├── 15-20_*.sql                               # v0.7.0新增：车道归一化、KPI表、OD距离v2
│   ├── deprecated_v0.5.0/                        # v0.5.0归档
│   ├── deprecated_edge_node_v0.6.0/              # Edge/Node/Facility废弃脚本
│   └── deprecated_phase2c_v0.6.0/                # OD基准v1归档
├── speed_data_upgrade/   # v0.7.5速度数据升级方案（已完成）
│   ├── QUICKSTART.md     # 快速执行指南
│   └── 15-17c_*.sql      # 三步修复脚本
├── batch_analysis/       # v0.8.0批次分析系统（已完成）
│   ├── 20-26_*.sql       # 批次质量、趋势、KPI分析
│   └── README.md         # 批次分析说明
├── data_desc/            # 数据描述统计
└── 99_maintenance/       # 维护脚本

api/                      # Flask后端API（v0.8.0）
├── app.py                # Flask应用主入口
├── asgi.py               # ASGI适配器（Uvicorn）
├── config.py             # 配置管理
├── database.py           # 数据库连接池
└── routes/               # API路由模块
    ├── kpi.py            # KPI分析API
    ├── trend.py          # 趋势分析API
    ├── overview.py       # 数据质量总览
    ├── risk.py           # 风险评估
    └── recommendations.py # 优化建议

web/                      # 前端系统（v0.8.0）
├── monitoring/           # 10个专题页面
│   ├── index.html        # 系统导航总入口
│   ├── kpi_dashboard.html      # KPI总览
│   ├── kpi_trend.html          # KPI趋势
│   └── ...               # 其他8个页面
├── js/                   # JavaScript模块
│   ├── api-client.js     # API客户端
│   ├── chart-utils.js    # 图表工具
│   └── shared/           # 共享组件
└── css/                  # 样式文件

tests/                    # 自动化测试（v0.8.0新增）
├── test_api_endpoints.py          # API端点测试
├── test_frontend_functionality.py # 前端功能测试
└── test_batch_selector_detailed.py # 批次选择器测试

docs/
├── 01-项目方案/          # 架构设计方案
│   ├── v0.8.0升级方案-历史批次KPI分析与趋势监测系统.md
│   ├── 趋势分析页面设计方案.md
│   └── 功能页面设计方案.md
├── 02-数据说明/          # 数据文档
│   ├── baseline_schema基准流量数据说明.md
│   ├── highway_schema数据说明.md
│   └── DWD_四表结构说明.md
├── 05-执行记录/          # 开发历程记录
│   ├── v0.8.0升级完成报告-20251007.md
│   ├── KPI对比批次功能增强完成报告-20251010.md
│   ├── archived_v0.5.0_v0.6.0/    # v0.5.0/v0.6.0归档
│   └── archived_v0.7.0_intermediate/ # v0.7.0中间版本归档
├── OD数据分析指南.md     # OD路径计算完整手册
├── 批次历程分析系统使用说明.md
└── API集成完成报告.md

scripts/
├── python/               # Python工具脚本
│   ├── batch_calculate_sumo_routes.py  # SUMO路径批量计算
│   └── ...
└── powershell/           # PowerShell自动化脚本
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

## 关键查询示例 (v0.8.0)

### 基准数据查询
```sql
-- 查询门架基准（工作日模式）
SELECT
    gantry_id, hour_of_day,
    flow_p50, flow_p85, flow_p95,
    avg_speed, speed_p50, speed_p85, free_flow_speed
FROM baseline.baseflow_pattern_gantry
WHERE pattern_type = 'workday'
  AND gantry_id = 'G000551001000110010'
ORDER BY hour_of_day;

-- 查询OD基准（Top-3000热点OD）
SELECT
    origin_gantry_id, destination_gantry_id,
    hour_of_day, pattern_type,
    flow_p50, avg_duration, distance_km
FROM baseline.baseflow_pattern_od
WHERE origin_gantry_id = 'G000551001000110010'
  AND destination_gantry_id = 'G000551005001520010'
ORDER BY hour_of_day;

-- 查询收费广场基准
SELECT
    tollsquare_code, hour_of_day,
    flow_p50, flow_p85, flow_p95
FROM baseline.baseflow_pattern_tollsquare_on
WHERE tollsquare_code = 'G4202-YLKS'
  AND pattern_type = 'workday';
```

### 批次分析查询
```sql
-- 查询批次质量汇总（16批次）
SELECT
    batch_id, dimension,
    total_records, valid_records, data_quality_score,
    avg_flow, avg_speed, avg_distance
FROM highway.batch_quality_summary
WHERE dimension = 'gantry'
ORDER BY batch_id DESC;

-- 查询批次趋势（流量/速度变化）
SELECT
    batch_id, dimension,
    avg_flow_p50, flow_trend,
    avg_speed, speed_trend,
    anomaly_count
FROM highway.batch_trends
WHERE dimension = 'od'
ORDER BY batch_id;

-- 查询批次KPI汇总
SELECT
    batch_id, dimension, pattern_type,
    kpi_type, kpi_value,
    comparison_status, trend_direction
FROM highway.batch_kpi_summary
WHERE dimension = 'gantry'
  AND kpi_type = 'MTT'
ORDER BY batch_id DESC;
```

### OD路径距离查询（v0.7.0新增）
```sql
-- 查询Top-3000 OD对距离（混合策略）
SELECT
    origin_gantry_id, destination_gantry_id,
    distance_km, distance_source,
    sumo_distance_km, time_based_distance_km
FROM highway.od_route_distance
WHERE distance_source = 'sumo'  -- 88.6%使用SUMO精确距离
ORDER BY distance_km DESC
LIMIT 10;

-- 使用视图查询OD完整信息
SELECT * FROM highway.v_od_analysis_full
WHERE origin_gantry_id = 'G000551001000110010'
LIMIT 5;
```

### 历史基准快照查询
```sql
-- 查询历史批次基准数据
SELECT
    batch_id, dimension, entity_id,
    pattern_type, hour_of_day,
    flow_p50, avg_speed, free_flow_speed
FROM highway.historical_baseline
WHERE dimension = 'gantry'
  AND entity_id = 'G000551001000110010'
  AND batch_id = '20250915_20250921'
ORDER BY hour_of_day;
```

**废弃函数**：v0.5.0和v0.6.0的聚合函数已全部废弃，详见归档文件夹

## 关键指标 (v0.8.0)

### 基准指标（Baseline层）
- **flow_p50/p85/p95**: 流量分位数（veh/5min）- 中位/接近峰值/极端峰值
- **avg_speed**: 平均速度（km/h）
- **speed_p50/p85**: 速度分位数（km/h）
- **free_flow_speed**: 自由流速度（km/h）- P85速度
- **avg_duration**: 平均行程时间（秒）- 仅OD维度
- **distance_km**: 路径距离（km）- 仅OD维度

### KPI指标（v0.8.0新增）
**流量类KPI**（适用：门架/OD/收费广场）：
- **Flow_P50/P85/P95**: 流量分位数（veh/5min）
- **Flow_CV**: 流量变异系数（CV = σ/μ）
- **Capacity**: 估算容量（基于P95反推）

**速度类KPI**（适用：门架）：
- **Speed_Mean**: 平均速度（km/h）
- **Speed_P50**: 中位速度（km/h）- v0.8.1新增
- **Speed_P85**: 85分位速度（km/h）- v0.8.1新增
- **FreeFlowSpeed**: 自由流速度（km/h）
- **Speed_CV**: 速度变异系数
- **注意**: Speed_P50/P85 需要 ≥50% 速度数据覆盖率，否则返回NULL

**时间类KPI**（适用：OD）：
- **MTT**: 平均行程时间（Mean Travel Time，分钟）
- **PTI**: 规划时间指数（Planning Time Index = P95_TT / FreeFlow_TT）
- **TTI**: 行程时间指数（Travel Time Index = Mean_TT / FreeFlow_TT）

**拥堵类KPI**（适用：门架）：
- **CongestionIndex**: 拥堵指数（0-1，基于速度降低程度）
- **VC_Ratio**: 流量容量比（Volume/Capacity）

### 数据质量指标（v0.8.0新增）
- **data_quality_score**: 数据质量评分（0-100）
- **valid_records**: 有效记录数
- **coverage_rate**: 覆盖率（%）
- **missing_speed_rate**: 速度缺失率（%）
- **anomaly_count**: 异常记录数

### 趋势指标（v0.8.0新增）
- **flow_trend**: 流量趋势（上升/下降/稳定）
- **speed_trend**: 速度趋势
- **trend_direction**: 趋势方向（improving/declining/stable）
- **comparison_status**: 对比状态（better/worse/similar）

### KPI分组展示功能（v0.8.1新增，2025-10-17修正）

**功能说明**：多KPI分组对比展示系统，在同一图表中展示相关KPI，便于对比分析

**访问入口**：`http://localhost:8080/monitoring/kpi_group_view.html`

**API端点**：
- `GET /api/kpi/group/groups?dimension={dimension}` - 获取可用分组列表
- `GET /api/kpi/group/trend?entity_id={id}&dimension={dim}&pattern_type={pattern}&group_id={group}&limit={n}` - 获取分组趋势数据

**⚠️ 重要修正（2025-10-17）**：KPI分组配置已更新为使用 `batch_kpi_summary` 表中实际存在的列名

**5个KPI分组（修正版）**：

| 分组 | 包含KPI | KPI数量 | 适用维度 | 图表类型 |
|------|---------|---------|----------|----------|
| 流量与容量组 (flow) | flow_p85, capacity_utilization | 2 | 全部维度 | 折线图（双Y轴） |
| 速度组 (speed) | speed_p50, speed_p85, free_flow_speed, speed_std, speed_volatility_index | 5 | 仅门架 | 折线图（多Y轴） |
| 行程时间组 (time) | mtt_mean, mtt_p85 | 2 | 仅OD | 折线图 |
| 拥堵组 (congestion) | congestion_hours, speed_volatility_index | 2 | 仅门架 | 混合图 |
| 数据质量组 (quality) | data_completeness | 1 | 全部维度 | 柱状图 |

**batch_kpi_summary表实际可用的KPI列**：

✅ **确认存在的11个KPI列** (v0.8.1新增speed_p50/p85)：
- `flow_p85` - P85流量（veh/h）
- `capacity_utilization` - 容量利用率（%）
- `congestion_hours` - 拥堵小时数（小时）
- `data_completeness` - 数据完整性（%）
- `free_flow_speed` - 自由流速度（km/h，仅门架）
- `speed_p50` - 中位速度（km/h，仅门架）**✨ v0.8.1新增**
- `speed_p85` - 85分位速度（km/h，仅门架）**✨ v0.8.1新增**
- `speed_std` - 速度标准差（km/h，仅门架）
- `speed_volatility_index` - 速度波动指数（仅门架）
- `mtt_mean` - 平均行程时间（分钟，仅OD）
- `mtt_p85` - P85行程时间（分钟，仅OD）

❌ **不存在的列（已从配置中移除）**：
- `flow_mean`, `flow_p50`, `flow_p95` - 数据库中不存在
- `speed_mean`, `speed_p85` - 数据库中不存在
- `mtt_std`, `tt50`, `tt85`, `tt95` - 数据库中不存在
- `vc_ratio`, `estimated_capacity` - 数据库中不存在或全为NULL
- `speed_coverage_pct` - 数据库中不存在

**推荐测试实体**：
- 门架：`G000551002000110010` （有完整速度和流量数据）
- OD：`G42015100200801010->G42015100100502010` （有行程时间数据）
- 收费广场（入口）：`G00055100200104010`
- 收费广场（出口）：`G00055100200104010`

**技术实现**：
- 后端配置：`api/utils/kpi_groups.py` - 分组定义和维度兼容性
- API路由：`api/routes/kpi_group.py` - 分组查询和趋势数据
- 前端页面：`web/monitoring/kpi_group_view.html` - ECharts多系列图表
- 前端映射：`web/monitoring/kpi_dashboard.html` - KPI到分组的自动跳转

**特性**：
- ✅ 多KPI同图对比（支持双Y轴和多Y轴）
- ✅ 各KPI独立基准线（历史均值/理想值）
- ✅ 维度兼容性验证
- ✅ 交互式图表（缩放、图例切换）
- ✅ 从KPI总览自动跳转到对应分组
- ✅ URL参数自动加载（支持深链接）

**详细文档**：
- 实现报告：[docs/05-执行记录/KPI_Grouping_Feature_Implementation_Report.md](docs/05-执行记录/KPI_Grouping_Feature_Implementation_Report.md)
- 列名修正报告：[docs/05-执行记录/KPI_Grouping_Column_Name_Correction_Report.md](docs/05-执行记录/KPI_Grouping_Column_Name_Correction_Report.md)

---

### KPI基线策略配置（v0.8.1新增）

**功能说明**：多策略基线系统，修复零基线问题，支持三种计算策略

**配置位置**：`api/services/baseline_service.py`

#### 策略映射（14个KPI）

```python
BASELINE_STRATEGIES = {
    # 历史均值策略 (Historical Average) - 9个KPI
    'flow_mean': 'historical_mean',      # 查询历史批次平均值
    'flow_p50': 'historical_mean',
    'flow_p85': 'historical_mean',
    'flow_p95': 'historical_mean',
    'speed_mean': 'historical_mean',
    'speed_std': 'historical_mean',
    'speed_volatility_index': 'historical_mean',
    'mtt_mean': 'historical_mean',
    'mtt_std': 'historical_mean',
    'tt50': 'historical_mean',
    'tt85': 'historical_mean',
    'tt95': 'historical_mean',
    'congestion_hours': 'historical_mean',

    # 理想值策略 (Ideal Value) - 3个KPI
    'capacity_utilization': 'ideal_value',  # 85% (HCM Level C)
    'vc_ratio': 'ideal_value',              # 1.0 (饱和点)
    'free_flow_speed': 'ideal_value',       # 120 km/h (设计速度)

    # 无基线策略 (No Baseline) - 1个KPI
    'distance_km': 'no_baseline',           # 绝对测量值
}
```

#### 理想基线常量

| KPI | 数值 | 容差 | 来源 |
|-----|------|------|------|
| capacity_utilization | 85.0% | ±10% | HCM服务水平C阈值 |
| vc_ratio | 1.0 | ±0.2 | V/C=1.0饱和点 |
| free_flow_speed | 120.0 km/h | ±10 km/h | GB 50220-95一级公路设计速度 |

#### API响应结构（v0.8.1）

```json
{
  "baseline_mean": 350.5 | null,
  "baseline_std": 45.2 | null,
  "upper_threshold": 441.0 | null,
  "lower_threshold": 260.0 | null,
  "batch_count": 16,
  "baseline_type": "historical_mean" | "ideal_value" | "no_baseline" | "invalid",
  "data_available": true | false,
  "reason": "no_historical_data" | "incompatible_dimension" | "not_applicable" | null,
  "message": "该实体缺少历史基准数据(至少需要3个批次)" | null,
  "is_temporary_baseline": true | false
}
```

#### KPI-维度兼容性矩阵

**验证模块**：`api/services/baseline_validator.py`

| 维度 | 支持的KPI类型 |
|------|--------------|
| gantry (门架) | 流量、速度、拥堵类KPI |
| od (OD对) | 流量、行程时间、距离类KPI |
| tollsquare_on/off (收费广场) | 流量类KPI |

**无效组合示例**：
- ❌ `mtt_mean` (行程时间) + `gantry` → 返回 `{baseline_type: "invalid", reason: "incompatible_dimension"}`
- ❌ `speed_mean` (速度) + `od` → 返回错误信息 "速度KPI仅适用于门架维度"

#### NULL处理规则

**问题**：v0.8.0存在零基线bug（所有无数据情况返回0）

**修复**（v0.8.1）：
- ✅ 无历史数据 → 返回 `{baseline_mean: null, data_available: false, reason: "no_historical_data"}`
- ✅ 批次不足（<3） → 返回临时基线 `{is_temporary_baseline: true, batch_count: 2}`
- ✅ 无效组合 → 返回 `{baseline_type: "invalid", reason: "incompatible_dimension"}`
- ✅ 不适用指标 → 返回 `{baseline_type: "no_baseline", reason: "not_applicable"}`

#### 数据验证

**范围验证器**：`api/utils/validators.py` - `KPIValidator`类

```python
RULES = {
    'speed_mean': {'min': 10.0, 'max': 150.0, 'unit': 'km/h'},
    'flow_mean': {'min': 0.0, 'max': 10000.0, 'unit': 'veh/h'},
    'mtt_mean': {'min': 0.1, 'max': 1440.0, 'unit': 'minutes'},  # 24小时上限
    'capacity_utilization': {'min': 0.0, 'max': 200.0, 'unit': '%'},
    # ... 其他KPI
}
```

**使用方式**：
```python
from api.utils.validators import KPIValidator

is_valid, error_msg = KPIValidator.validate('speed_mean', 200.0)
# 返回: (False, 'speed_mean value 200.00 km/h is outside reasonable range [10-150 km/h]')
```

#### 测试覆盖

**测试文件**：`tests/test_baseline_service.py` （11个单元测试，100%通过率）

```bash
# 运行基线服务测试
python -m pytest tests/test_baseline_service.py -v

# 测试覆盖：
# - NULL处理（3个测试）
# - 多策略基线（3个测试）
# - KPI-维度验证（2个测试）
# - 临时基线（1个测试）
# - data_available标志（2个测试）
```

**相关文档**：
- 实施报告：[docs/05-执行记录/KPI_Baseline_Correction_Implementation_Report.md](docs/05-执行记录/KPI_Baseline_Correction_Implementation_Report.md)
- 研究分析：[docs/04-分析报告/KPI趋势分析基准线问题深度分析报告.md](docs/04-分析报告/KPI趋势分析基准线问题深度分析报告.md)

## 版本控制

当前版本在 `VERSION` 文件中追踪。重大变更时更新 `CHANGELOG.md`。

版本格式：`v{major}.{minor}.{patch}`

**版本历程**：
- **v0.8.1** (2025-10-17)：速度百分位KPI增强 - 新增speed_p50/p85指标，16批次回填完成
- **v0.8.0** (2025-10-07)：批次分析系统与KPI框架完成，10个前端页面上线
- **v0.7.5** (2025-10-05)：速度数据修复，98.23%覆盖率
- **v0.7.0** (2025-10-05)：多维度架构重构，废弃Edge/Node/Facility
- **v0.6.0** (2025-10-03)：基准评估体系重构，Phase 2A-2C完成
- **v0.5.0** (2025-10-02)：初版多尺度评估系统

变更日志示例：
```markdown
## v0.8.0 (2025-10-07)

- 新增 批次分析系统（16批次历史数据）
- 新增 8类KPI指标计算框架
- 新增 10个前端专题页面
- 新增 Flask后端API系统
- 完成 统一筛选器与批次选择器组件
```

## v0.8.0 核心特性

### 1. 批次历史分析系统 ✅
**数据范围**：16个周批次（2025-W24至2025-W39）
- 批次质量评估：4维度×16批次数据完整性分析
- 批次趋势监测：流量/速度/距离/时间跨批次变化
- 批次KPI汇总：8类KPI×4维度×4模式全面计算

**关键表**：
- `highway.batch_quality_summary` - 数据质量评分
- `highway.batch_trends` - 趋势分析
- `highway.batch_kpi_summary` - KPI汇总

### 2. 多维度KPI计算框架 ✅
**8类KPI指标**：
- 流量类：Flow_P50/P85/P95, Flow_CV, Capacity
- 速度类：Speed_Mean, FreeFlowSpeed, Speed_CV
- 时间类：MTT, PTI, TTI
- 拥堵类：CongestionIndex, VC_Ratio

**适用矩阵**：
- 流量类：门架 ✅ | OD ✅ | 收费广场 ✅
- 速度类：门架 ✅ | OD ❌ | 收费广场 ❌
- 时间类：门架 ❌ | OD ✅ | 收费广场 ❌
- 拥堵类：门架 ✅ | OD ❌ | 收费广场 ❌

### 3. Flask后端API系统 ✅
**9个API端点**：
- `/api/kpi/dashboard` - KPI总览（支持4维度×4模式×24小时）
- `/api/kpi/trend` - KPI趋势（16批次历史）
- `/api/kpi/batches` - 批次列表（按模式筛选）
- `/api/kpi/comparison` - 批次对比
- `/api/trend/multi_dimension` - 多维度趋势
- `/api/trend/weekly_pattern` - 周模式分析
- `/api/overview/quality` - 数据质量
- `/api/risk/assessment` - 风险评估
- `/api/recommendations/optimize` - 优化建议

**性能优化**：
- 内存缓存（5分钟TTL）
- 数据库连接池
- CORS跨域支持
- 异步数据加载

### 4. 交互式前端系统 ✅
**10个专题页面**：
1. **系统导航** (index.html) - 卡片式总入口
2. **KPI总览** (kpi_dashboard.html) - 实时KPI监测
3. **KPI趋势** (kpi_trend.html) - 16批次趋势分析
4. **批次对比** (kpi_comparison.html) - 批次间对比
5. **周模式** (weekly_pattern.html) - 工作日/周末/节假日模式
6. **驱动因素** (driver_analysis.html) - KPI影响因素分析
7. **数据质量** (data_quality.html) - 质量监测仪表板
8. **风险评估** (risk_assessment.html) - 风险预警
9. **API测试** (api_test.html) - 调试工具
10. **真实数据测试** (api_test_real.html) - 实际数据验证

**交互组件**：
- 统一筛选器（维度/模式/批次/时间四维联动）
- 批次选择器（支持所有历史批次切换）
- Chart.js响应式图表（折线图/柱状图/雷达图）
- 实时数据加载（异步API调用）

### 5. 测试覆盖 ✅
**自动化测试**：
- API端点测试（8/9通过，88.9%）
- 前端功能测试（批次API/模式切换/数据加载）
- 批次选择器详细测试（4模式×16批次）

**测试文件**：
- `tests/test_api_endpoints.py`
- `tests/test_frontend_functionality.py`
- `tests/test_batch_selector_detailed.py`

---

## 注意事项

- 这是 **Windows 开发环境**（PowerShell 脚本是主要自动化工具）
- PostgreSQL/PostGIS 必须配置环境变量以便 psql 访问
- 所有空间数据使用 SRID 4326 (WGS84)
- **API服务必须先启动**：前端页面依赖Flask API（默认端口5000）
- **浏览器CORS要求**：前端需通过http-server访问，不能直接打开HTML文件
- 本项目从早期阶段（stage 1-4）分离，维护独立脚手架

## 快速启动 (v0.8.0)

### 完整系统启动流程

1. **启动数据库**（PostgreSQL已配置）
2. **启动Flask API服务**
   ```bash
   python api/app.py
   # 或使用 Uvicorn: uvicorn api.asgi:app --host 0.0.0.0 --port 5000 --reload
   ```
3. **启动前端服务器**
   ```bash
   npx http-server web/ -p 8080 -c-1
   ```
4. **访问系统**
   - 主入口：http://localhost:8080/monitoring/index.html
   - API文档：http://localhost:5000/api/kpi/dashboard?dimension=gantry&pattern_type=workday

### 常见问题排查

**Q: 前端页面显示"无法连接API"？**
A: 检查Flask API是否启动（http://localhost:5000），确保CORS已启用

**Q: KPI数据为空？**
A: 检查数据库连接，确认 `highway.batch_kpi_summary` 表有数据

**Q: 批次选择器显示"暂无批次"？**
A: 检查 `/api/kpi/batches` 端点返回，确认对应模式下有批次数据

**Q: 图表不显示？**
A: 检查浏览器控制台，确认Chart.js已加载（从CDN或本地）
