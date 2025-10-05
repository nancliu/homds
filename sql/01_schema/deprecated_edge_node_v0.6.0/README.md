# 废弃的Edge/Node层架构

**废弃日期**: 2025-10-04
**原因**: 架构错配，门架数据强行映射到仿真路网导致覆盖率极低

## 问题总结

### Edge层问题
- 目标：将228个门架映射到sim_network_edges（1198条G4202边）
- 实际覆盖：仅97条边（8.1%）
- 根本原因：门架位置与仿真路网边对应关系稀疏

### Node层问题
- 目标：从Edge聚合到5136个multiscale_node_units
- 实际覆盖：仅143个节点（2.8%）
- 根本原因：Edge层数据缺失导致Node聚合失败

### 批次不稳定
- 早期批次（20240608）：仅46个G4202门架
- 中期批次（20250609-0803）：228个全路网门架
- 晚期批次（20250804-0928）：又回到46个G4202门架

## 新架构 (v0.7.0)

已重构为多维度并行聚合模型：
1. **Gantry层**：228个真实门架（baseline_gantry_hourly）- 100%覆盖
2. **Section层**：17个路段（baseline_section_hourly）- 新增
3. **Route层**：8条路线（baseline_route_hourly）- 新增
4. **Demonstration层**：8个示范段（baseline_demonstration_hourly）- 新增
5. **Network层**：1个全路网（baseline_network_hourly）

**注意**：v0.7.0中Facility层也已废弃，转向真实门架数据驱动。

## 归档文件

- `03_create_baseline_edge_node_tables.sql` - Edge/Node表定义（v0.6.0）
- `03_drop_edge_node_deprecated.sql` - Edge/Node清理脚本（已执行）
- `04_create_four_scale_aggregation_functions.sql` - 四层聚合函数（v0.6.0）
- `05_execute_phase2a_four_scale.sql` - 四层执行脚本（v0.6.0）

**废弃时间轴**：
- 2025-10-04: Edge/Node层废弃
- 2025-10-05: Facility层废弃（v0.7.0重构）
