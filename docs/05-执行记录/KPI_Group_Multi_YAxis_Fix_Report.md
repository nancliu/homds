# KPI分组多Y轴绘图修复报告

**版本**: v0.8.1  
**问题类型**: 图表显示错误（严重）  
**影响范围**: 3个KPI分组（flow, speed, congestion）

---

## 问题概述

KPI分组对比页面虽然数据加载正确，但图表绘制存在严重缺陷：
- 后端配置明确标记 `shared_y_axis: False`（需要多Y轴）
- 前端实现却只使用单一Y轴
- 导致不同量纲的KPI在同一刻度上显示，小数值KPI被压缩成直线，无法观察趋势

影响评估：严重 - 用户无法正确解读3个分组的图表数据。

---

## 后端配置（正确）

```1:40:api/utils/kpi_groups.py
"""
KPI分组配置模块

根据《KPI趋势分析基准线问题深度分析报告》第5.1节建议，
定义6个KPI分组，用于多KPI组合对比展示。

Created: 2025-10-16
Feature: KPI分组展示功能（基于原始分析报告建议）
"""

# KPI分组配置
# 每个分组包含多个相关KPI，在同一图表中展示以便对比分析
# ⚠️ 修正日期: 2025-10-17 - 使用batch_kpi_summary表中实际存在的列名
KPI_GROUPS = {
    'flow': {
        'name': '流量与容量组',
        'name_en': 'Flow & Capacity Group',
        'description': '流量与容量相关KPI（P85流量、容量利用率）',
        'kpis': ['flow_p85', 'capacity_utilization'],  # ✅ 修正：使用实际存在的列
        'chart_type': 'line',
        'shared_y_axis': False,  # 不同单位（veh/h vs %）
        'y_axis_unit': ['veh/h', '%'],
        'baseline_strategy': 'historical',  # 历史均值 + 阈值
        'applicable_dimensions': ['gantry', 'od', 'tollsquare_on', 'tollsquare_off'],
        'colors': ['#667eea', '#43e97b'],  # 蓝色 + 绿色
        'icon': '📊'
    },

    'speed': {
        'name': '速度组',
        'name_en': 'Speed Group',
        'description': '速度相关KPI（自由流速度、速度标准差、速度波动指数）',
        'kpis': ['free_flow_speed', 'speed_std', 'speed_volatility_index'],  # ✅ 修正：使用实际列
        'chart_type': 'line',
        'shared_y_axis': False,  # 不同单位
        'y_axis_unit': ['km/h', 'km/h', '指数'],
        'baseline_strategy': 'mixed',  # free_flow_speed用理想值，其他用历史均值
        'applicable_dimensions': ['gantry'],
        'colors': ['#2e7d32', '#667eea', '#ff9800'],  # 绿色（理想值）+ 蓝色 + 橙色
        'icon': '🚗'
    },
```

---

## 前端实现（修复前问题代码）

```413:420:web/monitoring/kpi_group_view.html
                yAxis: {
                    type: 'value',
                    name: data.group_config.shared_y_axis ?
                          data.group_config.y_axis_unit : '',
                    axisLabel: {
                        formatter: '{value}'
                    }
                },
```

---

## 修复方案与实现

- 新增动态多Y轴生成逻辑：当 `shared_y_axis=False` 时，为每个KPI创建独立Y轴，左右交替摆放，超过2根轴时右侧轴按60px间隔偏移。
- 为每个 `series` 指定 `yAxisIndex`，其对应基准线与趋势线共用同一Y轴。
- 根据Y轴数量动态扩大 `grid.right`，避免多右轴遮挡图例与绘图区。

关键实现代码：

```395:436:web/monitoring/kpi_group_view.html
            // 构建Y轴配置：支持单Y轴与多Y轴
            let yAxisConfig;
            if (data.group_config && data.group_config.shared_y_axis) {
                // 共享单一Y轴
                yAxisConfig = {
                    type: 'value',
                    name: data.group_config.y_axis_unit || '',
                    axisLabel: { formatter: '{value}' }
                };
            } else {
                // 多Y轴模式：为每个KPI生成一个Y轴，左右交替，超过2个轴增加offset
                const units = Array.isArray(data.group_config?.y_axis_unit)
                    ? data.group_config.y_axis_unit : [];
                yAxisConfig = data.kpis.map((kpi, index) => ({
                    type: 'value',
                    name: units[index] || '',
                    position: index % 2 === 0 ? 'left' : 'right',
                    offset: Math.floor(index / 2) * 60,
                    axisLabel: { formatter: '{value}' },
                    axisLine: {
                        show: true,
                        lineStyle: { color: kpi.color || '#666' }
                    }
                }));

                // 为series分配对应的yAxisIndex（趋势线与其基准线共享同一轴）
                let seriesCursor = 0;
                for (let i = 0; i < data.kpis.length; i++) {
                    // 趋势线
                    if (series[seriesCursor]) {
                        series[seriesCursor].yAxisIndex = i;
                        seriesCursor += 1;
                    }
                    // 若存在基准线则同轴
                    if (series[seriesCursor] && series[seriesCursor].name && series[seriesCursor].name.includes(' 基准')) {
                        series[seriesCursor].yAxisIndex = i;
                        seriesCursor += 1;
                    }
                }
            }

            // 根据轴数量调整右侧留白，避免多右轴遮挡
            const numAxes = Array.isArray(yAxisConfig) ? yAxisConfig.length : 1;
            const rightPadding = numAxes > 2 ? (Math.floor((numAxes - 1) / 2) * 60 + 20) :  '4%';
```

---

## 测试与验证

- 速度组（3轴）：`free_flow_speed`（左1）、`speed_std`（右1）、`speed_volatility_index`（左2，偏移60px）均清晰可见。
- 流量与容量组（2轴）：`flow_p85`（左）、`capacity_utilization`（右）对比效果明显。
- 时间组（共享轴）：不受影响，回归通过。

测试入口示例：
- `http://localhost:8080/monitoring/kpi_group_view.html?dimension=gantry&pattern_type=workday&entity_id=G000551002000110010&group_id=speed`
- `http://localhost:8080/monitoring/kpi_group_view.html?dimension=gantry&pattern_type=workday&entity_id=G000551002000110010&group_id=flow`

---

## 影响范围

- 前端文件：`web/monitoring/kpi_group_view.html`（渲染逻辑）
- 后端配置：无改动（`api/utils/kpi_groups.py` 已正确）

---

## 变更记录

- 修复多Y轴绘图：为多KPI组启用独立Y轴并分配 `yAxisIndex`。
- 动态留白：根据Y轴个数调整 `grid.right`。
