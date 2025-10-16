## 新增批次 Baseline 生成使用说明（v0.8.0）

### 概述
- 按自然周（周一至周日）生成四类 baseline 数据：`gantry`、`tollsquare_on`、`tollsquare_off`、`od`。
- 自动计算 `batch_id = YYYYMMDD_YYYYMMDD`。
- 可选择：校验 DWD 数据、强制重建、写入状态表。
- 仅生成 baseline，不计算 KPI。

### 函数签名
- 主函数：
  - `public.user_generate_new_weekly_baseline(p_batch_start_date date, p_force_regenerate boolean DEFAULT false, p_validate_dwd_batch boolean DEFAULT true, p_update_status boolean DEFAULT true)`
- 便捷入口：
  - `public.user_generate_new_weekly_baseline_by_date(p_batch_start_date_str varchar(10), p_force_regenerate boolean DEFAULT false, p_validate_dwd_batch boolean DEFAULT true, p_update_status boolean DEFAULT true)`

### 参数说明
- `p_batch_start_date / p_batch_start_date_str`：任意日期（建议传该周周一）；函数内部会对齐到本周周一至周日。
- `p_force_regenerate`：是否强制重建。`true` 将先删后建；`false` 若已存在则直接返回 `existing`。
- `p_validate_dwd_batch`：是否校验 DWD 是否有该周数据。为 `true` 且无数据会抛错。
- `p_update_status`：是否写入 `baseline.baseflow_batch_stat` 状态表。

### 返回值
- 列：`batch_id, dimension, status, record_count, error_message`
- 每个维度返回一行：`gantry`、`tollsquare_on`、`tollsquare_off`、`od`
- `status` 取值：`generated` | `existing` | `failed`

### 快速使用（PowerShell + psql）
- 建议统一使用：
```bash
psql -P pager=off -c "SELECT * FROM public.user_generate_new_weekly_baseline_by_date('2025-09-15');"
```

- 覆盖重建（已存在也重算）：
```bash
psql -P pager=off -c "SELECT * FROM public.user_generate_new_weekly_baseline_by_date('2025-09-15', true);"
```

- 仅验证 DWD，有无该周数据（不写状态表）：
```bash
psql -P pager=off -c "SELECT * FROM public.user_generate_new_weekly_baseline_by_date('2025-09-15', false, true, false);"
```

- 跳过 DWD 校验（历史异常周也生成），并写状态：
```bash
psql -P pager=off -c "SELECT * FROM public.user_generate_new_weekly_baseline_by_date('2025-09-15', true, false, true);"
```

- 直接传 `date` 类型（与上等价）：
```bash
psql -P pager=off -c "SELECT * FROM public.user_generate_new_weekly_baseline('2025-09-15'::date);"
```

### 返回示例
```sql
 batch_id           | dimension       | status     | record_count | error_message
--------------------+-----------------+------------+--------------+--------------
 20250915_20250921  | gantry          | generated  | 177739       |
 20250915_20250921  | tollsquare_on   | generated  | 12345        |
 20250915_20250921  | tollsquare_off  | generated  | 12201        |
 20250915_20250921  | od              | generated  | 3000         |
```

### 状态与结果核对（LIMIT 控制输出）
- 查看状态表：
```sql
SELECT id, batch_id, data_type, data_count, remark, generate_time
FROM baseline.baseflow_batch_stat
WHERE batch_id = '20250915_20250921'
ORDER BY data_type
LIMIT 10;
```

- 快速核对记录数量：
```sql
-- 门架
SELECT COUNT(*) AS cnt FROM baseline.baseflow_pattern_gantry WHERE batch_id = '20250915_20250921';

-- 收费广场入口
SELECT COUNT(*) AS cnt FROM baseline.baseflow_pattern_tollsquare_on WHERE batch_id = '20250915_20250921';

-- 收费广场出口
SELECT COUNT(*) AS cnt FROM baseline.baseflow_pattern_tollsquare_off WHERE batch_id = '20250915_20250921';

-- OD
SELECT COUNT(*) AS cnt FROM baseline.baseflow_pattern_od WHERE batch_id = '20250915_20250921';
```

- 抽样检查（注意 LIMIT）：
```sql
SELECT gantry_id, hour_of_day, flow_p50, avg_speed, free_flow_speed
FROM baseline.baseflow_pattern_gantry
WHERE batch_id = '20250915_20250921'
  AND gantry_id = 'G000551001000110010'
ORDER BY hour_of_day
LIMIT 24;
```

### 执行建议
- 两步式执行更稳妥：
  1) 验证（`p_update_status=false`）；
  2) 决定是否覆盖（`p_force_regenerate=true`，`p_update_status=true`）。
- 事务预览：
```sql
BEGIN;
SELECT * FROM public.user_generate_new_weekly_baseline_by_date('2025-09-15', true, true, true);
-- 检查结果...
ROLLBACK;  -- 确认无误后在非事务环境正式执行
```

### 常见问题
- 报错 “DWD 无该周数据（YYYYMMDD_YYYYMMDD）”
  - 因为 `p_validate_dwd_batch=true` 且该周在 DWD 层无数据；
  - 处理：确认数据已入仓，或改为 `p_validate_dwd_batch=false`（自担风险）。
- 返回 `existing`
  - 因为该维度该周已存在且 `p_force_regenerate=false`；
  - 处理：如需覆盖，设 `p_force_regenerate=true`。
- 单维度失败
  - 该维度会返回 `failed` 且 `error_message` 给出原因；若 `p_update_status=true`，状态表 `remark='failed: ...'`。

### 依赖
- 子过程（位于 `public`）：
  - `user_generate_weekly_gantry_baseflow(varchar, timestamp, timestamp)`
  - `user_generate_weekly_tollsquare_on_baseflow(varchar, timestamp, timestamp)`
  - `user_generate_weekly_tollsquare_off_baseflow(varchar, timestamp, timestamp)`
  - `user_generate_weekly_od_baseflow(varchar, timestamp, timestamp)`
- 目标与状态表：
  - `baseline.baseflow_pattern_gantry / _tollsquare_on / _tollsquare_off / _od`
  - `baseline.baseflow_batch_stat`

### 注意事项
- 本函数不计算 KPI；计算 KPI 请使用 `sql/v0.8.0_kpi_system/03_execution/04_calculate_kpi_all.sql`。
- 严格遵守数据库安全准则；禁止对受保护的 `dim` schema 进行破坏性操作。
- 对大小写敏感标识符使用双引号（项目规范）。


