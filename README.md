# HOMDS（高速公路运营管理决策支持系统）

- 基于前四阶段数据的第五阶段独立项目脚手架
- 使用 PowerShell + psql 执行SQL
- 输出位于 output/

## 版本

- 当前版本：v0.4.0
  - 新增：多尺度评估前端静态页面 `output/reports/multiscale_evaluation_dashboard.html`
  - 新增：数据描述统计脚本 `sql/data_desc/sim_network_counts.sql`（psql 直接执行，输出到 `output/reports/data_desc/`）
  - 优化：`docs/data_meta_desc/仿真路网基础数据-模板化数据项说明.md` 结构与表格化数据结构、psql检查指引
  - 优化：节点评估趋势图交互（点击节点行→渲染2小时/5分钟步长速度与V/C时间序列；时间轴显示真实开始/结束时间）

## 快速预览多尺度评估页面

1. 生成基础统计（可选）：
   ```bash
   psql -f sql/data_desc/sim_network_counts.sql
   ```
2. 打开静态页面：
   - `output/reports/multiscale_evaluation_dashboard.html`
   - 包含节点/设施/路网三级视图；节点页支持点击表格行联动趋势图；时间范围为近2小时（5分钟粒度）。

## 数据描述统计

- 脚本：`sql/data_desc/sim_network_counts.sql`
- 输出：`output/reports/data_desc/sim_network_counts.csv`
- 运行：
  ```bash
  psql -f sql/data_desc/sim_network_counts.sql
  ```
