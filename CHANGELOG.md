# Changelog

## v0.4.0

- 新增 多尺度评估静态页面：`output/reports/multiscale_evaluation_dashboard.html`
  - 节点评估：点击表格行联动趋势图；支持入/出速度与入/出V/C两类时间趋势
  - 时间轴：近2小时、5分钟采样；显示开始/结束时间（HH:MM）
- 新增 数据描述统计脚本：`sql/data_desc/sim_network_counts.sql`（psql直接执行，输出到 `output/reports/data_desc/`）
- 优化 `docs/data_meta_desc/仿真路网基础数据-模板化数据项说明.md`
  - 结构化字段表格、psql检查指引、更新频率与目录结构
- 调整 `.cursor/rules/data-meta-desc.mdc` 匹配范围，仅对 `docs/data_meta_desc/*.md` 生效


