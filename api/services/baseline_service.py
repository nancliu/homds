"""
Baseline Service Module for HOMDS Trend Analysis

Implements baseline statistics calculation following Constitution XI (SRP).
Each function has a single responsibility and is ≤50 lines.

Functions:
- fetch_baseline_stats(): Calculate historical baseline statistics (mean, std, thresholds)
- Multi-strategy baseline system (Feature: 005-docs-04-kpi)
  - calculate_historical_baseline(): Query historical data
  - calculate_ideal_baseline(): Return fixed ideal values
  - no_baseline(): Return null for non-applicable metrics

Updated: 2025-10-16 for KPI Baseline Correction System
"""

from api.database import get_db
from api.utils.logging_helper import log_query_result, log_error
from api.services.baseline_validator import validate_kpi_dimension_compatibility
from api.utils.validators import KPIValidator
import logging

logger = logging.getLogger(__name__)


# ============================================================================
# Baseline Strategy Configuration (Feature: 005-docs-04-kpi)
# ============================================================================

# Strategy mapping: which calculation method to use for each KPI
BASELINE_STRATEGIES = {
    # Historical Average Strategy
    'flow_mean': 'historical_mean',
    'flow_p50': 'historical_mean',
    'flow_p85': 'historical_mean',
    'flow_p95': 'historical_mean',
    'speed_mean': 'historical_mean',
    'speed_std': 'historical_mean',
    'speed_p50': 'historical_mean',  # v0.8.1
    'speed_p85': 'historical_mean',  # v0.8.1
    'speed_volatility_index': 'historical_mean',
    'mtt_mean': 'historical_mean',
    'mtt_std': 'historical_mean',
    'tt50': 'historical_mean',
    'tt85': 'historical_mean',
    'tt95': 'historical_mean',
    'congestion_hours': 'historical_mean',
    # Ideal Value Strategy
    'capacity_utilization': 'ideal_value',
    'vc_ratio': 'ideal_value',
    'free_flow_speed': 'ideal_value',
    # No Baseline Strategy
    'distance_km': 'no_baseline',
}

# Ideal baseline constants (HCM theory, design standards)
IDEAL_BASELINE_VALUES = {
    'capacity_utilization': {
        'value': 85.0,  # HCM Level of Service C threshold (%)
        'tolerance': 10.0,
        'message': 'HCM理论阈值 (Level of Service C)'
    },
    'vc_ratio': {
        'value': 1.0,  # Volume/Capacity = 1.0 (saturation)
        'tolerance': 0.2,
        'message': 'V/C = 1.0 为饱和点'
    },
    'free_flow_speed': {
        'value': 120.0,  # Design speed for highways (km/h)
        'tolerance': 10.0,
        'message': 'GB 50220-95: 一级公路设计速度'
    },
}


# ============================================================================
# Helper Functions - Strategy Implementations
# ============================================================================

def calculate_ideal_baseline(kpi_name):
    """
    Return ideal baseline value based on theory/standards.

    Args:
        kpi_name: KPI metric name

    Returns:
        dict: Baseline response with ideal value
    """
    config = IDEAL_BASELINE_VALUES.get(kpi_name)
    if not config:
        return no_baseline()

    value = config['value']
    tolerance = config['tolerance']

    return {
        'baseline_mean': value,
        'baseline_std': 0,
        'upper_threshold': value + tolerance,
        'lower_threshold': max(0, value - tolerance),
        'batch_count': None,
        'data_available': True,
        'baseline_type': 'ideal_value',
        'reason': None,
        'message': config['message'],
        'is_temporary_baseline': False,
        'validation_warnings': None
    }


def no_baseline():
    """
    Return null baseline for metrics that don't need comparison.

    Returns:
        dict: Baseline response indicating no baseline applicable
    """
    return {
        'baseline_mean': None,
        'baseline_std': None,
        'upper_threshold': None,
        'lower_threshold': None,
        'batch_count': 0,
        'data_available': False,
        'baseline_type': 'no_baseline',
        'reason': 'not_applicable',
        'message': '此指标无需基准线',
        'is_temporary_baseline': False,
        'validation_warnings': None
    }


def calculate_historical_baseline(entity_id, dimension, pattern_type, kpi_name, db):
    """
    Calculate baseline from historical data (historical_baseline or batch_kpi_summary).

    Args:
        entity_id: Entity identifier
        dimension: Analysis dimension
        pattern_type: Time pattern
        kpi_name: KPI metric name
        db: Database connection

    Returns:
        dict: Baseline response with historical statistics
    """
    # Map KPI names to historical_baseline fields
    kpi_field_mapping = {
        'speed_mean': 'speed_baseline_mean',
        'speed_std': 'speed_baseline_std',
        'mtt_mean': 'mtt_baseline_mean',
        'mtt_std': 'mtt_baseline_std',
        'flow_mean': 'flow_baseline_mean',
        'flow_std': 'flow_baseline_std'
    }

    baseline_field = kpi_field_mapping.get(kpi_name)
    params = (entity_id, dimension, pattern_type)

    # Try historical_baseline table first
    if baseline_field:
        baseline_query = f"""
            SELECT
                {baseline_field} as baseline_mean,
                {baseline_field.replace('_mean', '_std')} as baseline_std,
                baseline_batch_count as batch_count
            FROM highway.historical_baseline
            WHERE entity_id = %s
              AND dimension = %s
              AND pattern_type = %s
              AND {baseline_field} IS NOT NULL
        """
        baseline_result = db.execute_query(baseline_query, params)
    else:
        baseline_result = None

    # If historical_baseline has data, use it
    if baseline_result and len(baseline_result) > 0:
        data = baseline_result[0]
        mean = data.get('baseline_mean', 0)
        std = data.get('baseline_std', 1)
        count = data.get('batch_count', 0)

        log_query_result(logger, f"Baseline from historical_baseline for {kpi_name}", count)
    else:
        # Fallback: calculate from batch_kpi_summary
        fallback_query = f"""
            SELECT
                AVG({kpi_name}) as baseline_mean,
                STDDEV({kpi_name}) as baseline_std,
                COUNT(*) as batch_count
            FROM highway.batch_kpi_summary
            WHERE entity_id = %s
              AND dimension = %s
              AND pattern_type = %s
              AND {kpi_name} IS NOT NULL
        """

        fallback_result = db.execute_query(fallback_query, (entity_id, dimension, pattern_type, kpi_name))

        if fallback_result and len(fallback_result) > 0:
            data = fallback_result[0]
            mean = data.get('baseline_mean')
            std = data.get('baseline_std')
            count = data.get('batch_count', 0)

            if mean is None or count == 0:
                # No data available
                return {
                    'baseline_mean': None,
                    'baseline_std': None,
                    'upper_threshold': None,
                    'lower_threshold': None,
                    'batch_count': 0,
                    'data_available': False,
                    'baseline_type': 'historical_mean',
                    'reason': 'no_historical_data',
                    'message': '该实体缺少历史基准数据(至少需要3个批次)',
                    'is_temporary_baseline': False,
                    'validation_warnings': None
                }

            log_query_result(logger, f"Baseline calculated from batch_kpi_summary for {kpi_name}", count)
        else:
            # No data in either table
            return {
                'baseline_mean': None,
                'baseline_std': None,
                'upper_threshold': None,
                'lower_threshold': None,
                'batch_count': 0,
                'data_available': False,
                'baseline_type': 'historical_mean',
                'reason': 'no_historical_data',
                'message': '该实体缺少历史基准数据(至少需要3个批次)',
                'is_temporary_baseline': False,
                'validation_warnings': None
            }

    # Check if temporary baseline (insufficient batches)
    is_temporary = count < 3
    if is_temporary:
        logger.warning(f"Temporary baseline: {count} batches (minimum: 3)")

    # Calculate thresholds
    std = std if std is not None else 0
    upper_threshold = mean + 2 * std
    lower_threshold = mean - 2 * std

    # Validate baseline
    result = {
        'baseline_mean': round(mean, 3) if mean is not None else None,
        'baseline_std': round(std, 3) if std is not None else None,
        'upper_threshold': round(upper_threshold, 3),
        'lower_threshold': round(lower_threshold, 3),
        'batch_count': count,
        'data_available': True,
        'baseline_type': 'historical_mean',
        'reason': 'limited_data' if is_temporary else None,
        'message': '基于当前批次的临时基准(批次数不足)' if is_temporary else None,
        'is_temporary_baseline': is_temporary,
        'validation_warnings': None
    }

    # Validate reasonable ranges
    is_valid, warnings = KPIValidator.validate_baseline(result, kpi_name)
    if not is_valid:
        result['validation_warnings'] = warnings
        logger.error(f"Baseline validation failed for {kpi_name}: {warnings}")

    return result


def fetch_baseline_stats(entity_id, dimension, pattern_type, kpi_name):
    """
    Calculate baseline statistics using multi-strategy approach.

    Updated: 2025-10-16 - Feature: 005-docs-04-kpi (KPI Baseline Correction System)
    - Implements null handling (FR-001): Returns null instead of zero when no data
    - Implements multi-strategy baselines (FR-003): historical, ideal, or no baseline
    - Implements KPI-dimension validation (FR-002): Rejects invalid combinations
    - Implements temporary baselines (FR-009): Uses current batch when insufficient history

    Args:
        entity_id: Entity identifier (gantry_id, od_pair, etc.)
        dimension: Analysis dimension (gantry, od, tollsquare_on, tollsquare_off)
        pattern_type: Time pattern (workday, weekend, holiday_free, holiday_nofree)
        kpi_name: KPI metric name (flow_mean, speed_mean, mtt_mean, etc.)

    Returns:
        dict: Baseline statistics with new fields:
            - baseline_mean: float | None (null if unavailable)
            - baseline_std: float | None
            - upper_threshold: float | None
            - lower_threshold: float | None
            - batch_count: int | None
            - data_available: bool (explicit flag)
            - baseline_type: str (historical_mean, ideal_value, no_baseline, invalid)
            - reason: str | None (machine-readable reason when data_available=false)
            - message: str | None (human-readable Chinese message)
            - is_temporary_baseline: bool (true if batch_count < 3)
            - validation_warnings: list | None (range validation errors)
    """
    try:
        # Step 1: Validate KPI-dimension compatibility (FR-002)
        is_valid, error_msg = validate_kpi_dimension_compatibility(kpi_name, dimension)

        if not is_valid:
            return {
                'baseline_mean': None,
                'baseline_std': None,
                'upper_threshold': None,
                'lower_threshold': None,
                'batch_count': 0,
                'data_available': False,
                'baseline_type': 'invalid',
                'reason': 'incompatible_dimension',
                'message': error_msg,
                'is_temporary_baseline': False,
                'validation_warnings': None
            }

        # Step 2: Select baseline strategy (FR-003)
        strategy = BASELINE_STRATEGIES.get(kpi_name, 'historical_mean')

        if strategy == 'ideal_value':
            return calculate_ideal_baseline(kpi_name)
        elif strategy == 'no_baseline':
            return no_baseline()
        else:  # historical_mean
            db = get_db()
            return calculate_historical_baseline(entity_id, dimension, pattern_type, kpi_name, db)

    except Exception as e:
        log_error(logger, f"Failed to fetch baseline stats for {entity_id}", {
            'entity_id': entity_id,
            'dimension': dimension,
            'pattern_type': pattern_type,
            'kpi_name': kpi_name,
            'error': str(e)
        })

        # Return null instead of zero on error (FR-001)
        return {
            'baseline_mean': None,
            'baseline_std': None,
            'upper_threshold': None,
            'lower_threshold': None,
            'batch_count': 0,
            'data_available': False,
            'baseline_type': 'historical_mean',
            'reason': 'query_error',
            'message': f'查询基准数据时出错: {str(e)}',
            'is_temporary_baseline': False,
            'validation_warnings': None
        }
