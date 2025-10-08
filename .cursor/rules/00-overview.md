## HOMDS 项目规则概览（Cursor Rule）

- 目标：在 Cursor 中为 HOMDS 提供一致的开发约束，优先对齐 v0.8.0 升级方案（历史批次KPI分析与趋势监测系统）。
- 适用范围：SQL（PostgreSQL）、Python 工具脚本、前端静态页面、自动化脚本与文档。
- 总原则：
  - 始终以中文沟通与编写注释/文档。
  - 谨慎操作数据库，维度表与生产数据只读；高危操作先在临时表验证并使用事务保护。
  - 遵循 v0.8.0 的KPI与趋势监测设计，不随意更改指标定义与定量阈值。

优先级（冲突裁决顺序）：
1) `DATABASE_SAFETY_GUIDELINES.mdc`
2) `20-database-postgres.md`
3) `10-language-and-style.md`
4) 其他文件（索引/说明不参与冲突裁决）

参考文档：`docs/01-项目方案/v0.8.0升级方案-历史批次KPI分析与趋势监测系统.md`、`CLAUDE.md`


