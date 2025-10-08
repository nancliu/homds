### DWD→Baseline 转换阶段执行报告（v0.8.0链路）

#### 1. 背景与目标
- **目标**：完成 DWD 周明细到 Baseline 基准表的转换与全量重建，确保门架速度字段贯通，批次与时间窗口严格对齐，为后续 KPI 计算与趋势监测提供可靠数据基础。
- **现行链路**：采用 v0.8.0 下的统一生成/重建脚本与函数；`sql/speed_data_upgrade/` 已标注为“已归档（Deprecated）”，仅作历史与应急参考。

#### 2. 实施范围
- Baseline 四张基准表：
  - `baseline.baseflow_pattern_gantry`
  - `baseline.baseflow_pattern_od`
  - `baseline.baseflow_pattern_tollsquare_on`
  - `baseline.baseflow_pattern_tollsquare_off`
- 生成函数（v0.8.0 版本）：
  - `public.user_generate_weekly_gantry_baseflow(...)`
  - `public.user_generate_weekly_tollsquare_on_baseflow(...)`
  - `public.user_generate_weekly_tollsquare_off_baseflow(...)`
  - `public.user_generate_weekly_od_baseflow(...)`

#### 3. 执行脚本与顺序（实际完成方式）
- 表结构与函数更新：
  - `sql/v0.8.0_kpi_system/03_execution/01_execute_v0.8.0_upgrade.sql`
- 全量快速重建（按整周批次，周一至周日）：
  - `sql/v0.8.0_kpi_system/03_execution/03_quick_regenerate.sql`
    - Step 1 清理：TRUNCATE 以上四张 Baseline 表
    - Step 2 重建：按 `dwd.*_weekly` 批次循环执行 `user_generate_*` 函数
    - Step 3 验证：输出各表记录数与批次数统计

#### 4. 关键变更与一致性
- 门架表新增并贯通速度统计字段：`avg_speed`, `speed_stddev`, `speed_p50`, `speed_p85`, `free_flow_speed`, `avg_duration`, `distance_km`。
- 批次窗口：统一采用整周（Mon-Sun），`batch_id` 规范为 `YYYYMMDD_YYYYMMDD`，与 DWD 源时间对齐。
- `sql/speed_data_upgrade/` 目录：标记为“已归档（Deprecated）”，不再作为执行入口。

#### 5. 数据结果概览（来自基准表说明与实际重建口径）
- `baseline.baseflow_pattern_gantry`：约 180,934 行
- `baseline.baseflow_pattern_od`：约 2,220,272 行
- `baseline.baseflow_pattern_tollsquare_on`：约 113,777 行
- `baseline.baseflow_pattern_tollsquare_off`：约 111,900 行
- 合计：约 2,626,946 行

说明：上述数量用于规模级核对，实际以库内 `COUNT(*)` 为准。

#### 6. 校验摘要（示例查询，建议限量展示）
```sql
-- 1) 批次数与规模核对（limit展示）
SELECT batch_id, COUNT(*) AS cnt
FROM baseline.baseflow_pattern_gantry
GROUP BY batch_id
ORDER BY batch_id
LIMIT 10;

-- 2) 速度覆盖率（门架表，总体）
SELECT 
  ROUND(COUNT(avg_speed)*100.0/NULLIF(COUNT(*),0), 2) AS speed_coverage_pct
FROM baseline.baseflow_pattern_gantry;

-- 3) 批次一致性（门架 × 模式 × 小时完整性快速抽样）
SELECT pattern_type, hour, COUNT(*) AS entities
FROM baseline.baseflow_pattern_gantry
WHERE batch_id = (
  SELECT batch_id FROM (
    SELECT DISTINCT batch_id FROM baseline.baseflow_pattern_gantry ORDER BY batch_id DESC LIMIT 1
  ) t
)
GROUP BY pattern_type, hour
ORDER BY pattern_type, hour
LIMIT 24;
```

#### 7. 异常与处理（本阶段未复现的典型风险）
- 批次错配：通过统一周窗口与 `batch_id` 规范避免；如遇异常，优先使用 v0.8.0 执行脚本重新生成。
- 速度字段为空：若个别批次或门架为 NULL，先比对 DWD 原始供给，再依需要重跑单批次 `user_generate_*`。

#### 8. 结论与建议
- 现行 v0.8.0 链路已完成 DWD→Baseline 的标准化转换与重建；门架速度字段贯通，可直接用于 KPI 计算与趋势监测。
- 生产建议：
  - 以整周批次为单位周期性重建，保持 `batch_id` 与 DWD 对齐。
  - 建议在 KPI 计算前执行一次规模与覆盖率快检；异常批次优先重跑单批次生成函数。
  - `sql/speed_data_upgrade/` 仅保留为历史与应急参考，不作为常规入口。


