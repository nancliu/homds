"""
Parameter Validation Decorators for HOMDS KPI Trend Analysis API

Provides reusable validation decorators to enforce Constitution principles:
- Data integrity (valid dimension/pattern/batch_id values)
- Clear error messages for API consumers
- Centralized validation logic (DRY principle)

Usage:
    from api.utils.validators import validate_dimension, validate_pattern

    @validate_dimension
    @validate_pattern
    def get_kpi_trend(dimension, pattern_type, kpi_type):
        # dimension and pattern_type are guaranteed to be valid
        ...
"""

from functools import wraps
from flask import jsonify, request

# Valid dimension values (from highway schema)
VALID_DIMENSIONS = ['gantry', 'od', 'tollsquare_on', 'tollsquare_off']

# Valid pattern types (from baseline schema)
VALID_PATTERNS = ['workday', 'weekend', 'holiday_free', 'holiday_nofree']

# Valid KPI types (from batch_kpi_summary table)
VALID_KPI_TYPES = [
    'Flow_P50', 'Flow_P85', 'Flow_P95', 'Flow_CV', 'Capacity',
    'Speed_Mean', 'FreeFlowSpeed', 'Speed_CV',
    'MTT', 'PTI', 'TTI',
    'CongestionIndex', 'VC_Ratio'
]


def validate_dimension(func):
    """
    Decorator to validate 'dimension' parameter.
    
    Checks request.args or function kwargs for 'dimension' parameter.
    Returns 400 error if dimension is missing or invalid.
    
    Valid dimensions: gantry, od, tollsquare_on, tollsquare_off
    """
    @wraps(func)
    def wrapper(*args, **kwargs):
        # Get dimension from request args or kwargs
        dimension = request.args.get('dimension') or kwargs.get('dimension')
        
        if not dimension:
            return jsonify({
                'error': 'Missing required parameter: dimension',
                'valid_values': VALID_DIMENSIONS
            }), 400
        
        if dimension not in VALID_DIMENSIONS:
            return jsonify({
                'error': f'Invalid dimension: {dimension}',
                'valid_values': VALID_DIMENSIONS
            }), 400
        
        # Add validated dimension to kwargs
        kwargs['dimension'] = dimension
        return func(*args, **kwargs)
    
    return wrapper


def validate_pattern(func):
    """
    Decorator to validate 'pattern_type' parameter.
    
    Checks request.args or function kwargs for 'pattern_type' parameter.
    Returns 400 error if pattern_type is missing or invalid.
    
    Valid patterns: workday, weekend, holiday_free, holiday_nofree
    """
    @wraps(func)
    def wrapper(*args, **kwargs):
        # Get pattern_type from request args or kwargs
        pattern_type = request.args.get('pattern_type') or kwargs.get('pattern_type')
        
        if not pattern_type:
            return jsonify({
                'error': 'Missing required parameter: pattern_type',
                'valid_values': VALID_PATTERNS
            }), 400
        
        if pattern_type not in VALID_PATTERNS:
            return jsonify({
                'error': f'Invalid pattern_type: {pattern_type}',
                'valid_values': VALID_PATTERNS
            }), 400
        
        # Add validated pattern_type to kwargs
        kwargs['pattern_type'] = pattern_type
        return func(*args, **kwargs)
    
    return wrapper


def validate_batch_id(func):
    """
    Decorator to validate 'batch_id' parameter format.
    
    Checks request.args or function kwargs for 'batch_id' parameter.
    Returns 400 error if batch_id is missing or has invalid format.
    
    Valid format: YYYYMMDD_YYYYMMDD (e.g., '20250915_20250921')
    Length: exactly 17 characters
    """
    @wraps(func)
    def wrapper(*args, **kwargs):
        # Get batch_id from request args or kwargs
        batch_id = request.args.get('batch_id') or kwargs.get('batch_id')
        
        if not batch_id:
            return jsonify({
                'error': 'Missing required parameter: batch_id',
                'format': 'YYYYMMDD_YYYYMMDD (e.g., 20250915_20250921)'
            }), 400
        
        # Validate format: YYYYMMDD_YYYYMMDD
        if len(batch_id) != 17 or batch_id[8] != '_':
            return jsonify({
                'error': f'Invalid batch_id format: {batch_id}',
                'format': 'YYYYMMDD_YYYYMMDD (e.g., 20250915_20250921)',
                'example': '20250915_20250921'
            }), 400
        
        # Validate date parts are numeric
        start_date, end_date = batch_id.split('_')
        if not (start_date.isdigit() and end_date.isdigit()):
            return jsonify({
                'error': f'Invalid batch_id: dates must be numeric',
                'received': batch_id
            }), 400
        
        # Add validated batch_id to kwargs
        kwargs['batch_id'] = batch_id
        return func(*args, **kwargs)
    
    return wrapper


def validate_kpi_type(func):
    """
    Decorator to validate 'kpi_type' parameter.

    Checks request.args or function kwargs for 'kpi_type' parameter.
    Returns 400 error if kpi_type is missing or invalid.

    Valid KPI types: Flow_P50, Flow_P85, Speed_Mean, MTT, etc.
    """
    @wraps(func)
    def wrapper(*args, **kwargs):
        # Get kpi_type from request args or kwargs
        kpi_type = request.args.get('kpi_type') or kwargs.get('kpi_type')

        if not kpi_type:
            return jsonify({
                'error': 'Missing required parameter: kpi_type',
                'valid_values': VALID_KPI_TYPES
            }), 400

        if kpi_type not in VALID_KPI_TYPES:
            return jsonify({
                'error': f'Invalid kpi_type: {kpi_type}',
                'valid_values': VALID_KPI_TYPES
            }), 400

        # Add validated kpi_type to kwargs
        kwargs['kpi_type'] = kpi_type
        return func(*args, **kwargs)

    return wrapper


# ============================================================================
# KPI Value Range Validation (Feature: 005-docs-04-kpi)
# ============================================================================

from typing import Tuple, List, Optional, Dict, Any


class ValidationError(Exception):
    """Custom exception for validation failures."""
    pass


class KPIValidator:
    """
    Validate KPI values against reasonable ranges.
    Implements FR-010 (reasonable range validation).

    Created: 2025-10-16
    Feature: 005-docs-04-kpi (KPI Baseline Correction System)
    """

    # Validation rules (min, max, unit)
    RULES = {
        'speed_mean': {'min': 10.0, 'max': 150.0, 'unit': 'km/h'},
        'speed_std': {'min': 0.0, 'max': 50.0, 'unit': 'km/h'},
        'speed_p50': {'min': 10.0, 'max': 150.0, 'unit': 'km/h', 'applicable_dimensions': ['gantry']},  # v0.8.1
        'speed_p85': {'min': 10.0, 'max': 150.0, 'unit': 'km/h', 'applicable_dimensions': ['gantry']},  # v0.8.1
        'free_flow_speed': {'min': 60.0, 'max': 150.0, 'unit': 'km/h'},
        'flow_mean': {'min': 0.0, 'max': 10000.0, 'unit': 'veh/h'},
        'flow_p50': {'min': 0.0, 'max': 10000.0, 'unit': 'veh/h'},
        'flow_p85': {'min': 0.0, 'max': 10000.0, 'unit': 'veh/h'},
        'flow_p95': {'min': 0.0, 'max': 10000.0, 'unit': 'veh/h'},
        'mtt_mean': {'min': 0.1, 'max': 1440.0, 'unit': 'minutes'},
        'mtt_std': {'min': 0.0, 'max': 500.0, 'unit': 'minutes'},
        'tt50': {'min': 0.1, 'max': 1440.0, 'unit': 'minutes'},
        'tt85': {'min': 0.1, 'max': 1440.0, 'unit': 'minutes'},
        'tt95': {'min': 0.1, 'max': 1440.0, 'unit': 'minutes'},
        'capacity_utilization': {'min': 0.0, 'max': 200.0, 'unit': '%'},
        'vc_ratio': {'min': 0.0, 'max': 3.0, 'unit': 'ratio'},
        'congestion_hours': {'min': 0.0, 'max': 168.0, 'unit': 'hours'},
        'speed_volatility_index': {'min': 0.0, 'max': 1.0, 'unit': 'index'},
    }

    @classmethod
    def validate(cls, kpi_name: str, value: float) -> Tuple[bool, Optional[str]]:
        """
        Validate a KPI value against its reasonable range.

        Args:
            kpi_name: KPI metric name
            value: Value to validate

        Returns:
            tuple: (is_valid, error_message)
        """
        if value is None:
            return True, None

        rule = cls.RULES.get(kpi_name)
        if not rule:
            return True, None

        min_val, max_val, unit = rule['min'], rule['max'], rule['unit']

        if value < min_val or value > max_val:
            error_msg = (
                f"{kpi_name} value {value:.2f} {unit} is outside reasonable range "
                f"[{min_val}-{max_val} {unit}]"
            )
            return False, error_msg

        return True, None

    @classmethod
    def validate_baseline(cls, baseline_dict: Dict[str, Any], kpi_name: str) -> Tuple[bool, List[str]]:
        """
        Validate all KPI values in a baseline response.

        Args:
            baseline_dict: Baseline response with baseline_mean, etc.
            kpi_name: KPI name for validation

        Returns:
            tuple: (is_valid, error_messages)
        """
        errors = []

        if not kpi_name:
            return True, []

        if baseline_dict.get('baseline_mean') is not None:
            is_valid, error_msg = cls.validate(kpi_name, baseline_dict['baseline_mean'])
            if not is_valid:
                errors.append(error_msg)

        for field in ['upper_threshold', 'lower_threshold']:
            if baseline_dict.get(field) is not None:
                value = baseline_dict[field]
                rule = cls.RULES.get(kpi_name)
                if rule and value > rule['max'] * 2:
                    errors.append(f"{field} {value:.2f} is unreasonably high")

        return len(errors) == 0, errors
