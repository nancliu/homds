# ⚠️ 批次ID时间对齐问题说明

## 问题发现

在执行`17_regenerate_all_batches.sql`时发现：

### 现象
1. **批次ID异常**：如`20240608_20241108`（跨度5个月）
2. **年份混乱**：部分使用2024年，部分使用2025年
3. **日期顺序错误**：如`20250915_20240921`（结束日期早于开始日期）
4. **无数据生成**：因时间不匹配，DWD层无对应数据

### 根本原因

**DWD层实际数据范围**: 2025-06-09 至 2025-09-28

**Baseline层batch_id**: 混用2024和2025年份，导致时间解析错误

```
DWD实际数据:     2025-06-09 ━━━━━━━━━━━━━━━━━━━━━━━━━━ 2025-09-28
                              ↓ 时间不匹配
Baseline batch:  20240608_20241108 (2024-06-08 到 2024-11-08)
                              ↓ 查询结果
查询结果:        0条记录（时间范围外）
```

---

## 解决方案（3种方案对比）

### 方案选择

| 方案 | 优势 | 劣势 | 执行时间 | 推荐度 |
|------|------|------|---------|-------|
| **C: 完全重新生成** | 彻底解决，batch_id正确，数据最干净 | 需要清空表 | 30-60分钟 | ⭐⭐⭐⭐⭐ **最推荐** |
| **A: 清理+修复** | 删除错误批次，保留部分结构 | 需要两步操作 | 10-30分钟 | ⭐⭐⭐ 备选 |
| **B: 仅修复速度** | 快速修复，不改变结构 | batch_id仍含错误年份 | 10-30分钟 | ⭐⭐ 不推荐 |

---

### 方案C：完全重新生成（最推荐）✅✅✅

**核心思路**:
- 备份现有baseline数据
- 清空baseline表
- 根据DWD层的16周数据完全重新生成
- 生成正确的batch_id格式（20250609_20250615等）
- 100%速度数据覆盖

**执行脚本**: `17c_regenerate_clean_batches.sql`

**生成批次**（16周，2025-W24 至 2025-W39）:
```
20250609_20250615  # Week 24
20250616_20250622  # Week 25
20250623_20250629  # Week 26
...
20250922_20250928  # Week 39
```

**优势**:
- ✅ batch_id完全正确（YYYYMMDD_YYYYMMDD格式，2025年）
- ✅ 数据最干净（无历史遗留问题）
- ✅ 100%速度覆盖（从DWD真实数据）
- ✅ 与DWD时间范围完全对齐
- ✅ 自动备份（可回滚）

---

### 方案A：清理+修复（备选）

**核心思路**:
- 删除2024年错误批次
- 保留2025年批次（如有）
- 修正年份并从DWD提取速度数据更新

**执行脚本**:
1. `17b_clean_invalid_batches.sql` - 删除2024批次
2. `17a_fix_batch_id_alignment.sql` - 修复速度数据

**优势**:
- ✅ 保留部分现有数据结构
- ✅ 删除错误批次

**劣势**:
- ⚠️ 需要两步操作
- ⚠️ 可能残留格式不一致的batch_id

---

### 方案B：仅修复速度字段（不推荐）

**核心思路**:
- 保留现有batch_id不变（包括错误的2024年）
- 自动修正年份解析
- 从DWD层提取对应时间段的速度数据
- 更新baseline表的速度字段

**执行脚本**: `17a_fix_batch_id_alignment.sql`

**优势**:
- ✅ 快速修复，不改变现有结构

**劣势**:
- ❌ batch_id仍含错误年份（20240608等）
- ❌ 数据不干净，遗留历史问题
- ❌ 难以维护和追溯

---

## 修正后的执行流程（3种方案）

### ✅ 方案C：完全重新生成（推荐）

```bash
# Step 1-2: 扩展表结构 + 修改聚合函数
psql -P pager=off -f sql/speed_data_upgrade/01_schema/15_extend_baseline_speed_fields.sql
psql -P pager=off -f sql/speed_data_upgrade/01_schema/16_update_baseline_aggregation.sql

# Step 3c: 完全重新生成（30-60分钟）
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17c_regenerate_clean_batches.sql

# 验证
psql -P pager=off -f sql/speed_data_upgrade/02_validation/verify_speed_coverage.sql
```

### ⚠️ 方案A：清理+修复（备选）

```bash
# Step 1-2同上

# Step 3a: 删除2024批次
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17b_clean_invalid_batches.sql

# Step 3b: 修复速度数据
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17a_fix_batch_id_alignment.sql

# 验证（同上）
```

### ❌ 方案B：仅修复（不推荐）

```bash
# Step 1-2同上

# Step 3: 直接修复速度字段
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17a_fix_batch_id_alignment.sql

# 验证（同上）
```

---

## 方案C详细说明（17c脚本工作原理）

### 数据流程

```
1. 备份现有数据
   └─> baseline.baseflow_pattern_gantry_backup_20251007

2. 清空baseline表
   └─> TRUNCATE baseline.baseflow_pattern_gantry

3. 按周遍历DWD数据（16周）
   ├─> 2025-W24: 06-09 至 06-15 → batch_id=20250609_20250615
   ├─> 2025-W25: 06-16 至 06-22 → batch_id=20250616_20250622
   ├─> ...
   └─> 2025-W39: 09-22 至 09-28 → batch_id=20250922_20250928

4. 每周调用聚合函数
   └─> public.user_generate_weekly_gantry_baseflow(batch_id, start, end)

5. 生成baseline数据（含速度）
   └─> 16批次 × ~10,752条/批 ≈ 172,000条记录
```

### 生成的batch_id示例

```sql
SELECT batch_id FROM baseline.baseflow_pattern_gantry
ORDER BY batch_id;

-- 预期结果（16批次）：
20250609_20250615  # 2025-W24
20250616_20250622  # 2025-W25
20250623_20250629  # 2025-W26
20250630_20250706  # 2025-W27
20250707_20250713  # 2025-W28
20250714_20250720  # 2025-W29
20250721_20250727  # 2025-W30
20250728_20250803  # 2025-W31
20250804_20250810  # 2025-W32
20250811_20250817  # 2025-W33
20250818_20250824  # 2025-W34
20250825_20250831  # 2025-W35
20250901_20250907  # 2025-W36
20250908_20250914  # 2025-W37
20250915_20250921  # 2025-W38
20250922_20250928  # 2025-W39
```

---

## 方案A详细说明（17a+17b脚本）

### 17b_clean_invalid_batches.sql 工作原理

```sql
-- 删除所有含2024年的批次
DELETE FROM baseline.baseflow_pattern_gantry
WHERE batch_id ~ '^2024'        -- 以2024开头
    OR batch_id LIKE '%_2024%';  -- 包含_2024
```

### 17a_fix_batch_id_alignment.sql 工作原理

```sql
FOR each batch_id IN baseline.baseflow_pattern_gantry:
    -- 1. 解析batch_id中的日期
    start_date = PARSE(batch_id前8位)
    end_date = PARSE(batch_id后8位)

    -- 2. 修正年份
    IF year(start_date) == 2024:
        corrected_start = start_date + 1年

    IF year(end_date) == 2024:
        corrected_end = end_date + 1年

    -- 3. 修正日期顺序
    IF corrected_end < corrected_start:
        corrected_end = corrected_start + 6天  # 假设周批次

    -- 4. 从DWD层聚合速度数据
    speed_data = AGGREGATE(
        dwd.dwd_flow_gantry_weekly
        WHERE start_time BETWEEN corrected_start AND corrected_end
        GROUP BY gantry_id, pattern_type, hour
    )

    -- 5. 更新baseline表
    UPDATE baseline.baseflow_pattern_gantry
    SET avg_speed = speed_data.avg_speed,
        speed_stddev = speed_data.speed_stddev,
        ...
    WHERE batch_id = current_batch_id
```

---

## 验证方法

### 快速验证

```sql
-- 检查速度覆盖率（期望100%）
SELECT
    batch_id,
    COUNT(*) as total,
    COUNT(avg_speed) as with_speed,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as coverage_pct
FROM baseline.baseflow_pattern_gantry
GROUP BY batch_id
ORDER BY batch_id;
```

### 预期结果

```
 batch_id          | total | with_speed | coverage_pct
-------------------+-------+------------+--------------
 20240608_20241108 | 10752 | 10752      | 100.00      ✅
 20250609_20250706 | 10752 | 10752      | 100.00      ✅
 ...
```

---

## 技术细节

### batch_id实际含义推测

根据数据分析，`batch_id`格式为`YYYYMMDD_YYYYMMDD`，但：
- **前8位**: 可能是批次创建日期（错误使用了2024/2025混杂）
- **后8位**: 可能是批次结束日期（同样年份混乱）

**实际对应的DWD数据范围**:
```sql
SELECT
    MIN(start_time)::date as earliest,
    MAX(start_time)::date as latest
FROM dwd.dwd_flow_gantry_weekly;

-- 结果: 2025-06-09 to 2025-09-28
```

### 为什么不直接修改batch_id？

1. **保持数据一致性**: 其他表可能引用了这些batch_id
2. **最小化影响**: 仅修复速度字段，不改变主键
3. **快速恢复**: 避免级联更新和数据重建

---

## FAQ

### Q1: 为什么会出现年份错误？

**可能原因**:
- baseline数据生成时使用了错误的日期参数
- 批次命名规则与实际数据时间不匹配
- 数据迁移过程中年份未正确转换

### Q2: 修复后batch_id仍显示2024年，有影响吗？

**答**: 无影响。batch_id仅作为标识符，实际速度数据已从DWD层的正确时间范围（2025年）提取。

### Q3: 如果需要完全重建怎么办？

**方案A**（彻底重建）:
```sql
-- 1. 清空baseline表
TRUNCATE TABLE baseline.baseflow_pattern_gantry;

-- 2. 根据DWD时间范围重新生成
-- 按周划分批次（2025-06-09 到 2025-09-28）
SELECT public.user_generate_weekly_gantry_baseflow(
    '20250609_20250615',
    '2025-06-09'::TIMESTAMP,
    '2025-06-15'::TIMESTAMP
);
-- ... 重复所有批次
```

---

## 后续建议

### 给数据团队

1. **规范batch_id命名**: 使用`YYYYMMDD_YYYYMMDD`格式，确保年份正确
2. **验证数据时间**: baseline聚合时验证时间范围与DWD一致
3. **添加约束**: 在baseline表添加CHECK约束，防止时间倒置

```sql
-- 建议添加约束
ALTER TABLE baseline.baseflow_pattern_gantry
ADD CONSTRAINT check_batch_id_format
CHECK (batch_id ~ '^\d{8}_\d{8}$');
```

---

**文档版本**: v1.1
**更新日期**: 2025-10-07
**问题状态**: 已识别 + 已提供修复方案
