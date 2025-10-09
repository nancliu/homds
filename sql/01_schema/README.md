# Highway Schema 脚本执行顺序

本目录包含HOMDS项目highway schema的所有表结构和函数创建脚本。

## 📋 执行顺序（v0.7.0 - 重构完成 ✅）

### Phase 3B - 多维度架构重构

**架构调整**：废弃Edge/Node/Facility三层，新增Section/Route/Demonstration三维度

1. **03b_drop_facility_deprecated.sql** ✅ **已执行**
   - 废弃Facility层对象
   - 删除：`baseline_facility_*` 表和 `aggregate_facility_baseline()` 函数

2. **04_create_section_baseline_table.sql** ✅ **已执行**
   - 创建路段层基准表（v0.7.0）
   - 表：`baseline_section_hourly/daily/weekly`

3. **04_create_route_baseline_table.sql** ✅ **已执行**
   - 创建路线层基准表（v0.7.0）
   - 表：`baseline_route_hourly/daily/weekly`

4. **04_create_demonstration_baseline_table.sql** ✅ **已执行**
   - 创建示范段层基准表（v0.7.0）
   - 表：`baseline_demonstration_hourly/daily/weekly`

5. **05_create_multidim_aggregation_functions.sql** ❌ **已删除**（不再使用）
   - 创建多维度聚合函数（v0.7.0）
   - 函数：`aggregate_section_baseline()`, `aggregate_route_baseline()`, `aggregate_demonstration_baseline()`

**注意**：Phase 3B脚本需要先创建维度表（dim.dim_section, dim.dim_route, dim.dim_demonstration）才能执行聚合
---

## 📋 执行顺序（v0.7.0 - OD基准表v2）

### Phase 2C (v2) - OD基准重构

15. **19_create_od_baseline_v2.sql** ✅ **已执行**
   - 创建OD距离表（v0.7.0）
   - 表：highway.od_route_distance (3000记录)
   - 视图：v_top3000_od_pairs, v_od_distance_hybrid, v_od_analysis_full
   - 混合距离策略：SUMO精确距离 + 时间反推回退

16. **20_initialize_top3000_od.sql** ✅ **已执行**
   - 初始化Top-3000 OD对
   - 计算时间反推距离（2986/3000成功）
   - SUMO距离通过Python脚本计算（2659/3000成功）

**Python脚本**:
- scripts/python/batch_calculate_sumo_routes.py - SUMO批量计算（88.6%成功率）

**核心文档**:
- docs/OD数据分析指南.md - 完整分析手册
- docs/05-执行记录/OD基准表v2完整执行总结-20251006.md - 执行记录
- docs/05-执行记录/基于SUMO的OD路径计算方案-20251005.md - SUMO技术方案

**数据覆盖率**:
- Top-3000 OD对：覆盖95.7%的总流量
- SUMO精确距离：88.6% (2659/3000)
- 混合策略：100% (3000/3000)


---

## 📋 执行顺序（v0.6.0 - 已完成）

### Phase 2A - 多尺度基准建立

1. **02_create_route_code_mapping.sql**
   - 创建路线编码映射表
   - 用途：G4202路线编码标准化

2. **03_create_baseline_edge_node_tables.sql**
   - 创建Edge层和Node层基准表
   - 表：`baseline_edge_hourly`, `baseline_node_hourly`
   - 核心：4层级多尺度架构底层

3. **04_create_four_scale_aggregation_functions.sql**
   - 创建4尺度聚合函数
   - 函数：Edge/Node/Facility/Network聚合
   - 用途：从门架流量聚合到多层级基准

4. **05_execute_phase2a_four_scale.sql**
   - 执行Phase 2A多尺度聚合
   - 生成：`baseline_facility_hourly`, `baseline_network_hourly`

---

### Phase 2B - 收费广场基准

5. **06_create_tollsquare_baseline_tables.sql**
   - 创建收费广场基准表
   - 表：`baseline_tollsquare_entry_hourly`, `baseline_tollsquare_exit_hourly`

6. **07_create_tollsquare_import_function.sql**
   - 创建收费广场基准导入函数
   - 函数：`import_tollsquare_baseline()`

7. **08_create_multi_batch_import_function.sql**
   - 创建多批次导入函数
   - 函数：`import_baseline_batch()`
   - 用途：自动化批量导入14批次数据

---

### Phase 2C - OD基准建立

8. **09_create_od_import_function.sql**
   - 创建OD基准导入函数（初版）
   - 函数：`import_od_baseline_v1()`

9. **10_create_od_import_function_optimized.sql**
   - OD导入函数优化版（当前使用）
   - 函数：`import_od_baseline()`
   - 优化：Top-500热点OD识别

---

### Phase 3A - 批次对比与异常检测

10. **11_create_phase3_tables.sql**
    - 创建Phase 3A核心表
    - 表：`batch_comparison`, `anomaly_summary`, `baseline_metadata`

11. **12_create_phase3_views.sql**
    - 创建Phase 3A视图
    - 视图：批次对比、异常汇总视图

12. **13_create_phase3_functions.sql**
    - 创建Phase 3A核心函数
    - 函数：Z-score计算、异常检测

13. **14_create_batch_processing_functions.sql**
    - 创建批量处理函数
    - 函数：`process_batch_comparison()`, `calculate_anomaly_summary()`

---

## 📦 已归档脚本

### deprecated_phase2c_v0.6.0/ ✅ **2025-10-06新增**

Phase 2C OD基准表（v0.6.0），已被OD基准表v2替代：

- `09_create_od_import_function.sql` - OD导入函数初版（v0.6.0）
- `10_create_od_import_function_optimized.sql` - OD导入优化版（v0.6.0）
- `baseline_od_hourly_sample.csv` - 1000条样本数据
- `drop_phase2c_objects.sql` - Phase 2C清理脚本
- 完整清理文档和README

**归档日期**: 2025-10-06
**归档原因**: v0.7.0重构，采用新的OD基准表v2架构（Top-3000，混合距离策略）

---

### deprecated_edge_node_v0.6.0/ ✅ **2025-10-05新增**

Edge/Node/Facility三层架构脚本，已被v0.7.0多维度架构替代：

- `03_create_baseline_edge_node_tables.sql` - Edge/Node表定义（v0.6.0）
- `03_drop_edge_node_deprecated.sql` - Edge/Node清理脚本（已执行）
- `04_create_four_scale_aggregation_functions.sql` - 四层聚合函数（v0.6.0）
- `05_execute_phase2a_four_scale.sql` - 四层执行脚本（v0.6.0）

**归档日期**: 2025-10-05
**归档原因**: v0.7.0重构，废弃Edge/Node/Facility层，转向Gantry/Section/Route/Demonstration多维度模型

---

### deprecated_v0.5.0/

以下8个脚本为v0.5.0早期版本，已被上述脚本替代：

- `01_create_highway_schema_g4202.sql` - 旧版schema创建
- `01_create_highway_baseline_tables.sql` - 旧版基准表
- `01_create_highway_baseline_functions.sql` - 旧版基准函数
- `01_create_highway_aggregation_functions.sql` - 旧版聚合函数
- `01_create_highway_tollsquare_baseline_tables.sql` - 旧版收费广场表
- `01_create_highway_tollsquare_baseline_functions.sql` - 旧版收费广场函数
- `01_create_highway_od_baseline_tables.sql` - 旧版OD表
- `01_create_highway_od_baseline_functions.sql` - 旧版OD函数

**归档日期**: 2025-10-04
**归档原因**: Phase 2A重构，采用新的4层级聚合架构

---

## 🚀 快速执行

### 完整初始化（从零开始）

```bash
# 按顺序执行所有脚本
for i in {2..14}; do
  file=$(ls sql/01_schema/${i}_*.sql 2>/dev/null)
  if [ -f "$file" ]; then
    echo "Executing: $file"
    psql -f "$file"
  fi
done
```

### 仅执行Phase 2A

```bash
psql -f sql/01_schema/02_create_route_code_mapping.sql
psql -f sql/01_schema/03_create_baseline_edge_node_tables.sql
psql -f sql/01_schema/04_create_four_scale_aggregation_functions.sql
psql -f sql/01_schema/05_execute_phase2a_four_scale.sql
```

### 仅执行Phase 3A

```bash
psql -f sql/01_schema/11_create_phase3_tables.sql
psql -f sql/01_schema/12_create_phase3_views.sql
psql -f sql/01_schema/13_create_phase3_functions.sql
psql -f sql/01_schema/14_create_batch_processing_functions.sql
```

---

## 📝 注意事项

1. **执行顺序**: 必须按编号顺序执行，前序脚本创建后续脚本依赖的表/函数
2. **幂等性**: 大部分脚本包含 `DROP TABLE IF EXISTS` 或 `CREATE OR REPLACE FUNCTION`
3. **数据保护**: 执行前请确认不会删除重要数据
4. **依赖检查**: 确保 `dim` 和 `zngs` schema 已存在

---

## 🔧 故障排查

**Q: 执行失败提示找不到函数？**
A: 检查是否按顺序执行，函数定义在前序脚本中

**Q: 表已存在错误？**
A: 正常，脚本会先DROP再CREATE

**Q: 如何重置整个schema？**
A: `DROP SCHEMA highway CASCADE; CREATE SCHEMA highway;` 然后重新执行

---

**最后更新**: 2025-10-05
**维护者**: HOMDS Development Team
**版本**: v0.7.0 (Phase 2架构重构完成)
