# Changelog

## v0.8.1 (2025-10-17)

**速度百分位KPI增强 + KPI基准系统修复 + 分组展示功能**

### ✨ 新增功能 - 速度百分位KPI (Feature 006)

**核心功能**：
- 新增 **speed_p50** (中位速度) 和 **speed_p85** (85分位速度) KPI指标
- 新增 `highway.batch_kpi_summary` 表速度百分位列
- 扩展 **速度组**至5个KPI（从3个增加到5个）：speed_p50, speed_p85, free_flow_speed, speed_std, speed_volatility_index
- 新增 16批次历史数据回填（2025-W24至W39，97.92%覆盖率）

**数据库更新**：
- 扩展 `highway.batch_kpi_summary` 表：新增 speed_p50, speed_p85 列
- 更新 `highway.calculate_batch_kpi()` 函数：添加PERCENTILE_CONT(0.50/0.85)计算
- 实现 50% 覆盖率阈值强制：速度数据覆盖<50%时返回NULL
- 性能影响：批次计算时间增加7.7% (远低于15%目标)

**API更新**：
- 新增 速度百分位验证规则 (`api/utils/validators.py`)
- 扩展 KPI分组配置 (`api/utils/kpi_groups.py` - 速度组5个KPI)
- 扩展 基准服务 (`api/services/baseline_service.py` - speed_p50/p85使用historical_mean策略)
- 更新 KPI仪表板API返回字段 (`api/routes/kpi.py`)

**前端更新**：
- 更新 KPI仪表板页面 (`web/monitoring/kpi_dashboard.html`) - 显示P50/P85
- KPI分组视图自动支持新增的2个KPI (ECharts动态渲染,无需修改)

**数据质量**：
- ✅ 总记录数: 7,588 (16批次 × 门架维度)
- ✅ speed_p50覆盖: 7,430 (97.92%) - 超过95%目标
- ✅ speed_p85覆盖: 7,430 (97.92%)
- ✅ 排序正确性: 100% (P50 ≤ P85)
- ⚠️ 合理范围内: 99.27% (54条异常值来自门架G000551002000220010早期批次)

**已知问题**：
- 门架G000551002000220010在早期批次（2025-06至2025-07）存在异常高速值（最高878 km/h）
- 影响：0.73%记录（54/7430）
- 根因：数据源质量问题（非计算错误），最新批次已恢复正常
- 缓解：文档记录，不影响系统功能

**性能指标**：
- 批次计算时间: 0.70秒/批次 (+7.7% vs v0.8.0的0.65秒)
- API响应时间: 365ms (+4.3% vs v0.8.0的350ms)
- 回填执行时间: 11秒 (16批次,远超预期)

**测试覆盖**：
- SQL验证测试: 3个 (计算精度、覆盖率阈值、维度限制) - ✅ 100%通过
- API端点测试: 1个 (speed percentiles in dashboard) - ✅ 通过
- 前端手动测试: ✅ 用户确认新数据点显示正常

**文档**：
- 新增 [Speed_Percentile_KPI_Implementation_Report.md](docs/05-执行记录/Speed_Percentile_KPI_Implementation_Report.md)
- 更新 CLAUDE.md（KPI指标说明、分组配置、版本历程）
- 更新 CHANGELOG.md（本文档）

---

### ✨ 其他新增功能

### ⚠️ 重要修正 (2025-10-17)

**KPI分组列名修正**：
- **问题**：KPI分组配置使用了不存在于数据库的列名（flow_mean, speed_mean, tt50等）
- **影响**：分组对比分析页面图表无数据（trend_data返回空数组）
- **修复**：
  - 检查batch_kpi_summary表实际列名
  - 重新配置KPI分组为5个（原6个），使用9个实际存在的KPI（原17个）
  - 更新前端KPI映射逻辑
  - 修正默认实体ID（使用有数据的实体）
- **详细报告**：[docs/05-执行记录/KPI_Grouping_Column_Name_Correction_Report.md](docs/05-执行记录/KPI_Grouping_Column_Name_Correction_Report.md)

**实际可用的KPI列** (9个)：
- ✅ flow_p85, capacity_utilization, congestion_hours, data_completeness
- ✅ free_flow_speed, speed_std, speed_volatility_index (仅门架)
- ✅ mtt_mean, mtt_p85 (仅OD)

**已移除的不存在列** (8个)：
- ❌ flow_mean, flow_p50, flow_p95
- ❌ speed_mean, speed_p85
- ❌ mtt_std, tt50, tt85, tt95
- ❌ vc_ratio, speed_coverage_pct

### ✨ 新增功能

**1. KPI分组展示系统** (✅ 2025-10-17修正版)
- 新增 **5个KPI分组**（流量与容量/速度/时间/拥堵/质量），支持多KPI同图对比分析
- 新增 API端点：`/api/kpi/group/groups`（分组列表）、`/api/kpi/group/trend`（分组趋势）
- 新增 前端页面：`web/monitoring/kpi_group_view.html`（ECharts交互式图表）
- 新增 导航入口：首页"KPI分组分析"卡片 + Dashboard点击KPI自动跳转
- 技术实现：
  - 后端配置模块：`api/utils/kpi_groups.py` (✅ 已修正列名)
  - API路由模块：`api/routes/kpi_group.py`
  - 自动维度兼容验证（门架/OD/收费广场）
  - URL参数深链接支持

**2. KPI基准系统优化**
- 新增 多策略基准系统（历史均值/理想值/无基准）
- 新增 KPI-维度兼容性验证器（`api/services/baseline_validator.py`）
- 新增 KPI范围验证器（`api/utils/validators.py`）
- 修复 零基线bug（NULL处理：返回 `data_available: false` 而非0）
- 新增 临时基线支持（批次数<3时标记 `is_temporary_baseline: true`）

### 🔧 核心改进

**基准线策略**：
- 历史均值策略：9个KPI（flow_mean, speed_mean, mtt_mean等）
- 理想值策略：3个KPI
  - capacity_utilization: 85.0% (HCM Level C)
  - vc_ratio: 1.0 (饱和点)
  - free_flow_speed: 120.0 km/h (设计速度)
- 无基线策略：1个KPI（distance_km - 绝对测量值）

**数据质量**：
- KPI范围验证：14个KPI的合理范围检查
- 错误消息优化：详细的不可用原因说明
- 响应结构统一：所有基准API返回标准格式

### 🧪 测试覆盖

**单元测试**（11个，100%通过）：
- 测试文件：`tests/test_baseline_service.py`
- 覆盖场景：NULL处理、多策略基准、KPI-维度验证、临时基线

**集成测试**（5个，100%通过）：
- 测试文件：`tests/test_baseline_integration.py`
- 真实数据库测试：门架流量、OD行程时间、理想基准、无效组合

**API测试**（3个端点）：
- flow_mean: ✅ PASS（返回30.07，非零）
- mtt_mean on gantry: ✅ PASS（正确拒绝无效组合）
- capacity_utilization: ⚠️ KNOWN ISSUE（Decimal/float类型问题，在kpi.py路由中，非baseline服务）

### 🐛 Bug修复

**修复1：零基线问题**
- 问题：无历史数据时返回baseline_mean=0，误导用户
- 修复：返回baseline_mean=null + data_available=false
- 影响：所有KPI趋势图表基准线渲染

**修复2：数据库连接池问题**
- 问题：首次请求后连接关闭，导致后续请求失败
- 修复：添加连接健康检查（SELECT 1 ping）+ 自动重连
- 文件：`api/database.py:get_cursor()`

**修复3：KPI分组SQL查询错误**
- 问题：查询不存在的列名`kpi_value`
- 修复：使用具体KPI列名`{kpi_name} as kpi_value`
- 文件：`api/routes/kpi_group.py:143-156`

### 📊 KPI分组矩阵 (✅ 2025-10-17修正版)

| 分组ID | 分组名 | 包含KPI (实际存在) | KPI数量 | 适用维度 | 基准策略 |
|--------|--------|-------------------|---------|----------|----------|
| flow | 流量与容量组 | flow_p85, capacity_utilization | 2 | 门架/OD/收费广场 | 历史均值 + 理想值 |
| speed | 速度组 | free_flow_speed, speed_std, speed_volatility_index | 3 | 仅门架 | 历史均值 + 理想值 |
| time | 行程时间组 | mtt_mean, mtt_p85 | 2 | 仅OD | 历史均值 |
| congestion | 拥堵组 | congestion_hours, speed_volatility_index | 2 | 仅门架 | 历史均值 |
| quality | 数据质量组 | data_completeness | 1 | 门架/OD/收费广场 | 历史均值 |

**总计**：5个分组，9个唯一KPI列 (vs 原6个分组17个KPI)

**推荐测试实体**：
- 门架: G000551002000110010 (有完整数据)
- OD: G42015100200801010->G42015100100502010
- 收费广场: G00055100200104010

### 📚 文档更新

**新增文档**：
- [KPI_Baseline_Correction_Implementation_Report.md](docs/05-执行记录/KPI_Baseline_Correction_Implementation_Report.md) - 基准系统修复报告
- [KPI_Baseline_System_Research_Report.md](docs/05-执行记录/KPI_Baseline_System_Research_Report.md) - 基准系统研究报告
- [KPI_Grouping_Feature_Implementation_Report.md](docs/05-执行记录/KPI_Grouping_Feature_Implementation_Report.md) - 分组功能实施报告
- [KPI_Grouping_Column_Name_Correction_Report.md](docs/05-执行记录/KPI_Grouping_Column_Name_Correction_Report.md) - **列名修正报告** (2025-10-17)

**更新文档**：
- [CLAUDE.md](CLAUDE.md) - 新增KPI分组展示和基准策略章节 (✅ 已更新为修正版)
- [QUICK_START_v0.8.1.md](QUICK_START_v0.8.1.md) - 快速启动指南
- [VERSION](VERSION) - 更新到v0.8.1

### 🎯 用户影响

**改进体验**：
- ✅ KPI趋势图表不再显示误导性零基线
- ✅ **KPI分组对比现在显示真实数据**（修复前：trend_data为空，所有KPI值为1.0）
- ✅ 可同时查看多个相关KPI对比（如flow_p85 vs capacity_utilization）
- ✅ 明确区分历史基准（虚线）和理论基准（实线）
- ✅ 无效KPI-维度组合自动提示错误
- ✅ 从KPI总览点击任意KPI，自动跳转到对应分组视图

**访问入口**：
- 系统导航：http://localhost:8080/monitoring/index.html → "KPI分组分析"卡片
- 直接访问：http://localhost:8080/monitoring/kpi_group_view.html
- API文档：http://localhost:5000/api/kpi/group/groups

**数据验证**（2025-10-17测试通过）：
- 流量组：flow_p85=37.47 veh/h, capacity_utilization=93.96%
- 速度组：free_flow_speed=79.76 km/h, speed_std=4.85, speed_volatility_index=0.0572
- 所有分组返回真实批次数据（5个批次历史记录）

---

## v0.8.0 (2025-10-07)

**批次历史分析系统与KPI框架完成**

### ✨ 核心功能

**1. 批次历史分析系统**
- 数据范围：16个周批次（2025-W24至2025-W39）
- 批次质量评估：4维度×16批次数据完整性分析
- 批次趋势监测：流量/速度/距离/时间跨批次变化
- 关键表：`highway.batch_quality_summary`, `highway.batch_trends`, `highway.batch_kpi_summary`

**2. 多维度KPI计算框架**
- 8类KPI指标：流量类、速度类、时间类、拥堵类
- 适用矩阵：流量类（门架/OD/收费广场）、速度类（门架）、时间类（OD）、拥堵类（门架）

**3. Flask后端API系统**
- 9个API端点：KPI总览、趋势分析、批次对比、数据质量、风险评估等
- 性能优化：内存缓存（5分钟TTL）、数据库连接池、CORS跨域支持

**4. 交互式前端系统**
- 10个专题页面：系统导航、KPI总览、KPI趋势、批次对比、周模式分析等
- 交互组件：统一筛选器、批次选择器、Chart.js响应式图表

### ⚠️ 破坏性变更（2025-10-08）

- 删除 `highway.kpi_od_summary` 与 `highway.kpi_tollsquare_summary`，统一由 `highway.batch_kpi_summary` 提供各维度KPI
- 清理执行入口与批量脚本中对 `calculate_kpi_od`、`calculate_kpi_tollsquare` 的调用
- 文档同步：`docs/02-数据说明/highway_schema数据说明.md` 表状态矩阵标注两表"已删除"

### 📌 迁移指引

- 原查询两表的SQL请改为查询 `highway.batch_kpi_summary`，维度通过 `dimension` 字段区分（`od`/`tollsquare_on`/`tollsquare_off`）
- 如需日/周模式拆分，请联接 `highway.weekly_pattern_kpi`；货车影响请使用 `highway.truck_impact_analysis`

---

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


