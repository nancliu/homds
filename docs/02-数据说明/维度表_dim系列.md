# 维度表 (dim_* 系列)

**分类**: 维度数据 - 参考表

**数据源**: dim schema

**更新频率**: 静态或定期更新

**总表数**: 5

---

## 概述

dim_* 系列表格提供**维度参考数据**，用于分析查询中的过滤、分组和标准化。这些表格是典型的**数据仓库维度表**，支持时间维度、空间维度和业务维度的规范化查询。

**核心用途**:
- 时间模式分析（工作日/周末/节假日）
- 路线和路段标准化
- 门架桩号一致性检查
- 节假日免费通行识别

---

## 表格清单

### 1. dim_time_dimensions
**用途**: 时间维度表（支持小时到月的多粒度分析）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| hour | timestamp | 小时时间戳 |
| day | timestamp | 日期（去除时分秒） |
| week | timestamp | 周起始日期（周一） |
| month | timestamp | 月起始日期 |
| day_of_week | numeric | 星期几（0=周日, 1=周一, ..., 6=周六） |
| weekday_weekend | text | 工作日/周末标识（Weekday/Weekend） |
| holiday_flag | text | 节假日标识（Holiday/Non-Holiday） |
| is_free_highway | boolean | 是否高速免费通行 |

**数据范围**: 通常覆盖项目分析周期（如 2024-01-01 至 2025-12-31）

**样例查询**:
```sql
-- 查询2024年所有高速免费通行日
SELECT DISTINCT day, holiday_flag
FROM dim.dim_time_dimensions
WHERE is_free_highway = true
  AND EXTRACT(YEAR FROM day) = 2024
ORDER BY day;

-- 按工作日/周末分组统计流量模式
SELECT td.weekday_weekend,
       AVG(ft.flow) as avg_flow,
       MAX(ft.flow) as peak_flow
FROM highway.flow_table ft
JOIN dim.dim_time_dimensions td
  ON DATE_TRUNC('hour', ft.timestamp) = td.hour
GROUP BY td.weekday_weekend;

-- 识别节假日高峰模式
SELECT td.day, td.holiday_flag,
       COUNT(DISTINCT ft.gantry_id) as active_gantries,
       SUM(ft.flow) as total_flow
FROM highway.flow_table ft
JOIN dim.dim_time_dimensions td
  ON DATE_TRUNC('day', ft.timestamp) = td.day
WHERE td.holiday_flag = 'Holiday'
GROUP BY td.day, td.holiday_flag
ORDER BY total_flow DESC;
```

**与基准分析集成**:
```sql
-- v0.6.0 基准计算中使用 dim_time_dimensions 识别模式类型
SELECT gantry_id, time_slot_15min,
       CASE
         WHEN td.is_free_highway THEN 'holiday_free'
         WHEN td.holiday_flag = 'Holiday' THEN 'holiday_nofree'
         WHEN td.weekday_weekend = 'Weekend' THEN 'weekend'
         ELSE 'workday'
       END as pattern_type,
       AVG(flow) as flow_p50
FROM highway.gantry_flow gf
JOIN dim.dim_time_dimensions td
  ON DATE_TRUNC('hour', gf.timestamp) = td.hour
GROUP BY gantry_id, time_slot_15min, pattern_type;
```

---

### 2. dim_holidays
**用途**: 节假日参考表（中国法定节假日和调休日）

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| holiday_date | date | 日期（主键） |
| holiday_name | text | 节假日名称（元旦/春节/清明/五一/端午/中秋/国庆等） |
| is_free | boolean | 是否高速免费通行 |
| is_workday | boolean | 是否调休工作日 |

**数据覆盖**: 2024-2025年中国法定节假日

**样例数据**:
```
2025-01-01 | 元旦  | false | false  (节假日不免费)
2025-02-08 | 春节  | true  | false  (春节免费)
2025-02-15 | 调休  | false | true   (节后调休工作日)
```

**高速免费通行规则**:
- **免费节假日**: 春节、清明、五一、国庆（is_free = true）
- **不免费节假日**: 元旦、端午、中秋（is_free = false）
- **调休工作日**: is_workday = true

**样例查询**:
```sql
-- 查询2025年所有免费通行日
SELECT holiday_date, holiday_name
FROM dim.dim_holidays
WHERE is_free = true
  AND EXTRACT(YEAR FROM holiday_date) = 2025
ORDER BY holiday_date;

-- 识别调休工作日（需特殊处理的日期）
SELECT holiday_date, holiday_name
FROM dim.dim_holidays
WHERE is_workday = true
ORDER BY holiday_date;

-- 节假日流量统计
SELECT h.holiday_name, h.is_free,
       AVG(ft.flow) as avg_flow,
       MAX(ft.flow) as peak_flow
FROM highway.flow_table ft
JOIN dim.dim_holidays h
  ON DATE(ft.timestamp) = h.holiday_date
GROUP BY h.holiday_name, h.is_free
ORDER BY peak_flow DESC;
```

**与 dim_time_dimensions 的关系**:
- `dim_holidays` 是权威节假日源数据
- `dim_time_dimensions.holiday_flag` 和 `is_free_highway` 由 `dim_holidays` 派生
- 更新 `dim_holidays` 后需重新生成 `dim_time_dimensions`

---

### 3. dim_route_codes
**用途**: 路线编码标准化参考表

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| route_code | varchar | 路线编码（如 G4202, G5, S81） |

**数据内容**: 四川省高速公路路线编码清单

**样例数据**:
```
G4202  - 成都绕城高速
G5     - 京昆高速（成绵段）
S81    - 德会高速
SA3    - 成安渝高速
```

**用途**:
- 路线编码一致性检查
- 下拉列表数据源
- 路线维度过滤

**样例查询**:
```sql
-- 验证 all_gantry_84 中的路线编码是否都在标准清单中
SELECT DISTINCT ag.ROUTE_CODE
FROM dim.all_gantry_84 ag
WHERE ag.ROUTE_CODE NOT IN (SELECT route_code FROM dim.dim_route_codes);

-- 按路线统计设施数量
SELECT rc.route_code,
       COUNT(DISTINCT ag.GANTRYID) as gantry_count,
       COUNT(DISTINCT at.STATION_CODE) as station_count
FROM dim.dim_route_codes rc
LEFT JOIN dim.all_gantry_84 ag ON rc.route_code = ag.ROUTE_CODE
LEFT JOIN dim.all_toll_84 at ON rc.route_code = at.ROUTE_CODE
GROUP BY rc.route_code
ORDER BY gantry_count DESC;
```

---

### 4. dim_section_names
**用途**: 路段名称标准化参考表

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| route_code | varchar | 路线编码 |
| section_name | varchar | 路段名称 |

**数据内容**: 路线-路段映射清单

**样例数据**:
```
G4202 | G4202成都绕城高速（绕东段）
G4202 | G4202成都绕城高速（绕西段）
G5    | G5京昆高速（成绵段）
S81   | S81德会高速
```

**用途**:
- 路段名称规范化
- 路段-路线关联验证
- 路段级聚合分析

**样例查询**:
```sql
-- 按路段统计门架数量
SELECT sn.route_code, sn.section_name,
       COUNT(DISTINCT ag.GANTRYID) as gantry_count
FROM dim.dim_section_names sn
LEFT JOIN dim.all_gantry_84 ag
  ON sn.route_code = ag.ROUTE_CODE
  AND sn.section_name = ag.SECTION_NAME
GROUP BY sn.route_code, sn.section_name
ORDER BY gantry_count DESC;

-- 检查设施表中是否存在未标准化的路段名称
SELECT DISTINCT ag.SECTION_NAME
FROM dim.all_gantry_84 ag
WHERE NOT EXISTS (
  SELECT 1 FROM dim.dim_section_names sn
  WHERE sn.section_name = ag.SECTION_NAME
);
```

---

### 5. dim_gantry_stakes
**用途**: 门架桩号参考维度表

**关键字段**:

| 字段名 | 类型 | 说明 |
|--------|------|------|
| GANTRYID | varchar | 门架ID |
| GANTRY_STAKE | double precision | 标准桩号（公里） |
| ROUTE_CODE | varchar | 路线编码 |

**用途**:
- 桩号一致性验证
- 桩号缺失数据补全
- 里程排序和区间查询

**样例查询**:
```sql
-- 验证 all_gantry_84 中的桩号是否与标准桩号一致
SELECT ag.GANTRYID, ag.GANTRY_STAKE as actual_stake,
       dgs.GANTRY_STAKE as standard_stake,
       ABS(ag.GANTRY_STAKE - dgs.GANTRY_STAKE) as stake_diff
FROM dim.all_gantry_84 ag
JOIN dim.dim_gantry_stakes dgs
  ON ag.GANTRYID = dgs.GANTRYID
WHERE ABS(ag.GANTRY_STAKE - dgs.GANTRY_STAKE) > 0.1  -- 差异 > 100米
ORDER BY stake_diff DESC;

-- 按桩号排序查询门架
SELECT dgs.GANTRYID, dgs.GANTRY_STAKE, dgs.ROUTE_CODE
FROM dim.dim_gantry_stakes dgs
WHERE dgs.ROUTE_CODE = 'G4202'
ORDER BY dgs.GANTRY_STAKE;

-- 查询某个桩号区间内的门架
SELECT dgs.GANTRYID, dgs.GANTRY_STAKE
FROM dim.dim_gantry_stakes dgs
WHERE dgs.ROUTE_CODE = 'G4202'
  AND dgs.GANTRY_STAKE BETWEEN 10.0 AND 30.0
ORDER BY dgs.GANTRY_STAKE;
```

---

## 维度表使用模式

### 1. 时间维度过滤
```sql
-- 查询工作日早高峰流量
SELECT gf.gantry_id, gf.timestamp, gf.flow
FROM highway.gantry_flow gf
JOIN dim.dim_time_dimensions td
  ON DATE_TRUNC('hour', gf.timestamp) = td.hour
WHERE td.weekday_weekend = 'Weekday'
  AND EXTRACT(HOUR FROM td.hour) BETWEEN 7 AND 9;
```

### 2. 节假日模式识别
```sql
-- 按节假日类型统计流量
SELECT
  CASE
    WHEN h.is_free THEN 'holiday_free'
    WHEN h.holiday_date IS NOT NULL THEN 'holiday_nofree'
    WHEN td.weekday_weekend = 'Weekend' THEN 'weekend'
    ELSE 'workday'
  END as pattern_type,
  COUNT(*) as record_count,
  AVG(gf.flow) as avg_flow
FROM highway.gantry_flow gf
JOIN dim.dim_time_dimensions td
  ON DATE_TRUNC('hour', gf.timestamp) = td.hour
LEFT JOIN dim.dim_holidays h
  ON DATE(gf.timestamp) = h.holiday_date
GROUP BY pattern_type;
```

### 3. 路线-路段层级分析
```sql
-- 按路线-路段层级统计流量
SELECT rc.route_code, sn.section_name,
       COUNT(DISTINCT gf.gantry_id) as gantry_count,
       SUM(gf.flow) as total_flow
FROM dim.dim_route_codes rc
JOIN dim.dim_section_names sn ON rc.route_code = sn.route_code
JOIN dim.all_gantry_84 ag
  ON sn.route_code = ag.ROUTE_CODE
  AND sn.section_name = ag.SECTION_NAME
JOIN highway.gantry_flow gf ON ag.GANTRYID = gf.gantry_id
GROUP BY rc.route_code, sn.section_name
ORDER BY total_flow DESC;
```

### 4. 桩号区间聚合
```sql
-- 按10公里桩号区间聚合流量
SELECT dgs.ROUTE_CODE,
       FLOOR(dgs.GANTRY_STAKE / 10) * 10 as stake_range_start,
       FLOOR(dgs.GANTRY_STAKE / 10) * 10 + 10 as stake_range_end,
       COUNT(DISTINCT dgs.GANTRYID) as gantry_count,
       AVG(gf.flow) as avg_flow
FROM dim.dim_gantry_stakes dgs
JOIN highway.gantry_flow gf ON dgs.GANTRYID = gf.gantry_id
GROUP BY dgs.ROUTE_CODE, stake_range_start, stake_range_end
ORDER BY dgs.ROUTE_CODE, stake_range_start;
```

---

## 维度表维护

### 1. dim_holidays 更新流程
```sql
-- 每年需更新下一年的节假日数据
INSERT INTO dim.dim_holidays (holiday_date, holiday_name, is_free, is_workday)
VALUES
  ('2026-01-01', '元旦', false, false),
  ('2026-02-17', '春节', true, false),
  -- ... 其他节假日
ON CONFLICT (holiday_date) DO UPDATE
SET holiday_name = EXCLUDED.holiday_name,
    is_free = EXCLUDED.is_free,
    is_workday = EXCLUDED.is_workday;

-- 更新后重新生成 dim_time_dimensions
-- (需运行时间维度生成脚本)
```

### 2. 路线编码新增
```sql
-- 新增路线编码
INSERT INTO dim.dim_route_codes (route_code)
VALUES ('G4218')
ON CONFLICT DO NOTHING;

-- 新增路段名称
INSERT INTO dim.dim_section_names (route_code, section_name)
VALUES ('G4218', 'G4218雅康高速（雅安-康定段）');
```

### 3. 桩号数据校正
```sql
-- 批量更新标准桩号
UPDATE dim.dim_gantry_stakes dgs
SET GANTRY_STAKE = ag.corrected_stake
FROM (
  SELECT GANTRYID, GANTRY_STAKE as corrected_stake
  FROM dim.all_gantry_84
  WHERE is_active = true
) ag
WHERE dgs.GANTRYID = ag.GANTRYID;
```

---

## 数据质量监控

### 1. 时间维度完整性检查
```sql
-- 检查是否存在时间维度缺失
WITH date_range AS (
  SELECT generate_series('2024-01-01'::date, '2025-12-31'::date, '1 day'::interval) as check_date
)
SELECT dr.check_date
FROM date_range dr
LEFT JOIN dim.dim_time_dimensions td
  ON dr.check_date = td.day
WHERE td.day IS NULL;
```

### 2. 节假日数据验证
```sql
-- 检查节假日是否覆盖当前年度
SELECT EXTRACT(YEAR FROM holiday_date) as year,
       COUNT(*) as holiday_count,
       SUM(CASE WHEN is_free THEN 1 ELSE 0 END) as free_count
FROM dim.dim_holidays
GROUP BY year
ORDER BY year;
```

### 3. 编码标准化验证
```sql
-- 检查所有设施表中是否存在未标准化的路线编码
SELECT 'gantry' as source, DISTINCT ROUTE_CODE
FROM dim.all_gantry_84
WHERE ROUTE_CODE NOT IN (SELECT route_code FROM dim.dim_route_codes)
UNION
SELECT 'toll', DISTINCT ROUTE_CODE
FROM dim.all_toll_84
WHERE ROUTE_CODE NOT IN (SELECT route_code FROM dim.dim_route_codes);
```

---

## 注意事项

**维护责任**:
- dim_holidays: 每年12月更新下一年数据
- dim_time_dimensions: 节假日更新后重新生成
- dim_route_codes / dim_section_names: 新路线开通时更新
- dim_gantry_stakes: 门架调整时同步更新

**数据一致性**:
- 维度表更新后需验证关联表的数据完整性
- 禁止删除仍在使用的维度值
- 维度表主键不可变更

**性能优化**:
- 维度表数据量小，建议全表缓存
- 时间维度连接频繁，hour/day 字段建议建索引
- 路线编码、路段名称建议建唯一索引

---

**文档版本**: v1.0
**最后更新**: 2025-10-03
**维护者**: HOMDS 项目组
