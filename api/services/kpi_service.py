"""
KPI Service Module for HOMDS Trend Analysis

Implements KPI data fetching and anomaly detection following Constitution XI (SRP).
Each function has a single responsibility and is ≤50 lines.

Functions:
- fetch_trend_data(): Query KPI historical data for trend visualization
- detect_anomalies(): Identify anomalous batches using z-score thresholds
"""

from api.database import get_db
from api.utils.logging_helper import log_query_result, log_error
import logging

logger = logging.getLogger(__name__)


def fetch_trend_data(entity_id, dimension, pattern_type, kpi_name, limit=16):
    """
    Query KPI historical trend data for a specific entity.
    
    Args:
        entity_id (str): Entity identifier (gantry_id, od_pair, etc.)
        dimension (str): Analysis dimension (gantry, od, tollsquare_on, tollsquare_off)
        pattern_type (str): Time pattern (workday, weekend, holiday_free, holiday_nofree)
        kpi_name (str): KPI metric name (Flow_P50, Speed_Mean, MTT, etc.)
        limit (int): Maximum number of batches to return (default: 16)
    
    Returns:
        list: List of trend data points with batch_id, kpi_value, data_completeness, sample_count
    
    Raises:
        Exception: If database query fails
    """
    try:
        db = get_db()
        
        # Build dynamic query based on KPI name
        query = f"""
            SELECT 
                batch_id,
                {kpi_name} as kpi_value,
                data_completeness,
                sample_count
            FROM highway.batch_kpi_summary
            WHERE entity_id = %s 
              AND dimension = %s
              AND pattern_type = %s 
              AND {kpi_name} IS NOT NULL
            ORDER BY batch_id DESC 
            LIMIT %s
        """
        
        params = (entity_id, dimension, pattern_type, limit)
        results = db.execute_query(query, params)
        
        log_query_result(logger, f"KPI trend query for {kpi_name}", len(results))
        
        return results
        
    except Exception as e:
        log_error(logger, f"Failed to fetch trend data for {entity_id}", {
            'entity_id': entity_id,
            'dimension': dimension,
            'pattern_type': pattern_type,
            'kpi_name': kpi_name,
            'error': str(e)
        })
        raise


def detect_anomalies(trend_data, baseline_stats):
    """
    Detect anomalous batches using z-score thresholds.
    
    Args:
        trend_data (list): List of trend data points from fetch_trend_data()
        baseline_stats (dict): Baseline statistics with 'mean' and 'std' keys
    
    Returns:
        list: Enhanced trend data with anomaly detection results
        Each item includes: batch_id, kpi_value, deviation_pct, z_score, alert_level
    
    Algorithm:
        - Calculate z-score: (value - mean) / std
        - Critical: |z-score| > 2.0 (red)
        - Warning: 1.5 < |z-score| ≤ 2.0 (orange)  
        - Normal: |z-score| ≤ 1.5 (green)
    """
    if not trend_data or not baseline_stats:
        return []

    # 统一数值类型为 float，避免 Decimal 与 float 混算
    baseline_mean_raw = baseline_stats.get('baseline_mean', 0)
    baseline_std_raw = baseline_stats.get('baseline_std', 1)

    try:
        baseline_mean = float(baseline_mean_raw) if baseline_mean_raw is not None else 0.0
    except Exception:
        baseline_mean = 0.0

    try:
        baseline_std = float(baseline_std_raw) if baseline_std_raw is not None else 1.0
    except Exception:
        baseline_std = 1.0
    
    # Avoid division by zero
    if baseline_std == 0:
        baseline_std = 1
    
    enhanced_data = []
    
    for data_point in trend_data:
        kpi_value_raw = data_point.get('kpi_value', 0)

        # 统一转换 KPI 值为 float，并处理 None
        try:
            kpi_value = float(kpi_value_raw) if kpi_value_raw is not None else 0.0
        except Exception:
            kpi_value = 0.0
        
        # Calculate deviation percentage
        deviation_pct = ((kpi_value - baseline_mean) / baseline_mean * 100) if baseline_mean != 0 else 0
        
        # Calculate z-score
        z_score = (kpi_value - baseline_mean) / baseline_std
        
        # Determine alert level based on z-score
        abs_z_score = abs(z_score)
        if abs_z_score > 2.0:
            alert_level = 'critical'
        elif abs_z_score > 1.5:
            alert_level = 'warning'
        else:
            alert_level = 'normal'
        
        # Create enhanced data point
        enhanced_point = {
            'batch_id': data_point.get('batch_id'),
            'kpi_value': kpi_value,
            'deviation_pct': round(deviation_pct, 2),
            'z_score': round(z_score, 3),
            'alert_level': alert_level,
            'data_completeness': data_point.get('data_completeness', 0),
            'sample_count': data_point.get('sample_count', 0)
        }
        
        enhanced_data.append(enhanced_point)
    
    return enhanced_data
