# Phase 3: 基准对比与异常检测系统（精简版）

**文档版本**: v3.0 (MVP精简版)
**创建日期**: 2025-10-03
**最后修订**: 2025-10-03
**适用版本**: HOMDS v0.6.0+
**状态**: 实施阶段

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

基于Phase 2建立的**多批次多尺度基准体系**（5批次×9张表×1.43M记录），构建**批次对比与异常检测系统**，实现：

1. **批次对比**：Week-over-Week 趋势分析
2. **异常检测**：统计阈值法识别显著偏离
3. **多尺度下钻**：Network → Facility → Node → Edge → Gantry
4. **可视化仪表板**：3个核心页面，交互式分析

### 设计理念（务实路线）

**v3.0 变更原因**：

- ❌ **v2.0 问题**：范围过大（实时监测+预测+ML），与现有数据能力不匹配（无实时流）
- ✅ **v3.0 策略**：聚焦现有数据优势（5批次历史基准），先完成MVP，再迭代扩展
- ✅ **时间调整**：7周 → 2周（Phase 3A）
- ✅ **技术简化**：纯SQL+HTML+ECharts，无需API服务器/React/ML模型

---

## 🎯 Phase 3A MVP范围

### 现有数据能力评估

**Phase 2 已完成数据准备**：

- ✅ **时间覆盖**：~3个月（2025-06-09 ~ 2025-08-03，14+批次可用）
- ✅ **空间覆盖**：5层级（Gantry/Edge/Node/Facility/Network）+ OD + Tollsquare
- ✅ **模式分类**：3种（workday/weekend/holiday_free）
- ✅ **统计指标**：mean_flow, p50, p85, p95, stddev, sample_count
- ✅ **总数据量**：1.43M+ 条基准记录

**Phase 3A 核心功能**（基于现有数据）：

1. **多批次趋势分析**

   - 可视化3个月14+批次的流量演变
   - 识别长期趋势（增长/下降）
   - 识别季节性模式（夏季高峰）
2. **批次间对比**

   - Week-over-Week 变化率计算
   - 显著变化识别（±15%阈值）
   - 异常批次标记（如Week +3数据不完整）
3. **统计异常检测**

   - Z-score计算（基于多批次均值/标准差）
   - 5级分类：very_low/low/normal/high/very_high
   - 异常点高亮和汇总报告
4. **多尺度对比下钻**

   - 从路网层发现异常 → 下钻到设施层定位问题点
   - 交互式表格+趋势图联动
   - 支持5个空间层级切换

### 不在 Phase 3A 范围

❌ **实时监测**（需5分钟级实时数据流，Phase 3A无此数据）
❌ **预测功能**（需ARIMA/ML模型，Phase 3B+实现）
❌ **事件检测**（需实时上下游关联，Phase 3B+实现）
❌ **决策建议生成**（需业务规则库，Phase 3C+实现）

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
    unit_type VARCHAR(20) NOT NULL,  -- gantry/edge/node/facility/network/tollsquare/od
    unit_id VARCHAR(100) NOT NULL,

    -- 时间维度
    pattern_type VARCHAR(20) NOT NULL,  -- workday/weekend/holiday_free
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
    total_hours INTEGER,  -- 总小时数（24或72）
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

### 3.2 核心视图（3个）

#### 视图1: v_multibatch_trend（多批次趋势）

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

    -- P85趋势
    AVG(p85_flow) as avg_p85_flow,

    -- 线性趋势（简化：最新 vs 最早）
    (MAX(mean_flow) - MIN(mean_flow)) / NULLIF(MIN(mean_flow), 0) * 100 as trend_pct

FROM (
    SELECT 'gantry' as unit_type, gantry_id as unit_id, * FROM highway.baseline_gantry_hourly
    UNION ALL
    SELECT 'edge', edge_id, * FROM highway.baseline_edge_hourly
    UNION ALL
    SELECT 'node', unit_id, * FROM highway.baseline_node_hourly
    UNION ALL
    SELECT 'facility', facility_id, * FROM highway.baseline_facility_hourly
    UNION ALL
    SELECT 'network', network_id, * FROM highway.baseline_network_hourly
) all_baselines
GROUP BY unit_type, unit_id, pattern_type, hour;
```

#### 视图2: v_batch_comparison_summary（批次对比摘要）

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
    MIN(flow_change_pct) as max_decrease_pct

FROM highway.batch_comparison
GROUP BY current_batch_id, baseline_batch_id, unit_type;
```

#### 视图3: v_anomaly_hotspots（异常热点）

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

    -- 异常评分（用于排序）
    (severe_anomaly_hours * 10 + high_anomaly_hours * 5 + low_anomaly_hours * 2) as anomaly_score

FROM highway.anomaly_summary
WHERE anomaly_level >= 1  -- 排除完全正常的单元
ORDER BY anomaly_score DESC, anomaly_level DESC;
```

---

## 🧠 核心算法

### 4.1 批次对比算法

**函数**: `highway.calculate_batch_comparison(p_current_batch, p_baseline_batch)`

**逻辑**：

```sql
-- Step 1: 计算多批次历史统计（用于Z-score）
WITH historical_stats AS (
    SELECT
        unit_type, unit_id, pattern_type, hour,
        AVG(mean_flow) as hist_mean,
        STDDEV(mean_flow) as hist_stddev
    FROM all_baseline_tables
    WHERE baseline_batch_id NOT IN (p_current_batch, p_baseline_batch)  -- 排除对比双方
    GROUP BY unit_type, unit_id, pattern_type, hour
),

-- Step 2: 获取当前批次和基准批次数据
current_data AS (...),
baseline_data AS (...),

-- Step 3: 计算对比指标
comparisons AS (
    SELECT
        c.*,
        b.mean_flow as baseline_mean_flow,

        -- 变化百分比
        CASE WHEN b.mean_flow > 0
            THEN (c.mean_flow - b.mean_flow) / b.mean_flow * 100
            ELSE NULL
        END as flow_change_pct,

        -- Z-score（基于历史）
        CASE WHEN h.hist_stddev > 0
            THEN (c.mean_flow - h.hist_mean) / h.hist_stddev
            ELSE 0
        END as z_score

    FROM current_data c
    LEFT JOIN baseline_data b USING (unit_type, unit_id, pattern_type, hour)
    LEFT JOIN historical_stats h USING (unit_type, unit_id, pattern_type, hour)
)

-- Step 4: 分类
INSERT INTO highway.batch_comparison (...)
SELECT
    *,
    CASE
        WHEN z_score > 2.5 THEN 'very_high'
        WHEN z_score > 1.5 THEN 'high'
        WHEN z_score < -2.5 THEN 'very_low'
        WHEN z_score < -1.5 THEN 'low'
        ELSE 'normal'
    END as change_category,

    (ABS(flow_change_pct) > 15 OR ABS(z_score) > 2.0) as is_significant
FROM comparisons;
```

**性能优化**：

- 使用临时表物化historical_stats（避免重复计算）
- 批量INSERT（每层级一次）
- 索引优化JOIN操作

### 4.2 异常汇总算法

**函数**: `highway.calculate_anomaly_summary(p_batch_id)`

**逻辑**：

```sql
INSERT INTO highway.anomaly_summary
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

    MAX(flow_change_pct) as max_positive_deviation_pct,
    MIN(flow_change_pct) as max_negative_deviation_pct,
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
GROUP BY unit_type, unit_id, pattern_type;
```

### 4.3 趋势识别算法（简化版）

**函数**: `highway.identify_trends(p_unit_type, p_unit_id, p_pattern_type, p_hour)`

**返回**：

```json
{
  "trend_direction": "increasing",  // increasing/decreasing/stable
  "trend_strength": 0.85,  // 0-1, 基于R²
  "avg_change_per_week": 2.5,  // 百分比
  "is_seasonal": true
}
```

**算法**（线性回归简化版）：

```sql
SELECT
    -- 趋势方向
    CASE
        WHEN REGR_SLOPE(mean_flow, batch_number) > 0.5 THEN 'increasing'
        WHEN REGR_SLOPE(mean_flow, batch_number) < -0.5 THEN 'decreasing'
        ELSE 'stable'
    END as trend_direction,

    -- R²拟合度
    POWER(REGR_R2(mean_flow, batch_number), 2) as trend_strength,

    -- 平均周变化
    REGR_SLOPE(mean_flow, batch_number) / AVG(mean_flow) * 100 as avg_change_per_week

FROM (
    SELECT
        baseline_batch_id,
        ROW_NUMBER() OVER (ORDER BY baseline_batch_id) as batch_number,
        mean_flow
    FROM highway.baseline_gantry_hourly
    WHERE gantry_id = p_unit_id
      AND pattern_type = p_pattern_type
      AND hour = p_hour
) batch_series;
```

---

## 🎨 可视化设计

### 5.1 页面1: 批次趋势总览

**URL**: `output/reports/phase3_batch_trends.html`

**布局**：

```
┌──────────────────────────────────────────────────────────────┐
│ 📊 G4202 多批次趋势分析 (14+ Batches, 2025-06-09 ~ 08-03)    │
├──────────────────────────────────────────────────────────────┤
│ [下拉选择] 层级: Network ▼  模式: Workday ▼  小时: 08:00 ▼  │
├──────────────────────────────────────────────────────────────┤
│                                                              │
│ [ECharts折线图] 14批次流量趋势                                │
│   Y轴: 流量 (veh/hour)                                       │
│   X轴: 批次日期                                              │
│   系列:
- 状态评级地图
- 异常点高亮

### Module 2: 智能异常检测 (Intelligent Anomaly Detection)

**功能**：
- 多维度异常检测（流量/速度/密度/V/C比）
- 5级异常分类系统
- 异常根因分析
- 历史异常模式学习

**检测维度**：

| 维度 | 正常范围 | 异常阈值 | 严重异常阈值 |
|------|----------|----------|--------------|
| 流量偏离 | ≤1.5σ | 1.5σ - 2.5σ | >2.5σ |
| 速度下降 | >80% P50 | 60%-80% P50 | <60% P50 |
| V/C比 | <0.75 | 0.75-0.90 | >0.90 |
| 密度 | <25 veh/km | 25-35 veh/km | >35 veh/km |

**异常等级**：
- **🟢 Level 0**: 正常运行
- **🟡 Level 1**: 轻微偏离（提示）
- **🟠 Level 2**: 异常偏高/偏低（警告）
- **🔴 Level 3**: 严重异常（告警）
- **⚫ Level 4**: 极端异常（紧急）

### Module 3: 预测分析 (Predictive Analytics)

**功能**：
- 未来15/30/60分钟流量预测
- 拥堵蔓延预测
- 高峰时段预判
- 容量瓶颈识别

**算法**：
- **短期预测** (15-30min): ARIMA时间序列
- **中期预测** (60min): 机器学习（历史模式匹配）
- **长期预测** (日/周): 基准模式复用

**准确率目标**：
- 15分钟预测：≥90%
- 60分钟预测：≥85%

### Module 4: 事件检测 (Incident Detection)

**功能**：
- 自动事件检测（拥堵/事故/施工）
- 事件影响范围分析
- 二次事故风险评估
- 应急响应建议

**检测方法**：
- **速度突降检测**：速度<50% P50 且持续>5分钟
- **流量突增检测**：流量>2σ 且上游正常
- **排队检测**：连续3个检测点速度<30km/h
- **异常模式识别**：与历史模式显著偏离

### Module 5: 决策支持 (Decision Support)

**功能**：
- 优化建议生成
- 应急预案匹配
- 资源调度建议
- 效果评估

**建议类型**：
- 速度引导建议
- 车道管制建议
- 信息发布建议
- 分流诱导建议

---

## 🗄️ 数据架构

### 新增数据表

#### 1. highway.monitoring_realtime (实时监测表)

```sql
CREATE TABLE highway.monitoring_realtime (
    monitor_id BIGSERIAL PRIMARY KEY,

    -- 空间维度
    unit_type VARCHAR(20) NOT NULL,  -- edge/node/facility/network
    unit_id VARCHAR(100) NOT NULL,
    route_code VARCHAR(20),

    -- 时间维度
    timestamp TIMESTAMP NOT NULL,
    time_slot INTEGER,  -- 15分钟时间片 (0-95)
    pattern_type VARCHAR(20),  -- workday/weekend/holiday_free

    -- 流量指标
    current_flow NUMERIC(10, 2),
    baseline_p50 NUMERIC(10, 2),
    baseline_p85 NUMERIC(10, 2),
    baseline_p95 NUMERIC(10, 2),
    flow_deviation NUMERIC(10, 2),  -- (current - p50) / p50
    flow_z_score NUMERIC(6, 2),

    -- 速度指标
    current_speed NUMERIC(6, 2),
    baseline_speed NUMERIC(6, 2),
    speed_ratio NUMERIC(5, 4),  -- current / baseline

    -- 密度与V/C比
    current_density NUMERIC(8, 2),
    vc_ratio NUMERIC(5, 4),
    estimated_capacity NUMERIC(10, 2),

    -- 状态评级
    los_level CHAR(1),  -- A/B/C/D/E/F
    anomaly_level INTEGER,  -- 0-4
    status_color VARCHAR(20),  -- green/yellow/orange/red/black

    -- 元数据
    data_quality_score INTEGER,  -- 0-100
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_monitoring_realtime_time ON highway.monitoring_realtime(timestamp DESC);
CREATE INDEX idx_monitoring_realtime_unit ON highway.monitoring_realtime(unit_type, unit_id);
CREATE INDEX idx_monitoring_realtime_anomaly ON highway.monitoring_realtime(anomaly_level) WHERE anomaly_level >= 2;
```

#### 2. highway.anomaly_events (异常事件表)

```sql
CREATE TABLE highway.anomaly_events (
    event_id BIGSERIAL PRIMARY KEY,

    -- 事件基本信息
    event_type VARCHAR(50) NOT NULL,  -- flow_spike/flow_drop/speed_drop/congestion/incident
    severity_level INTEGER NOT NULL,  -- 1-4

    -- 空间范围
    affected_unit_type VARCHAR(20),
    affected_unit_ids TEXT[],
    upstream_units TEXT[],
    downstream_units TEXT[],

    -- 时间范围
    start_time TIMESTAMP NOT NULL,
    end_time TIMESTAMP,
    duration_minutes INTEGER,

    -- 事件特征
    max_deviation NUMERIC(10, 2),
    max_z_score NUMERIC(6, 2),
    affected_area_km NUMERIC(8, 2),
    estimated_delay_hours NUMERIC(10, 2),

    -- 根因分析
    probable_cause VARCHAR(100),
    upstream_event_id BIGINT,  -- 关联上游事件
    is_secondary BOOLEAN DEFAULT FALSE,

    -- 处置建议
    recommended_action TEXT,
    action_priority INTEGER,  -- 1-5

    -- 处置状态
    status VARCHAR(20) DEFAULT 'active',  -- active/resolved/escalated
    resolved_at TIMESTAMP,
    resolution_note TEXT,

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_anomaly_events_time ON highway.anomaly_events(start_time DESC);
CREATE INDEX idx_anomaly_events_status ON highway.anomaly_events(status) WHERE status = 'active';
CREATE INDEX idx_anomaly_events_severity ON highway.anomaly_events(severity_level DESC);
```

#### 3. highway.predictions (预测结果表)

```sql
CREATE TABLE highway.predictions (
    prediction_id BIGSERIAL PRIMARY KEY,

    -- 预测对象
    unit_type VARCHAR(20) NOT NULL,
    unit_id VARCHAR(100) NOT NULL,

    -- 预测时间
    forecast_time TIMESTAMP NOT NULL,  -- 发布预测的时间
    target_time TIMESTAMP NOT NULL,    -- 预测的目标时间
    horizon_minutes INTEGER NOT NULL,  -- 预测时长（15/30/60）

    -- 预测值
    predicted_flow NUMERIC(10, 2),
    predicted_speed NUMERIC(6, 2),
    predicted_density NUMERIC(8, 2),
    predicted_vc_ratio NUMERIC(5, 4),
    predicted_los CHAR(1),

    -- 置信区间
    flow_lower_bound NUMERIC(10, 2),
    flow_upper_bound NUMERIC(10, 2),
    confidence_level NUMERIC(5, 4),  -- 0.80/0.90/0.95

    -- 预测方法
    algorithm VARCHAR(50),  -- arima/ml/pattern_matching

    -- 实际值（事后填充，用于验证）
    actual_flow NUMERIC(10, 2),
    actual_speed NUMERIC(6, 2),
    prediction_error NUMERIC(10, 2),

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_predictions_time ON highway.predictions(forecast_time DESC);
CREATE INDEX idx_predictions_target ON highway.predictions(target_time);
CREATE INDEX idx_predictions_unit ON highway.predictions(unit_type, unit_id);
```

#### 4. highway.performance_kpis (性能KPI汇总表)

```sql
CREATE TABLE highway.performance_kpis (
    kpi_id BIGSERIAL PRIMARY KEY,

    -- 统计维度
    unit_type VARCHAR(20) NOT NULL,
    unit_id VARCHAR(100) NOT NULL,
    time_period VARCHAR(20) NOT NULL,  -- hour/day/week/month
    period_start TIMESTAMP NOT NULL,
    period_end TIMESTAMP NOT NULL,

    -- 流量KPI
    total_volume BIGINT,
    avg_flow NUMERIC(10, 2),
    peak_flow NUMERIC(10, 2),
    peak_hour VARCHAR(5),  -- HH:MM

    -- 速度KPI
    avg_speed NUMERIC(6, 2),
    free_flow_speed NUMERIC(6, 2),
    congested_speed NUMERIC(6, 2),
    speed_variance NUMERIC(6, 2),

    -- 拥堵KPI
    congestion_hours NUMERIC(6, 2),
    congestion_ratio NUMERIC(5, 4),  -- 拥堵时间占比
    avg_vc_ratio NUMERIC(5, 4),
    max_vc_ratio NUMERIC(5, 4),

    -- LOS统计
    los_a_hours NUMERIC(6, 2),
    los_b_hours NUMERIC(6, 2),
    los_c_hours NUMERIC(6, 2),
    los_d_hours NUMERIC(6, 2),
    los_e_hours NUMERIC(6, 2),
    los_f_hours NUMERIC(6, 2),
    avg_los CHAR(1),

    -- 异常统计
    anomaly_count INTEGER,
    severe_anomaly_count INTEGER,
    incident_count INTEGER,
    avg_incident_duration NUMERIC(6, 2),

    -- 可靠性KPI
    travel_time_index NUMERIC(5, 2),  -- 实际/自由流时间
    planning_time_index NUMERIC(5, 2),  -- 95%置信/自由流时间
    reliability_rating NUMERIC(3, 1),  -- 0-10分

    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_performance_kpis_period ON highway.performance_kpis(period_start DESC);
CREATE INDEX idx_performance_kpis_unit ON highway.performance_kpis(unit_type, unit_id);
```

---

## 📈 监测指标体系

### 一级指标（核心KPI）

| 指标                 | 计算方法              | 正常值     | 告警阈值   |
| -------------------- | --------------------- | ---------- | ---------- |
| **流量偏离率** | (Current - P50) / P50 | ±30%      | ±50%      |
| **速度比**     | Current / Baseline    | >0.80      | <0.60      |
| **V/C比**      | Flow / Capacity       | <0.75      | >0.90      |
| **密度**       | Flow / Speed          | <25 veh/km | >35 veh/km |
| **LOS等级**    | HCM 2010标准          | A/B/C      | E/F        |

### 二级指标（辅助分析）

- **排队长度** (Queue Length)
- **延误时间** (Delay)
- **行程时间指数** (Travel Time Index)
- **可靠性指数** (Reliability)
- **拥堵蔓延速度** (Congestion Propagation Speed)

### 三级指标（专项分析）

- **车型比例** (Vehicle Mix)
- **车道利用率** (Lane Utilization)
- **瓶颈强度** (Bottleneck Intensity)
- **事故风险指数** (Crash Risk Index)

---

## 🧠 异常检测算法

### 算法1: 统计阈值法 (Statistical Threshold)

**适用场景**：流量/速度突变检测

**算法**：

```sql
-- Z-Score异常检测
z_score = (current_value - baseline_mean) / baseline_stddev

IF |z_score| > 2.5 THEN
    severity = 'severe'
ELSIF |z_score| > 1.5 THEN
    severity = 'moderate'
ELSE
    severity = 'normal'
END IF
```

**优点**：简单、快速、可解释性强
**缺点**：需要正态分布假设

### 算法2: 时间序列分析 (Time Series Analysis)

**适用场景**：趋势异常、周期异常

**方法**：

- **ARIMA模型**：预测下一时刻值，比较实际值
- **指数平滑**：平滑时间序列，检测突变点
- **季节性分解**：分离趋势、季节性、残差

### 算法3: 空间关联检测 (Spatial Correlation)

**适用场景**：事故/施工导致的局部异常

**算法**：

```python
# 上下游一致性检查
if downstream_speed < 0.5 * upstream_speed and downstream_flow < 0.8 * upstream_flow:
    potential_incident = True
    incident_location = downstream_unit
```

### 算法4: 模式匹配 (Pattern Matching)

**适用场景**：重复性异常事件识别

**方法**：

- 构建历史异常事件库
- 计算当前状态与历史模式的相似度
- 匹配度>85%则触发同类预警

### 算法5: 机器学习 (Machine Learning)

**适用场景**：复杂异常、多维关联

**模型**：

- **Isolation Forest**：无监督异常检测
- **LSTM-Autoencoder**：时序异常检测
- **Random Forest**：多特征异常分类

**训练数据**：

- 正常样本：基准期数据
- 异常样本：历史事件标注数据

---

## 🎨 可视化仪表板设计

### 设计原则

参考**JMT Traffic Management Dashboard** (ACEC 2024金奖)：

1. **用户体验优先**：直观、易操作、信息密度适中
2. **关键信息突出**：使用颜色编码、大小区分
3. **实时响应**：≤2秒刷新
4. **多设备适配**：支持大屏/PC/平板

### 主界面布局 (Primary Dashboard)

#### 顶部状态栏 (Header)

```
┌─────────────────────────────────────────────────────────────────┐
│ 🚗 HOMDS 高速公路运行监测平台 v0.6.0        📅 2025-10-03 14:35 │
│ ─────────────────────────────────────────────────────────────── │
│ 🟢 G4202: 正常  🟡 G5: 轻度拥堵  🟢 G76: 正常  ⚫ S81: 无数据  │
└─────────────────────────────────────────────────────────────────┘
```

#### 左侧导航 (Sidebar)

- 🏠 总览 (Overview)
- 📊 实时监测 (Real-Time)
- ⚠️ 异常告警 (Alerts) [红点提示]
- 🔮 预测分析 (Predictions)
- 📈 性能报告 (Performance)
- ⚙️ 设置 (Settings)

#### 中央区域 (Main Content)

**Tab 1: 路网总览**

```
┌────────────────────────────────────────────────────────────┐
│ 📍 G4202全线运行态势图                                     │
│                                                            │
│    [地图可视化]                                            │
│    - 颜色编码：绿(正常)/黄(预警)/红(告警)/黑(严重)        │
│    - 点击节点显示详情                                      │
│    - 实时流量动画                                          │
│                                                            │
│ 当前状态：                                                 │
│   ✅ 正常路段: 87%    ⚠️ 预警路段: 10%   🔴 告警路段: 3%  │
└────────────────────────────────────────────────────────────┘
```

**Tab 2: 关键指标卡片 (KPI Cards)**

```
┌───────────────┬───────────────┬───────────────┬───────────────┐
│ 📊 总流量     │ 🚗 平均速度   │ ⚡ V/C比      │ 🎯 LOS等级    │
│ 12,450 veh/h │ 87.3 km/h    │ 0.67         │ B (良好)      │
│ ↑ 8.5%       │ ↓ 3.2%       │ ↑ 0.05       │ 稳定          │
│ vs 基准P50   │ vs 自由流    │ vs 昨日      │ 近7日平均     │
└───────────────┴───────────────┴───────────────┴───────────────┘
```

**Tab 3: 实时趋势图 (Time Series Charts)**

```
┌────────────────────────────────────────────────────────────┐
│ 流量趋势 (最近2小时，5分钟采样)                            │
│                                                            │
│ 15000├─────┬─────┬─────┬─────┬─────┬─────┬─────┬─────┐   │
│      │     │     │     │     │ ●●●●│●●●  │     │     │   │
│ 12000├─────┼─────┼─────┼─────●─────●─────●─────●─────┤   │
│      │     │     │  ●●●│●●●●●│     │     │  ●●●│●●●● │   │
│  9000├─────┼─●●●●┼●────┼─────┼─────┼─────┼●────┼─────┤   │
│      │ P95 ─────────────────────────────────────────  │   │
│  6000├ P85 ─────────────────────────────────────────  │   │
│      │ P50 ─────────────────────────────────────────  │   │
│  3000├─────┴─────┴─────┴─────┴─────┴─────┴─────┴─────┤   │
│      13:00 13:15 13:30 13:45 14:00 14:15 14:30 14:45    │
│                                                            │
│ 🔵 实时值  ─── 基准P50  ─── 基准P85  ─── 基准P95         │
└────────────────────────────────────────────────────────────┘
```

#### 右侧面板 (Right Panel)

**异常告警列表 (Alert Feed)**

```
┌────────────────────────────────────────────────────────┐
│ ⚠️ 实时告警 (3条未处理)                                │
├────────────────────────────────────────────────────────┤
│ 🔴 14:32 | 严重                                        │
│    成都北收费站 出口流量异常偏高                       │
│    当前: 1,850 veh/h  基准P95: 1,200 veh/h            │
│    偏离: +54.2%  Z-Score: 3.2                         │
│    [查看详情] [处置]                                   │
├────────────────────────────────────────────────────────┤
│ 🟠 14:28 | 警告                                        │
│    G4202-K85路段 速度下降                              │
│    当前: 52 km/h  基准: 88 km/h (速度比: 0.59)        │
│    可能原因: 上游拥堵蔓延                              │
│    [查看详情] [忽略]                                   │
├────────────────────────────────────────────────────────┤
│ 🟡 14:25 | 提示                                        │
│    德阳收费站 入口流量偏低                             │
│    当前: 320 veh/h  基准P50: 480 veh/h               │
│    [查看详情]                                          │
└────────────────────────────────────────────────────────┘
```

**预测分析 (Forecast)**

```
┌────────────────────────────────────────────────────────┐
│ 🔮 未来60分钟预测                                      │
├────────────────────────────────────────────────────────┤
│ 📈 流量趋势: 稳中有升                                  │
│    15分钟后: 12,800 veh/h (置信度: 92%)               │
│    30分钟后: 13,200 veh/h (置信度: 88%)               │
│    60分钟后: 13,500 veh/h (置信度: 81%)               │
│                                                        │
│ ⚠️ 潜在风险:                                           │
│    • 15:30 成都南收费站可能出现短时拥堵                │
│      (预测V/C: 0.88, 风险等级: 中)                    │
│                                                        │
│ 💡 建议措施:                                           │
│    • 提前发布路况信息                                  │
│    • 准备应急车道开放预案                              │
└────────────────────────────────────────────────────────┘
```

### 详细分析页面 (Drill-Down Pages)

#### 单点详情页 (Unit Detail)

点击任一收费站/路段/门架后显示：

```
┌────────────────────────────────────────────────────────────┐
│ 📍 成都北收费站 (toll_station_G4202001)                   │
├────────────────────────────────────────────────────────────┤
│ 基本信息                                                   │
│   路线: G4202  桩号: K15+200  类型: 收费站主线            │
│   车道数: 入口8条 出口10条                                │
│                                                            │
│ 当前状态 (14:35)                                          │
│   入口流量: 1,850 veh/h  出口流量: 1,620 veh/h           │
│   平均速度: 35 km/h  V/C比: 0.92  LOS: E (拥堵)          │
│   异常等级: 🔴 Level 3 (严重)                             │
│                                                            │
│ 与基准对比 (工作日模式, 14:00-15:00)                      │
│   流量偏离: +54.2% (基准P50: 1,200 veh/h)                │
│   Z-Score: 3.2 (远超正常范围)                             │
│   历史同期: P95: 1,450 veh/h (当前超过P95)               │
│                                                            │
│ 趋势分析 (最近2小时)                                       │
│   [流量趋势图]                                             │
│   [速度趋势图]                                             │
│                                                            │
│ 上下游关联                                                 │
│   上游: 成都东互通 (正常, 流量1,200 veh/h)                │
│   下游: 德阳收费站 (预警, V/C=0.78)                       │
│   拥堵蔓延风险: 高 (预计20分钟后影响下游)                 │
│                                                            │
│ 建议措施                                                   │
│   1. 开放应急车道 (预计缓解30%)                           │
│   2. 发布拥堵预警信息至上游10km                           │
│   3. 协调下游收费站加快通行                               │
│                                                            │
│ [生成报告] [导出数据] [设置告警规则]                      │
└────────────────────────────────────────────────────────────┘
```

### 性能报告页 (Performance Report)

```
┌────────────────────────────────────────────────────────────┐
│ 📊 G4202全线性能报告 (本周)                                │
├────────────────────────────────────────────────────────────┤
│ 综合评分: 82/100 (良好) [↑ 5分 vs 上周]                  │
│                                                            │
│ Top KPIs                                                   │
│   平均速度: 78.5 km/h (目标: ≥75 km/h) ✅                │
│   拥堵时长: 8.2小时 (占比: 4.9%) ✅                       │
│   平均V/C: 0.58 (目标: <0.75) ✅                          │
│   异常事件: 12次 (目标: <15次) ✅                         │
│   LOS等级: 72% A/B级, 23% C级, 5% D/E/F级                │
│                                                            │
│ LOS分布 (168小时)                                          │
│   ████████████████████████ A级: 45% (75.6h)              │
│   ███████████████ B级: 27% (45.4h)                        │
│   ████████ C级: 23% (38.6h)                               │
│   ██ D级: 3% (5.0h)                                       │
│   █ E/F级: 2% (3.4h)                                      │
│                                                            │
│ 重点路段分析                                               │
│   🏆 最佳: 绵阳北-江油段 (平均LOS: A, 拥堵0次)           │
│   ⚠️ 关注: 成都北收费站 (平均LOS: C, 拥堵5次)            │
│                                                            │
│ 时段分析                                                   │
│   早高峰 (07:00-09:00): 平均流量 11,200 veh/h, LOS: B    │
│   晚高峰 (17:00-19:00): 平均流量 13,500 veh/h, LOS: C    │
│   平峰时段: 平均流量 6,800 veh/h, LOS: A                  │
│                                                            │
│ 可靠性指标                                                 │
│   行程时间指数: 1.15 (实际/自由流时间)                    │
│   规划时间指数: 1.38 (95%置信/自由流时间)                │
│   可靠性评分: 7.8/10 (较可靠)                             │
│                                                            │
│ [下载PDF报告] [对比历史周期] [自定义指标]                 │
└────────────────────────────────────────────────────────────┘
```

---

## 🛠️ 实施计划

### Week 1-2: 数据层开发

**任务**：

- [X] 创建监测数据表（monitoring_realtime, anomaly_events等）
- [ ] 开发实时数据采集函数
- [ ] 开发基准对比计算函数
- [ ] 开发异常检测核心函数

**交付物**：

- 4张新表创建完成
- 5个核心函数就绪
- 单元测试通过

### Week 3-4: 算法层开发

**任务**：

- [ ] 实现5种异常检测算法
- [ ] 开发预测算法（ARIMA + 模式匹配）
- [ ] 开发事件检测引擎
- [ ] 开发决策建议生成器

**交付物**：

- 异常检测准确率≥85%
- 15分钟预测准确率≥90%
- 决策建议库完成

### Week 5-6: 可视化开发

**任务**：

- [ ] 设计UI/UX原型
- [ ] 开发主仪表板页面
- [ ] 开发单点详情页
- [ ] 开发性能报告页
- [ ] 开发实时告警组件

**技术栈**：

- **前端**: React + ECharts / D3.js
- **后端API**: FastAPI / Flask
- **实时通信**: WebSocket
- **地图**: Mapbox / Leaflet

**交付物**：

- 功能完整的仪表板
- 响应时间<2秒
- 支持1000+并发用户

### Week 7: 集成测试与优化

**任务**：

- [ ] 端到端测试
- [ ] 性能压力测试
- [ ] 用户体验测试
- [ ] Bug修复与优化

---

## ✅ 验收标准

### 功能验收

- [X] **实时监测**：支持5分钟级监测，数据延迟<30秒
- [ ] **异常检测**：准确率≥85%，漏报率<5%
- [ ] **预测分析**：15分钟预测准确率≥90%
- [ ] **可视化**：页面加载<2秒，图表渲染<500ms
- [ ] **告警系统**：响应时间<3分钟，支持多渠道推送

### 性能验收

- [ ] **并发能力**：支持1000+并发用户
- [ ] **数据处理**：处理10万+记录/分钟
- [ ] **存储效率**：数据压缩率≥60%
- [ ] **查询速度**：复杂查询<3秒

### 专业性验收

- [ ] **符合标准**：满足FHWA/中国智慧高速公路标准
- [ ] **指标完整**：覆盖Top 10 Traffic KPIs
- [ ] **可扩展性**：支持新路段/新指标快速接入
- [ ] **易用性**：普通用户5分钟上手

---

## 📚 参考资料

1. **FHWA Traffic Monitoring Guide 2024** - 美国联邦公路管理局
2. **Highway Capacity Manual (HCM) 2010** - 道路通行能力手册
3. **PTV Flows Documentation** - PTV集团交通管理系统
4. **TrafficVision TMC Platform** - 智能交通监测平台
5. **T/CECS G:V60-01-2024** - 中国高速公路智慧建设管理标准
6. **Isarsoft Traffic KPI Framework** - 交通性能测量最佳实践

---

**文档维护**: Claude Code
**最后更新**: 2025-10-03
**版本历史**: v1.0 (初始版本) → v2.0 (专业级优化)
