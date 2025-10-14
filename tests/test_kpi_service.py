"""
KPI Service Unit Tests

Tests for api/services/kpi_service.py following Constitution VI (Test Coverage).
Covers anomaly detection logic with various edge cases.
"""

import pytest
import sys
import os

# Add the project root to the Python path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', '..'))

from api.services.kpi_service import detect_anomalies


class TestKPIService:
    """Test cases for KPI service functions"""

    def test_detect_anomalies_normal_values(self):
        """Test anomaly detection with normal values (within ±1.5σ)"""
        trend_data = [
            {'kpi_value': 100, 'batch_id': '20250901_20250907'},
            {'kpi_value': 105, 'batch_id': '20250908_20250914'},
            {'kpi_value': 95, 'batch_id': '20250915_20250921'}
        ]
        
        baseline_stats = {
            'mean': 100,
            'std': 10
        }
        
        result = detect_anomalies(trend_data, baseline_stats)
        
        # All values should be normal
        assert len(result) == 3
        assert all(point['alert_level'] == 'normal' for point in result)
        assert result[0]['z_score'] == 0.0  # (100-100)/10 = 0
        assert result[1]['z_score'] == 0.5  # (105-100)/10 = 0.5
        assert result[2]['z_score'] == -0.5  # (95-100)/10 = -0.5

    def test_detect_anomalies_warning_boundary(self):
        """Test anomaly detection at warning boundary (±1.5σ)"""
        trend_data = [
            {'kpi_value': 116, 'batch_id': '20250901_20250907'},  # +1.6σ (warning)
            {'kpi_value': 84, 'batch_id': '20250908_20250914'}    # -1.6σ (warning)
        ]
        
        baseline_stats = {
            'mean': 100,
            'std': 10
        }
        
        result = detect_anomalies(trend_data, baseline_stats)
        
        # Both should be warning level (1.5 < |z-score| ≤ 2.0)
        assert len(result) == 2
        assert result[0]['alert_level'] == 'warning'  # 1.6σ = warning
        assert result[1]['alert_level'] == 'warning'  # -1.6σ = warning
        assert result[0]['z_score'] == 1.6
        assert result[1]['z_score'] == -1.6

    def test_detect_anomalies_critical_boundary(self):
        """Test anomaly detection at critical boundary (±2.0σ)"""
        trend_data = [
            {'kpi_value': 121, 'batch_id': '20250901_20250907'},  # +2.1σ (critical)
            {'kpi_value': 79, 'batch_id': '20250908_20250914'}    # -2.1σ (critical)
        ]
        
        baseline_stats = {
            'mean': 100,
            'std': 10
        }
        
        result = detect_anomalies(trend_data, baseline_stats)
        
        # Both should be critical level (|z-score| > 2.0)
        assert len(result) == 2
        assert result[0]['alert_level'] == 'critical'  # 2.1σ = critical
        assert result[1]['alert_level'] == 'critical'  # -2.1σ = critical
        assert result[0]['z_score'] == 2.1
        assert result[1]['z_score'] == -2.1

    def test_detect_anomalies_nan_handling(self):
        """Test anomaly detection with NaN values"""
        trend_data = [
            {'kpi_value': None, 'batch_id': '20250901_20250907'},
            {'kpi_value': 100, 'batch_id': '20250908_20250914'}
        ]
        
        baseline_stats = {
            'mean': 100,
            'std': 10
        }
        
        result = detect_anomalies(trend_data, baseline_stats)
        
        # Should handle None values gracefully
        assert len(result) == 2
        assert result[0]['kpi_value'] == 0  # None converted to 0
        assert result[1]['kpi_value'] == 100

    def test_detect_anomalies_empty_data(self):
        """Test anomaly detection with empty data"""
        trend_data = []
        baseline_stats = {'mean': 100, 'std': 10}
        
        result = detect_anomalies(trend_data, baseline_stats)
        
        assert result == []

    def test_detect_anomalies_no_baseline(self):
        """Test anomaly detection with no baseline stats"""
        trend_data = [{'kpi_value': 100, 'batch_id': '20250901_20250907'}]
        baseline_stats = None
        
        result = detect_anomalies(trend_data, baseline_stats)
        
        assert result == []

    def test_detect_anomalies_zero_std(self):
        """Test anomaly detection with zero standard deviation"""
        trend_data = [
            {'kpi_value': 100, 'batch_id': '20250901_20250907'},
            {'kpi_value': 105, 'batch_id': '20250908_20250914'}
        ]
        
        baseline_stats = {
            'mean': 100,
            'std': 0  # Zero standard deviation
        }
        
        result = detect_anomalies(trend_data, baseline_stats)
        
        # Should handle zero std gracefully (use std=1)
        assert len(result) == 2
        assert result[0]['z_score'] == 0.0  # (100-100)/1 = 0
        assert result[1]['z_score'] == 5.0  # (105-100)/1 = 5

    def test_detect_anomalies_deviation_percentage(self):
        """Test deviation percentage calculation"""
        trend_data = [
            {'kpi_value': 110, 'batch_id': '20250901_20250907'}  # +10%
        ]
        
        baseline_stats = {
            'mean': 100,
            'std': 10
        }
        
        result = detect_anomalies(trend_data, baseline_stats)
        
        assert len(result) == 1
        assert result[0]['deviation_pct'] == 10.0  # (110-100)/100 * 100 = 10%

    def test_detect_anomalies_zero_mean(self):
        """Test anomaly detection with zero baseline mean"""
        trend_data = [
            {'kpi_value': 5, 'batch_id': '20250901_20250907'}
        ]
        
        baseline_stats = {
            'mean': 0,
            'std': 1
        }
        
        result = detect_anomalies(trend_data, baseline_stats)
        
        assert len(result) == 1
        assert result[0]['deviation_pct'] == 0.0  # Avoid division by zero
        assert result[0]['z_score'] == 5.0  # (5-0)/1 = 5


if __name__ == '__main__':
    pytest.main([__file__, '-v'])
