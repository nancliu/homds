# 速度数据提升方案 (Speed Data Upgrade)

> 状态：已归档（Deprecated）
>
> 说明：该目录用于 v0.7.5 的“速度数据修复”一次性实施方案，现已完成并被 v0.8.0 统一的生成与再生流程替代。请在 v0.8.0 及后续版本使用 `sql/v0.8.0_kpi_system/` 目录下的函数与执行脚本进行全量重建与再生；本目录仅作为历史记录与应急参考保留。

## 📋 方案概述

**目标**: 修复baseline层速度数据流断裂问题，实现100%真实速度数据覆盖

**方案类型**: 数据源修复（非LSTM填补）

**执行周期**: 2-3天

**影响范围**:
- `baseline.baseflow_pattern_gantry` - 添加7个速度字段
- `public.user_generate_weekly_gantry_baseflow` - 修改聚合逻辑
- 历史14批次数据 - 重新生成

---

## 🔍 问题诊断

### 当前数据链路问题

```
DWD层 (dwd.dwd_flow_gantry_weekly)
  ├── ✅ avg_speed字段存在
  ├── ✅ 100%数据覆盖（246门架 × 7.2M记录）
  └── ✅ 全部5条路线有速度数据
      ↓ [聚合函数缺陷，速度字段被丢弃]
Baseline层 (baseline.baseflow_pattern_gantry)
  ├── ❌ 表结构缺失avg_speed字段
  └── ❌ 聚合函数未计算速度统计
      ↓ [无法迁移]
Highway层 (highway.baseline_gantry_hourly)
  ├── ✅ avg_speed字段存在
  └── ❌ 数据全部为NULL（120,955条记录）
```

### 数据覆盖情况（修正）

| 层级 | 门架数 | 记录数 | 速度覆盖 | 路线覆盖 |
|-----|-------|--------|---------|---------|
| DWD | 246 | 7.2M+ | 100% | 全部5条路线 |
| Baseline | 228 | ~150k | **0%** | N/A |
| Highway | 228 | ~120k | **0%** | N/A |

**关键发现**: DWD层已有完整速度数据，无需LSTM模型填补！

---

## 🎯 解决方案

### 三步修复流程

1. **扩展表结构** - 为baseline层添加7个速度字段
2. **修改聚合函数** - 从DWD层正确聚合速度统计
3. **重新生成数据** - 批量处理14个历史批次

### 预期成果

升级后数据质量：

```
DWD层:       ✅ 246门架 × 7.2M记录（保持）
             ✅ avg_speed 100%覆盖（保持）
                 ↓ [修复聚合函数]
Baseline层:  ✅ 新增7个速度字段
             ✅ avg_speed覆盖228门架×3模式×24小时×14批次
             ✅ 速度数据100%完整
                 ↓ [正常迁移]
Highway层:   ✅ avg_speed 100%覆盖（从baseline自动获取）
             ✅ 支持12项核心KPI计算
```

---

## 📂 文件结构

```
sql/speed_data_upgrade/
├── README.md                           # 本文档
├── 01_schema/
│   ├── 15_extend_baseline_speed_fields.sql      # Step 1: 扩展表结构
│   ├── 16_update_baseline_aggregation.sql       # Step 2: 修改聚合函数
│   └── 17_regenerate_all_batches.sql            # Step 3: 重新生成批次
├── 02_validation/
│   ├── verify_speed_coverage.sql                # 速度覆盖率检查
│   └── data_quality_report.sql                  # 数据质量报告
└── 03_reports/
    └── execution_log.md                         # 执行日志（手动填写）
```

---

## 🚀 执行步骤

### Phase 1: 数据库架构升级 (预计30分钟)

#### Step 1.1: 扩展表结构 (5分钟)

```bash
psql -P pager=off -f sql/speed_data_upgrade/01_schema/15_extend_baseline_speed_fields.sql
```

**预期输出**:
```
ALTER TABLE
COMMENT
✓ Added 7 speed fields to baseline.baseflow_pattern_gantry
```

#### Step 1.2: 修改聚合函数 (10分钟)

```bash
psql -P pager=off -f sql/speed_data_upgrade/01_schema/16_update_baseline_aggregation.sql
```

**预期输出**:
```
CREATE OR REPLACE FUNCTION
✓ Updated public.user_generate_weekly_gantry_baseflow
```

#### Step 1.3: 重新生成历史批次 (2-4小时)

```bash
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17_regenerate_all_batches.sql > logs/batch_regeneration.log 2>&1
```

**预期输出**:
```
NOTICE: Processing batch 1: 20240608_20240614...
NOTICE: ✓ Batch 20240608_20240614 completed: 10,752 records with speed data
...
NOTICE: ✅ All 14 batches regenerated!
NOTICE: Speed coverage: 100.00% (150,528/150,528)
```

---

### Phase 2: 数据质量验证 (预计15分钟)

#### Step 2.1: 速度覆盖率检查

```bash
psql -P pager=off -f sql/speed_data_upgrade/02_validation/verify_speed_coverage.sql
```

**预期结果**:
```
 batch_id        | total_records | speed_records | coverage
-----------------+---------------+---------------+----------
 20240608_20240614 | 10,752       | 10,752        | 100.00%
 20240615_20240621 | 10,752       | 10,752        | 100.00%
 ...
```

#### Step 2.2: 数据质量报告

```bash
psql -P pager=off -f sql/speed_data_upgrade/02_validation/data_quality_report.sql
```

**预期输出CSV**: `output/reports/speed_data_quality_report.csv`

---

## ✅ 验收标准

### 关键指标

1. **Baseline层速度覆盖率**: 100% (当前0%)
2. **Highway层速度覆盖率**: 100% (当前39.9%)
3. **数据准确性**: 来自DWD真实观测数据
4. **历史批次**: 14批次全部包含速度数据

### 验证查询

```sql
-- 验证Baseline层
SELECT
    COUNT(*) as total,
    COUNT(avg_speed) as with_speed,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*),2) as pct
FROM baseline.baseflow_pattern_gantry;
-- 期望: pct = 100.00

-- 验证Highway层
SELECT
    COUNT(*) as total,
    COUNT(avg_speed) as with_speed,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*),2) as pct
FROM highway.baseline_gantry_hourly;
-- 期望: pct = 100.00

-- 验证速度合理性
SELECT
    MIN(avg_speed) as min_speed,
    MAX(avg_speed) as max_speed,
    ROUND(AVG(avg_speed),2) as avg_speed,
    ROUND(AVG(free_flow_speed),2) as avg_free_flow
FROM baseline.baseflow_pattern_gantry
WHERE avg_speed IS NOT NULL;
-- 期望: min_speed > 0, max_speed < 150, avg_speed 60-100
```

---

## 🎁 核心优势

| 维度 | 优势 |
|-----|------|
| **数据质量** | 100%真实观测数据，无模型误差 |
| **实施速度** | 2-3天完成 vs 2周LSTM开发 |
| **维护成本** | 零维护，一劳永逸 |
| **系统复杂度** | 移除LSTM模块，降低复杂度 |
| **向后兼容** | 自动修复v0.7.0遗留问题 |

---

## 📊 对v0.8.0影响

### 简化的实施计划

| 原计划 | 优化后 | 节省 |
|--------|--------|------|
| Week 1-2: LSTM模型开发 | Week 1: 数据源修复 | 1周 |
| Week 2: 数据质量监控 | Week 2: 数据验证 | 简化 |
| 总计2周 | 总计2-3天 | **10天** |

### 移除的模块

- ❌ LSTM速度填补模型 (`scripts/python/speed_imputation_lstm.py`)
- ❌ 速度填补结果表 (`highway.speed_imputation_results`)
- ❌ TensorFlow/Keras依赖
- ❌ PostgreSQL plpython3u扩展

---

## 🔧 故障排查

### 问题1: 重新生成批次失败

**症状**: `ERROR: batch_id not found`

**解决**:
```sql
-- 检查现有批次
SELECT DISTINCT batch_id FROM baseline.baseflow_pattern_gantry ORDER BY batch_id;

-- 手动指定批次重新生成
SELECT public.user_generate_weekly_gantry_baseflow(
    '20240608_20240614',
    '2024-06-08 00:00:00'::TIMESTAMP,
    '2024-06-14 23:59:59'::TIMESTAMP
);
```

### 问题2: 速度数据仍为NULL

**症状**: 重新生成后avg_speed仍为NULL

**可能原因**:
1. DWD层对应时间段无速度数据
2. 聚合函数未正确更新

**排查**:
```sql
-- 检查DWD层原始数据
SELECT COUNT(*), COUNT(avg_speed), COUNT(avg_speed)*100.0/COUNT(*)
FROM dwd.dwd_flow_gantry_weekly
WHERE start_time BETWEEN '2024-06-08' AND '2024-06-14';

-- 检查函数版本
\df public.user_generate_weekly_gantry_baseflow
```

### 问题3: Highway层未自动更新

**症状**: Baseline层有速度，Highway层仍为NULL

**解决**: Highway层数据需要重新从Baseline导入
```sql
-- 重新运行Highway层导入脚本（如有）
-- 或手动更新
UPDATE highway.baseline_gantry_hourly h
SET avg_speed = b.avg_speed,
    free_flow_speed = b.free_flow_speed
FROM baseline.baseflow_pattern_gantry b
WHERE h.batch_id = b.batch_id
    AND h.gantry_id = b.gantry_id
    AND h.pattern_type = b.pattern_type
    AND h.hour_of_day = b.hour;
```

---

## 📝 执行记录

执行后请在 `03_reports/execution_log.md` 中记录：

- 执行时间
- 执行人
- 各步骤耗时
- 遇到的问题及解决方案
- 最终验收结果

---

**文档版本**: v1.0
**创建日期**: 2025-10-07
**维护人**: HOMDS开发团队
**状态**: 待执行
