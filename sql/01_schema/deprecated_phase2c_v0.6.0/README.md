# Phase 2C 归档说明（v0.6.0）

**归档日期**: 2025-10-06
**归档原因**: v0.7.0重构，Phase 2C（OD基准与收费广场基准）不属于新架构核心维度

## 归档内容

### SQL脚本

**Phase 2B - 收费广场基准**:
- `06_create_tollsquare_baseline_tables.sql` - 收费广场基准表创建
- `07_create_tollsquare_import_function.sql` - 单批次导入函数
- `08_create_multi_batch_import_function.sql` - 多批次批量导入

**Phase 2C - OD基准**:
- `09_create_od_import_function.sql` - OD导入函数（初版）
- `10_create_od_import_function_optimized.sql` - OD导入优化版（Top-500）
- `15_create_od_routing_functions.sql` - Method 1路径计算（通行时间反推法）
- `18_create_od_hybrid_strategy.sql` - SUMO混合策略（未提交版本）

### 数据样本

- `baseline_od_hourly_sample.csv` - OD基准表样本（1000条记录）

## 废弃的表

| 表名 | 大小 | 记录数 | 说明 |
|------|------|--------|------|
| baseline_od_hourly | 818 MB | 2,020,721 | Top-500 OD基准（12批次） |
| baseline_tollsquare_entry_hourly | 21 MB | - | 收费广场入口基准 |
| baseline_tollsquare_exit_hourly | 20 MB | - | 收费广场出口基准 |
| batch_analysis_tollsquare_on | 16 kB | - | 收费广场批次分析 |
| batch_analysis_tollsquare_off | 16 kB | - | 收费广场批次分析 |

## 废弃的视图

- `v_od_summary` - OD汇总视图
- `v_od_routing_summary` - OD路径汇总
- `v_od_hybrid_metrics` - OD混合指标（SUMO+Method1）
- `v_top3000_od_pairs` - Top-3000 OD对

## v0.7.0架构说明

v0.7.0采用**四维度评估框架**，不再包含OD和收费广场维度：

1. **门架层 (Gantry)** - 228个门架单点分析
2. **路段层 (Section)** - 相邻门架间路段评估
3. **路线层 (Route)** - 8条路线整体状态
4. **示范段层 (Demonstration)** - 重点示范路段

## 数据恢复

如需恢复Phase 2C功能：

```bash
# 恢复表结构
psql -f deprecated_phase2c_v0.6.0/06_create_tollsquare_baseline_tables.sql
psql -f deprecated_phase2c_v0.6.0/10_create_od_import_function_optimized.sql

# 重新导入数据
SELECT highway.import_baseline_batch();  -- 收费广场
SELECT highway.import_od_baseline('batch_id_start', 'batch_id_end');  -- OD
```

## 历史价值

Phase 2C完成了以下工作：
- ✅ Top-500热点OD识别与基准建立
- ✅ 14批次收费广场基准导入
- ✅ Method 1路径距离计算（100%成功率）
- ✅ SUMO duarouter集成（精确几何距离）
- ✅ 混合策略探索（SUMO距离 + 通行时间拥堵分析）

这些经验为后续空间分析和路径优化提供了宝贵参考。

---

**维护者**: HOMDS Development Team
**版本**: v0.6.0 → v0.7.0 过渡期
