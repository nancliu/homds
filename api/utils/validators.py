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
