"""
Unit tests for baseline_service.py - KPI Baseline Correction System

Tests User Stories 1-4:
- US1: Null handling for missing historical data
- US2: Multi-strategy baseline system (historical/ideal/no_baseline)
- US3: KPI-dimension validation
- US4: Baseline metadata for tooltips

Created: 2025-10-16
Feature: 005-docs-04-kpi
"""

import pytest
from unittest.mock import Mock, patch, MagicMock
from api.services.baseline_service import fetch_baseline_stats


class TestNullHandling:
    """Test US1: Return null for missing data instead of zero"""

    def test_null_handling_no_data(self):
        """FR-001: Return null when no historical data exists"""
        with patch('api.services.baseline_service.get_db') as mock_get_db:
            mock_db = Mock()
            mock_db.execute_query.return_value = []  # No data
            mock_get_db.return_value = mock_db

            result = fetch_baseline_stats('NONEXISTENT', 'gantry', 'workday', 'flow_mean')

            assert result['baseline_mean'] is None
            assert result['data_available'] is False
            assert result['reason'] == 'no_historical_data'
            assert '至少需要3个批次' in result['message']

    def test_historical_baseline_query_valid_data(self):
        """FR-001: Return valid baseline_mean > 0 for known entity"""
        with patch('api.services.baseline_service.get_db') as mock_get_db:
            mock_db = Mock()
            # Mock historical_baseline table response
            mock_db.execute_query.return_value = [{
                'baseline_mean': 350.5,
                'baseline_std': 45.2,
                'batch_count': 16
            }]
            mock_get_db.return_value = mock_db

            result = fetch_baseline_stats('G000551001000110010', 'gantry', 'workday', 'flow_mean')

            assert result['baseline_mean'] == 350.5
            assert result['baseline_std'] == 45.2
            assert result['data_available'] is True
            assert result['batch_count'] == 16

    def test_fallback_mechanism(self):
        """FR-007: Fallback to batch_kpi_summary when historical_baseline empty"""
        with patch('api.services.baseline_service.get_db') as mock_get_db:
            mock_db = Mock()
            # First call (historical_baseline): empty
            # Second call (batch_kpi_summary): has data
            mock_db.execute_query.side_effect = [
                [],  # historical_baseline empty
                [{  # batch_kpi_summary has data
                    'baseline_mean': 320.0,
                    'baseline_std': 40.0,
                    'batch_count': 10
                }]
            ]
            mock_get_db.return_value = mock_db

            result = fetch_baseline_stats('G_NEW', 'gantry', 'workday', 'flow_mean')

            assert result['baseline_mean'] == 320.0
            assert result['data_available'] is True
            assert mock_db.execute_query.call_count == 2


class TestMultiStrategyBaseline:
    """Test US2: Distinguish historical vs ideal baselines"""

    def test_ideal_baseline_strategy(self):
        """FR-003: capacity_utilization returns 85% ideal value"""
        result = fetch_baseline_stats('G123', 'gantry', 'workday', 'capacity_utilization')

        assert result['baseline_mean'] == 85.0
        assert result['baseline_type'] == 'ideal_value'
        assert result['data_available'] is True
        assert result['batch_count'] is None  # Not applicable for ideal values

    def test_historical_baseline_strategy(self):
        """FR-003: flow_mean uses historical_mean strategy"""
        with patch('api.services.baseline_service.get_db') as mock_get_db:
            mock_db = Mock()
            mock_db.execute_query.return_value = [{
                'baseline_mean': 350.5,
                'baseline_std': 45.2,
                'batch_count': 16
            }]
            mock_get_db.return_value = mock_db

            result = fetch_baseline_stats('G123', 'gantry', 'workday', 'flow_mean')

            assert result['baseline_type'] == 'historical_mean'
            assert result['baseline_mean'] > 0

    def test_no_baseline_strategy(self):
        """FR-003: distance_km returns no_baseline"""
        result = fetch_baseline_stats('OD123', 'od', 'workday', 'distance_km')

        assert result['data_available'] is False
        assert result['baseline_type'] == 'no_baseline'
        assert result['reason'] == 'not_applicable'


class TestKPIDimensionValidation:
    """Test US3: Prevent invalid KPI-dimension combinations"""

    def test_kpi_dimension_validation_invalid(self):
        """FR-002: Reject mtt_mean on gantry dimension"""
        result = fetch_baseline_stats('G123', 'gantry', 'workday', 'mtt_mean')

        assert result['data_available'] is False
        assert result['baseline_type'] == 'invalid'
        assert result['reason'] == 'incompatible_dimension'
        assert 'OD维度' in result['message']

    def test_kpi_dimension_validation_valid(self):
        """FR-002: Accept speed_mean on gantry dimension"""
        with patch('api.services.baseline_service.get_db') as mock_get_db:
            mock_db = Mock()
            mock_db.execute_query.return_value = [{
                'baseline_mean': 85.0,
                'baseline_std': 10.0,
                'batch_count': 16
            }]
            mock_get_db.return_value = mock_db

            result = fetch_baseline_stats('G123', 'gantry', 'workday', 'speed_mean')

            # Should not have invalid status
            assert result['baseline_type'] != 'invalid'


class TestTemporaryBaseline:
    """Test FR-009: Temporary baseline for insufficient data"""

    def test_temporary_baseline_insufficient_batches(self):
        """FR-009: Use current batch as temporary baseline when batch_count < 3"""
        with patch('api.services.baseline_service.get_db') as mock_get_db:
            mock_db = Mock()
            mock_db.execute_query.side_effect = [
                [],  # historical_baseline empty
                [{  # batch_kpi_summary with only 2 batches
                    'baseline_mean': 300.0,
                    'baseline_std': 30.0,
                    'batch_count': 2
                }]
            ]
            mock_get_db.return_value = mock_db

            result = fetch_baseline_stats('G_NEW', 'gantry', 'workday', 'flow_mean')

            assert result['is_temporary_baseline'] is True
            assert result['batch_count'] == 2
            assert result['reason'] == 'limited_data'


class TestDataAvailableFlag:
    """Test FR-001: data_available flag logic"""

    def test_data_available_true_for_valid_baseline(self):
        """data_available=true when baseline_mean is not null"""
        with patch('api.services.baseline_service.get_db') as mock_get_db:
            mock_db = Mock()
            mock_db.execute_query.return_value = [{
                'baseline_mean': 350.5,
                'baseline_std': 45.2,
                'batch_count': 16
            }]
            mock_get_db.return_value = mock_db

            result = fetch_baseline_stats('G123', 'gantry', 'workday', 'flow_mean')

            assert result['data_available'] is True

    def test_data_available_false_for_no_data(self):
        """data_available=false when no historical data"""
        with patch('api.services.baseline_service.get_db') as mock_get_db:
            mock_db = Mock()
            mock_db.execute_query.return_value = []
            mock_get_db.return_value = mock_db

            result = fetch_baseline_stats('NONEXISTENT', 'gantry', 'workday', 'flow_mean')

            assert result['data_available'] is False


if __name__ == '__main__':
    pytest.main([__file__, '-v'])
