# KPI趋势分析基准线问题深度分析报告

**版本**: v1.0
**日期**: 2025-10-15
**分析范围**: KPI趋势图基准线配置、KPI指标含义、可视化策略
**状态**: 🔴 Critical - 基准线配置错误影响趋势分析可用性

---

## 📋 执行摘要

### 核心问题

用户反馈：**"所有指标的基准线都是0"**，导致KPI趋势图无法正确反映数据偏离程度。

### 问题根源

1. **概念性错误**：基准线（baseline）代表**历史平均水平**，不应该恒为0
2. **数据缺失**：部分实体/维度在`historical_baseline`表中无数据，返回默认值0
3. **指标适配性问题**：部分KPI指标不适用于特定维度，查询返回NULL被误处理为0
4. **可视化策略不当**：不同类型KPI需要不同的基准线策略

### 影响评估

- **严重性**: 🔴 High - 影响趋势分析的核心功能
- **影响范围**: 所有KPI趋势图（8类KPI×4维度×4模式）
- **用户体验**: 无法识别异常批次，趋势分析失效

### 修复建议

1. **短期修复**（1-2小时）：
   - 修复默认值逻辑，将baseline_mean默认值改为实际历史均值
   - 添加数据有效性检查，避免显示无效基准线

2. **中期优化**（1-2天）：
   - 根据KPI类型采用不同的基准线策略（历史均值/理想值/无基准）
   - 补全`historical_baseline`表数据
   - 增强前端错误处理

3. **长期改进**（1周）：
   - 实现自适应基准线（根据KPI类型智能选择）
   - 建立数据质量监控
   - 提供基准线配置界面

---

## 1. 问题现象分析

### 1.1 当前实现

**后端基准线计算逻辑** ([api/services/baseline_service.py](api/services/baseline_service.py#L18-L151)):

```python
def fetch_baseline_stats(entity_id, dimension, pattern_type, kpi_name):
    """
    Calculate historical baseline statistics for anomaly detection.

    Returns:
        dict: Baseline statistics with keys:
            - baseline_mean: Historical average  # ⚠️ 关键字段
            - baseline_std: Standard deviation
            - upper_threshold: mean + 2*std
            - lower_threshold: mean - 2*std
    """
    # 步骤1: 查询 historical_baseline 表
    baseline_query = f"""
        SELECT {baseline_field} as baseline_mean,
               {baseline_field.replace('_mean', '_std')} as baseline_std
        FROM highway.historical_baseline
        WHERE entity_id = %s AND dimension = %s AND pattern_type = %s
    """

    # 步骤2: 如果 historical_baseline 无数据，从 batch_kpi_summary 计算
    fallback_query = f"""
        SELECT AVG({kpi_name}) as baseline_mean,
               STDDEV({kpi_name}) as baseline_std,
               COUNT(*) as batch_count
        FROM highway.batch_kpi_summary
        WHERE entity_id = %s AND dimension = %s AND pattern_type = %s
          AND {kpi_name} IS NOT NULL
    """

    # ⚠️ 问题点: 如果两次查询都无数据，返回默认值0
    return {
        'baseline_mean': 0,      # ← 这里导致基准线为0
        'baseline_std': 1,
        'upper_threshold': 2,
        'lower_threshold': -2,
        'batch_count': 0
    }
```

**前端基准线绘制** ([web/monitoring/kpi_trend.html](web/monitoring/kpi_trend.html#L1260-L1389)):

```javascript
// 准备基准线数据（水平线）
const baselineValues = trendData.map(() => baseline.baseline_mean);  // ← 所有批次使用同一个值

// 绘制基准线（灰色虚线）
{
    name: '基线均值',
    type: 'line',
    data: baselineValues,  // ← 如果baseline_mean=0，这条线就是y=0
    smooth: true,
    itemStyle: { color: '#999' },
    lineStyle: { width: 2, type: 'dashed' }
}
```

### 1.2 数据验证

**数据库实际数据** (2025-10-15查询):

```sql
-- 查询 historical_baseline 表（3个示例）
SELECT entity_id, dimension, pattern_type,
       speed_baseline_mean, flow_baseline_mean, mtt_baseline_mean
FROM highway.historical_baseline WHERE dimension='gantry' LIMIT 3;

--  entity_id          | dimension | pattern_type   | speed_baseline_mean | flow_baseline_mean | mtt_baseline_mean
-- --------------------+-----------+----------------+---------------------+--------------------+------------------
--  S420251002000620010| gantry    | holiday_nofree |               97.49 |              37.73 |             NULL
--  S420251002000610010| gantry    | holiday_nofree |               NULL  |              35.68 |             NULL
--  S420251002001510010| gantry    | holiday_nofree |               NULL  |              50.05 |             NULL
```

**关键发现**：
1. ✅ 部分字段有历史基准数据（如`speed_baseline_mean=97.49`）
2. ❌ 部分字段为NULL（如门架维度的`mtt_baseline_mean`应该为NULL，因为行程时间仅OD有效）
3. ⚠️ 当查询的KPI不适配当前维度时，返回NULL → 被处理为0

### 1.3 问题根因链

```
用户请求KPI趋势图
    ↓
API查询 historical_baseline 表
    ↓
情况1: 实体不存在于表中 → 查询返回空结果集 → baseline_mean=0 ❌
情况2: KPI字段为NULL（不适配） → baseline_mean=NULL → 前端显示0 ❌
情况3: 数据库查询失败 → 异常捕获 → 返回默认值0 ❌
    ↓
前端绘制 y=0 的水平基准线
    ↓
结果：所有KPI趋势图基准线都是0，无法判断偏离程度
```

---

## 2. KPI指标详细解析

### 2.1 指标分类矩阵

基于HOMDS系统的KPI定义（来源：[v0.8.0升级方案](docs/01-项目方案/v0.8.0升级方案-历史批次KPI分析与趋势监测系统.md)）：

| KPI类型        | 指标名称                    | 单位    | 含义说明                                           | 适用维度                    | 基准线策略         |
| -------------- | --------------------------- | ------- | -------------------------------------------------- | --------------------------- | ------------------ |
| **流量类**     | flow_mean                   | veh/h   | 平均流量（所有小时样本的均值）                     | 门架/OD/收费广场            | **历史均值**       |
|                | flow_p85                    | veh/h   | 85分位数流量（接近峰值，容量估算基准）             | 门架/OD/收费广场            | **历史均值**       |
|                | flow_p95                    | veh/h   | 95分位数流量（极端峰值）                           | 门架/OD/收费广场            | **历史均值**       |
|                | flow_p50                    | veh/h   | 中位数流量（抗异常值干扰）                         | 门架/OD/收费广场            | **历史均值**       |
| **速度类**     | speed_mean                  | km/h    | 平均速度（周内所有样本的速度均值）                 | **仅门架**                  | **历史均值**       |
|                | speed_std                   | km/h    | 速度标准差（速度波动幅度）                         | **仅门架**                  | **历史均值**       |
|                | free_flow_speed             | km/h    | 自由流速度（低流量条件下的P85速度，拥堵判定基准）  | **仅门架**                  | **理想值（设计速度）** |
|                | speed_volatility_index      | %       | 速度波动指数（CV变异系数 = speed_std/speed_mean）  | **仅门架**                  | **历史均值**       |
| **时间类**     | mtt_mean                    | 分钟    | 平均行程时间（Mean Travel Time）                   | **仅OD**                    | **历史均值**       |
|                | tt50 / tt85 / tt95          | 分钟    | 行程时间分位数（P50/P85/P95）                      | **仅OD**                    | **历史均值**       |
|                | mtt_std                     | 分钟    | 行程时间标准差（时间可靠性指标）                   | **仅OD**                    | **历史均值**       |
| **容量利用类** | capacity_utilization        | %       | 容量利用率 = Flow_P85 / Estimated_Capacity         | 门架/OD/收费广场            | **理想值（85%）**  |
|                | vc_ratio                    | 无量纲  | 流量容量比（V/C Ratio）                            | 门架                        | **理想值（1.0）**  |
|                | congestion_hours            | 小时    | 拥堵小时数（速度 < 阈值的小时数）                  | **仅门架**                  | **理想值（0）**    |
| **其他**       | distance_km                 | km      | 路径距离（SUMO计算或时间反推）                     | **仅OD**                    | **无需基准线**     |
|                | estimated_capacity          | veh/h   | 估算容量（P85 ÷ 0.85）                             | 门架                        | **无需基准线**     |

### 2.2 各类KPI的具体含义与分析要点

#### 2.2.1 流量类KPI

**flow_mean（平均流量）**
- **计算方法**: 周内所有5分钟粒度样本的平均流量（veh/h换算）
- **业务含义**: 反映某实体的常态化流量水平
- **基准线含义**: 历史16批次的平均流量均值（如门架X的历史平均流量 = 350 veh/h）
- **偏离判断**:
  - +20%以上 → 流量异常增长（可能原因：路网变化、事件影响）
  - -20%以上 → 流量异常下降（可能原因：分流、管制）
- **趋势图适用性**: ✅ **强烈推荐** - 流量是最核心的交通指标，趋势变化有明确业务意义

**flow_p85（85分位数流量）**
- **计算方法**: 周内所有样本中，85%的样本值低于此值
- **业务含义**: 接近峰值的流量水平，用于容量估算（HCM理论：容量 ≈ P85 ÷ 0.85）
- **基准线含义**: 历史P85的平均值（如历史峰值流量 = 480 veh/h）
- **偏离判断**: P85变化比flow_mean更敏感，反映峰值时段的流量变化
- **趋势图适用性**: ✅ **强烈推荐** - 用于监测峰值流量变化

**flow_p95（95分位数流量）**
- **计算方法**: 周内所有样本中，95%的样本值低于此值
- **业务含义**: 极端峰值流量，用于容量冗余评估
- **基准线含义**: 历史P95的平均值
- **趋势图适用性**: ✅ 推荐 - 监测极端流量事件

#### 2.2.2 速度类KPI（⚠️ 仅门架维度）

**speed_mean（平均速度）**
- **计算方法**: 周内所有5分钟样本的平均速度（km/h）
- **业务含义**: 反映路段的通行效率
- **基准线含义**: 历史平均速度（如门架X的历史平均速度 = 85 km/h）
- **偏离判断**:
  - 速度下降10%以上 → 可能存在拥堵或限速变化
  - 速度上升10%以上 → 可能存在流量降低或管制放松
- **趋势图适用性**: ✅ **强烈推荐** - 速度是拥堵的直接指标

**speed_std（速度标准差）**
- **计算方法**: 周内速度样本的标准差（σ）
- **业务含义**: 速度波动幅度，反映交通流稳定性
- **基准线含义**: 历史速度标准差均值（如历史σ = 12 km/h）
- **偏离判断**:
  - 标准差增大 → 交通流不稳定性增加（可能存在间歇性拥堵）
  - 标准差减小 → 交通流更均匀
- **趋势图适用性**: ✅ 推荐 - 监测交通流稳定性变化

**free_flow_speed（自由流速度）**
- **计算方法**: 低流量条件下（flow < capacity×0.3）的P85速度
- **业务含义**: 路段的理想通行速度（无拥堵时的速度基准）
- **基准线含义**: **⚠️ 应使用设计速度（如120 km/h）或历史最高速度**，而非历史均值
- **偏离判断**:
  - 自由流速度下降 → 可能存在限速变化、路况恶化
  - 自由流速度不应频繁变化（相对稳定）
- **趋势图适用性**: ⚠️ **谨慎使用** - 该指标相对稳定，变化幅度小，趋势分析意义有限

**speed_volatility_index（速度波动指数）**
- **计算方法**: CV变异系数 = speed_std / speed_mean × 100%
- **业务含义**: 归一化的速度波动程度（消除速度绝对值的影响）
- **基准线含义**: 历史CV均值（如历史CV = 15%）
- **偏离判断**:
  - CV > 20% → 交通流不稳定（可能存在频繁的加减速）
  - CV < 10% → 交通流非常稳定
- **趋势图适用性**: ✅ 推荐 - 监测交通流稳定性的归一化指标

#### 2.2.3 时间类KPI（⚠️ 仅OD维度）

**mtt_mean（平均行程时间）**
- **计算方法**: 周内所有OD出行样本的平均行程时间（分钟）
- **业务含义**: 从起点到终点的平均通行时间
- **基准线含义**: 历史平均行程时间（如OD对A→B的历史均值 = 18分钟）
- **偏离判断**:
  - 行程时间增加20%以上 → 可能存在拥堵
  - 行程时间减少20%以上 → 可能存在路径优化或流量降低
- **趋势图适用性**: ✅ **强烈推荐** - OD维度的核心指标

**tt50 / tt85 / tt95（行程时间分位数）**
- **计算方法**: 周内行程时间样本的P50/P85/P95分位数
- **业务含义**:
  - TT50（中位数）：抗异常值的典型行程时间
  - TT85：规划时间（Planning Time）的基准
  - TT95：极端拥堵时的行程时间
- **基准线含义**: 历史分位数均值
- **趋势图适用性**: ✅ **强烈推荐** - 尤其是TT85用于可靠性分析

#### 2.2.4 容量利用类KPI

**capacity_utilization（容量利用率）**
- **计算方法**: Flow_P85 / Estimated_Capacity × 100%
- **业务含义**: 峰值流量占估算容量的比例
- **基准线含义**: **⚠️ 应使用理想值85%**，而非历史均值
  - 理论基础：HCM理论认为V/C=0.85是服务水平C的阈值
  - 85%以上表示接近饱和，可能出现拥堵
- **偏离判断**:
  - > 90% → 拥堵风险高（Critical）
  - 70%-90% → 繁忙（Warning）
  - < 70% → 正常（Normal）
- **趋势图适用性**: ✅ **强烈推荐** - 但基准线应为85%（横线），而非历史均值

**vc_ratio（流量容量比）**
- **计算方法**: Flow / Capacity
- **业务含义**: 流量占容量的比例（与capacity_utilization类似，但可能使用不同的容量估算方法）
- **基准线含义**: **⚠️ 应使用理想值1.0**，而非历史均值
- **趋势图适用性**: ✅ 推荐 - 基准线应为1.0

**congestion_hours（拥堵小时数）**
- **计算方法**: 周内速度 < 拥堵阈值（如60 km/h）的小时数
- **业务含义**: 拥堵持续时长
- **基准线含义**: **⚠️ 理想值应为0**（无拥堵），而非历史均值
- **偏离判断**:
  - 拥堵小时数增加 → 拥堵恶化
  - 拥堵小时数减少 → 改善
- **趋势图适用性**: ✅ **强烈推荐** - 拥堵直接指标，基准线为y=0

---

## 3. 基准线策略分析

### 3.1 三种基准线策略

| 策略类型           | 定义                                     | 适用指标                                         | 基准线值                               | 示例                                  |
| ------------------ | ---------------------------------------- | ------------------------------------------------ | -------------------------------------- | ------------------------------------- |
| **历史均值基准**   | 使用历史批次的平均值作为基准             | flow_mean, speed_mean, mtt_mean, speed_std等     | `AVG(历史批次的KPI值)`                 | 门架X历史平均流量 = 350 veh/h         |
| **理想值基准**     | 使用理论最优值或设计标准作为基准         | capacity_utilization, vc_ratio, congestion_hours | 固定值（如85%, 1.0, 0）                | 容量利用率基准 = 85%                  |
| **无基准线**       | 指标本身不需要基准线，趋势图独立展示     | distance_km, estimated_capacity等                | 不绘制基准线，仅显示趋势               | OD对距离（绝对值，不需要判断偏离）    |

### 3.2 当前实现问题

**问题1：混淆了历史均值和理想值**

```javascript
// 当前实现（错误）
const baselineValues = trendData.map(() => baseline.baseline_mean);  // ← 所有KPI都用历史均值

// 问题示例：capacity_utilization
// - 历史均值可能是 78%（历史16批次的平均容量利用率）
// - 但理想基准应该是 85%（HCM理论阈值）
// - 结果：用户看到"容量利用率 = 80%，高于基准78%"，误以为拥堵，实际未达到85%阈值
```

**问题2：未处理数据缺失情况**

```python
# baseline_service.py (第111-117行)
# 当数据缺失时，返回默认值0
return {
    'baseline_mean': 0,      # ← 错误：应该返回None或使用备用策略
    'baseline_std': 1,
    'upper_threshold': 2,
    'lower_threshold': -2,
    'batch_count': 0
}

# 影响：前端绘制 y=0 的基准线，对于speed_mean（如85 km/h）完全无意义
```

**问题3：未验证KPI-维度适配性**

```python
# 当前查询逻辑
kpi_field_mapping = {
    'speed_mean': 'speed_baseline_mean',
    'mtt_mean': 'mtt_baseline_mean',
    # ...
}

# 问题：如果查询 门架维度 的 mtt_mean（行程时间）
# - historical_baseline 表中该字段为 NULL（门架没有行程时间）
# - 返回 baseline_mean=0
# - 前端绘制 y=0 的基准线，完全错误
```

### 3.3 正确的基准线策略矩阵

| KPI指标               | 基准线策略         | 基准线值计算方法                                             | 示例基准线值          |
| --------------------- | ------------------ | ------------------------------------------------------------ | --------------------- |
| flow_mean             | 历史均值基准       | `AVG(batch_kpi_summary.flow_mean) WHERE entity_id=X AND pattern=Y` | 350 veh/h             |
| flow_p85              | 历史均值基准       | `AVG(batch_kpi_summary.flow_p85)`                            | 480 veh/h             |
| speed_mean            | 历史均值基准       | `AVG(batch_kpi_summary.speed_mean)`                          | 85 km/h               |
| speed_std             | 历史均值基准       | `AVG(batch_kpi_summary.speed_std)`                           | 12 km/h               |
| free_flow_speed       | **理想值基准**     | **设计速度（如120 km/h）或 MAX(历史自由流速度)**             | **120 km/h**          |
| speed_volatility_index| 历史均值基准       | `AVG(batch_kpi_summary.speed_volatility_index)`              | 15%                   |
| mtt_mean              | 历史均值基准       | `AVG(batch_kpi_summary.mtt_mean)`                            | 18 分钟               |
| tt85                  | 历史均值基准       | `AVG(batch_kpi_summary.tt85)`                                | 22 分钟               |
| capacity_utilization  | **理想值基准**     | **固定值 85%**（HCM理论阈值）                                | **85%**               |
| vc_ratio              | **理想值基准**     | **固定值 1.0**                                               | **1.0**               |
| congestion_hours      | **理想值基准**     | **固定值 0**（无拥堵）                                       | **0 小时**            |
| distance_km           | **无基准线**       | 不绘制基准线                                                 | -                     |
| estimated_capacity    | **无基准线**       | 不绘制基准线                                                 | -                     |

---

## 4. 问题修复方案

### 4.1 短期修复（优先级：🔴 Critical）

**修复目标**: 1-2小时内恢复基本功能，确保基准线不再显示为0

#### 修复点1：后端默认值处理

**文件**: `api/services/baseline_service.py`

```python
# 当前实现（第111-117行）
if not baseline_result or len(baseline_result) == 0:
    return {
        'baseline_mean': 0,  # ❌ 错误
        'baseline_std': 1,
        'upper_threshold': 2,
        'lower_threshold': -2,
        'batch_count': 0
    }

# ✅ 修复方案1：返回None，由前端处理
if not baseline_result or len(baseline_result) == 0:
    return {
        'baseline_mean': None,  # ← 前端判断None时不绘制基准线
        'baseline_std': None,
        'upper_threshold': None,
        'lower_threshold': None,
        'batch_count': 0,
        'data_available': False  # ← 新增标记
    }

# ✅ 修复方案2：使用当前批次数据作为临时基准（如果无历史数据）
if not baseline_result:
    # 查询当前批次的单点数据作为临时基准
    current_query = f"""
        SELECT {kpi_name} as current_value
        FROM highway.batch_kpi_summary
        WHERE entity_id = %s AND dimension = %s AND pattern_type = %s
        ORDER BY batch_id DESC LIMIT 1
    """
    current_result = db.execute_query(current_query, params)

    if current_result and current_result[0]['current_value'] is not None:
        current_value = current_result[0]['current_value']
        return {
            'baseline_mean': current_value,  # ← 使用当前值作为临时基准
            'baseline_std': current_value * 0.1,  # ← 假设10%的波动
            'upper_threshold': current_value * 1.2,
            'lower_threshold': current_value * 0.8,
            'batch_count': 1,
            'data_available': True,
            'is_temporary_baseline': True  # ← 标记为临时基准
        }
    else:
        return None  # ← 完全无数据时返回None
```

#### 修复点2：前端None值处理

**文件**: `web/monitoring/kpi_trend.html`

```javascript
// 当前实现（第1257-1264行）
const baselineValues = trendData.map(() => baseline.baseline_mean);  // ← 如果baseline_mean=null会报错

// ✅ 修复：检查baseline有效性
function updateTrendChart() {
    if (!currentData || !currentData.trend_data) return;

    const trendData = currentData.trend_data.reverse();
    const baseline = currentData.baseline;

    // ← 新增：检查baseline数据有效性
    const hasValidBaseline = baseline &&
                             baseline.baseline_mean !== null &&
                             baseline.baseline_mean !== undefined &&
                             baseline.data_available !== false;

    // 准备数据
    const batchIds = trendData.map(d => d.batch_id);
    const kpiValues = trendData.map(d => d.kpi_value);

    // ← 修复：仅在有有效基准线时绘制
    const series = [
        {
            name: currentData.kpi_name,
            type: 'line',
            data: kpiValues,
            // ...
        }
    ];

    if (hasValidBaseline) {
        const baselineValues = trendData.map(() => baseline.baseline_mean);
        series.push({
            name: '基线均值',
            type: 'line',
            data: baselineValues,
            lineStyle: { type: 'dashed', color: '#999' }
        });

        // 上下阈值线（如果存在）
        if (baseline.upper_threshold !== null) {
            series.push({
                name: '上阈值',
                type: 'line',
                data: trendData.map(() => baseline.upper_threshold),
                lineStyle: { type: 'dotted', color: '#f57c00' }
            });
        }

        if (baseline.lower_threshold !== null) {
            series.push({
                name: '下阈值',
                type: 'line',
                data: trendData.map(() => baseline.lower_threshold),
                lineStyle: { type: 'dotted', color: '#f57c00' }
            });
        }
    } else {
        // ← 新增：无基准线时显示提示
        console.warn(`KPI ${currentData.kpi_name} 无历史基准数据，仅显示趋势`);
    }

    const option = {
        series: series,
        // ...
    };

    trendChart.setOption(option);
}
```

#### 修复点3：KPI适配性验证

**文件**: `api/services/baseline_service.py`

```python
# ✅ 新增：KPI-维度适配性检查
KPI_DIMENSION_COMPATIBILITY = {
    'gantry': ['flow_mean', 'flow_p85', 'speed_mean', 'speed_std', 'free_flow_speed',
               'capacity_utilization', 'congestion_hours', 'speed_volatility_index'],
    'od': ['flow_mean', 'flow_p85', 'mtt_mean', 'tt50', 'tt85', 'tt95',
           'capacity_utilization', 'distance_km'],
    'tollsquare_on': ['flow_mean', 'flow_p85', 'capacity_utilization'],
    'tollsquare_off': ['flow_mean', 'flow_p85', 'capacity_utilization']
}

def fetch_baseline_stats(entity_id, dimension, pattern_type, kpi_name):
    # ← 新增：检查KPI是否适用于当前维度
    if kpi_name not in KPI_DIMENSION_COMPATIBILITY.get(dimension, []):
        logger.warning(f"KPI {kpi_name} 不适用于维度 {dimension}")
        return {
            'baseline_mean': None,
            'baseline_std': None,
            'error_message': f'KPI {kpi_name} 不适用于 {dimension} 维度'
        }

    # ... 继续原有逻辑
```

### 4.2 中期优化（优先级：🟡 High）

**修复目标**: 1-2天内实现智能基准线策略

#### 优化点1：实现多策略基准线

**文件**: `api/services/baseline_service.py`

```python
# ✅ 新增：基准线策略配置
BASELINE_STRATEGY_CONFIG = {
    # 历史均值策略
    'historical_mean': {
        'kpis': ['flow_mean', 'flow_p85', 'flow_p95', 'speed_mean', 'speed_std',
                 'mtt_mean', 'tt50', 'tt85', 'tt95', 'speed_volatility_index'],
        'method': 'historical_average'
    },
    # 理想值策略
    'ideal_value': {
        'kpis': ['capacity_utilization', 'vc_ratio', 'congestion_hours', 'free_flow_speed'],
        'values': {
            'capacity_utilization': 85.0,  # 85%（HCM理论阈值）
            'vc_ratio': 1.0,
            'congestion_hours': 0.0,  # 无拥堵
            'free_flow_speed': 120.0  # 设计速度（可根据路段类型调整）
        }
    },
    # 无基准线策略
    'no_baseline': {
        'kpis': ['distance_km', 'estimated_capacity', 'sample_count', 'data_completeness']
    }
}

def fetch_baseline_stats(entity_id, dimension, pattern_type, kpi_name):
    """
    智能基准线计算（支持多种策略）
    """
    # 检查KPI适配性
    if kpi_name not in KPI_DIMENSION_COMPATIBILITY.get(dimension, []):
        return None  # 不适配则返回None

    # 判断基准线策略
    if kpi_name in BASELINE_STRATEGY_CONFIG['ideal_value']['kpis']:
        # 策略1：使用理想值
        ideal_value = BASELINE_STRATEGY_CONFIG['ideal_value']['values'].get(kpi_name)
        if ideal_value is not None:
            return {
                'baseline_mean': ideal_value,
                'baseline_std': 0,  # 理想值无标准差
                'upper_threshold': ideal_value * 1.1,  # 允许10%偏差
                'lower_threshold': ideal_value * 0.9,
                'baseline_type': 'ideal_value',
                'data_available': True
            }

    elif kpi_name in BASELINE_STRATEGY_CONFIG['no_baseline']['kpis']:
        # 策略2：无基准线
        return {
            'baseline_mean': None,
            'baseline_type': 'no_baseline',
            'data_available': False
        }

    else:
        # 策略3：历史均值（默认）
        # ... 原有historical_baseline查询逻辑
        return fetch_historical_baseline(entity_id, dimension, pattern_type, kpi_name)
```

#### 优化点2：补全historical_baseline表数据

**文件**: SQL脚本

```sql
-- ✅ 补全缺失的历史基准数据（针对所有维度）
-- 执行时机：每周批次更新后运行

-- 更新门架维度历史基准
SELECT highway.update_historical_baseline('gantry', 3);

-- 更新OD维度历史基准
SELECT highway.update_historical_baseline('od', 3);

-- 更新收费广场维度历史基准（自动处理on和off）
SELECT highway.update_historical_baseline('tollsquare', 3);

-- 验证数据完整性
SELECT dimension, pattern_type, COUNT(*) as entity_count,
       COUNT(CASE WHEN flow_baseline_mean IS NOT NULL THEN 1 END) as flow_count,
       COUNT(CASE WHEN speed_baseline_mean IS NOT NULL THEN 1 END) as speed_count,
       COUNT(CASE WHEN mtt_baseline_mean IS NOT NULL THEN 1 END) as mtt_count
FROM highway.historical_baseline
GROUP BY dimension, pattern_type
ORDER BY dimension, pattern_type;
```

#### 优化点3：前端智能基准线绘制

**文件**: `web/monitoring/kpi_trend.html`

```javascript
// ✅ 智能基准线绘制逻辑
function renderBaselineSeries(baseline, kpiName, trendData) {
    const series = [];

    // 检查基准线类型
    const baselineType = baseline.baseline_type || 'historical_mean';

    if (baselineType === 'no_baseline') {
        // 无基准线：仅显示趋势
        return series;
    }

    if (baseline.baseline_mean === null || baseline.baseline_mean === undefined) {
        // 数据缺失：显示警告
        console.warn(`KPI ${kpiName} 缺少基准线数据`);
        return series;
    }

    // 绘制基准线
    const baselineValues = trendData.map(() => baseline.baseline_mean);

    series.push({
        name: baselineType === 'ideal_value' ? '理想基准' : '历史基准',
        type: 'line',
        data: baselineValues,
        smooth: true,
        itemStyle: {
            color: baselineType === 'ideal_value' ? '#2e7d32' : '#999'  // 理想值用绿色，历史值用灰色
        },
        lineStyle: {
            width: 2,
            type: 'dashed'
        },
        markPoint: {
            data: baselineType === 'ideal_value' ? [{
                name: '理想阈值',
                value: baseline.baseline_mean,
                xAxis: trendData.length - 1,
                yAxis: baseline.baseline_mean,
                label: {
                    formatter: baselineType === 'ideal_value'
                        ? `理想值: ${baseline.baseline_mean.toFixed(1)}%`
                        : ''
                }
            }] : []
        }
    });

    // 绘制阈值线（仅历史均值策略）
    if (baselineType === 'historical_mean' && baseline.upper_threshold !== null) {
        series.push({
            name: '上阈值 (+2σ)',
            type: 'line',
            data: trendData.map(() => baseline.upper_threshold),
            lineStyle: { type: 'dotted', color: '#f57c00', width: 1 }
        });

        series.push({
            name: '下阈值 (-2σ)',
            type: 'line',
            data: trendData.map(() => baseline.lower_threshold),
            lineStyle: { type: 'dotted', color: '#f57c00', width: 1 }
        });
    }

    return series;
}
```

### 4.3 长期改进（优先级：🟢 Medium）

#### 改进点1：基准线配置界面

**目标**: 允许用户自定义基准线策略

**UI设计**:
```
[KPI趋势分析页面]
┌────────────────────────────────────────┐
│ 基准线设置 🔧                          │
├────────────────────────────────────────┤
│ □ 显示基准线                          │
│ ● 历史均值（16批次平均）              │
│ ○ 理想值（85%容量）                   │
│ ○ 自定义值：_____                     │
│                                        │
│ □ 显示阈值线（±2σ）                  │
│ □ 显示置信区间（阴影）                │
└────────────────────────────────────────┘
```

#### 改进点2：数据质量监控

**目标**: 实时监控基准线数据完整性

```sql
-- ✅ 创建数据质量监控视图
CREATE OR REPLACE VIEW highway.v_baseline_data_quality AS
SELECT
    dimension,
    pattern_type,
    COUNT(DISTINCT entity_id) as total_entities,
    COUNT(CASE WHEN flow_baseline_mean IS NOT NULL THEN 1 END) as flow_baseline_count,
    COUNT(CASE WHEN speed_baseline_mean IS NOT NULL THEN 1 END) as speed_baseline_count,
    COUNT(CASE WHEN mtt_baseline_mean IS NOT NULL THEN 1 END) as mtt_baseline_count,
    ROUND(100.0 * COUNT(CASE WHEN flow_baseline_mean IS NOT NULL THEN 1 END) / NULLIF(COUNT(DISTINCT entity_id), 0), 2) as flow_coverage_pct,
    ROUND(100.0 * COUNT(CASE WHEN speed_baseline_mean IS NOT NULL THEN 1 END) / NULLIF(COUNT(DISTINCT entity_id), 0), 2) as speed_coverage_pct,
    ROUND(100.0 * COUNT(CASE WHEN mtt_baseline_mean IS NOT NULL THEN 1 END) / NULLIF(COUNT(DISTINCT entity_id), 0), 2) as mtt_coverage_pct
FROM highway.historical_baseline
GROUP BY dimension, pattern_type
ORDER BY dimension, pattern_type;

-- 查询示例
SELECT * FROM highway.v_baseline_data_quality;
```

#### 改进点3：自动化测试

**目标**: 自动检测基准线配置错误

```python
# tests/test_baseline_logic.py
import pytest
from api.services.baseline_service import fetch_baseline_stats

def test_baseline_should_not_be_zero():
    """测试：基准线不应为0（除非是congestion_hours等理想值为0的指标）"""
    result = fetch_baseline_stats(
        entity_id='G000551001000110010',
        dimension='gantry',
        pattern_type='workday',
        kpi_name='flow_mean'
    )

    assert result is not None, "基准线数据不应为None"

    if result.get('data_available'):
        assert result['baseline_mean'] > 0, \
            f"flow_mean的基准线不应为0，实际值：{result['baseline_mean']}"

def test_kpi_dimension_compatibility():
    """测试：KPI-维度适配性检查"""
    # 门架维度查询行程时间（不适配）
    result = fetch_baseline_stats(
        entity_id='G000551001000110010',
        dimension='gantry',
        pattern_type='workday',
        kpi_name='mtt_mean'  # ← 行程时间仅OD有效
    )

    assert result is None or result.get('error_message') is not None, \
        "门架维度不应返回行程时间基准线"

def test_ideal_value_baseline():
    """测试：理想值基准线策略"""
    result = fetch_baseline_stats(
        entity_id='G000551001000110010',
        dimension='gantry',
        pattern_type='workday',
        kpi_name='capacity_utilization'
    )

    assert result is not None
    assert result['baseline_mean'] == 85.0, \
        f"容量利用率基准线应为85%，实际值：{result['baseline_mean']}"
    assert result['baseline_type'] == 'ideal_value'
```

---

## 5. 可视化策略建议

### 5.1 分组绘制策略

根据KPI特性，建议采用**分组绘制**策略，而非单一趋势图：

| 图表组         | 包含KPI                                      | 图表类型           | 基准线策略       |
| -------------- | -------------------------------------------- | ------------------ | ---------------- |
| **流量组**     | flow_mean, flow_p85, flow_p95                | 折线图（共享Y轴）  | 历史均值 + 阈值  |
| **速度组**     | speed_mean, free_flow_speed                  | 折线图             | 历史均值 + 理想值|
| **时间组**     | mtt_mean, tt50, tt85, tt95                   | 折线图（共享Y轴）  | 历史均值 + 阈值  |
| **容量组**     | capacity_utilization, vc_ratio               | 折线图 + 面积图    | 理想值（85%/1.0）|
| **拥堵组**     | congestion_hours, speed_volatility_index     | 柱状图 + 折线图    | 理想值（0）      |
| **质量组**     | data_completeness, speed_coverage_pct        | 柱状图             | 理想值（100%）   |

### 5.2 推荐的图表布局

**方案1：单KPI深度分析（当前实现）**
```
┌─────────────────────────────────────────┐
│ 📊 speed_mean 趋势分析（最近16批次）   │
├─────────────────────────────────────────┤
│                                         │
│   ┌─────────────────────────────┐       │
│   │   实际值（蓝色粗线）        │       │
│   │   历史基准（灰色虚线）      │       │
│   │   上阈值（橙色点线）        │       │
│   │   下阈值（橙色点线）        │       │
│   └─────────────────────────────┘       │
│                                         │
│ 当前值: 82.5 km/h | 基准: 85.0 km/h    │
│ 偏离度: -2.9% (Normal)                 │
└─────────────────────────────────────────┘
```

**方案2：多KPI组合对比（推荐新增）**
```
┌─────────────────────────────────────────┐
│ 📊 流量类KPI综合趋势                   │
├─────────────────────────────────────────┤
│                                         │
│   ┌─ Flow_Mean ─ Flow_P85 ─ Flow_P95 ┐ │
│   │   (共享Y轴，不同颜色)             │ │
│   │   历史基准（各自虚线）            │ │
│   └───────────────────────────────────┘ │
│                                         │
│ Flow_Mean: 350 veh/h (基准: 345)       │
│ Flow_P85:  480 veh/h (基准: 475)       │
│ Flow_P95:  585 veh/h (基准: 580)       │
└─────────────────────────────────────────┘
```

**方案3：对比视图（推荐新增）**
```
┌─────────────────────────────────────────┐
│ 📊 批次对比：20250915 vs 基准          │
├─────────────────────────────────────────┤
│                                         │
│   ┌─────────────────────────────┐       │
│   │   雷达图（8个KPI维度）      │       │
│   │   - 当前批次（蓝色）        │       │
│   │   - 历史基准（灰色）        │       │
│   │   - 理想值（绿色虚线）      │       │
│   └─────────────────────────────┘       │
│                                         │
│ 异常指标：                              │
│ ⚠️ capacity_utilization: 92% (基准85%) │
│ ⚠️ congestion_hours: 5h (基准0h)       │
└─────────────────────────────────────────┘
```

### 5.3 不适合趋势分析的KPI

以下KPI **不推荐绘制趋势图**：

| KPI指标           | 不推荐原因                                           | 替代展示方式                   |
| ----------------- | ---------------------------------------------------- | ------------------------------ |
| distance_km       | 固定值，不随时间变化                                 | 静态标注（OD对属性）           |
| estimated_capacity| 计算值，变化幅度小                                   | 表格显示（容量评估表）         |
| sample_count      | 技术指标，非业务KPI                                  | 数据质量报告（单独页面）       |
| free_flow_speed   | 相对稳定，变化缓慢                                   | 表格显示 + 异常告警            |
| data_completeness | 质量指标，应单独监控                                 | 数据质量仪表板                 |

---

## 6. 实施路线图

### Phase 1: 紧急修复（T+2小时）

**目标**: 确保基准线不再显示为0

| 任务ID | 任务描述                               | 负责人   | 预计工时 | 文件                            |
| ------ | -------------------------------------- | -------- | -------- | ------------------------------- |
| T001   | 修改baseline_service.py返回None       | 后端开发 | 0.5h     | api/services/baseline_service.py|
| T002   | 前端添加None值检查                     | 前端开发 | 0.5h     | web/monitoring/kpi_trend.html   |
| T003   | 添加KPI-维度适配性检查                 | 后端开发 | 0.5h     | api/services/baseline_service.py|
| T004   | 测试验证（门架/OD/收费广场各3个实体）  | 测试     | 0.5h     | -                               |

### Phase 2: 智能基准线（T+2天）

**目标**: 实现多策略基准线

| 任务ID | 任务描述                               | 负责人   | 预计工时 | 文件                            |
| ------ | -------------------------------------- | -------- | -------- | ------------------------------- |
| T101   | 实现BASELINE_STRATEGY_CONFIG配置      | 后端开发 | 2h       | api/services/baseline_service.py|
| T102   | 补全historical_baseline表数据         | 数据工程 | 1h       | SQL脚本                         |
| T103   | 前端实现智能基准线绘制                 | 前端开发 | 2h       | web/monitoring/kpi_trend.html   |
| T104   | 添加理想值基准线标注                   | 前端开发 | 1h       | web/monitoring/kpi_trend.html   |
| T105   | 集成测试（所有KPI×所有维度）           | 测试     | 2h       | tests/                          |

### Phase 3: 用户体验优化（T+1周）

**目标**: 提供配置界面和质量监控

| 任务ID | 任务描述                               | 负责人   | 预计工时 | 文件                            |
| ------ | -------------------------------------- | -------- | -------- | ------------------------------- |
| T201   | 设计基准线配置UI                       | 前端开发 | 4h       | web/monitoring/kpi_trend.html   |
| T202   | 实现数据质量监控视图                   | 后端开发 | 2h       | SQL视图                         |
| T203   | 添加基准线说明文档（用户手册）         | 技术写作 | 2h       | docs/用户手册/                  |
| T204   | 添加自动化测试                         | 测试     | 4h       | tests/test_baseline_logic.py    |
| T205   | 性能优化（缓存策略）                   | 后端开发 | 2h       | api/utils/cache_decorator.py    |

---

## 7. 验收标准

### 7.1 功能验收

| 验收项                                 | 验收标准                                           | 测试方法                               |
| -------------------------------------- | -------------------------------------------------- | -------------------------------------- |
| 基准线不再为0                          | 所有KPI趋势图的基准线值 > 0（除congestion_hours） | 手工测试：查看10个随机实体的趋势图     |
| KPI-维度适配性检查                     | 门架查询mtt_mean返回错误提示或空                   | 单元测试：test_kpi_dimension_compatibility |
| 理想值基准线                           | capacity_utilization基准线=85%                     | 手工测试：查看容量利用率趋势图         |
| 数据缺失处理                           | 无历史数据时不绘制基准线，显示提示                 | 手工测试：查看新增实体的趋势图         |

### 7.2 性能验收

| 验收项                                 | 验收标准                                           | 测试方法                               |
| -------------------------------------- | -------------------------------------------------- | -------------------------------------- |
| API响应时间                            | /api/kpi/trend接口响应时间 < 500ms                | 性能测试：100次并发请求                |
| 前端渲染时间                           | 趋势图渲染时间 < 1s                                | 前端性能测试：Chrome DevTools          |

### 7.3 数据质量验收

| 验收项                                 | 验收标准                                           | 测试方法                               |
| -------------------------------------- | -------------------------------------------------- | -------------------------------------- |
| historical_baseline覆盖率             | 所有维度×模式的实体覆盖率 > 95%                   | SQL查询：v_baseline_data_quality视图   |
| 基准线有效性                           | 基准线值在合理范围内（如speed: 60-120 km/h）      | 数据校验脚本                           |

---

## 8. 风险与缓解措施

| 风险ID | 风险描述                               | 影响程度 | 概率 | 缓解措施                               |
| ------ | -------------------------------------- | -------- | ---- | -------------------------------------- |
| R001   | historical_baseline表数据缺失         | High     | 中   | 使用fallback策略（batch_kpi_summary）  |
| R002   | 理想值基准不符合实际（如85%过于保守） | Medium   | 低   | 提供配置界面，允许用户自定义           |
| R003   | 前端兼容性问题（旧浏览器不支持）       | Low      | 低   | 添加polyfill，降级处理                 |
| R004   | 性能下降（多策略查询增加复杂度）       | Medium   | 中   | 使用缓存（cache_decorator）            |

---

## 9. 参考文献

1. **Highway Capacity Manual (HCM) 6th Edition** - 容量利用率理论基础
2. **HOMDS v0.8.0升级方案** - KPI定义与计算方法
3. **baseline_schema数据说明** - 基准数据结构
4. **highway_schema数据说明** - KPI数据表结构

---

## 10. 附录

### 附录A: KPI单位速查表

| KPI指标               | 单位     | 说明                               |
| --------------------- | -------- | ---------------------------------- |
| flow_mean/p85/p95     | veh/h    | 车辆/小时（已从5分钟粒度换算）     |
| speed_mean/std/p85    | km/h     | 千米/小时                          |
| free_flow_speed       | km/h     | 千米/小时                          |
| mtt_mean/tt50/tt85    | 分钟     | 分钟（已从秒换算）                 |
| capacity_utilization  | %        | 百分比（0-100）                    |
| vc_ratio              | 无量纲   | 比值（0-2，通常0-1.2）             |
| congestion_hours      | 小时     | 小时数（0-168，周最大168小时）     |
| speed_volatility_index| %        | 百分比（变异系数CV）               |
| distance_km           | km       | 千米                               |

### 附录B: 基准线颜色规范

| 基准线类型     | 颜色代码 | 线型   | 粗细 | 示例                     |
| -------------- | -------- | ------ | ---- | ------------------------ |
| 历史均值       | #999999  | 虚线   | 2px  | 灰色虚线（常规基准）     |
| 理想值         | #2e7d32  | 实线   | 2px  | 绿色实线（设计目标）     |
| 上阈值（+2σ） | #f57c00  | 点线   | 1px  | 橙色点线（预警上限）     |
| 下阈值（-2σ） | #f57c00  | 点线   | 1px  | 橙色点线（预警下限）     |
| 实际值         | #667eea  | 实线   | 3px  | 蓝色粗线（当前批次数据） |

---

**报告结束**

**下一步行动**:
1. ✅ 立即执行Phase 1紧急修复（预计2小时）
2. 📅 安排Phase 2开发（本周内完成）
3. 📊 建立数据质量监控仪表板（下周）

**联系人**:
- 技术负责人: [待填写]
- 数据工程师: [待填写]
- 测试负责人: [待填写]
