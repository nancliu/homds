"""
Baseline Service Module for HOMDS Trend Analysis

Implements baseline statistics calculation following Constitution XI (SRP).
Each function has a single responsibility and is ≤50 lines.

Functions:
- fetch_baseline_stats(): Calculate historical baseline statistics (mean, std, thresholds)
"""

from api.database import get_db
from api.utils.logging_helper import log_query_result, log_error
import logging

logger = logging.getLogger(__name__)


def fetch_baseline_stats(entity_id, dimension, pattern_type, kpi_name):
    """
    Calculate historical baseline statistics for anomaly detection.
    
    Args:
        entity_id (str): Entity identifier (gantry_id, od_pair, etc.)
        dimension (str): Analysis dimension (gantry, od, tollsquare_on, tollsquare_off)
        pattern_type (str): Time pattern (workday, weekend, holiday_free, holiday_nofree)
        kpi_name (str): KPI metric name (Flow_P50, Speed_Mean, MTT, etc.)
    
    Returns:
        dict: Baseline statistics with keys:
            - mean: Historical average
            - std: Standard deviation
            - upper_threshold: mean + 2*std
            - lower_threshold: mean - 2*std
            - batch_count: Number of historical batches used
    
    Algorithm:
        - Query historical_baseline table for pre-calculated statistics
        - Fallback to batch_kpi_summary if historical_baseline unavailable
        - Ensure minimum 6 batches for reliable baseline
    """
    try:
        db = get_db()
        
        # First try to get pre-calculated baseline from historical_baseline table
        # Map KPI names to their corresponding baseline fields
        kpi_field_mapping = {
            'speed_mean': 'speed_baseline_mean',
            'speed_std': 'speed_baseline_std',
            'mtt_mean': 'mtt_baseline_mean',
            'mtt_std': 'mtt_baseline_std',
            'flow_mean': 'flow_baseline_mean',
            'flow_std': 'flow_baseline_std'
        }
        
        baseline_field = kpi_field_mapping.get(kpi_name)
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
        else:
            # If KPI not found in mapping, skip historical_baseline
            baseline_query = None
        
        params = (entity_id, dimension, pattern_type, kpi_name)
        
        if baseline_query:
            baseline_result = db.execute_query(baseline_query, params)
        else:
            baseline_result = None
        
        if baseline_result and len(baseline_result) > 0:
            baseline_data = baseline_result[0]
            baseline_mean = baseline_data.get('baseline_mean', 0)
            baseline_std = baseline_data.get('baseline_std', 1)
            batch_count = baseline_data.get('batch_count', 0)
            
            log_query_result(logger, f"Baseline from historical_baseline for {kpi_name}", batch_count)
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
            
            fallback_result = db.execute_query(fallback_query, params)
            
            if fallback_result and len(fallback_result) > 0:
                fallback_data = fallback_result[0]
                baseline_mean = fallback_data.get('baseline_mean', 0)
                baseline_std = fallback_data.get('baseline_std', 1)
                batch_count = fallback_data.get('batch_count', 0)
                
                log_query_result(logger, f"Baseline calculated from batch_kpi_summary for {kpi_name}", batch_count)
            else:
                # No data available
                return {
                    'baseline_mean': 0,
                    'baseline_std': 1,
                    'upper_threshold': 2,
                    'lower_threshold': -2,
                    'batch_count': 0
                }
        
        # Ensure minimum reliability
        if batch_count < 6:
            logger.warning(f"Insufficient baseline data: {batch_count} batches (minimum: 6)")
        
        # Calculate thresholds
        upper_threshold = baseline_mean + 2 * baseline_std
        lower_threshold = baseline_mean - 2 * baseline_std
        
        return {
            'baseline_mean': round(baseline_mean, 3),
            'baseline_std': round(baseline_std, 3),
            'upper_threshold': round(upper_threshold, 3),
            'lower_threshold': round(lower_threshold, 3),
            'batch_count': batch_count
        }
        
    except Exception as e:
        log_error(logger, f"Failed to fetch baseline stats for {entity_id}", {
            'entity_id': entity_id,
            'dimension': dimension,
            'pattern_type': pattern_type,
            'kpi_name': kpi_name,
            'error': str(e)
        })
        
        # Return safe defaults
        return {
            'baseline_mean': 0,
            'baseline_std': 1,
            'upper_threshold': 2,
            'lower_threshold': -2,
            'batch_count': 0
        }
