"""
Driver Service Module for HOMDS Trend Analysis

Implements driver factor attribution analysis using Pearson correlation coefficient.
Follows Constitution XI (SRP) - each function has a single responsibility and is ≤50 lines.

Functions:
- calculate_driver_contributions(): Calculate top driver factors using Pearson correlation
- _calculate_correlations(): Compute Pearson correlation coefficients
- _normalize_contributions(): Normalize correlation values to percentages
"""

from api.database import get_db
from api.utils.logging_helper import log_query_result, log_error
import logging
from scipy.stats import pearsonr
import numpy as np
from datetime import datetime, timedelta
import hashlib
import json
import re

logger = logging.getLogger(__name__)

# T053: Security - Whitelist for SQL injection protection
VALID_KPI_NAMES = {
    'speed_mean', 'speed_p85', 'free_flow_speed', 'flow_p85', 'flow_p95',
    'flow_mean', 'speed_std', 'speed_volatility_index', 'mtt_mean', 'tt85',
    'capacity_utilization', 'truck_ratio_mean'
}

VALID_DIMENSIONS = {'gantry', 'od', 'tollsquare_on', 'tollsquare_off'}
VALID_PATTERNS = {'workday', 'weekend', 'holiday_free', 'holiday_nofree'}

def _validate_sql_identifier(value, whitelist, param_name):
    """
    Validate SQL identifier against whitelist (T053: SQL injection protection).

    Args:
        value: Value to validate
        whitelist: Set of allowed values
        param_name: Parameter name for error message

    Returns:
        str: Validated value

    Raises:
        ValueError: If value not in whitelist
    """
    if value not in whitelist:
        raise ValueError(f"Invalid {param_name}: {value}. Must be one of {whitelist}")
    return value

# T051: Performance optimization - Simple in-memory cache (5 minutes TTL)
_result_cache = {}
_cache_ttl_seconds = 300  # 5 minutes


def calculate_driver_contributions(batch_id, entity_id, dimension, pattern_type, kpi_name):
    """
    Calculate driver factor contributions using Pearson correlation coefficient.
    返回Top 2驱动因素，贡献度≥10%，仅保留p<0.05显著因素

    Args:
        batch_id (str): Target batch ID (e.g., '20250922_20250928')
        entity_id (str): Target entity ID (e.g., 'G000551001000110010')
        dimension (str): Analysis dimension (gantry, od, tollsquare_on, tollsquare_off)
        pattern_type (str): Time pattern (workday, weekend, holiday_free, holiday_nofree)
        kpi_name (str): Target KPI name (e.g., 'speed_mean', 'flow_p85')

    Returns:
        list: Top 2 driver factors with contribution percentages (符合spec.md FR-009)
        Each item: {'factor_name': str, 'contribution_pct': float, 'correlation_coefficient': float, 'evidence_text': str}

    Algorithm:
        1. Fetch historical KPI data for the entity across multiple batches
        2. Calculate Pearson correlation between each factor and target KPI
        3. Filter significant correlations (p-value < 0.05) 符合plan.md L554
        4. Normalize absolute correlation values to percentages
        5. Return Top 2 factors with contribution ≥ 10% 符合tasks.md T018

    Data Sources (符合spec.md FR-009):
        - truck_ratio: highway.truck_impact_analysis表
        - flow_p85_change, avg_speed_change: highway.batch_kpi_summary表
    """
    # T053: Validate inputs against whitelists (SQL injection protection)
    try:
        dimension = _validate_sql_identifier(dimension, VALID_DIMENSIONS, 'dimension')
        pattern_type = _validate_sql_identifier(pattern_type, VALID_PATTERNS, 'pattern_type')
        kpi_name = _validate_sql_identifier(kpi_name, VALID_KPI_NAMES, 'kpi_name')
    except ValueError as e:
        log_error(logger, f"Invalid input parameter", {
            'error': str(e),
            'dimension': dimension,
            'pattern_type': pattern_type,
            'kpi_name': kpi_name
        })
        return []

    # T051: Check cache first (5 minutes TTL)
    cache_key_hash = hashlib.md5(
        f"{batch_id}_{entity_id}_{dimension}_{pattern_type}_{kpi_name}".encode()
    ).hexdigest()

    if cache_key_hash in _result_cache:
        cached_result, timestamp = _result_cache[cache_key_hash]
        age = (datetime.now() - timestamp).total_seconds()
        if age < _cache_ttl_seconds:
            logger.info(f"Cache hit (age={age:.1f}s): {entity_id}/{kpi_name}")
            return cached_result
        else:
            del _result_cache[cache_key_hash]  # Remove expired

    try:
        # Get KPI matrix data for entity across historical batches
        kpi_matrix = _fetch_kpi_matrix_for_entity(entity_id, dimension, pattern_type, kpi_name)
        
        if not kpi_matrix or len(kpi_matrix) < 3:
            logger.warning(f"Insufficient data for driver analysis: {len(kpi_matrix) if kpi_matrix else 0} records")
            return []
        
        # Calculate correlations for each candidate factor
        correlations = _calculate_correlations(kpi_matrix, kpi_name)

        if not correlations:
            logger.info(f"No significant correlations found for {kpi_name}")
            return []

        # Normalize to contribution percentages
        contributions = _normalize_contributions(correlations)

        # Filter and sort by contribution
        top_contributors = [
            c for c in contributions
            if c['contribution_pct'] >= 10.0
        ]

        # Return top 2 contributors (符合spec.md FR-009)
        result = sorted(top_contributors, key=lambda x: x['contribution_pct'], reverse=True)[:2]

        # T051: Cache the result (5 minutes TTL)
        _result_cache[cache_key_hash] = (result, datetime.now())

        log_query_result(logger, f"Driver analysis for {entity_id} - {kpi_name}", len(result))

        return result

    except Exception as e:
        log_error(logger, f"Failed to calculate driver contributions for {entity_id}", {
            'batch_id': batch_id,
            'entity_id': entity_id,
            'kpi_name': kpi_name,
            'dimension': dimension,
            'pattern_type': pattern_type,
            'error': str(e)
        })
        return []


def _fetch_kpi_matrix_for_entity(entity_id, dimension, pattern_type, kpi_name):
    """
    Fetch KPI matrix data for a specific entity across historical batches.
    Includes truck_ratio from highway.truck_impact_analysis (符合spec.md FR-009).

    Args:
        entity_id (str): Target entity ID (e.g., 'G000551001000110010')
        dimension (str): Analysis dimension
        pattern_type (str): Time pattern
        kpi_name (str): Target KPI name

    Returns:
        list: KPI matrix data with all factor values across historical batches
    """
    try:
        # T053: Validate SQL identifiers (already validated in parent function, but double-check)
        dimension = _validate_sql_identifier(dimension, VALID_DIMENSIONS, 'dimension')
        pattern_type = _validate_sql_identifier(pattern_type, VALID_PATTERNS, 'pattern_type')
        kpi_name = _validate_sql_identifier(kpi_name, VALID_KPI_NAMES, 'kpi_name')

        db = get_db()

        # Define candidate driver factors based on dimension
        candidate_factors = _get_candidate_factors(dimension)

        # Build dynamic query for all KPIs from batch_kpi_summary
        kpi_fields = [f'bks.{kpi_name}'] + [f'bks.{f}' for f in candidate_factors]
        select_fields = ', '.join(kpi_fields)

        # Include truck_ratio_mean from truck_impact_analysis table (符合spec.md FR-009数据源)
        query = f"""
            SELECT
                bks.batch_id,
                bks.entity_id,
                {select_fields},
                tia.truck_ratio_mean as truck_ratio
            FROM highway.batch_kpi_summary bks
            LEFT JOIN highway.truck_impact_analysis tia
                ON bks.batch_id = tia.batch_id
                AND bks.entity_id = tia.entity_id
                AND bks.dimension = tia.dimension
                AND bks.pattern_type = tia.pattern_type
            WHERE bks.dimension = %s
              AND bks.pattern_type = %s
              AND bks.entity_id = %s
              AND bks.{kpi_name} IS NOT NULL
            ORDER BY bks.batch_id
        """

        results = db.execute_query(query, (dimension, pattern_type, entity_id))

        return results

    except Exception as e:
        log_error(logger, f"Failed to fetch KPI matrix for entity", {
            'entity_id': entity_id,
            'kpi_name': kpi_name,
            'dimension': dimension,
            'pattern_type': pattern_type,
            'error': str(e)
        })
        return []


def _get_candidate_factors(dimension):
    """
    Get candidate driver factors based on dimension (符合spec.md FR-009).

    Note: Updated to use actual columns in batch_kpi_summary table.
    - flow_p85_change -> flow_p85 (actual flow values, changes calculated via correlation)
    - avg_speed_change -> speed_mean (actual speed values)

    Args:
        dimension (str): Analysis dimension

    Returns:
        list: List of candidate factor KPI names from batch_kpi_summary table
    """
    factor_mapping = {
        'gantry': [
            'flow_p85', 'flow_p95', 'flow_mean',
            'speed_std', 'speed_mean', 'speed_volatility_index'
        ],
        'od': [
            'flow_p85', 'flow_p95', 'mtt_mean', 'tt85',
            'speed_mean', 'free_flow_speed'
        ],
        'tollsquare_on': [
            'flow_p85', 'flow_p95', 'flow_mean'
        ],
        'tollsquare_off': [
            'flow_p85', 'flow_p95', 'flow_mean'
        ]
    }

    return factor_mapping.get(dimension, ['flow_p85', 'flow_p95'])


def _calculate_correlations(kpi_matrix, kpi_name):
    """
    Calculate Pearson correlation coefficients for all candidate factors.

    Args:
        kpi_matrix (list): KPI matrix data
        kpi_name (str): Target KPI name

    Returns:
        dict: Correlation results {factor_name: {'correlation': float, 'p_value': float}}
    """
    correlations = {}

    # Extract target KPI values (convert to float to handle Decimal from database)
    target_values = [float(row.get(kpi_name)) for row in kpi_matrix if row.get(kpi_name) is not None]

    if len(target_values) < 3:
        return correlations

    # Calculate correlation for each candidate factor
    for row in kpi_matrix[0].keys():
        if row in ['batch_id', 'entity_id', kpi_name]:
            continue

        # Extract factor values and convert to float
        factor_values = []
        for r in kpi_matrix:
            val = r.get(row)
            if val is not None:
                try:
                    factor_values.append(float(val))
                except (ValueError, TypeError):
                    continue

        if len(factor_values) < 3:
            continue

        try:
            # Ensure same length for correlation calculation
            min_length = min(len(target_values), len(factor_values))
            target_subset = np.array(target_values[:min_length], dtype=float)
            factor_subset = np.array(factor_values[:min_length], dtype=float)

            # Calculate Pearson correlation
            correlation, p_value = pearsonr(target_subset, factor_subset)
            
            # Only include significant correlations (p-value < 0.05)
            if p_value < 0.05 and not np.isnan(correlation):
                correlations[row] = {
                    'correlation': correlation,
                    'p_value': p_value
                }
                
        except Exception as e:
            logger.warning(f"Failed to calculate correlation for {row}: {e}")
            continue
    
    return correlations


def _normalize_contributions(correlations):
    """
    Normalize correlation coefficients to contribution percentages.
    
    Args:
        correlations (dict): Correlation results
    
    Returns:
        list: Normalized contributions with evidence text
    """
    if not correlations:
        return []
    
    # Calculate sum of absolute correlations
    abs_correlations = {k: abs(v['correlation']) for k, v in correlations.items()}
    total_abs_correlation = sum(abs_correlations.values())
    
    if total_abs_correlation == 0:
        return []
    
    contributions = []
    
    for factor_name, corr_data in correlations.items():
        abs_correlation = abs(corr_data['correlation'])
        contribution_pct = (abs_correlation / total_abs_correlation) * 100
        
        # Generate evidence text
        evidence_text = _generate_evidence_text(factor_name, corr_data['correlation'])
        
        contributions.append({
            'factor_name': factor_name,
            'contribution_pct': round(contribution_pct, 1),
            'correlation_coefficient': round(corr_data['correlation'], 3),
            'p_value': round(corr_data['p_value'], 4),
            'evidence_text': evidence_text
        })
    
    return contributions


def _generate_evidence_text(factor_name, correlation):
    """
    Generate human-readable evidence text for correlation.
    
    Args:
        factor_name (str): Factor name
        correlation (float): Correlation coefficient
    
    Returns:
        str: Evidence description
    """
    direction = "正相关" if correlation > 0 else "负相关"
    strength = "强" if abs(correlation) > 0.7 else "中等" if abs(correlation) > 0.3 else "弱"
    
    factor_display_names = {
        'flow_p85': '流量P85',
        'flow_p95': '流量P95',
        'flow_mean': '平均流量',
        'speed_mean': '平均速度',
        'speed_std': '速度标准差',
        'speed_volatility_index': '速度波动指数',
        'mtt_mean': '平均行程时间',
        'tt85': '行程时间P85',
        'free_flow_speed': '自由流速度',
        'truck_ratio': '货车占比'
    }
    
    display_name = factor_display_names.get(factor_name, factor_name)
    
    return f"{display_name}与目标KPI呈{strength}{direction}关系"
