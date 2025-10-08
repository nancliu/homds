# 速度数据提升方案 - 快速执行指南

> 状态：已归档（Deprecated）
>
> 说明：本指南对应 v0.7.5 的一次性修复流程，当前已由 v0.8.0 的统一执行脚本与函数替代（参见 `sql/v0.8.0_kpi_system/03_execution/` 与 `02_functions/`）。如需全量重建或再生，请优先使用 v0.8.0 链路；仅在应急回滚或复盘时参考本指南。

## 📋 方案概述

**目标**: 修复baseline层速度数据流断裂，实现100%真实速度数据覆盖

**方案**: 数据源修复（基于DWD层已有完整速度数据）

**执行周期**: 2-3天

---

## 🚀 快速执行（3条命令）

### 前提条件

✅ PostgreSQL已配置环境变量
✅ psql命令可用
✅ 当前目录为项目根目录 `d:\projects\homds`

### 执行命令（修正版 - 处理batch_id时间对齐问题）

⚠️ **重要**: 发现baseline表中存在2024年错误批次数据，提供3种解决方案

#### 方案C：完全重新生成（最推荐）✅✅✅

**优势**: 最彻底，生成正确batch_id，100%速度覆盖，数据最干净

```bash
# Step 1: 扩展表结构（5分钟）
psql -P pager=off -f sql/speed_data_upgrade/01_schema/15_extend_baseline_speed_fields.sql

# Step 2: 修改聚合函数（10分钟）
psql -P pager=off -f sql/speed_data_upgrade/01_schema/16_update_baseline_aggregation.sql

# Step 3c: 完全重新生成16周批次数据（30-60分钟）⭐⭐⭐ 推荐
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17c_regenerate_clean_batches.sql

# 验证结果
psql -P pager=off -f sql/speed_data_upgrade/02_validation/verify_speed_coverage.sql
psql -P pager=off -f sql/speed_data_upgrade/02_validation/data_quality_report.sql
```

#### 方案A：清理后修复（备选）

**优势**: 保留部分现有数据结构，修复速度字段

```bash
# Step 1-2同上

# Step 3a: 删除2024年无效批次（1分钟）
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17b_clean_invalid_batches.sql

# Step 3b: 修复剩余批次的速度数据（10-30分钟）
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17a_fix_batch_id_alignment.sql

# 验证结果（同上）
```

#### 方案B：仅修复速度数据（不推荐）

**劣势**: 保留混乱的2024年batch_id，数据不干净

```bash
# Step 1-2同上

# Step 3: 直接修复速度字段（不删除2024批次）
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17a_fix_batch_id_alignment.sql

# 验证结果（同上）
```

> **方案对比**: 查看 [BATCH_ID_FIX.md](BATCH_ID_FIX.md) 了解详细对比

---

## 📂 文件结构

```
sql/speed_data_upgrade/
├── README.md                                    # 详细说明文档
├── QUICKSTART.md                                # 快速执行指南（本文档）
├── BATCH_ID_FIX.md                              # 批次ID问题说明 ⭐ 必读
├── 01_schema/                                   # 数据库架构升级
│   ├── 15_extend_baseline_speed_fields.sql      # Step 1: 扩展表结构
│   ├── 16_update_baseline_aggregation.sql       # Step 2: 修改聚合函数
│   ├── 17a_fix_batch_id_alignment.sql           # 方案A/B: 修复速度数据
│   ├── 17b_clean_invalid_batches.sql            # 方案A: 清理2024批次
│   ├── 17c_regenerate_clean_batches.sql         # ⭐⭐⭐ 方案C: 完全重新生成（推荐）
│   └── 17_regenerate_all_batches.sql            # (已废弃)
├── 02_validation/                               # 数据质量验证
│   ├── verify_speed_coverage.sql                # 速度覆盖率检查
│   └── data_quality_report.sql                  # 数据质量报告
└── 03_reports/                                  # 执行记录
    └── execution_log.md                         # 执行日志模板
```

---

## ✅ 验收标准

运行完成后，执行快速验证：

```sql
-- 验证Baseline层速度覆盖率（期望100%）
SELECT
    COUNT(*) as total,
    COUNT(avg_speed) as with_speed,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*),2) as coverage_pct
FROM baseline.baseflow_pattern_gantry;

-- 验证批次完整性（期望所有批次100%）
SELECT
    batch_id,
    COUNT(*) as records,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*),2) as coverage_pct
FROM baseline.baseflow_pattern_gantry
GROUP BY batch_id
ORDER BY batch_id;
```

**验收通过标准**:
- ✅ Baseline层速度覆盖率 = 100%
- ✅ 所有批次速度覆盖率 = 100%（方案C: 16个批次，方案A: 10-12个批次）
- ✅ 速度值合理（10-150 km/h范围）
- ✅ batch_id格式正确：`20250609_20250615` 等（2025年，正确周范围）
- ✅ 无2024年批次残留

---

## 🎯 核心优势

| 对比项 | LSTM方案（原计划） | 数据源修复方案（本方案） |
|--------|-------------------|---------------------|
| 数据来源 | 模型预测 | DWD真实观测数据 ✅ |
| 覆盖率 | 100% | 100% |
| 数据质量 | 60-80%置信度 | 100%准确 ✅ |
| 实施周期 | 2周 | 2-3天 ✅ |
| 长期维护 | 需持续训练/调优 | 一劳永逸 ✅ |
| 系统复杂度 | 增加LSTM模块 | 简化架构 ✅ |

---

## 📞 支持

遇到问题请查看：
- 详细说明: [sql/speed_data_upgrade/README.md](README.md)
- 执行日志: [sql/speed_data_upgrade/03_reports/execution_log.md](03_reports/execution_log.md)

---

**方案版本**: v1.1 (修正batch_id问题)
**创建日期**: 2025-10-07
**更新日期**: 2025-10-07 (发现并修复batch_id时间对齐问题)
**状态**: 待执行
