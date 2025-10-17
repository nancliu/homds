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
        'description': '速度相关KPI（中位速度、85分位速度、自由流速度、速度标准差、速度波动指数）',
        'kpis': ['speed_p50', 'speed_p85', 'free_flow_speed', 'speed_std', 'speed_volatility_index'],  # v0.8.1新增speed_p50/p85
        'chart_type': 'line',
        'shared_y_axis': False,  # 不同单位
        'y_axis_unit': ['km/h', 'km/h', 'km/h', 'km/h', '指数'],
        'baseline_strategy': 'mixed',  # free_flow_speed用理想值，p50/p85/std用历史均值
        'applicable_dimensions': ['gantry'],
        'colors': ['#667eea', '#43e97b', '#2e7d32', '#ff9800', '#f093fb'],  # 蓝色 + 青绿 + 深绿 + 橙色 + 紫色
        'icon': '🚗'
    },

    'time': {
        'name': '行程时间组',
        'name_en': 'Travel Time Group',
        'description': '行程时间相关KPI（平均行程时间、P85行程时间）',
        'kpis': ['mtt_mean', 'mtt_p85'],  # ✅ 修正：仅保留实际存在的列
        'chart_type': 'line',
        'shared_y_axis': True,
        'y_axis_unit': '分钟',
        'baseline_strategy': 'historical',  # 历史均值 + 阈值
        'applicable_dimensions': ['od'],
        'colors': ['#667eea', '#f093fb'],  # 蓝紫渐变
        'icon': '⏱️'
    },

    'congestion': {
        'name': '拥堵组',
        'name_en': 'Congestion Group',
        'description': '拥堵相关KPI（拥堵小时数、速度波动指数）',
        'kpis': ['congestion_hours', 'speed_volatility_index'],  # ✅ 已存在
        'chart_type': 'mixed',  # 柱状图 + 折线图
        'shared_y_axis': False,  # 不同单位
        'y_axis_unit': ['小时', '指数'],
        'baseline_strategy': 'ideal',  # 理想值（0小时、低波动）
        'applicable_dimensions': ['gantry'],
        'colors': ['#f44336', '#ff9800'],  # 红色（拥堵）+ 橙色
        'icon': '🚦'
    },

    'quality': {
        'name': '数据质量组',
        'name_en': 'Data Quality Group',
        'description': '数据质量相关KPI（数据完整性）',
        'kpis': ['data_completeness'],  # ✅ 修正：移除不存在的speed_coverage_pct
        'chart_type': 'bar',
        'shared_y_axis': True,
        'y_axis_unit': '%',
        'baseline_strategy': 'ideal',  # 理想值（100%）
        'applicable_dimensions': ['gantry', 'od', 'tollsquare_on', 'tollsquare_off'],
        'colors': ['#4caf50'],  # 绿色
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


# KPI显示名称映射（中文）- 仅包含batch_kpi_summary表中实际存在的列
KPI_DISPLAY_NAMES = {
    # 流量类 - ✅ 实际存在
    'flow_p85': 'P85流量',

    # 速度类 - ✅ 实际存在 (v0.8.1新增speed_p50/p85)
    'speed_p50': '中位速度(P50)',
    'speed_p85': '85分位速度(P85)',
    'speed_std': '速度标准差',
    'free_flow_speed': '自由流速度',
    'speed_volatility_index': '速度波动指数',

    # 时间类 - ✅ 实际存在
    'mtt_mean': '平均行程时间',
    'mtt_p85': 'P85行程时间',

    # 容量类 - ✅ 实际存在
    'capacity_utilization': '容量利用率',

    # 拥堵类 - ✅ 实际存在
    'congestion_hours': '拥堵小时数',

    # 质量类 - ✅ 实际存在
    'data_completeness': '数据完整性',

    # ❌ 以下列不存在于batch_kpi_summary表（已移除）:
    # 'flow_mean', 'flow_p50', 'flow_p95'
    # 'speed_mean', 'speed_p85'
    # 'mtt_std', 'tt50', 'tt85', 'tt95'
    # 'vc_ratio', 'estimated_capacity'
    # 'speed_coverage_pct', 'speed_data_quality'
    # 'distance_km'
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
