"""
Driver Service Unit Tests

Tests for api/services/driver_service.py following Constitution VI (Test Coverage).
Covers Pearson correlation calculation and contribution normalization.
"""

import pytest
import sys
import os
import numpy as np

# Add the project root to the Python path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))

from api.services.driver_service import (
    _calculate_correlations, 
    _normalize_contributions,
    _get_candidate_factors
)


class TestDriverService:
    """Test cases for driver service functions"""

    def test_calculate_correlations_perfect_positive(self):
        """Test correlation calculation with perfect positive correlation"""
        kpi_matrix = [
            {'batch_id': '20250901_20250907', 'speed_mean': 100, 'flow_p85': 200},
            {'batch_id': '20250908_20250914', 'speed_mean': 110, 'flow_p85': 220},
            {'batch_id': '20250915_20250921', 'speed_mean': 120, 'flow_p85': 240}
        ]
        
        correlations = _calculate_correlations(kpi_matrix, 'speed_mean')
        
        assert 'flow_p85' in correlations
        assert abs(correlations['flow_p85']['correlation'] - 1.0) < 0.001
        assert correlations['flow_p85']['p_value'] < 0.05

    def test_calculate_correlations_perfect_negative(self):
        """Test correlation calculation with perfect negative correlation"""
        kpi_matrix = [
            {'batch_id': '20250901_20250907', 'speed_mean': 100, 'flow_p85': 200},
            {'batch_id': '20250908_20250914', 'speed_mean': 110, 'flow_p85': 180},
            {'batch_id': '20250915_20250921', 'speed_mean': 120, 'flow_p85': 160}
        ]
        
        correlations = _calculate_correlations(kpi_matrix, 'speed_mean')
        
        assert 'flow_p85' in correlations
        assert abs(correlations['flow_p85']['correlation'] - (-1.0)) < 0.001
        assert correlations['flow_p85']['p_value'] < 0.05

    def test_calculate_correlations_no_correlation(self):
        """Test correlation calculation with no correlation"""
        kpi_matrix = [
            {'batch_id': '20250901_20250907', 'speed_mean': 100, 'flow_p85': 200},
            {'batch_id': '20250908_20250914', 'speed_mean': 100, 'flow_p85': 300},
            {'batch_id': '20250915_20250921', 'speed_mean': 100, 'flow_p85': 250}
        ]
        
        correlations = _calculate_correlations(kpi_matrix, 'speed_mean')
        
        # Should have no significant correlations (speed_mean is constant)
        assert len(correlations) == 0

    def test_calculate_correlations_insufficient_data(self):
        """Test correlation calculation with insufficient data"""
        kpi_matrix = [
            {'batch_id': '20250901_20250907', 'speed_mean': 100, 'flow_p85': 200}
        ]
        
        correlations = _calculate_correlations(kpi_matrix, 'speed_mean')
        
        # Should return empty due to insufficient data
        assert len(correlations) == 0

    def test_calculate_correlations_missing_values(self):
        """Test correlation calculation with missing values"""
        kpi_matrix = [
            {'batch_id': '20250901_20250907', 'speed_mean': 100, 'flow_p85': 200},
            {'batch_id': '20250908_20250914', 'speed_mean': None, 'flow_p85': 220},
            {'batch_id': '20250915_20250921', 'speed_mean': 120, 'flow_p85': None}
        ]
        
        correlations = _calculate_correlations(kpi_matrix, 'speed_mean')
        
        # Should handle missing values gracefully
        assert len(correlations) == 0  # Not enough valid pairs

    def test_normalize_contributions_normal_case(self):
        """Test contribution normalization with normal case"""
        correlations = {
            'flow_p85': {'correlation': 0.8, 'p_value': 0.01},
            'speed_std': {'correlation': 0.6, 'p_value': 0.02},
            'capacity_utilization': {'correlation': 0.4, 'p_value': 0.03}
        }
        
        contributions = _normalize_contributions(correlations)
        
        assert len(contributions) == 3
        
        # Check that contributions sum to 100%
        total_contribution = sum(c['contribution_pct'] for c in contributions)
        assert abs(total_contribution - 100.0) < 0.2  # Allow for rounding errors
        
        # Check ordering (should be by absolute correlation)
        assert contributions[0]['factor_name'] == 'flow_p85'  # 0.8
        assert contributions[1]['factor_name'] == 'speed_std'  # 0.6
        assert contributions[2]['factor_name'] == 'capacity_utilization'  # 0.4

    def test_normalize_contributions_empty_correlations(self):
        """Test contribution normalization with empty correlations"""
        correlations = {}
        
        contributions = _normalize_contributions(correlations)
        
        assert contributions == []

    def test_normalize_contributions_zero_total(self):
        """Test contribution normalization with zero total correlation"""
        correlations = {
            'factor1': {'correlation': 0.0, 'p_value': 0.01},
            'factor2': {'correlation': 0.0, 'p_value': 0.02}
        }
        
        contributions = _normalize_contributions(correlations)
        
        assert contributions == []

    def test_normalize_contributions_evidence_text(self):
        """Test evidence text generation"""
        correlations = {
            'flow_p85': {'correlation': 0.8, 'p_value': 0.01},
            'speed_std': {'correlation': -0.6, 'p_value': 0.02}
        }

        contributions = _normalize_contributions(correlations)

        assert len(contributions) == 2

        # Check evidence text
        flow_contribution = next(c for c in contributions if c['factor_name'] == 'flow_p85')
        assert '正相关' in flow_contribution['evidence_text']
        assert '强' in flow_contribution['evidence_text']

        speed_contribution = next(c for c in contributions if c['factor_name'] == 'speed_std')
        assert '负相关' in speed_contribution['evidence_text']
        assert '中等' in speed_contribution['evidence_text']

    def test_normalize_contributions_top2_filtering(self):
        """T028 - Test Top 2 filtering (符合spec.md FR-009)"""
        correlations = {
            'factor1': {'correlation': 0.8, 'p_value': 0.01},
            'factor2': {'correlation': 0.6, 'p_value': 0.02},
            'factor3': {'correlation': 0.5, 'p_value': 0.03},
            'factor4': {'correlation': 0.3, 'p_value': 0.04}
        }

        contributions = _normalize_contributions(correlations)

        # Should return all 4 (normalization doesn't filter, filtering happens in main function)
        assert len(contributions) == 4

        # But they should be sorted by contribution descending
        assert contributions[0]['factor_name'] == 'factor1'
        assert contributions[1]['factor_name'] == 'factor2'

    def test_normalize_contributions_below_10_percent(self):
        """T028 - Test filtering contributions <10% (符合spec.md FR-009)"""
        # Create scenario where some factors have very low correlation
        correlations = {
            'strong_factor': {'correlation': 0.9, 'p_value': 0.001},
            'weak_factor1': {'correlation': 0.05, 'p_value': 0.04},  # <10% contribution
            'weak_factor2': {'correlation': 0.03, 'p_value': 0.045}  # <10% contribution
        }

        contributions = _normalize_contributions(correlations)

        # All contributions are returned by normalization function
        assert len(contributions) == 3

        # But check that weak factors have <10% contribution
        weak1 = next(c for c in contributions if c['factor_name'] == 'weak_factor1')
        weak2 = next(c for c in contributions if c['factor_name'] == 'weak_factor2')

        # Both should have <10% contribution
        assert weak1['contribution_pct'] < 10.0
        assert weak2['contribution_pct'] < 10.0

        # Strong factor should have >80% contribution
        strong = next(c for c in contributions if c['factor_name'] == 'strong_factor')
        assert strong['contribution_pct'] > 80.0

    def test_normalize_contributions_all_below_10_percent(self):
        """T028 - Test all factors <10% contribution edge case (符合spec.md FR-009)"""
        # Create scenario where all factors have equal weak correlation
        correlations = {
            'factor1': {'correlation': 0.1, 'p_value': 0.04},
            'factor2': {'correlation': 0.1, 'p_value': 0.04},
            'factor3': {'correlation': 0.1, 'p_value': 0.04},
            'factor4': {'correlation': 0.1, 'p_value': 0.04}
        }

        contributions = _normalize_contributions(correlations)

        # All contributions should be ~25% each (4 equal factors)
        assert len(contributions) == 4
        for contrib in contributions:
            assert 20.0 < contrib['contribution_pct'] < 30.0  # Allow rounding tolerance

    def test_get_candidate_factors_gantry(self):
        """Test candidate factors for gantry dimension (updated for actual database columns)"""
        factors = _get_candidate_factors('gantry')

        expected_factors = [
            'flow_p85', 'flow_p95', 'flow_mean',
            'speed_std', 'speed_mean', 'speed_volatility_index'
        ]

        assert factors == expected_factors

    def test_get_candidate_factors_od(self):
        """Test candidate factors for od dimension (updated for actual database columns)"""
        factors = _get_candidate_factors('od')

        expected_factors = [
            'flow_p85', 'flow_p95', 'mtt_mean', 'tt85',
            'speed_mean', 'free_flow_speed'
        ]

        assert factors == expected_factors

    def test_get_candidate_factors_tollsquare(self):
        """Test candidate factors for tollsquare dimensions (updated for actual database columns)"""
        factors_on = _get_candidate_factors('tollsquare_on')
        factors_off = _get_candidate_factors('tollsquare_off')

        expected_factors = ['flow_p85', 'flow_p95', 'flow_mean']

        assert factors_on == expected_factors
        assert factors_off == expected_factors

    def test_get_candidate_factors_unknown_dimension(self):
        """Test candidate factors for unknown dimension (updated for actual database columns)"""
        factors = _get_candidate_factors('unknown_dimension')

        # Should return default factors
        expected_factors = ['flow_p85', 'flow_p95']
        assert factors == expected_factors


if __name__ == '__main__':
    pytest.main([__file__, '-v'])
