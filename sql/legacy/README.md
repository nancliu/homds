# Legacy SQL Scripts

此目录包含旧版通用SQL脚本，已被G4202专项模块取代。

## 目录说明

### 已弃用模块
这些脚本为早期通用版本，功能较为基础：

- `01_create_highway_schema.sql` - 通用schema创建（已被 `sql/01_schema/01_create_highway_schema_g4202.sql` 取代）
- `03_analysis/03_01_node_analysis.sql` - 通用节点分析（180行，已被 `03_02_node_analysis_module.sql` 取代）
- `03_analysis/03_02_facility_analysis.sql` - 通用设施分析
- `03_analysis/03_03_network_analysis.sql` - 通用路网分析
- `03_analysis/03_04_safety_risk_analysis.sql` - 通用风险分析
- `03_analysis/03_05_optimization_recommendations.sql` - 通用优化建议

### 为什么保留？

1. **历史参考**: 记录项目演进过程
2. **通用模板**: 可用于其他非G4202路网项目
3. **学习资源**: 展示从通用到专项的设计演变

### 当前使用的模块

请使用 `sql/03_analysis/` 下的G4202专项模块（v0.5.0+）：

- `03_01_baseline_analysis.sql` - 基准分析（门架映射、流量模式）
- `03_02_node_analysis.sql` - 节点分析（LOS计算、性能评估）
- `03_03_facility_network_analysis.sql` - 设施与路网分析
- `03_04_decision_support.sql` - 决策支持（风险评估、优化建议）

---

**迁移日期**: 2025-10-02
**版本**: v0.5.0
