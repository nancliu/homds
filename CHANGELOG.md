# Changelog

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


