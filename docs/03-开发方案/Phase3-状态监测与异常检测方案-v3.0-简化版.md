# Phase 3: 基准对比与异常检测系统（v3.0 精简版）

**文档版本**: v3.0 (MVP精简版)
**创建日期**: 2025-10-03
**适用版本**: HOMDS v0.6.0+
**状态**: 实施阶段
**工期**: 2周

---

## 📋 目录

1. [系统概述](#系统概述)
2. [Phase 3A MVP范围](#phase-3a-mvp范围)
3. [数据架构](#数据架构)
4. [核心算法](#核心算法)
5. [可视化设计](#可视化设计)
6. [实施计划](#实施计划)
7. [验收标准](#验收标准)
8. [Phase 3B+ 扩展计划](#phase-3b-扩展计划)

---

## 📊 系统概述

### 核心目标

基于Phase 2建立的**多批次多尺度基准体系**（14+批次×9张表×1.43M记录），构建**批次对比与异常检测系统**，实现：

1. **批次对比**：Week-over-Week 趋势分析（3个月历史）
2. **异常检测**：统计阈值法识别显著偏离
3. **多尺度下钻**：Network → Facility → Node → Edge（含Gantry门架级）
4. **可视化仪表板**：3个核心页面，交互式分析

**说明**：4层空间层级 + 2个专项维度（Tollsquare收费广场、OD起终点）

### 设计理念（务实路线）

**v3.0 变更原因**：

- ❌ **v2.0 问题**：范围过大（实时监测+预测+ML），与现有数据能力不匹配（无实时流）
- ✅ **v3.0 策略**：聚焦现有数据优势（14+批次历史基准），先完成MVP，再迭代扩展
- ✅ **时间调整**：7周 → 2周（Phase 3A）
- ✅ **技术简化**：纯SQL+HTML+ECharts，无需API服务器/React/ML模型

---

## 🎯 Phase 3A MVP范围

### 现有数据能力评估

**Phase 2 已完成数据准备**：

- ✅ **时间覆盖**：~3个月（2025-06-09 ~ 2025-08-03，14+批次可用）
- ✅ **空间层级**：4层（Edge/Node/Facility/Network）+ 2专项（Tollsquare/OD）
  - **Edge 层**：包含门架级数据（Gantry 是 Edge 的子集/监测点）
  - **专项维度**：Tollsquare（收费广场进出口）、OD（起终点对）
- ✅ **模式分类**：3种（workday/weekend/holiday_free）+ holiday_nofree（仅Tollsquare）
- ✅ **统计指标**：mean_flow, p50, p85, p95, stddev, sample_count
- ✅ **总数据量**：1.43M+ 条基准记录

**Phase 3A 核心功能**（基于现有数据）：

1. **多批次趋势分析**

   - 可视化3个月14+批次的流量演变
   - 识别长期趋势（增长/下降）
   - 识别季节性模式（夏季高峰）
   - 线性回归趋势拟合
2. **批次间对比**

   - Week-over-Week 变化率计算
   - 显著变化识别（±15%阈值）
   - 异常批次标记（如Week +3数据不完整）
   - Z-score标准化对比
3. **统计异常检测**

   - Z-score计算（基于14批次均值/标准差）
   - 5级分类：very_low/low/normal/high/very_high
   - 异常点高亮和汇总报告
   - 异常热点排名
4. **多尺度对比下钻**

   - 从路网层发现异常 → 下钻到设施层定位问题点
   - 下钻路径：Network → Facility → Node → Edge
   - 交互式表格+趋势图联动
   - 支持4层+2专项维度切换

### 不在 Phase 3A 范围

❌ **实时监测**（需5分钟级实时数据流，Phase 3B实现）
❌ **预测功能**（需ARIMA/ML模型，Phase 3C实现）
❌ **事件检测**（需实时上下游关联，Phase 3B实现）
❌ **决策建议生成**（需业务规则库，Phase 3C实现）

---

## 🗄️ 数据架构

### 3.1 新增表（2张，精简设计）

#### 表1: highway.batch_comparison（批次对比结果）

**用途**：存储任意两批次间的对比分析结果

```sql
CREATE TABLE highway.batch_comparison (
    comparison_id BIGSERIAL PRIMARY KEY,

    -- 批次信息
    current_batch_id VARCHAR(50) NOT NULL,
    baseline_batch_id VARCHAR(50) NOT NULL,  -- 参考批次（通常为前一周）

    -- 空间维度
    unit_type VARCHAR(20) NOT NULL,  -- edge/node/facility/network/tollsquare/od
    unit_id VARCHAR(100) NOT NULL,   -- Edge层包含门架级数据（gantry是edge的子集）

    -- 时间维度
    pattern_type VARCHAR(20) NOT NULL,  -- workday/weekend/holiday_free/holiday_nofree
    hour INTEGER NOT NULL CHECK (hour BETWEEN 0 AND 23),

    -- 当前批次指标
    current_mean_flow NUMERIC(10,2),
    current_p50_flow NUMERIC(10,2),
    current_p85_flow NUMERIC(10,2),
    current_p95_flow NUMERIC(10,2),

    -- 基准批次指标
    baseline_mean_flow NUMERIC(10,2),
    baseline_p50_flow NUMERIC(10,2),
    baseline_p85_flow NUMERIC(10,2),

    -- 对比指标
    flow_change_pct NUMERIC(8,2),  -- (current - baseline) / baseline * 100
    flow_change_abs NUMERIC(10,2),  -- current - baseline
    z_score NUMERIC(6,2),  -- 基于多批次历史计算

    -- 分类
    change_category VARCHAR(20),  -- very_low/low/normal/high/very_high
    is_significant BOOLEAN,  -- |change_pct| > 15% OR |z_score| > 2.0

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour)
);

CREATE INDEX idx_batch_comparison_unit ON highway.batch_comparison(unit_type, unit_id);
CREATE INDEX idx_batch_comparison_batch ON highway.batch_comparison(current_batch_id, baseline_batch_id);
CREATE INDEX idx_batch_comparison_significant ON highway.batch_comparison(is_significant) WHERE is_significant = TRUE;
```

**预估数据量**：

- 每对批次对比：~500k条记录（4层+2专项×约200单元均值×3模式×24小时）
- 13对相邻批次对比：~6.5M条记录

**说明**：

- Edge 层数据已包含门架级粒度（baseline_edge_hourly 表）
- Gantry 门架原始数据表（baseline_gantry_hourly）可作为 Edge 的细粒度参考
- Phase 3A 主要对比4个主层级，门架级详情可按需查询

#### 表2: highway.anomaly_summary（异常汇总表）

**用途**：汇总每个批次每个单元的异常状态

```sql
CREATE TABLE highway.anomaly_summary (
    summary_id BIGSERIAL PRIMARY KEY,

    -- 批次与单元
    batch_id VARCHAR(50) NOT NULL,
    unit_type VARCHAR(20) NOT NULL,
    unit_id VARCHAR(100) NOT NULL,

    -- 统计周期
    pattern_type VARCHAR(20),  -- NULL表示全模式汇总

    -- 异常统计
    total_hours INTEGER,  -- 总小时数（24或72/96）
    normal_hours INTEGER,  -- 正常小时数
    low_anomaly_hours INTEGER,  -- 偏低异常小时数
    high_anomaly_hours INTEGER,  -- 偏高异常小时数
    severe_anomaly_hours INTEGER,  -- 严重异常小时数（|z|>2.5）

    -- 关键指标
    max_positive_deviation_pct NUMERIC(8,2),  -- 最大正偏离
    max_negative_deviation_pct NUMERIC(8,2),  -- 最大负偏离
    max_z_score NUMERIC(6,2),
    min_z_score NUMERIC(6,2),

    -- 异常等级
    anomaly_level INTEGER CHECK (anomaly_level BETWEEN 0 AND 3),
    /*
     0 = 正常（异常小时数 < 10%）
     1 = 轻微异常（10%-25%）
     2 = 中度异常（25%-50%）
     3 = 严重异常（>50%）
    */

    -- 元数据
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    UNIQUE (batch_id, unit_type, unit_id, pattern_type)
);

CREATE INDEX idx_anomaly_summary_batch ON highway.anomaly_summary(batch_id);
CREATE INDEX idx_anomaly_summary_level ON highway.anomaly_summary(anomaly_level) WHERE anomaly_level >= 2;
```

**预估数据量**：

- 每批次：~5k条记录（5层×230单元×4模式）
- 14批次：~70k条记录

### 3.2 核心视图（4个）

#### 视图1: v_multibatch_trend（多批次趋势）

**用途**：聚合所有批次，提供每个单元的历史趋势统计

```sql
CREATE OR REPLACE VIEW highway.v_multibatch_trend AS
SELECT
    unit_type,
    unit_id,
    pattern_type,
    hour,

    -- 聚合所有批次
    COUNT(DISTINCT baseline_batch_id) as batch_count,
    AVG(mean_flow) as avg_mean_flow,
    STDDEV(mean_flow) as stddev_mean_flow,
    MIN(mean_flow) as min_mean_flow,
    MAX(mean_flow) as max_mean_flow,

    -- P50趋势
    AVG(p50_flow) as avg_p50_flow,
    MIN(p50_flow) as min_p50_flow,
    MAX(p50_flow) as max_p50_flow,

    -- P85/P95趋势
    AVG(p85_flow) as avg_p85_flow,
    AVG(p95_flow) as avg_p95_flow,

    -- 简化趋势（最新 vs 最早）
    (MAX(mean_flow) - MIN(mean_flow)) / NULLIF(MIN(mean_flow), 0) * 100 as trend_pct,

    -- 变异系数（CV）
    STDDEV(mean_flow) / NULLIF(AVG(mean_flow), 0) as coefficient_variation

FROM (
    -- 4个主层级
    SELECT 'edge', edge_id, baseline_batch_id, pattern_type, hour, mean_flow, p50_flow, p85_flow, p95_flow
    FROM highway.baseline_edge_hourly
    UNION ALL
    SELECT 'node', unit_id, baseline_batch_id, pattern_type, hour, mean_flow, p50_flow, p85_flow, p95_flow
    FROM highway.baseline_node_hourly
    UNION ALL
    SELECT 'facility', facility_id, baseline_batch_id, pattern_type, hour, mean_flow, p50_flow, p85_flow, p95_flow
    FROM highway.baseline_facility_hourly
    UNION ALL
    SELECT 'network', network_id, baseline_batch_id, pattern_type, hour, mean_flow, p50_flow, p85_flow, p95_flow
    FROM highway.baseline_network_hourly

    -- 可选：包含门架级详细数据（如需要）
    -- UNION ALL
    -- SELECT 'gantry', gantry_id, baseline_batch_id, pattern_type, hour, mean_flow, p50_flow, p85_flow, p95_flow
    -- FROM highway.baseline_gantry_hourly
) all_baselines
GROUP BY unit_type, unit_id, pattern_type, hour;
```

#### 视图2: v_batch_comparison_summary（批次对比摘要）

**用途**：汇总批次间对比的整体情况

```sql
CREATE OR REPLACE VIEW highway.v_batch_comparison_summary AS
SELECT
    current_batch_id,
    baseline_batch_id,
    unit_type,

    -- 整体统计
    COUNT(*) as total_comparisons,
    COUNT(*) FILTER (WHERE is_significant) as significant_count,
    ROUND(COUNT(*) FILTER (WHERE is_significant)::NUMERIC / COUNT(*) * 100, 2) as significant_pct,

    -- 变化方向统计
    COUNT(*) FILTER (WHERE change_category = 'very_high') as very_high_count,
    COUNT(*) FILTER (WHERE change_category = 'high') as high_count,
    COUNT(*) FILTER (WHERE change_category = 'normal') as normal_count,
    COUNT(*) FILTER (WHERE change_category = 'low') as low_count,
    COUNT(*) FILTER (WHERE change_category = 'very_low') as very_low_count,

    -- 平均变化
    AVG(flow_change_pct) as avg_change_pct,
    MAX(flow_change_pct) as max_increase_pct,
    MIN(flow_change_pct) as max_decrease_pct,
    AVG(ABS(flow_change_pct)) as avg_abs_change_pct

FROM highway.batch_comparison
GROUP BY current_batch_id, baseline_batch_id, unit_type;
```

#### 视图3: v_anomaly_hotspots（异常热点）

**用途**：识别需要关注的异常单元

```sql
CREATE OR REPLACE VIEW highway.v_anomaly_hotspots AS
SELECT
    batch_id,
    unit_type,
    unit_id,
    pattern_type,
    anomaly_level,
    severe_anomaly_hours,
    max_z_score,
    min_z_score,
    max_positive_deviation_pct,
    max_negative_deviation_pct,

    -- 异常评分（用于排序）
    (severe_anomaly_hours * 10 + high_anomaly_hours * 5 + low_anomaly_hours * 2) as anomaly_score

FROM highway.anomaly_summary
WHERE anomaly_level >= 1  -- 排除完全正常的单元
ORDER BY anomaly_score DESC, anomaly_level DESC;
```

#### 视图4: v_batch_metadata（批次元数据）

**用途**：提供批次基本信息和质量评估

```sql
CREATE OR REPLACE VIEW highway.v_batch_metadata AS
SELECT
    baseline_batch_id,
    MIN(created_at) as first_record_time,
    MAX(created_at) as last_record_time,

    -- 数据覆盖统计
    COUNT(DISTINCT gantry_id) as gantry_count,
    COUNT(DISTINCT CASE WHEN unit_type = 'edge' THEN unit_id END) as edge_count,
    COUNT(DISTINCT CASE WHEN unit_type = 'facility' THEN unit_id END) as facility_count,

    -- 数据质量
    COUNT(*) as total_records,
    AVG(sample_count) as avg_sample_count,
    COUNT(*) FILTER (WHERE sample_count = 0) as supplemented_records,

    -- 质量评分
    CASE
        WHEN COUNT(DISTINCT gantry_id) >= 225 AND AVG(sample_count) > 100 THEN 'High'
        WHEN COUNT(DISTINCT gantry_id) >= 200 AND AVG(sample_count) > 50 THEN 'Medium'
        ELSE 'Low'
    END as quality_rating

FROM (
    SELECT 'gantry' as unit_type, gantry_id, gantry_id as unit_id, baseline_batch_id, sample_count, created_at FROM highway.baseline_gantry_hourly
    UNION ALL
    SELECT 'edge', NULL, edge_id, baseline_batch_id, sample_count, created_at FROM highway.baseline_edge_hourly
    UNION ALL
    SELECT 'facility', NULL, facility_id, baseline_batch_id, sample_count, created_at FROM highway.baseline_facility_hourly
) all_data
GROUP BY baseline_batch_id;
```

---

## 🧠 核心算法

### 4.1 批次对比算法

**函数**: `highway.calculate_batch_comparison(p_current_batch, p_baseline_batch, p_layer DEFAULT 'all')`

**参数**：

- `p_current_batch`: 当前批次ID（如 '20250714_20250720'）
- `p_baseline_batch`: 参考批次ID（通常为前一周）
- `p_layer`: 可选层级过滤（'gantry'/'edge'/'node'/'facility'/'network'/'all'）

**返回**: TEXT（执行统计）

**实现逻辑**：

```sql
CREATE OR REPLACE FUNCTION highway.calculate_batch_comparison(
    p_current_batch VARCHAR,
    p_baseline_batch VARCHAR,
    p_layer VARCHAR DEFAULT 'all'
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_layer VARCHAR;
BEGIN
    -- 清理旧数据（如果重新计算）
    DELETE FROM highway.batch_comparison
    WHERE current_batch_id = p_current_batch
      AND baseline_batch_id = p_baseline_batch
      AND (p_layer = 'all' OR unit_type = p_layer);

    -- Step 1: 计算多批次历史统计（用于Z-score）
    CREATE TEMP TABLE IF NOT EXISTS temp_historical_stats AS
    SELECT
        unit_type, unit_id, pattern_type, hour,
        AVG(mean_flow) as hist_mean,
        STDDEV(mean_flow) as hist_stddev,
        COUNT(*) as hist_batch_count
    FROM (
        SELECT 'gantry' as unit_type, gantry_id as unit_id, baseline_batch_id, pattern_type, hour, mean_flow
        FROM highway.baseline_gantry_hourly
        WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)
          AND (p_layer = 'all' OR 'gantry' = p_layer)
        UNION ALL
        SELECT 'edge', edge_id, baseline_batch_id, pattern_type, hour, mean_flow
        FROM highway.baseline_edge_hourly
        WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)
          AND (p_layer = 'all' OR 'edge' = p_layer)
        UNION ALL
        SELECT 'node', unit_id, baseline_batch_id, pattern_type, hour, mean_flow
        FROM highway.baseline_node_hourly
        WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)
          AND (p_layer = 'all' OR 'node' = p_layer)
        UNION ALL
        SELECT 'facility', facility_id, baseline_batch_id, pattern_type, hour, mean_flow
        FROM highway.baseline_facility_hourly
        WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)
          AND (p_layer = 'all' OR 'facility' = p_layer)
        UNION ALL
        SELECT 'network', network_id, baseline_batch_id, pattern_type, hour, mean_flow
        FROM highway.baseline_network_hourly
        WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)
          AND (p_layer = 'all' OR 'network' = p_layer)
    ) all_hist
    GROUP BY unit_type, unit_id, pattern_type, hour;

    CREATE INDEX IF NOT EXISTS idx_temp_hist_stats ON temp_historical_stats(unit_type, unit_id, pattern_type, hour);

    -- Step 2: 批量插入对比结果
    WITH current_data AS (
        -- 4个主层级（不包含gantry，gantry数据已聚合到edge层）
        SELECT 'edge', edge_id, pattern_type, hour, mean_flow, p50_flow, p85_flow, p95_flow
        FROM highway.baseline_edge_hourly
        WHERE baseline_batch_id = p_current_batch AND (p_layer = 'all' OR 'edge' = p_layer)
        UNION ALL
        SELECT 'node', unit_id, pattern_type, hour, mean_flow, p50_flow, p85_flow, p95_flow
        FROM highway.baseline_node_hourly
        WHERE baseline_batch_id = p_current_batch AND (p_layer = 'all' OR 'node' = p_layer)
        UNION ALL
        SELECT 'facility', facility_id, pattern_type, hour, mean_flow, p50_flow, p85_flow, p95_flow
        FROM highway.baseline_facility_hourly
        WHERE baseline_batch_id = p_current_batch AND (p_layer = 'all' OR 'facility' = p_layer)
        UNION ALL
        SELECT 'network', network_id, pattern_type, hour, mean_flow, p50_flow, p85_flow, p95_flow
        FROM highway.baseline_network_hourly
        WHERE baseline_batch_id = p_current_batch AND (p_layer = 'all' OR 'network' = p_layer)
    ),
    baseline_data AS (
        SELECT 'edge', edge_id, pattern_type, hour, mean_flow, p50_flow, p85_flow
        FROM highway.baseline_edge_hourly
        WHERE baseline_batch_id = p_baseline_batch AND (p_layer = 'all' OR 'edge' = p_layer)
        UNION ALL
        SELECT 'node', unit_id, pattern_type, hour, mean_flow, p50_flow, p85_flow
        FROM highway.baseline_node_hourly
        WHERE baseline_batch_id = p_baseline_batch AND (p_layer = 'all' OR 'node' = p_layer)
        UNION ALL
        SELECT 'facility', facility_id, pattern_type, hour, mean_flow, p50_flow, p85_flow
        FROM highway.baseline_facility_hourly
        WHERE baseline_batch_id = p_baseline_batch AND (p_layer = 'all' OR 'facility' = p_layer)
        UNION ALL
        SELECT 'network', network_id, pattern_type, hour, mean_flow, p50_flow, p85_flow
        FROM highway.baseline_network_hourly
        WHERE baseline_batch_id = p_baseline_batch AND (p_layer = 'all' OR 'network' = p_layer)
    ),

    -- 注意：如需门架级详细对比，可单独查询 baseline_gantry_hourly 表
    comparisons AS (
        SELECT
            p_current_batch as current_batch_id,
            p_baseline_batch as baseline_batch_id,
            c.unit_type,
            c.unit_id,
            c.pattern_type,
            c.hour,

            -- 当前批次
            c.mean_flow as current_mean_flow,
            c.p50_flow as current_p50_flow,
            c.p85_flow as current_p85_flow,
            c.p95_flow as current_p95_flow,

            -- 基准批次
            b.mean_flow as baseline_mean_flow,
            b.p50_flow as baseline_p50_flow,
            b.p85_flow as baseline_p85_flow,

            -- 变化量
            c.mean_flow - b.mean_flow as flow_change_abs,

            -- 变化百分比
            CASE WHEN b.mean_flow > 0
                THEN (c.mean_flow - b.mean_flow) / b.mean_flow * 100
                ELSE NULL
            END as flow_change_pct,

            -- Z-score（基于历史多批次）
            CASE WHEN h.hist_stddev > 0
                THEN (c.mean_flow - h.hist_mean) / h.hist_stddev
                ELSE 0
            END as z_score

        FROM current_data c
        LEFT JOIN baseline_data b USING (unit_type, unit_id, pattern_type, hour)
        LEFT JOIN temp_historical_stats h USING (unit_type, unit_id, pattern_type, hour)
    )
    INSERT INTO highway.batch_comparison (
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,
        change_category, is_significant
    )
    SELECT
        current_batch_id, baseline_batch_id, unit_type, unit_id, pattern_type, hour,
        current_mean_flow, current_p50_flow, current_p85_flow, current_p95_flow,
        baseline_mean_flow, baseline_p50_flow, baseline_p85_flow,
        flow_change_pct, flow_change_abs, z_score,

        -- 分类
        CASE
            WHEN z_score > 2.5 THEN 'very_high'
            WHEN z_score > 1.5 THEN 'high'
            WHEN z_score < -2.5 THEN 'very_low'
            WHEN z_score < -1.5 THEN 'low'
            ELSE 'normal'
        END as change_category,

        -- 显著性判定
        (ABS(flow_change_pct) > 15 OR ABS(z_score) > 2.0) as is_significant

    FROM comparisons
    WHERE baseline_mean_flow IS NOT NULL;  -- 排除基准批次缺失的记录

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    -- 清理临时表
    DROP TABLE IF EXISTS temp_historical_stats;

    RETURN format('Batch comparison completed: %s records inserted in %s seconds',
                  v_inserted_count,
                  EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);
END;
$$ LANGUAGE plpgsql;
```

**性能优化**：

- 使用临时表物化historical_stats（避免重复计算）
- 单次UNION ALL + 批量INSERT（减少IO）
- 索引优化JOIN操作
- 可选层级过滤（减少数据量）

**调用示例**：

```sql
-- 对比相邻两周（所有4层）
SELECT highway.calculate_batch_comparison('20250616_20250713', '20250609_20250706');

-- 仅对比Edge层
SELECT highway.calculate_batch_comparison('20250616_20250713', '20250609_20250706', 'edge');

-- 仅对比Network层（最快）
SELECT highway.calculate_batch_comparison('20250616_20250713', '20250609_20250706', 'network');
```

### 4.2 异常汇总算法

**函数**: `highway.calculate_anomaly_summary(p_batch_id, p_baseline_batch DEFAULT NULL)`

**参数**：

- `p_batch_id`: 目标批次ID
- `p_baseline_batch`: 可选，指定参考批次（默认使用前一周）

**返回**: TEXT

**实现逻辑**：

```sql
CREATE OR REPLACE FUNCTION highway.calculate_anomaly_summary(
    p_batch_id VARCHAR,
    p_baseline_batch VARCHAR DEFAULT NULL
)
RETURNS TEXT AS $$
DECLARE
    v_start_time TIMESTAMP := clock_timestamp();
    v_inserted_count INTEGER := 0;
    v_used_baseline VARCHAR;
BEGIN
    -- 自动选择前一周作为基准（如果未指定）
    IF p_baseline_batch IS NULL THEN
        SELECT baseline_batch_id INTO v_used_baseline
        FROM highway.baseline_metadata
        WHERE baseline_batch_id < p_batch_id
        ORDER BY baseline_batch_id DESC
        LIMIT 1;

        IF v_used_baseline IS NULL THEN
            RAISE EXCEPTION 'No baseline batch found before %', p_batch_id;
        END IF;
    ELSE
        v_used_baseline := p_baseline_batch;
    END IF;

    -- 确保已计算批次对比
    IF NOT EXISTS (
        SELECT 1 FROM highway.batch_comparison
        WHERE current_batch_id = p_batch_id AND baseline_batch_id = v_used_baseline
        LIMIT 1
    ) THEN
        RAISE EXCEPTION 'Batch comparison not found. Run calculate_batch_comparison() first.';
    END IF;

    -- 清理旧汇总
    DELETE FROM highway.anomaly_summary WHERE batch_id = p_batch_id;

    -- 生成汇总
    INSERT INTO highway.anomaly_summary (
        batch_id, unit_type, unit_id, pattern_type,
        total_hours, normal_hours, low_anomaly_hours, high_anomaly_hours, severe_anomaly_hours,
        max_positive_deviation_pct, max_negative_deviation_pct,
        max_z_score, min_z_score,
        anomaly_level
    )
    SELECT
        p_batch_id,
        unit_type,
        unit_id,
        pattern_type,

        COUNT(*) as total_hours,
        COUNT(*) FILTER (WHERE change_category = 'normal') as normal_hours,
        COUNT(*) FILTER (WHERE change_category IN ('low', 'very_low')) as low_anomaly_hours,
        COUNT(*) FILTER (WHERE change_category IN ('high', 'very_high')) as high_anomaly_hours,
        COUNT(*) FILTER (WHERE ABS(z_score) > 2.5) as severe_anomaly_hours,

        MAX(flow_change_pct) FILTER (WHERE flow_change_pct > 0) as max_positive_deviation_pct,
        MIN(flow_change_pct) FILTER (WHERE flow_change_pct < 0) as max_negative_deviation_pct,
        MAX(z_score) as max_z_score,
        MIN(z_score) as min_z_score,

        -- 异常等级判定
        CASE
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.5 THEN 3
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.25 THEN 2
            WHEN COUNT(*) FILTER (WHERE change_category != 'normal')::NUMERIC / COUNT(*) > 0.1 THEN 1
            ELSE 0
        END as anomaly_level

    FROM highway.batch_comparison
    WHERE current_batch_id = p_batch_id
      AND baseline_batch_id = v_used_baseline
    GROUP BY unit_type, unit_id, pattern_type;

    GET DIAGNOSTICS v_inserted_count = ROW_COUNT;

    RETURN format('Anomaly summary completed: %s units analyzed, baseline=%s, time=%ss',
                  v_inserted_count,
                  v_used_baseline,
                  EXTRACT(EPOCH FROM (clock_timestamp() - v_start_time))::INTEGER);
END;
$$ LANGUAGE plpgsql;
```

**调用示例**：

```sql
-- 自动选择前一周作为基准
SELECT highway.calculate_anomaly_summary('20250616_20250713');

-- 指定基准周
SELECT highway.calculate_anomaly_summary('20250616_20250713', '20250609_20250706');
```

### 4.3 批量批次对比（便捷函数）

**函数**: `highway.calculate_all_batch_comparisons()`

**用途**：自动对比所有相邻批次

```sql
CREATE OR REPLACE FUNCTION highway.calculate_all_batch_comparisons()
RETURNS TABLE (
    batch_pair TEXT,
    status TEXT,
    message TEXT
) AS $$
DECLARE
    v_batch_pair RECORD;
    v_result TEXT;
BEGIN
    FOR v_batch_pair IN
        SELECT
            baseline_batch_id as current_batch,
            LAG(baseline_batch_id) OVER (ORDER BY baseline_batch_id) as baseline_batch
        FROM (SELECT DISTINCT baseline_batch_id FROM highway.baseline_metadata ORDER BY baseline_batch_id) batches
    LOOP
        IF v_batch_pair.baseline_batch IS NOT NULL THEN
            BEGIN
                v_result := highway.calculate_batch_comparison(
                    v_batch_pair.current_batch,
                    v_batch_pair.baseline_batch
                );

                -- 生成异常汇总
                v_result := v_result || '; ' || highway.calculate_anomaly_summary(
                    v_batch_pair.current_batch,
                    v_batch_pair.baseline_batch
                );

                RETURN QUERY SELECT
                    v_batch_pair.current_batch || ' vs ' || v_batch_pair.baseline_batch,
                    'SUCCESS'::TEXT,
                    v_result;

            EXCEPTION WHEN OTHERS THEN
                RETURN QUERY SELECT
                    v_batch_pair.current_batch || ' vs ' || v_batch_pair.baseline_batch,
                    'ERROR'::TEXT,
                    SQLERRM;
            END;
        END IF;
    END LOOP;

    RETURN;
END;
$$ LANGUAGE plpgsql;
```

**调用示例**：

```sql
-- 一键计算所有相邻批次对比
SELECT * FROM highway.calculate_all_batch_comparisons();
```

---

## 🎨 可视化设计

### 5.1 页面1: 批次趋势总览

**文件**: `output/reports/phase3_batch_trends.html`

**功能**：

- 展示14+批次的流量演变趋势
- 支持多维度切换（层级/模式/时段）
- 显著变化点高亮

**布局**：

```
┌──────────────────────────────────────────────────────────────┐
│ 📊 G4202 多批次趋势分析 (14 Batches, Jun-Aug 2025)           │
├──────────────────────────────────────────────────────────────┤
│ [选择器] 层级: Network▼  模式: Workday▼  小时: 08:00▼        │
├──────────────────────────────────────────────────────────────┤
│                                                              │
│ [ECharts折线图] 14批次流量趋势                                │
│   Y轴: 流量 (veh/hour)                                       │
│   X轴: 批次日期                                              │
│   系列:                                                      │
│     ━━ Mean Flow (实际值)                                    │
│     ─ ─ P50 (中位数)                                         │
│     ─ ─ P85 (高峰基准)                                       │
│     ···· P95 (极端峰值)                                      │
│   标注:                                                      │
│     ● 显著增长点（+15%）                                     │
│     ○ 显著下降点（-15%）                                     │
│     ⚠ 数据质量异常                                           │
│                                                              │
├──────────────────────────────────────────────────────────────┤
│ [统计卡片区]                                                  │
│  ┌──────────┬──────────┬──────────┬──────────┐              │
│  │ 平均流量  │ 增长趋势  │ 变异系数  │ 批次数   │              │
│  │ 85.2     │ +8.5%    │ 0.12     │ 14       │              │
│  │ veh/h    │ (线性)   │ (稳定)   │ weeks    │              │
│  └──────────┴──────────┴──────────┴──────────┘              │
│                                                              │
├──────────────────────────────────────────────────────────────┤
│ [热力图] 24小时×14批次流量分布                                │
│   颜色编码: 绿(低) → 黄(中) → 红(高)                          │
│   点击单元格显示详情                                          │
└──────────────────────────────────────────────────────────────┘
```

**数据查询**（嵌入JS）：

```javascript
fetch('/api/phase3/trend?unit_type=network&unit_id=G4202&pattern=workday&hour=8')
  .then(res => res.json())
  .then(data => {
    // data = [{batch_id, mean_flow, p50, p85, p95}, ...]
    renderTrendChart(data);
  });
```

### 5.2 页面2: 批次对比详情

**文件**: `output/reports/phase3_batch_comparison.html`

**功能**：

- 对比任意两个批次
- 多尺度下钻（点击表格行下钻到下层）
- 异常热点排名

**布局**：

```
┌──────────────────────────────────────────────────────────────┐
│ 🔍 批次对比分析                                               │
├──────────────────────────────────────────────────────────────┤
│ [选择器]                                                      │
│   当前批次: 20250714_20250720 ▼                              │
│   基准批次: 20250609_20250706 ▼                              │
│   层级: Network ▼                                            │
├──────────────────────────────────────────────────────────────┤
│ [对比摘要卡片]                                                │
│  ┌──────────────┬──────────────┬──────────────┐             │
│  │ 总对比数     │ 显著变化数   │ 显著变化率   │             │
│  │ 360          │ 45           │ 12.5%        │             │
│  └──────────────┴──────────────┴──────────────┘             │
│                                                              │
│  ┌───────────────────────────────────────────┐              │
│  │ 变化分布:                                  │              │
│  │  ■ Very High (8)  ■ High (15)            │              │
│  │  ■ Normal (312)   ■ Low (18)  ■ Very Low (7)           │
│  └───────────────────────────────────────────┘              │
│                                                              │
├──────────────────────────────────────────────────────────────┤
│ [对比表格] - 可排序、可下钻                                   │
│ ┌────┬─────────┬───────┬───────┬────────┬──────┬──────┐    │
│ │ #  │ Unit ID │ 当前  │ 基准  │ 变化%  │ Z分  │ 等级 │    │
│ ├────┼─────────┼───────┼───────┼────────┼──────┼──────┤    │
│ │ 1  │ G4202   │ 1850  │ 1200  │ +54.2% │ 3.2  │ 🔴VH │ ← 点击下钻到Facility层
│ │ 2  │ G5      │  980  │ 1050  │  -6.7% │-0.8  │ 🟢N  │    │
│ │ 3  │ G76     │  450  │  420  │  +7.1% │ 0.5  │ 🟢N  │    │
│ └────┴─────────┴───────┴───────┴────────┴──────┴──────┘    │
│                                                              │
│ [下钻面包屑] Network > G4202 > 成都北收费站 > Node_N123 > Edge_E456 │
│                                                              │
├──────────────────────────────────────────────────────────────┤
│ [异常热点列表] Top 10                                         │
│ ┌────┬─────────────────┬──────┬────────┬──────┐            │
│ │ 1  │ 成都北收费站     │ 🔴 3 │ +54.2% │  45  │            │
│ │ 2  │ 德阳收费站       │ 🟠 2 │ +28.5% │  38  │            │
│ │ 3  │ Edge_G4202_K85  │ 🟠 2 │ -32.1% │  35  │            │
│ └────┴─────────────────┴──────┴────────┴──────┘            │
│     单元名称            异常等级  最大偏离  异常评分           │
└──────────────────────────────────────────────────────────────┘
```

**交互逻辑**：

1. 点击表格行 → 下钻到下一层级（Network → Facility → Node → Edge → Gantry）
2. 面包屑导航支持返回上层
3. 鼠标悬停显示详细tooltip（包含P50/P85/P95对比）

### 5.3 页面3: 异常监控仪表板

**文件**: `output/reports/phase3_anomaly_dashboard.html`

**功能**：

- 实时展示最新批次的异常情况
- 异常单元地图可视化（如有GIS数据）
- 异常趋势分析

**布局**：

```
┌──────────────────────────────────────────────────────────────┐
│ ⚠️ 异常监控仪表板                                             │
├──────────────────────────────────────────────────────────────┤
│ [批次选择] 最新批次: 20250728_20250803 ▼                      │
│ [刷新] 最后更新: 2025-10-03 14:35                            │
├──────────────────────────────────────────────────────────────┤
│ [异常统计卡片]                                                │
│  ┌──────────┬──────────┬──────────┬──────────┐              │
│  │ 严重异常  │ 中度异常  │ 轻微异常  │ 正常单元 │              │
│  │ 🔴 3     │ 🟠 12    │ 🟡 25    │ 🟢 1850  │              │
│  │ (0.2%)   │ (0.6%)   │ (1.3%)   │ (97.9%)  │              │
│  └──────────┴──────────┴──────────┴──────────┘              │
│                                                              │
├──────────────────────────────────────────────────────────────┤
│ [地图可视化] G4202路网                                         │
│   ● 门架/收费站点位                                           │
│   颜色编码:                                                   │
│     🔴 红色 - 严重异常 (anomaly_level=3)                      │
│     🟠 橙色 - 中度异常 (anomaly_level=2)                      │
│     🟡 黄色 - 轻微异常 (anomaly_level=1)                      │
│     🟢 绿色 - 正常 (anomaly_level=0)                          │
│   点击点位显示详情弹窗                                         │
│                                                              │
├──────────────────────────────────────────────────────────────┤
│ [异常单元列表] - 按异常评分排序                               │
│ ┌───┬────────────┬─────┬────────┬──────┬─────┬──────┐      │
│ │#  │ 单元名称   │层级 │等级    │评分  │异常时│操作  │      │
│ ├───┼────────────┼─────┼────────┼──────┼─────┼──────┤      │
│ │1  │成都北收费站│Fac  │🔴 严重 │  95  │ 18h │[详情]│      │
│ │2  │德阳收费站  │Fac  │🟠 中度 │  72  │ 12h │[详情]│      │
│ │3  │G4202_E85   │Edge │🟠 中度 │  68  │ 14h │[详情]│      │
│ └───┴────────────┴─────┴────────┴──────┴─────┴──────┘      │
│                                                              │
│ [导出] 📥 导出异常报告 (CSV / PDF)                            │
└──────────────────────────────────────────────────────────────┘
```

**详情弹窗**（点击单元）：

```
┌─────────────────────────────────────────────┐
│ 📍 成都北收费站 (G4202_Toll_001)             │
├─────────────────────────────────────────────┤
│ 异常等级: 🔴 严重 (Level 3)                  │
│ 异常评分: 95 / 100                          │
│                                             │
│ 统计信息:                                    │
│   总时段数: 72 (3模式 × 24小时)              │
│   正常: 54 (75%)                            │
│   异常: 18 (25%)                            │
│     - 严重异常: 5                           │
│     - 偏高异常: 8                           │
│     - 偏低异常: 5                           │
│                                             │
│ 最大偏离:                                    │
│   正偏离: +54.2% (工作日 08:00)             │
│   负偏离: -28.5% (周末 15:00)               │
│   最大Z分: 3.2                              │
│   最小Z分: -2.8                             │
│                                             │
│ [查看24小时趋势图]  [对比历史批次]          │
└─────────────────────────────────────────────┘
```

---

## 🛠️ 实施计划

### Week 1: 数据层与算法（5天）

#### Day 1-2: 表结构与视图

**任务**：

- [X] 创建 `highway.batch_comparison` 表
- [X] 创建 `highway.anomaly_summary` 表
- [X] 创建 4个核心视图
- [X] 编写表结构SQL脚本

**交付物**：

- `sql/01_schema/11_create_phase3_tables.sql`
- `sql/01_schema/12_create_phase3_views.sql`

**验证**：

```sql
-- 验证表存在
\dt highway.batch_comparison
\dt highway.anomaly_summary

-- 验证视图可用
SELECT * FROM highway.v_batch_metadata LIMIT 5;
```

#### Day 3-4: 核心函数

**任务**：

- [x] 实现 `calculate_batch_comparison()` 函数（4层版本）
- [x] 实现 `calculate_anomaly_summary()` 函数（4层版本）
- [x] 实现 `calculate_all_batch_comparisons()` 便捷函数
- [x] 单元测试（测试3对批次）

**交付物**：

- `sql/01_schema/13_create_phase3_functions.sql` ✅
- `sql/01_schema/14_create_batch_processing_functions.sql` ✅
- `sql/99_maintenance/test_phase3_functions.sql` ✅

**验证**：

```sql
-- 测试单次对比
SELECT highway.calculate_batch_comparison('20250616_20250713', '20250609_20250706', 'network');

-- 验证结果
SELECT COUNT(*), change_category, is_significant
FROM highway.batch_comparison
WHERE current_batch_id = '20250616_20250713'
GROUP BY change_category, is_significant;
```

#### Day 5: 批量计算与优化

**任务**：

- [x] 运行 `calculate_all_batch_comparisons()`，计算13对相邻批次
- [x] 性能测试（目标：单对批次<60秒）
- [x] 优化慢查询（如需要）
- [x] 生成异常汇总数据

**交付物**：

- 完整的 `batch_comparison` 表（550k记录，213MB）✅
- 完整的 `anomaly_summary` 表（23k记录，7.4MB）✅
- Phase3A-Day5批量处理完成报告 ✅

**验证**：

```sql
-- 验证数据量
SELECT
    COUNT(*) as total_comparisons,
    COUNT(DISTINCT current_batch_id) as batch_count,
    COUNT(DISTINCT unit_type) as layer_count
FROM highway.batch_comparison;
-- Expected: ~5M, 13, 4 (edge/node/facility/network)

-- 验证异常汇总
SELECT anomaly_level, COUNT(*)
FROM highway.anomaly_summary
GROUP BY anomaly_level
ORDER BY anomaly_level DESC;
```

---

### Week 2: 可视化与集成（5天）

#### Day 6-7: 页面开发

**任务**：

- [ ] 开发页面1: 批次趋势总览
  - HTML结构 + ECharts折线图
  - 下拉选择器（层级/模式/小时）
  - 统计卡片
  - 热力图
- [ ] 开发页面2: 批次对比详情
  - 对比表格（可排序）
  - 下钻导航
  - 异常热点列表

**技术栈**：

- HTML5 + CSS3 (Bootstrap 5)
- ECharts 5.x
- 数据源：嵌入式SQL查询结果（通过psql导出JSON）

**交付物**：

- `output/reports/phase3_batch_trends.html`
- `output/reports/phase3_batch_comparison.html`

#### Day 8: 异常监控仪表板

**任务**：

- [ ] 开发页面3: 异常监控仪表板
  - 异常统计卡片
  - 异常单元列表
  - 详情弹窗
  - （可选）地图可视化（如有GIS数据）

**交付物**：

- `output/reports/phase3_anomaly_dashboard.html`

#### Day 9: 集成与联调

**任务**：

- [ ] 集成3个页面到统一仪表板入口
  - 更新 `web/dashboard.html`，新增 "Phase 3" Tab
- [ ] 数据导出功能
  - 批量导出CSV（批次对比结果）
  - PDF报告生成（异常汇总）
- [ ] 跨页面导航优化
  - 页面1 → 页面2（点击批次）
  - 页面2 → 页面3（点击异常单元）

**交付物**：

- 更新后的 `web/dashboard.html`
- 导出脚本 `scripts/powershell/export_phase3_data.ps1`

#### Day 10: 测试、文档与交付

**任务**：

- [ ] 端到端测试
  - 浏览器兼容性测试（Chrome/Edge/Firefox）
  - 响应式布局测试（1920×1080 / 1366×768）
  - 数据准确性验证（抽样对比SQL结果）
- [ ] 性能测试
  - 页面加载时间（目标<3秒）
  - 图表渲染性能（目标<500ms）
- [ ] 文档编写
  - 用户操作手册
  - 开发者文档（函数API、表结构说明）
  - 执行总结报告

**交付物**：

- `docs/05-执行记录/Phase3A-执行总结.md`
- `docs/04-用户手册/Phase3-可视化使用指南.md`
- `docs/03-开发方案/Phase3-API文档.md`

---

### 时间估算

| 阶段           | 任务     | 预计时间       | 关键里程碑                 |
| -------------- | -------- | -------------- | -------------------------- |
| Week 1         | 数据层   | 2天            | 表+视图创建完成            |
| Week 1         | 算法层   | 2天            | 核心函数测试通过           |
| Week 1         | 批量计算 | 1天            | 6.5M记录生成完成           |
| Week 2         | 可视化   | 3天            | 3个页面开发完成            |
| Week 2         | 集成测试 | 2天            | 端到端测试通过             |
| **总计** |          | **10天** | **Phase 3A MVP交付** |

---

## ✅ 验收标准

### 功能验收（必须）

1. **批次对比功能**

   - ✅ 支持任意两批次对比
   - ✅ 计算flow_change_pct, z_score准确
   - ✅ 5级分类逻辑正确
   - ✅ 13对相邻批次全部计算完成
2. **异常检测功能**

   - ✅ 异常等级判定准确（0-3级）
   - ✅ 异常热点排名合理
   - ✅ Z-score基于多批次历史计算正确
3. **可视化功能**

   - ✅ 3个页面全部可访问
   - ✅ 趋势图正确显示14批次数据
   - ✅ 下钻导航功能正常
   - ✅ 异常点高亮有效
4. **数据准确性**

   - ✅ 抽样验证：10个单元×3模式，对比SQL计算结果误差<1%
   - ✅ 批次覆盖：14批次全部包含
   - ✅ 数据完整性：batch_comparison表主键无重复

### 性能验收（必须）

1. **计算性能**

   - ✅ 单对批次对比：<60秒（5层全计算）
   - ✅ 单对批次对比（单层）：<15秒
   - ✅ 异常汇总生成：<10秒
2. **查询性能**

   - ✅ 视图查询：<5秒（v_multibatch_trend单层）
   - ✅ 批次对比查询：<3秒（单批次×单层）
3. **可视化性能**

   - ✅ 页面加载：<3秒（包含数据请求）
   - ✅ 图表渲染：<500ms（14批次×24小时数据点）
   - ✅ 表格排序/筛选：<200ms

### 可用性验收（必须）

1. **易用性**

   - ✅ 普通用户5分钟理解页面布局
   - ✅ 下拉选择器响应灵敏
   - ✅ 表格可排序、可筛选
   - ✅ Tooltip提示信息完整
2. **文档完整性**

   - ✅ 用户手册包含操作截图
   - ✅ 开发者文档包含函数签名和示例
   - ✅ 执行总结包含关键发现

### 专业性验收（可选，Phase 3B+）

⏸️ **符合FHWA标准**（Phase 3B实现）
⏸️ **实时监测能力**（需实时数据流）
⏸️ **预测功能**（需ARIMA/ML模型）
⏸️ **告警推送**（需集成通知系统）

---

## 🚀 Phase 3B+ 扩展计划

### Phase 3B: 实时监测接入（4周）

**前提条件**：

- 获取5分钟级实时流量数据接口
- 或从DWD周流量表增量导入最新周数据

**核心功能**：

1. **实时数据采集**

   - 5分钟级数据ETL流程
   - 增量导入到 `highway.realtime_flow` 表
2. **实时对比**

   - 当前流量 vs 最新基准批次
   - 实时异常检测
   - 自动告警触发
3. **可视化升级**

   - 实时仪表板（自动刷新）
   - 实时趋势曲线（最近2小时）
   - 告警消息推送

### Phase 3C: 预测分析（6周）

**前提条件**：

- 14+批次历史数据（已满足）
- Python环境（statsmodels/sklearn）

**核心功能**：

1. **短期预测（ARIMA）**

   - 未来15/30/60分钟流量预测
   - 置信区间计算
2. **模式匹配预测**

   - 识别相似历史模式
   - 基于历史模式预测未来趋势
3. **拥堵预测**

   - 预测未来2小时可能拥堵路段
   - 预警提前量≥30分钟

### Phase 3D: 决策支持（4周）

**核心功能**：

1. **优化建议生成**

   - 基于规则库自动生成建议
   - 示例："建议开放应急车道缓解拥堵"
2. **应急预案匹配**

   - 异常场景 → 预案库匹配
   - 历史处置效果评估
3. **效果评估**

   - 干预前后对比
   - ROI分析

---

## 📚 参考资料

1. **PostgreSQL Documentation**

   - Window Functions (REGR_SLOPE, REGR_R2)
   - Aggregate Functions (STDDEV, AVG, FILTER)
2. **ECharts Documentation**

   - 折线图（Line Chart）
   - 热力图（Heatmap）
   - 表格组件（Grid Component）
3. **交通工程标准**

   - Highway Capacity Manual (HCM) 2010
   - FHWA Traffic Monitoring Guide
4. **Phase 2执行记录**

   - Phase 2 多批次导入完成报告
   - Phase 2C OD导入完成总结

---

**文档维护**: Claude Code
**最后更新**: 2025-10-03
**版本历史**:

- v1.0 (初始版本，范围过大)
- v2.0 (专业级优化，实时监测+预测)
- v3.0 (精简MVP，聚焦批次对比) ← 当前版本

**状态**: ✅ **准备实施 Phase 3A**
