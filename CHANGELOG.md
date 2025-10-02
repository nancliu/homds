# Changelog

## v0.6.0 (规划中)

**基准评估体系重构** - 重新定义 Baseline，建立多时间尺度评估框架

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


