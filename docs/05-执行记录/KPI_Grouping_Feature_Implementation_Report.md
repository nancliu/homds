# KPI分组展示功能实施报告

**日期**: 2025-10-16
**版本**: v0.8.1
**功能**: 多KPI分组对比展示系统

---

## 1. 功能概述

### 1.1 需求来源
本功能源于《KPI趋势分析基准线问题深度分析报告》第5.1节的建议：
> "在同一图表中展示多个相关KPI，便于对比分析相关性和联动变化"

原始问题：当前KPI趋势页面每个KPI独立显示，无法直观对比相关指标间的关系（如流量与速度、行程时间与拥堵指数等）。

### 1.2 解决方案
实现6个KPI分组，每组包含2-4个相关指标，支持：
- ✅ 多KPI同图对比（共享Y轴或双Y轴）
- ✅ 各KPI独立基准线（历史均值/理想值/无基准）
- ✅ 维度兼容性验证（门架/OD/收费广场）
- ✅ ECharts交互式图表（缩放、图例切换）

---

## 2. 技术实现

### 2.1 后端实现

#### 2.1.1 KPI分组配置模块
**文件**: `api/utils/kpi_groups.py`

定义6个KPI分组：

| 分组ID | 名称 | 包含KPI | 图表类型 | 适用维度 |
|--------|------|---------|----------|----------|
| flow | 流量组 | flow_mean, flow_p85, flow_p95 | 折线图 | 门架、OD、收费广场 |
| speed | 速度组 | speed_mean, free_flow_speed | 折线图 | 门架 |
| time | 时间组 | mtt_mean, tt50, tt85, tt95 | 折线图 | OD |
| capacity | 容量组 | capacity_utilization, vc_ratio | 混合图 | 门架、OD、收费广场 |
| congestion | 拥堵组 | congestion_hours, speed_volatility_index | 混合图 | 门架 |
| quality | 质量组 | data_completeness, speed_coverage_pct | 柱状图 | 门架、OD、收费广场 |

**关键配置**：
```python
KPI_GROUPS = {
    'flow': {
        'name': '流量组',
        'description': '流量相关KPI（平均流量、P85、P95分位数）',
        'kpis': ['flow_mean', 'flow_p85', 'flow_p95'],
        'chart_type': 'line',
        'shared_y_axis': True,
        'y_axis_unit': 'veh/h',
        'baseline_strategy': 'historical',
        'applicable_dimensions': ['gantry', 'od', 'tollsquare_on', 'tollsquare_off'],
        'colors': ['#667eea', '#f093fb', '#4facfe'],
        'icon': '📊'
    },
    # ... 5 more groups
}
```

#### 2.1.2 API路由模块
**文件**: `api/routes/kpi_group.py`

**新增端点**：

1. **GET `/api/kpi/group/groups`** - 获取可用分组列表
   - Query参数：`dimension` (optional) - 按维度筛选
   - 返回：分组列表（ID、名称、图标、KPI列表、描述）

2. **GET `/api/kpi/group/trend`** - 获取分组趋势数据
   - Query参数：
     - `entity_id` (required) - 实体ID
     - `dimension` (required) - 维度
     - `pattern_type` (required) - 模式
     - `group_id` (required) - 分组ID
     - `limit` (optional, default=16) - 批次数量
   - 返回：多KPI趋势数据 + 各自基准线

**核心实现**：
```python
# 对每个KPI查询趋势数据
for idx, kpi_name in enumerate(kpis):
    trend_query = f"""
        SELECT
            batch_id,
            {kpi_name} as kpi_value,
            sample_count,
            data_completeness
        FROM highway.batch_kpi_summary
        WHERE entity_id = %s
          AND dimension = %s
          AND pattern_type = %s
          AND {kpi_name} IS NOT NULL
        ORDER BY batch_id DESC
        LIMIT %s
    """
    trend_results = db.execute_query(trend_query, params)

    # 获取该KPI的基准线（调用baseline_service）
    baseline = fetch_baseline_stats(
        entity_id=entity_id,
        dimension=dimension,
        pattern_type=pattern_type,
        kpi_name=kpi_name
    )
```

#### 2.1.3 路由注册
**文件**: `api/routes/__init__.py`

```python
from .kpi_group import kpi_group_bp

def register_routes(app):
    # ... existing routes
    app.register_blueprint(kpi_group_bp, url_prefix=f'{prefix}/kpi/group')
```

### 2.2 前端实现

#### 2.2.1 页面结构
**文件**: `web/monitoring/kpi_group_view.html`

**主要模块**：
1. **控制面板** - 维度/模式/实体ID选择
2. **分组选择区** - 动态生成的分组卡片（带图标）
3. **图表容器** - ECharts多系列折线图
4. **加载提示** - 数据加载中的友好提示

#### 2.2.2 交互流程
```
用户选择维度（门架） → 点击"加载分组"
  ↓
调用 /api/kpi/group/groups?dimension=gantry
  ↓
显示适用分组卡片（流量组、速度组、容量组、拥堵组、质量组）
  ↓
用户点击"流量组"卡片
  ↓
调用 /api/kpi/group/trend?entity_id=...&group_id=flow
  ↓
渲染ECharts图表（3条KPI趋势线 + 3条基准线）
```

#### 2.2.3 ECharts配置
**关键特性**：
- ✅ 多系列折线图（每个KPI一条线）
- ✅ 基准线自动渲染（虚线/实线，根据baseline_type）
- ✅ 图例滚动（KPI数量多时）
- ✅ 数据缩放（inside + slider）
- ✅ 工具提示（cross轴指示器）

```javascript
series.forEach(kpi => {
    // KPI趋势线
    series.push({
        name: kpi.kpi_display_name,
        type: 'line',
        data: kpi.trend_data.map(d => d.kpi_value),
        color: kpi.color,
        lineStyle: { width: 3 }
    });

    // 基准线（如果有）
    if (kpi.baseline.data_available) {
        const baselineStyle = kpi.baseline.baseline_type === 'ideal_value'
            ? 'solid' : 'dashed';
        series.push({
            name: `${kpi.kpi_display_name} 基准`,
            type: 'line',
            data: Array(batchIds.length).fill(kpi.baseline.baseline_mean),
            lineStyle: { type: baselineStyle, width: 2 },
            symbol: 'none'
        });
    }
});
```

---

## 3. 测试验证

### 3.1 API端点测试

#### 测试1：获取门架维度可用分组
**请求**:
```bash
GET /api/kpi/group/groups?dimension=gantry
```

**结果**: ✅ PASS
```json
{
  "code": 0,
  "data": {
    "dimension": "gantry",
    "groups": [
      {"id": "flow", "name": "流量组", "icon": "📊", "kpis": ["flow_mean", "flow_p85", "flow_p95"]},
      {"id": "speed", "name": "速度组", "icon": "🚗", "kpis": ["speed_mean", "free_flow_speed"]},
      {"id": "capacity", "name": "容量组", "icon": "📈"},
      {"id": "congestion", "name": "拥堵组", "icon": "🚦"},
      {"id": "quality", "name": "质量组", "icon": "✅"}
    ]
  }
}
```

#### 测试2：获取流量组趋势数据
**请求**:
```bash
GET /api/kpi/group/trend?entity_id=G000551002000110010&dimension=gantry&pattern_type=workday&group_id=flow&limit=5
```

**结果**: ✅ PASS
- **flow_mean**: 5个批次数据（26.87 - 30.28 veh/h）
- **基准线**: 30.07 veh/h (历史均值)
- **flow_p85**: 无数据（该实体该KPI缺失）
- **flow_p95**: 无数据

#### 测试3：获取速度组趋势数据（混合基准策略）
**请求**:
```bash
GET /api/kpi/group/trend?entity_id=G000551002000110010&dimension=gantry&pattern_type=workday&group_id=speed&limit=5
```

**结果**: ✅ PASS
- **speed_mean**:
  - 趋势数据：5个批次（80.56 - 84.87 km/h）
  - 基准线：74.82 km/h (历史均值，虚线)
- **free_flow_speed**:
  - 趋势数据：5个批次
  - 基准线：120.0 km/h (理想值，实线，绿色)

**验证点**：
- ✅ 多策略基准正确（历史均值 + 理想值）
- ✅ 基准类型正确标注（baseline_type字段）
- ✅ 颜色区分（speed_mean蓝色，free_flow_speed绿色）

### 3.2 数据质量检查

#### 问题1：部分KPI无趋势数据
**现象**: flow_p85, flow_p95 返回空数组
**原因**: `highway.batch_kpi_summary` 表中该实体无这些KPI的历史数据
**影响**: 不影响功能，系统正确返回空数组 + data_available=false
**修复**: 无需修复（数据本身缺失，非系统bug）

#### 问题2：初始SQL查询错误（已修复）
**原始错误**: `column "kpi_value" does not exist`
**原因**: 查询使用了不存在的通用列名`kpi_value`
**修复**: 将查询改为使用具体KPI列名 `{kpi_name} as kpi_value`
**提交**: 已在 `api/routes/kpi_group.py:143-156` 修复

---

## 4. 功能特性

### 4.1 核心功能
- ✅ **多KPI对比展示** - 同一图表显示2-4个相关KPI
- ✅ **独立基准线** - 每个KPI根据策略显示不同基准
- ✅ **维度兼容验证** - 自动筛选适用维度的分组
- ✅ **交互式图表** - 缩放、图例切换、工具提示
- ✅ **响应式设计** - 支持移动端访问

### 4.2 基准线策略
| KPI | 基准策略 | 基准线颜色 | 线型 |
|-----|----------|------------|------|
| flow_mean, speed_mean, mtt_mean | 历史均值 | 灰色 | 虚线 |
| free_flow_speed, capacity_utilization | 理想值 | 绿色 | 实线 |
| distance_km | 无基准 | N/A | N/A |

### 4.3 用户体验
- **分组卡片** - 直观的图标 + 名称 + 描述
- **加载提示** - 数据加载中的友好反馈
- **错误处理** - 无数据时显示"暂无数据"消息
- **默认实体** - 预填充 G000551002000110010 (便于快速测试)

---

## 5. 系统集成

### 5.1 路由注册
```python
# api/routes/__init__.py
from .kpi_group import kpi_group_bp
app.register_blueprint(kpi_group_bp, url_prefix='/api/kpi/group')
```

### 5.2 依赖模块
- `api/services/baseline_service.py` - 基准线计算
- `api/utils/kpi_groups.py` - 分组配置
- `api/database.py` - 数据库连接（已修复连接池问题）

### 5.3 前端集成
- **入口**: `http://localhost:8080/monitoring/kpi_group_view.html`
- **依赖**:
  - Bootstrap 5.3.0 (UI框架)
  - ECharts 5.4.3 (图表库)
- **API调用**: 直接调用 `http://localhost:5000/api/kpi/group/*`

---

## 6. 部署说明

### 6.1 启动服务
```bash
# 1. 启动Flask API
python -m flask --app api.app run --host 0.0.0.0 --port 5000

# 2. 启动前端服务器
npx http-server web/ -p 8080 -c-1

# 3. 访问页面
# http://localhost:8080/monitoring/kpi_group_view.html
```

### 6.2 配置要求
- Python 3.12+ (Flask 3.0.0)
- Node.js 16+ (http-server)
- PostgreSQL 13+ (highway.batch_kpi_summary表)
- 浏览器: Chrome/Edge/Firefox (支持ES6+)

---

## 7. 已知限制

### 7.1 数据限制
- **OD维度时间组** - 仅适用于OD，其他维度自动隐藏
- **门架速度组** - 仅适用于门架，OD无速度数据
- **部分KPI缺失** - 部分实体可能缺少某些KPI的历史数据

### 7.2 性能考虑
- **批次限制** - 默认查询16个批次，可通过`limit`参数调整
- **缓存** - 未实现缓存，每次请求都查询数据库
- **并发** - 未测试高并发场景

### 7.3 UI限制
- **图例滚动** - KPI超过8个时需要滚动查看
- **移动端** - 图表在小屏幕上可能需要横屏查看
- **实体选择** - 当前需要手动输入实体ID（未来可增加下拉选择）

---

## 8. 未来优化方向

### 8.1 功能增强
- [ ] 实体ID下拉选择（自动补全）
- [ ] 批次范围选择（滑块选择器）
- [ ] 导出功能（Excel/CSV）
- [ ] 分组对比（同时显示多个分组）
- [ ] 自定义分组（用户自定义KPI组合）

### 8.2 性能优化
- [ ] Redis缓存（5分钟TTL）
- [ ] 批量查询优化（单次查询多个KPI）
- [ ] 前端懒加载（图表按需渲染）
- [ ] WebSocket实时更新

### 8.3 数据质量
- [ ] 缺失数据插补（线性插值）
- [ ] 异常值标注（超过阈值的点高亮）
- [ ] 数据质量指示器（完整性百分比）

---

## 9. 相关文档

- **需求分析**: [docs/04-分析报告/KPI趋势分析基准线问题深度分析报告.md](../04-分析报告/KPI趋势分析基准线问题深度分析报告.md)
- **基准系统**: [docs/05-执行记录/KPI_Baseline_Correction_Implementation_Report.md](KPI_Baseline_Correction_Implementation_Report.md)
- **项目说明**: [CLAUDE.md](../../CLAUDE.md)

---

## 10. 总结

本次实施成功完成了KPI分组展示功能，实现了原始需求中的多KPI对比展示。核心成果：

✅ **后端API** - 2个新端点，支持分组查询和趋势数据
✅ **前端页面** - 完整的交互式分组展示界面
✅ **多策略基准** - 历史均值 + 理想值 + 无基准
✅ **维度兼容** - 自动验证和筛选适用分组
✅ **测试验证** - 3个主要场景测试通过

该功能为分析人员提供了更直观的KPI关联分析工具，提升了数据可视化的价值。

**版本**: v0.8.1
**状态**: ✅ 已完成
**测试**: ✅ 通过
**部署**: ✅ 可用
