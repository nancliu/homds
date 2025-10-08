# OD基准表v2 使用指南

**版本**: v0.7.0
**创建日期**: 2025-10-06
**状态**: ✅ 生产就绪

---

## 快速开始

### 查看Top-20 OD对

```sql
SELECT
    priority_rank,
    origin_id,
    destination_id,
    ROUND(total_flow, 0) as total_flow,
    distance_km,
    avg_travel_time
FROM highway.v_od_analysis_full
ORDER BY priority_rank
LIMIT 20;
```

### 检查数据状态

```sql
SELECT
    COUNT(*) as total_od_pairs,
    COUNT(CASE WHEN distance_km IS NOT NULL THEN 1 END) as with_distance,
    COUNT(CASE WHEN sumo_distance_km IS NOT NULL THEN 1 END) as with_sumo,
    ROUND(COUNT(CASE WHEN distance_km IS NOT NULL THEN 1 END) * 100.0 / COUNT(*), 1) || '%' as coverage
FROM highway.od_route_distance;
```

---

## 核心对象

### 1. 主表：highway.od_route_distance

**用途**: 存储Top-3000 OD对的距离信息

**字段**:
- `origin_id`, `destination_id` - OD对标识
- `priority_rank` - 流量排名（1=最高）
- `sumo_distance_km` - SUMO精确距离（待计算）
- `time_based_distance_km` - 通行时间反推距离（已完成）

**当前状态**: 3,000条记录，1.1 MB

### 2. 筛选视图：v_top3000_od_pairs

**用途**: 从baseline.baseflow_pattern_od筛选Top-3000 OD对

**筛选逻辑**:
```sql
-- 按总流量（SUM(mean)）降序排序，取前3000
-- Top-3000覆盖95.70%的总流量
```

### 3. 混合策略视图：v_od_distance_hybrid

**用途**: 优先使用SUMO距离，回退到通行时间法

```sql
SELECT
    origin_id,
    destination_id,
    COALESCE(sumo_distance_km, time_based_distance_km) as best_distance_km,
    distance_source  -- 'sumo' or 'time_based'
FROM highway.v_od_distance_hybrid;
```

### 4. 完整分析视图：v_od_analysis_full

**用途**: 整合流量、距离、拥堵指数

**关键字段**:
- `total_flow` - 总流量（SUM(mean)）
- `distance_km` - 最佳距离（混合策略）
- `avg_travel_time` - 平均通行时间（分钟）
- `congestion_index` - 拥堵指数（实际时间/自由流时间）

---

## 常用查询

### 按流量排序

```sql
SELECT * FROM highway.v_od_analysis_full
ORDER BY total_flow DESC
LIMIT 50;
```

### 拥堵分析

```sql
-- 拥堵最严重的OD对
SELECT
    priority_rank,
    origin_id,
    destination_id,
    distance_km,
    avg_travel_time,
    congestion_index
FROM highway.v_od_analysis_full
WHERE congestion_index IS NOT NULL
ORDER BY congestion_index DESC
LIMIT 20;
```

### 长距离OD对

```sql
SELECT * FROM highway.v_od_analysis_full
WHERE distance_km > 50
ORDER BY distance_km DESC;
```

### 组合条件筛选

```sql
SELECT * FROM highway.v_od_analysis_full
WHERE total_flow > 1000000    -- 流量>100万
  AND distance_km > 20        -- 距离>20km
  AND avg_travel_time > 10    -- 通行时间>10分钟
ORDER BY total_flow DESC;
```

---

## SUMO距离计算（可选）

### 前提条件

1. SUMO已安装（v1.24+）
2. Python环境配置完成

### 执行步骤

#### Step 1: 小规模测试

```bash
cd d:/projects/homds
python scripts/python/batch_calculate_sumo_routes.py --top 10 --verbose
```

**预期**: ~1分钟，成功率80-90%

#### Step 2: 分批计算

```bash
# Top-100 (5分钟)
python scripts/python/batch_calculate_sumo_routes.py --top 100

# Top-500 (25分钟)
python scripts/python/batch_calculate_sumo_routes.py --top 500

# Top-3000 (2.5小时，推荐夜间执行)
python scripts/python/batch_calculate_sumo_routes.py --top 3000 --batch-size 100
```

#### Step 3: 验证结果

```sql
-- SUMO覆盖率
SELECT
    COUNT(*) as total,
    COUNT(sumo_distance_km) as with_sumo,
    ROUND(COUNT(sumo_distance_km) * 100.0 / COUNT(*), 1) || '%' as sumo_coverage
FROM highway.od_route_distance;

-- SUMO vs 通行时间法对比
SELECT
    priority_rank,
    sumo_distance_km,
    time_based_distance_km as time_based_km,
    ROUND((time_based_km - sumo_distance_km) / NULLIF(sumo_distance_km, 0) * 100, 1) || '%' as diff_pct
FROM highway.v_od_distance_hybrid
WHERE sumo_distance_km IS NOT NULL
ORDER BY priority_rank
LIMIT 20;
```

---

## 数据更新

### 添加新OD对

```sql
-- 手动添加（流量排名3001+）
INSERT INTO highway.od_route_distance (
    origin_id,
    destination_id,
    priority_rank,
    is_top_3000
)
VALUES ('new_origin', 'new_dest', 3001, FALSE);

-- 计算距离
-- 方法1: 通行时间法（立即可用）
UPDATE highway.od_route_distance
SET time_based_distance_km = (
    SELECT ROUND((AVG(avg_travel_time) / 60.0) * 100, 2)
    FROM baseline.baseflow_pattern_od
    WHERE origin_id = 'new_origin' AND destination_id = 'new_dest'
)
WHERE origin_id = 'new_origin' AND destination_id = 'new_dest';

-- 方法2: SUMO精确距离（需要运行Python脚本）
```

### 重新计算Top-3000（季度任务）

```sql
-- 备份现有数据
CREATE TABLE highway.od_route_distance_backup AS
SELECT * FROM highway.od_route_distance;

-- 清空并重新初始化
TRUNCATE highway.od_route_distance;

-- 重新执行初始化脚本
\i sql/01_schema/20_initialize_top3000_od.sql
```

---

## 性能优化

### 索引状态

```sql
-- 查看现有索引
SELECT
    indexname,
    indexdef
FROM pg_indexes
WHERE tablename = 'od_route_distance';
```

**现有索引**:
- PRIMARY KEY (origin_id, destination_id)
- idx_od_distance_top3000 ON priority_rank WHERE is_top_3000 = TRUE
- idx_od_distance_sumo WHERE sumo_distance_km IS NOT NULL

### 查询优化建议

1. **使用视图**: 优先使用 `v_od_analysis_full`，已优化JOIN
2. **限制结果集**: 始终使用 `LIMIT` 或 `WHERE` 过滤
3. **避免全表扫描**: 利用 `priority_rank` 索引

```sql
-- ✅ 好的查询
SELECT * FROM highway.v_od_analysis_full
WHERE priority_rank <= 100;

-- ❌ 避免
SELECT * FROM highway.v_od_analysis_full;  -- 全表扫描
```

---

## 故障排查

### Q1: 视图返回空结果

**检查**:
```sql
SELECT COUNT(*) FROM highway.od_route_distance;
SELECT COUNT(*) FROM highway.v_top3000_od_pairs;
```

**解决**: 重新执行初始化脚本

### Q2: distance_km全部为NULL

**原因**: avg_travel_time缺失

**检查**:
```sql
SELECT
    COUNT(*) as total,
    COUNT(avg_travel_time) as with_time
FROM highway.v_top3000_od_pairs;
```

**解决**: 检查baseline.baseflow_pattern_od数据质量

### Q3: SUMO计算失败

**常见原因**:
- TAZ ID不存在于TAZ_6.add.xml
- 网络文件路径错误
- duarouter未安装

**检查**:
```bash
duarouter --version  # 确认SUMO已安装
python scripts/python/batch_calculate_sumo_routes.py --top 1 --verbose
```

---

## 相关文档

- [OD基准表v2实施方案](../../docs/05-执行记录/OD基准表v2实施方案-20251006.md)
- [OD基准表v2创建完成报告](../../docs/05-执行记录/OD基准表v2创建完成-20251006.md)
- [基于SUMO的OD路径计算方案](../../docs/05-执行记录/基于SUMO的OD路径计算方案-20251005.md)

---

**维护者**: HOMDS Development Team
**最后更新**: 2025-10-06
