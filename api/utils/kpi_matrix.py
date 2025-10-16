# api/utils/kpi_matrix.py
"""
KPI Applicability Matrix - Defines which KPI metrics are valid for each dimension.

This module provides the centralized KPI-dimension validation logic per FR-002
(KPI Applicability Rules) from specs/004-kpi/spec.md.

Author: Claude Code
Date: 2025-10-15
"""

from typing import List, Dict

# KPI-Dimension Applicability Matrix
# Defines which KPIs are applicable to each dimension type
KPI_DIMENSION_MATRIX: Dict[str, List[str]] = {
    'gantry': [
        # Speed-related KPIs (门架独有)
        'speed_mean',           # 平均速度
        'speed_std',            # 速度标准差
        'free_flow_speed',      # 自由流速度
        'speed_volatility_index',  # 速度波动指数
        # Flow-related KPIs (门架可用)
        'flow_mean',            # 平均流量
        'flow_p85',             # P85流量
        'flow_p95',             # P95流量
        'capacity_utilization', # 容量利用率
        'congestion_hours',     # 拥堵小时数
    ],
    'tollsquare_on': [
        # Flow-related KPIs only (收费广场入口)
        'flow_mean',            # 平均流量
        'flow_p85',             # P85流量
        'flow_p95',             # P95流量
        'capacity_utilization', # 容量利用率
    ],
    'tollsquare_off': [
        # Flow-related KPIs only (收费广场出口)
        'flow_mean',            # 平均流量
        'flow_p85',             # P85流量
        'flow_p95',             # P95流量
        'capacity_utilization', # 容量利用率
    ],
    'od': [
        # Travel time KPIs (OD独有)
        'mtt_mean',             # 平均行程时间
        'mtt_std',              # 行程时间标准差
        'tt50',                 # P50行程时间
        'tt85',                 # P85行程时间
        'tt95',                 # P95行程时间
        # Flow-related KPIs (OD可用)
        'flow_mean',            # 平均流量
        'flow_p85',             # P85流量
        'flow_p95',             # P95流量
        'capacity_utilization', # 容量利用率
        # Distance KPI (OD独有，静态值)
        'distance_km',          # 路径距离（无需基准）
    ]
}


def get_applicable_kpis(dimension: str) -> List[str]:
    """
    Get list of KPI names applicable to a given dimension.

    Args:
        dimension: One of 'gantry', 'tollsquare_on', 'tollsquare_off', 'od'

    Returns:
        List of KPI names (strings) that are applicable to this dimension.
        Returns empty list if dimension is invalid.

    Example:
        >>> get_applicable_kpis('gantry')
        ['speed_mean', 'speed_std', 'free_flow_speed', ...]
    """
    return KPI_DIMENSION_MATRIX.get(dimension, [])


def validate_kpi_dimension(kpi_name: str, dimension: str) -> bool:
    """
    Validate if a KPI is applicable to a given dimension.

    Args:
        kpi_name: KPI metric name (e.g., 'speed_mean', 'mtt_mean')
        dimension: One of 'gantry', 'tollsquare_on', 'tollsquare_off', 'od'

    Returns:
        True if KPI is applicable to dimension, False otherwise.

    Raises:
        ValueError: If KPI is not applicable to dimension (per FR-002.3)

    Example:
        >>> validate_kpi_dimension('speed_mean', 'gantry')
        True
        >>> validate_kpi_dimension('speed_mean', 'od')
        ValueError: KPI 'speed_mean' not applicable to dimension 'od'
    """
    applicable_kpis = get_applicable_kpis(dimension)

    if not applicable_kpis:
        raise ValueError(f"Invalid dimension: '{dimension}'")

    if kpi_name not in applicable_kpis:
        raise ValueError(
            f"KPI '{kpi_name}' not applicable to dimension '{dimension}'. "
            f"Valid KPIs for {dimension}: {', '.join(applicable_kpis)}"
        )

    return True


def get_kpi_display_name(kpi_name: str) -> str:
    """
    Get human-readable display name for KPI metric.

    Args:
        kpi_name: KPI metric name (e.g., 'speed_mean')

    Returns:
        Display name in Chinese (e.g., '平均速度')
    """
    KPI_DISPLAY_NAMES = {
        # Speed KPIs
        'speed_mean': '平均速度',
        'speed_std': '速度标准差',
        'free_flow_speed': '自由流速度',
        'speed_volatility_index': '速度波动指数',
        # Flow KPIs
        'flow_mean': '平均流量',
        'flow_p85': 'P85流量',
        'flow_p95': 'P95流量',
        'capacity_utilization': '容量利用率',
        'congestion_hours': '拥堵小时数',
        # Travel time KPIs
        'mtt_mean': '平均行程时间',
        'mtt_std': '行程时间标准差',
        'tt50': 'P50行程时间',
        'tt85': 'P85行程时间',
        'tt95': 'P95行程时间',
    }
    return KPI_DISPLAY_NAMES.get(kpi_name, kpi_name)


def get_all_dimensions() -> List[str]:
    """
    Get list of all valid dimension names.

    Returns:
        List of dimension strings: ['gantry', 'tollsquare_on', 'tollsquare_off', 'od']
    """
    return list(KPI_DIMENSION_MATRIX.keys())
