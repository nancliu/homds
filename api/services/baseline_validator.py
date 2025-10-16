"""
Baseline validation module - implements FR-002 (KPI-dimension compatibility)
Follows Constitution Principle II (Single Responsibility)

This module validates KPI-dimension compatibility to prevent invalid queries
like requesting travel time KPIs for gantry dimension.

Created: 2025-10-16
Feature: 005-docs-04-kpi (KPI Baseline Correction System)
"""

from api.utils.kpi_matrix import KPI_DIMENSION_MATRIX
import logging

logger = logging.getLogger(__name__)


def validate_kpi_dimension_compatibility(kpi_name, dimension):
    """
    Validate if a KPI is applicable to a given dimension.

    Args:
        kpi_name (str): KPI metric name (e.g., 'speed_mean', 'mtt_mean')
        dimension (str): Analysis dimension ('gantry', 'od', 'tollsquare_on', 'tollsquare_off')

    Returns:
        tuple: (is_valid: bool, error_message: str | None)

    Examples:
        >>> validate_kpi_dimension_compatibility('speed_mean', 'gantry')
        (True, None)
        >>> validate_kpi_dimension_compatibility('mtt_mean', 'gantry')
        (False, 'Travel time KPIs are only available for OD dimension')
    """
    valid_kpis = KPI_DIMENSION_MATRIX.get(dimension, [])

    if kpi_name in valid_kpis:
        return True, None

    # Generate helpful error message
    error_messages = {
        ('mtt_mean', 'gantry'): '行程时间KPI仅适用于OD维度',
        ('mtt_mean', 'tollsquare_on'): '行程时间KPI仅适用于OD维度',
        ('mtt_mean', 'tollsquare_off'): '行程时间KPI仅适用于OD维度',
        ('mtt_std', 'gantry'): '行程时间KPI仅适用于OD维度',
        ('mtt_std', 'tollsquare_on'): '行程时间KPI仅适用于OD维度',
        ('mtt_std', 'tollsquare_off'): '行程时间KPI仅适用于OD维度',
        ('tt50', 'gantry'): '行程时间KPI仅适用于OD维度',
        ('tt50', 'tollsquare_on'): '行程时间KPI仅适用于OD维度',
        ('tt50', 'tollsquare_off'): '行程时间KPI仅适用于OD维度',
        ('tt85', 'gantry'): '行程时间KPI仅适用于OD维度',
        ('tt85', 'tollsquare_on'): '行程时间KPI仅适用于OD维度',
        ('tt85', 'tollsquare_off'): '行程时间KPI仅适用于OD维度',
        ('tt95', 'gantry'): '行程时间KPI仅适用于OD维度',
        ('tt95', 'tollsquare_on'): '行程时间KPI仅适用于OD维度',
        ('tt95', 'tollsquare_off'): '行程时间KPI仅适用于OD维度',
        ('speed_mean', 'od'): '速度KPI仅适用于门架维度',
        ('speed_mean', 'tollsquare_on'): '速度KPI仅适用于门架维度',
        ('speed_mean', 'tollsquare_off'): '速度KPI仅适用于门架维度',
        ('speed_std', 'od'): '速度KPI仅适用于门架维度',
        ('speed_std', 'tollsquare_on'): '速度KPI仅适用于门架维度',
        ('speed_std', 'tollsquare_off'): '速度KPI仅适用于门架维度',
        ('free_flow_speed', 'od'): '速度KPI仅适用于门架维度',
        ('free_flow_speed', 'tollsquare_on'): '速度KPI仅适用于门架维度',
        ('free_flow_speed', 'tollsquare_off'): '速度KPI仅适用于门架维度',
        ('speed_volatility_index', 'od'): '速度KPI仅适用于门架维度',
        ('speed_volatility_index', 'tollsquare_on'): '速度KPI仅适用于门架维度',
        ('speed_volatility_index', 'tollsquare_off'): '速度KPI仅适用于门架维度',
        ('distance_km', 'gantry'): '距离KPI仅适用于OD维度',
        ('distance_km', 'tollsquare_on'): '距离KPI仅适用于OD维度',
        ('distance_km', 'tollsquare_off'): '距离KPI仅适用于OD维度',
    }

    error_msg = error_messages.get(
        (kpi_name, dimension),
        f'KPI {kpi_name} 不适用于 {dimension} 维度'
    )

    logger.warning(f"Invalid KPI-dimension combination: {kpi_name} + {dimension}")
    return False, error_msg
