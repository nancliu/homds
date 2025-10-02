# HOMDS（高速公路运营管理决策支持系统）

- 基于前四阶段数据的第五阶段独立项目脚手架
- 使用 PowerShell + psql 执行SQL
- 输出位于 output/

## 版本

- **当前版本：v0.5.0** (2025-10-02)
  - **整合与规范化**: SQL模块统一，消除技术债务
  - **前端统一**: 新增统一仪表板入口 `web/dashboard.html`（集成 G4202 + 多尺度评估 + 文档中心）
  - **SQL重组**: 旧版通用模块迁移至 `sql/legacy/`，G4202模块规范化命名
  - **API完善**: 已连接真实数据库（替代静态JSON）
  - **文档完善**: 新增 v0.5.0 开发规划、Legacy SQL 说明

- v0.4.0 (2025-10-01) - G4202系统开发完成
  - 新增：G4202专项系统（API + 前端 + 测试）
  - 新增：多尺度评估静态页面
  - 新增：数据描述统计脚本
  - 测试：100%通过率（11项测试）

## 快速访问仪表板

### 统一入口（推荐）
打开 `web/dashboard.html` - 集成所有仪表板：
- 📊 系统概览：功能介绍、数据规模、技术栈
- 🚗 G4202 专项：交互式数据分析系统（ECharts可视化）
- 📈 多尺度评估：节点/设施/路网三级视图
- 📖 文档中心：所有项目文档导航

### 独立访问
- G4202 系统：`web/index.html`
- 多尺度评估：`output/reports/multiscale_evaluation_dashboard.html`

### 数据统计（可选）
```bash
psql -P pager=off -f sql/data_desc/sim_network_counts.sql
# 输出: output/reports/data_desc/sim_network_counts.csv
```
