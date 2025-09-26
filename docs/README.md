# 文档

- 项目方案.md：总体方案
- 执行指南.md：执行步骤
- 数据需求与差距评估.md：数据支撑与差距
- 高速公路运营管理决策支持系统项目方案.md：独立项目建议
- 项目分离对比分析.md：分离合理性分析

## Schema 规划（摘要）

- `highway`：业务主题库，承载节点/设施/路网等分析与结果表（如 `segment_analysis`[节点层，legacy 命名]、`facility_analysis`、`network_analysis`、`optimization_recommendations`）。
- `cases`：案例库，管理交通仿真、事件、管控等实际/仿真案例的元信息与输出挂接。建议通过外键（如 `cases.case_id`）与 `highway` 中分析结果建立关联，既保留主题分析的稳定结构，又能记录多案例的输入假设与输出结果。

说明：`highway` 与 `cases` 推荐并存，职责分离；`cases` 关注“哪一次、什么假设、产出了什么”，`highway` 关注“当前权威或通用口径的分析结构与指标”。