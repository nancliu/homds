"""
KPI分组配置模块

根据《KPI趋势分析基准线问题深度分析报告》第5.1节建议，
定义6个KPI分组，用于多KPI组合对比展示。

Created: 2025-10-16
Feature: KPI分组展示功能（基于原始分析报告建议）
"""

# KPI分组配置
# 每个分组包含多个相关KPI，在同一图表中展示以便对比分析
KPI_GROUPS = {
    'flow': {
        'name': '流量组',
        'name_en': 'Flow Group',
        'description': '流量相关KPI（平均流量、P85、P95分位数）',
        'kpis': ['flow_mean', 'flow_p85', 'flow_p95'],
        'chart_type': 'line',
        'shared_y_axis': True,
        'y_axis_unit': 'veh/h',
        'baseline_strategy': 'historical',  # 历史均值 + 阈值
        'applicable_dimensions': ['gantry', 'od', 'tollsquare_on', 'tollsquare_off'],
        'colors': ['#667eea', '#f093fb', '#4facfe'],  # 蓝紫渐变
        'icon': '📊'
    },

    'speed': {
        'name': '速度组',
        'name_en': 'Speed Group',
        'description': '速度相关KPI（平均速度、自由流速度）',
        'kpis': ['speed_mean', 'free_flow_speed'],
        'chart_type': 'line',
        'shared_y_axis': True,
        'y_axis_unit': 'km/h',
        'baseline_strategy': 'mixed',  # speed_mean用历史均值，free_flow_speed用理想值
        'applicable_dimensions': ['gantry'],
        'colors': ['#667eea', '#2e7d32'],  # 蓝色 + 绿色（理想值）
        'icon': '🚗'
    },

    'time': {
        'name': '时间组',
        'name_en': 'Travel Time Group',
        'description': '行程时间相关KPI（平均行程时间、P50、P85、P95分位数）',
        'kpis': ['mtt_mean', 'tt50', 'tt85', 'tt95'],
        'chart_type': 'line',
        'shared_y_axis': True,
        'y_axis_unit': '分钟',
        'baseline_strategy': 'historical',  # 历史均值 + 阈值
        'applicable_dimensions': ['od'],
        'colors': ['#667eea', '#f093fb', '#4facfe', '#43e97b'],  # 渐变色系
        'icon': '⏱️'
    },

    'capacity': {
        'name': '容量组',
        'name_en': 'Capacity Group',
        'description': '容量利用率相关KPI（容量利用率、流量容量比）',
        'kpis': ['capacity_utilization', 'vc_ratio'],
        'chart_type': 'mixed',  # 折线图 + 面积图
        'shared_y_axis': False,  # 不同单位，使用双Y轴
        'y_axis_unit': ['%', 'ratio'],
        'baseline_strategy': 'ideal',  # 理想值（85%、1.0）
        'applicable_dimensions': ['gantry', 'od', 'tollsquare_on', 'tollsquare_off'],
        'colors': ['#2e7d32', '#f57c00'],  # 绿色（理想值）+ 橙色
        'icon': '📈'
    },

    'congestion': {
        'name': '拥堵组',
        'name_en': 'Congestion Group',
        'description': '拥堵相关KPI（拥堵小时数、速度波动指数）',
        'kpis': ['congestion_hours', 'speed_volatility_index'],
        'chart_type': 'mixed',  # 柱状图 + 折线图
        'shared_y_axis': False,  # 不同单位
        'y_axis_unit': ['小时', '指数'],
        'baseline_strategy': 'ideal',  # 理想值（0小时、低波动）
        'applicable_dimensions': ['gantry'],
        'colors': ['#f44336', '#ff9800'],  # 红色（拥堵）+ 橙色
        'icon': '🚦'
    },

    'quality': {
        'name': '质量组',
        'name_en': 'Data Quality Group',
        'description': '数据质量相关KPI（数据完整性、速度覆盖率）',
        'kpis': ['data_completeness', 'speed_coverage_pct'],
        'chart_type': 'bar',
        'shared_y_axis': True,
        'y_axis_unit': '%',
        'baseline_strategy': 'ideal',  # 理想值（100%）
        'applicable_dimensions': ['gantry', 'od', 'tollsquare_on', 'tollsquare_off'],
        'colors': ['#4caf50', '#8bc34a'],  # 绿色系
        'icon': '✅'
    }
}


# 反向映射：从KPI到所属分组
KPI_TO_GROUP = {}
for group_id, group_config in KPI_GROUPS.items():
    for kpi in group_config['kpis']:
        if kpi not in KPI_TO_GROUP:
            KPI_TO_GROUP[kpi] = []
        KPI_TO_GROUP[kpi].append(group_id)


# KPI显示名称映射（中文）
KPI_DISPLAY_NAMES = {
    # 流量类
    'flow_mean': '平均流量',
    'flow_p50': 'P50流量',
    'flow_p85': 'P85流量',
    'flow_p95': 'P95流量',

    # 速度类
    'speed_mean': '平均速度',
    'speed_std': '速度标准差',
    'speed_p85': 'P85速度',
    'free_flow_speed': '自由流速度',
    'speed_volatility_index': '速度波动指数',

    # 时间类
    'mtt_mean': '平均行程时间',
    'mtt_std': '行程时间标准差',
    'tt50': 'P50行程时间',
    'tt85': 'P85行程时间',
    'tt95': 'P95行程时间',

    # 容量类
    'capacity_utilization': '容量利用率',
    'vc_ratio': '流量容量比',
    'estimated_capacity': '估算容量',

    # 拥堵类
    'congestion_hours': '拥堵小时数',

    # 质量类
    'data_completeness': '数据完整性',
    'speed_coverage_pct': '速度覆盖率',
    'speed_data_quality': '速度数据质量',

    # 其他
    'distance_km': '距离'
}


def get_group_config(group_id):
    """
    获取分组配置

    Args:
        group_id: 分组ID（flow, speed, time, capacity, congestion, quality）

    Returns:
        dict: 分组配置，如果不存在返回None
    """
    return KPI_GROUPS.get(group_id)


def get_kpi_groups_for_dimension(dimension):
    """
    获取适用于指定维度的所有KPI分组

    Args:
        dimension: 维度名称（gantry, od, tollsquare_on, tollsquare_off）

    Returns:
        list: 适用的分组ID列表
    """
    applicable_groups = []
    for group_id, group_config in KPI_GROUPS.items():
        if dimension in group_config['applicable_dimensions']:
            applicable_groups.append({
                'id': group_id,
                'name': group_config['name'],
                'icon': group_config['icon'],
                'kpis': group_config['kpis'],
                'description': group_config['description']
            })
    return applicable_groups


def get_kpi_display_name(kpi_name):
    """
    获取KPI显示名称（中文）

    Args:
        kpi_name: KPI英文名称

    Returns:
        str: 中文显示名称，如果未找到则返回英文名
    """
    return KPI_DISPLAY_NAMES.get(kpi_name, kpi_name)


def validate_group_dimension_compatibility(group_id, dimension):
    """
    验证分组和维度的兼容性

    Args:
        group_id: 分组ID
        dimension: 维度名称

    Returns:
        tuple: (is_valid: bool, error_message: str | None)
    """
    group_config = get_group_config(group_id)

    if not group_config:
        return False, f"未知的KPI分组: {group_id}"

    if dimension not in group_config['applicable_dimensions']:
        return False, f"{group_config['name']}不适用于{dimension}维度"

    return True, None


# 导出接口
__all__ = [
    'KPI_GROUPS',
    'KPI_TO_GROUP',
    'KPI_DISPLAY_NAMES',
    'get_group_config',
    'get_kpi_groups_for_dimension',
    'get_kpi_display_name',
    'validate_group_dimension_compatibility'
]
