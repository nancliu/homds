"""
API Endpoints Integration Tests

Tests for KPI trend API endpoint following Constitution VI (Test Coverage).
Verifies API returns correct JSON structure with anomaly detection results.
"""

import pytest
import sys
import os
import json

# Add the project root to the Python path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))

from api.app import app


class TestKPITrendAPI:
    """Test cases for KPI trend API endpoint"""

    @pytest.fixture
    def client(self):
        """Create test client"""
        app.config['TESTING'] = True
        with app.test_client() as client:
            yield client

    def test_kpi_trend_success(self, client):
        """Test successful KPI trend API call"""
        response = client.get('/api/kpi/trend', query_string={
            'entity_id': 'G000551001000110010',
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'kpi_name': 'speed_mean',
            'limit': '5'
        })
        
        assert response.status_code == 200
        data = json.loads(response.data)
        
        # Verify response structure
        assert data['code'] == 0
        assert data['message'] == 'success'
        assert 'data' in data
        
        # Verify data structure
        response_data = data['data']
        assert 'trend_data' in response_data
        assert 'baseline' in response_data
        assert 'kpi_name' in response_data
        assert 'kpi_unit' in response_data
        assert 'entity_id' in response_data
        assert 'dimension' in response_data
        assert 'pattern_type' in response_data
        assert 'limit' in response_data

    def test_kpi_trend_missing_entity_id(self, client):
        """Test API with missing entity_id parameter"""
        response = client.get('/api/kpi/trend', query_string={
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'kpi_name': 'speed_mean'
        })
        
        assert response.status_code == 400
        data = json.loads(response.data)
        assert data['code'] == 400
        assert 'entity_id参数必填' in data['message']

    def test_kpi_trend_missing_kpi_name(self, client):
        """Test API with missing kpi_name parameter"""
        response = client.get('/api/kpi/trend', query_string={
            'entity_id': 'G000551001000110010',
            'dimension': 'gantry',
            'pattern_type': 'workday'
        })
        
        assert response.status_code == 400
        data = json.loads(response.data)
        assert data['code'] == 400
        assert 'kpi_name参数必填' in data['message']

    def test_kpi_trend_invalid_kpi_name(self, client):
        """Test API with invalid kpi_name parameter"""
        response = client.get('/api/kpi/trend', query_string={
            'entity_id': 'G000551001000110010',
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'kpi_name': 'invalid_kpi'
        })
        
        assert response.status_code == 400
        data = json.loads(response.data)
        assert data['code'] == 400
        assert '不支持的KPI指标' in data['message']

    def test_kpi_trend_with_anomalies(self, client):
        """Test API returns anomaly detection results"""
        response = client.get('/api/kpi/trend', query_string={
            'entity_id': 'G000551001000110010',
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'kpi_name': 'speed_mean',
            'limit': '3'
        })
        
        assert response.status_code == 200
        data = json.loads(response.data)
        
        # Check if trend_data contains anomaly information
        trend_data = data['data']['trend_data']
        if trend_data:  # If data exists
            for point in trend_data:
                assert 'batch_id' in point
                assert 'kpi_value' in point
                assert 'deviation_pct' in point
                assert 'z_score' in point
                assert 'alert_level' in point
                assert point['alert_level'] in ['normal', 'warning', 'critical']

    def test_kpi_trend_baseline_structure(self, client):
        """Test API returns proper baseline structure"""
        response = client.get('/api/kpi/trend', query_string={
            'entity_id': 'G000551001000110010',
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'kpi_name': 'speed_mean'
        })
        
        assert response.status_code == 200
        data = json.loads(response.data)
        
        baseline = data['data']['baseline']
        if baseline:  # If baseline data exists
            assert 'mean' in baseline
            assert 'std' in baseline
            assert 'upper_threshold' in baseline
            assert 'lower_threshold' in baseline
            assert 'batch_count' in baseline

    def test_kpi_trend_limit_validation(self, client):
        """Test API limit parameter validation"""
        # Test with limit > 20 (should be capped at 20)
        response = client.get('/api/kpi/trend', query_string={
            'entity_id': 'G000551001000110010',
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'kpi_name': 'speed_mean',
            'limit': '50'
        })
        
        assert response.status_code == 200
        data = json.loads(response.data)
        assert data['data']['limit'] == 20  # Should be capped at 20

    def test_kpi_trend_invalid_limit(self, client):
        """Test API with invalid limit parameter"""
        response = client.get('/api/kpi/trend', query_string={
            'entity_id': 'G000551001000110010',
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'kpi_name': 'speed_mean',
            'limit': 'invalid'
        })
        
        assert response.status_code == 200
        data = json.loads(response.data)
        assert data['data']['limit'] == 16  # Should default to 16

    def test_kpi_trend_different_dimensions(self, client):
        """Test API with different dimension values"""
        dimensions = ['gantry', 'od', 'tollsquare_on', 'tollsquare_off']
        
        for dimension in dimensions:
            response = client.get('/api/kpi/trend', query_string={
                'entity_id': 'G000551001000110010',
                'dimension': dimension,
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean'
            })
            
            assert response.status_code == 200
            data = json.loads(response.data)
            assert data['data']['dimension'] == dimension

    def test_kpi_trend_different_patterns(self, client):
        """Test API with different pattern_type values"""
        patterns = ['workday', 'weekend', 'holiday_free', 'holiday_nofree']
        
        for pattern in patterns:
            response = client.get('/api/kpi/trend', query_string={
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': pattern,
                'kpi_name': 'speed_mean'
            })
            
            assert response.status_code == 200
            data = json.loads(response.data)
            assert data['data']['pattern_type'] == pattern


if __name__ == '__main__':
    pytest.main([__file__, '-v'])
