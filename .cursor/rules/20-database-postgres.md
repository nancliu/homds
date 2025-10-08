## PostgreSQL 规则（Cursor Rule）

- Schema 职责：
  - dwd：数据明细层（只读来源）
  - baseline：基准聚合层（v0.7.5 已含速度字段）
  - highway：分析工作区（KPI/趋势监测新增表与函数）
  - dim：维度表（只读；强保护）

- 安全红线（严格遵守）：
  - 禁止对 dim.* 执行 TRUNCATE / DROP。
  - 禁止不带 WHERE 的 DELETE；生产环境 DELETE 仅在具名变更单、严格 WHERE、事务预演（BEGIN; … ROLLBACK;）、备份/回滚方案齐备的前提下允许。
  - 破坏性操作必须使用事务预览（BEGIN; … ROLLBACK;）。
  - 危险脚本以 DANGER_ 前缀标记。

- 命名/类型与风格：
  - SQL 函数命名添加 user_ 前缀用于临时/用户侧函数；正式发布使用 highway.* 命名空间。
  - 函数的返回类型与声明保持一致。
  - 使用 format() 注意不支持 C 风格小数点格式化（如 %.1f）。
  - RAISE 语句必须在 PL/pgSQL 函数体内。
  - 大写列/表名使用双引号。

- v0.8.0 KPI/趋势监测对齐：
  - 表：batch_kpi_summary、weekly_pattern_kpi、truck_impact_analysis、weather_impact_analysis、historical_baseline、kpi_trend_alert。
  - 函数：calculate_batch_kpi、calculate_weekly_pattern_kpi、calculate_truck_impact、update_historical_baseline、detect_kpi_trend、analyze_trend_driver。
  - 定量阈值与定义不得随意改动（保持与方案一致）。


