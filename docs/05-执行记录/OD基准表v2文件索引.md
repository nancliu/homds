# OD基准表v2 文件索引

**创建日期**: 2025-10-06
**版本**: v0.7.0
**总文件数**: 8个文件（92.7 KB）

---

## 📁 文件清单

### SQL脚本（2个，14.1 KB）

| # | 文件 | 大小 | 说明 |
|---|------|------|------|
| 1 | [sql/01_schema/19_create_od_baseline_v2.sql](../../sql/01_schema/19_create_od_baseline_v2.sql) | 10 KB | **表和视图创建**<br>- highway.od_route_distance表<br>- v_top3000_od_pairs视图（带去重）<br>- v_od_distance_hybrid视图<br>- v_od_analysis_full视图 |
| 2 | [sql/01_schema/20_initialize_top3000_od.sql](../../sql/01_schema/20_initialize_top3000_od.sql) | 4.1 KB | **数据初始化**<br>- 插入Top-3000 OD对<br>- 计算通行时间距离<br>- 验证结果 |

### Python脚本（1个，12 KB）

| # | 文件 | 大小 | 说明 |
|---|------|------|------|
| 3 | [scripts/python/batch_calculate_sumo_routes.py](../../scripts/python/batch_calculate_sumo_routes.py) | 12 KB | **SUMO批量计算**<br>- BatchSUMOCalculator类<br>- 断点续传支持<br>- 分批数据库更新<br>- 进度保存和错误处理 |

### 使用指南（1个，7.1 KB）

| # | 文件 | 大小 | 说明 |
|---|------|------|------|
| 4 | [sql/01_schema/README_OD_BASELINE_V2.md](../../sql/01_schema/README_OD_BASELINE_V2.md) | 7.1 KB | **快速开始指南**<br>- 核心对象说明<br>- 常用查询模板<br>- SUMO计算步骤<br>- 故障排查Q&A |

### 技术文档（3个，37.5 KB）

| # | 文件 | 大小 | 说明 |
|---|------|------|------|
| 5 | [docs/05-执行记录/OD基准表v2实施方案-20251006.md](OD基准表v2实施方案-20251006.md) | 11 KB | **设计方案文档**<br>- 背景和设计原则<br>- 数据库架构说明<br>- 实施步骤详解<br>- 预期结果对比 |
| 6 | [docs/05-执行记录/OD基准表v2创建完成-20251006.md](OD基准表v2创建完成-20251006.md) | 9.5 KB | **完成报告**<br>- 执行摘要<br>- 遇到的问题与解决方案<br>- 验证查询示例<br>- 下一步操作指南 |
| 7 | [docs/05-执行记录/OD基准表v2完整执行总结-20251006.md](OD基准表v2完整执行总结-20251006.md) | 17 KB | **完整执行总结**<br>- 执行步骤详解<br>- 问题与解决方案<br>- 性能指标统计<br>- 经验总结 |

### 分析参考手册（1个，22 KB）

| # | 文件 | 大小 | 说明 |
|---|------|------|------|
| 8 | [docs/OD数据分析指南.md](../OD数据分析指南.md) | 22 KB | **完整分析指南**<br>- 数据架构详解<br>- 核心概念说明（SUM(mean)等）<br>- 20+常用分析查询<br>- SUMO vs 通行时间法对比<br>- 性能优化建议<br>- 故障排查Q&A |

---

## 🚀 快速开始

### 新用户（首次使用）

**Step 1**: 阅读快速指南
```
📖 sql/01_schema/README_OD_BASELINE_V2.md
```

**Step 2**: 执行SQL脚本（如未执行）
```bash
cd d:/projects/homds
psql -P pager=off -f sql/01_schema/19_create_od_baseline_v2.sql
psql -P pager=off -f sql/01_schema/20_initialize_top3000_od.sql
```

**Step 3**: 查看Top-20 OD对
```sql
SELECT * FROM highway.v_od_analysis_full
ORDER BY priority_rank LIMIT 20;
```

### 数据分析师

**参考手册**:
```
📖 docs/OD数据分析指南.md (22 KB)
```

**关键内容**:
- 核心概念解释（什么是Top-3000？SUM(mean)是什么？）
- 20+常用分析查询（流量、距离、拥堵）
- SUMO vs 通行时间法详细对比
- 性能优化建议

### 开发人员

**技术文档**:
```
📖 docs/05-执行记录/OD基准表v2实施方案-20251006.md
📖 docs/05-执行记录/OD基准表v2完整执行总结-20251006.md
```

**Python脚本**:
```
📄 scripts/python/batch_calculate_sumo_routes.py
```

### 项目管理

**完成报告**:
```
📖 docs/05-执行记录/OD基准表v2创建完成-20251006.md
📖 docs/05-执行记录/OD基准表v2完整执行总结-20251006.md
```

**关键指标**:
- 存储优化: ↓ 99.87% (818 MB → 1.1 MB)
- OD对数: ↑ 500% (Top-500 → Top-3000)
- 流量覆盖: 95.70%
- SUMO成功率: 100% (Top-100)

---

## 📊 数据库对象映射

### 表

| 对象 | 创建脚本 | 说明文档 |
|------|---------|---------|
| highway.od_route_distance | 19_create_od_baseline_v2.sql | README_OD_BASELINE_V2.md |

### 视图

| 对象 | 创建脚本 | 说明文档 |
|------|---------|---------|
| highway.v_top3000_od_pairs | 19_create_od_baseline_v2.sql | OD数据分析指南.md |
| highway.v_od_distance_hybrid | 19_create_od_baseline_v2.sql | OD数据分析指南.md |
| highway.v_od_analysis_full | 19_create_od_baseline_v2.sql | OD数据分析指南.md |

---

## 🔍 常见问题

### Q1: 我应该从哪个文档开始？

**新用户**:
```
sql/01_schema/README_OD_BASELINE_V2.md (快速开始)
```

**数据分析**:
```
docs/OD数据分析指南.md (完整参考)
```

**技术深入**:
```
docs/05-执行记录/OD基准表v2完整执行总结-20251006.md
```

### Q2: 如何计算SUMO距离？

**查看文档**:
```
sql/01_schema/README_OD_BASELINE_V2.md (SUMO计算步骤)
```

**执行脚本**:
```bash
python scripts/python/batch_calculate_sumo_routes.py --top 100
```

### Q3: 什么是Top-3000？SUM(mean)是什么？

**查看说明**:
```
docs/OD数据分析指南.md (核心概念章节)
```

**简要回答**:
- Top-3000 = 按总流量（SUM(mean)）降序排序的前3000个OD对
- SUM(mean) = 某OD对所有记录的mean字段累加和
- mean = 该OD对在(pattern, hour, batch)下的平均流量

### Q4: SUMO距离和通行时间距离有什么区别？

**查看对比**:
```
docs/OD数据分析指南.md (SUMO vs 通行时间法章节)
```

**关键差异**:
- SUMO: 精确几何距离（平均12.77 km）
- 通行时间法: 包含延误（平均135.05 km，**高估10倍+**）

---

## 📝 文档更新日志

| 日期 | 文件 | 变更 |
|------|------|------|
| 2025-10-06 | 19_create_od_baseline_v2.sql | 修复DISTINCT ON去重问题 |
| 2025-10-06 | 全部文档 | 初始创建 |

---

## 🔗 相关链接

### 归档文件

- [Phase 2C归档](../../sql/01_schema/deprecated_phase2c_v0.6.0/) - v0.6.0旧版OD表（已废弃）

### 参考文档

- [基于SUMO的OD路径计算方案](基于SUMO的OD路径计算方案-20251005.md) - SUMO技术背景

### 主项目文档

- [CLAUDE.md](../../CLAUDE.md) - 项目总体说明
- [sql/01_schema/README.md](../../sql/01_schema/README.md) - Schema脚本执行顺序

---

**维护者**: HOMDS Development Team
**创建日期**: 2025-10-06
**版本**: v0.7.0
