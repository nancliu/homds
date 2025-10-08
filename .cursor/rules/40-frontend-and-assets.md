## 前端与静态资源（Cursor Rule）

- 页面组织：
  - v0.8.0 新增目录：`web/kpi/`，包含 `kpi_dashboard.html`、`kpi_trend.html`、`kpi_comparison.html`、`driver_analysis.html`、`weekly_pattern.html`。
  - 扩展 `web/baseline/data_quality.html`。
- 图表库：优先使用 ECharts 5.x（CDN），工具库 lodash、dayjs 可选。
  - 若 CDN 不可用，提供本地 fallback 资源（版本与 CDN 一致）。
- 数据来源：
  - 静态 JSON 放在 `web/data/` 或 `web/monitoring/data/`。
  - 或通过后端 `api/` 暴露只读接口，注意返回字段与方案一致。
  - 与数据库字段命名保持一致（`batch_kpi_summary`、`historical_baseline`、`kpi_trend_alert`）。
- 性能：首屏加载 <2s；大数据量图表渲染 <1s。


