"""
Driver Analysis API Integration Tests

Tests for driver analysis API endpoints following Constitution VI (Test Coverage).
Verifies API returns correct JSON structure with driver factor analysis.
"""

import pytest
import sys
import os
import json

# Add the project root to the Python path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))

from api.app import app


class TestDriverAnalysisAPI:
    """Test cases for driver analysis API endpoints"""

    @pytest.fixture
    def client(self):
        """Create test client"""
        app.config['TESTING'] = True
        with app.test_client() as client:
            yield client

    def test_driver_analysis_success(self, client):
        """T029 - Test successful driver analysis API call (POST /api/trend/driver)"""
        response = client.post('/api/trend/driver',
            json={
                'batch_id': '20250915_20250921',
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean'
            },
            content_type='application/json'
        )

        assert response.status_code == 200
        data = json.loads(response.data)

        # Verify response structure
        assert data['code'] == 200
        assert 'data' in data

        # Verify data structure
        response_data = data['data']
        assert 'batch_id' in response_data
        assert 'drivers' in response_data
        assert 'is_normal' in response_data
        assert response_data['batch_id'] == '20250915_20250921'

    def test_driver_analysis_missing_parameters(self, client):
        """Test API with missing required parameters"""
        response = client.post('/api/trend/driver', 
            json={
                'batch_id': '20250915_20250921',
                'entity_id': 'G000551001000110010'
                # Missing dimension, pattern_type, kpi_name
            },
            content_type='application/json'
        )
        
        assert response.status_code == 400
        data = json.loads(response.data)
        assert data['code'] == 400
        assert 'Missing required parameters' in data['message']

    def test_driver_analysis_no_json_body(self, client):
        """Test API with no JSON body"""
        response = client.post('/api/trend/driver')
        
        assert response.status_code == 400
        data = json.loads(response.data)
        assert data['code'] == 400
        assert 'Request body is required' in data['message']

    def test_driver_analysis_empty_json_body(self, client):
        """Test API with empty JSON body"""
        response = client.post('/api/trend/driver', 
            json={},
            content_type='application/json'
        )
        
        assert response.status_code == 400
        data = json.loads(response.data)
        assert data['code'] == 400
        assert 'Missing required parameters' in data['message']

    def test_driver_analysis_different_dimensions(self, client):
        """Test API with different dimension values"""
        dimensions = ['gantry', 'od', 'tollsquare_on', 'tollsquare_off']
        
        for dimension in dimensions:
            response = client.post('/api/trend/driver', 
                json={
                    'batch_id': '20250915_20250921',
                    'entity_id': 'G000551001000110010',
                    'dimension': dimension,
                    'pattern_type': 'workday',
                    'kpi_name': 'speed_mean'
                },
                content_type='application/json'
            )
            
            assert response.status_code == 200
            data = json.loads(response.data)
            assert data['code'] == 200

    def test_driver_analysis_different_patterns(self, client):
        """Test API with different pattern_type values"""
        patterns = ['workday', 'weekend', 'holiday_free', 'holiday_nofree']
        
        for pattern in patterns:
            response = client.post('/api/trend/driver', 
                json={
                    'batch_id': '20250915_20250921',
                    'entity_id': 'G000551001000110010',
                    'dimension': 'gantry',
                    'pattern_type': pattern,
                    'kpi_name': 'speed_mean'
                },
                content_type='application/json'
            )
            
            assert response.status_code == 200
            data = json.loads(response.data)
            assert data['code'] == 200

    def test_driver_analysis_different_kpis(self, client):
        """Test API with different KPI names"""
        kpis = ['speed_mean', 'flow_p85', 'mtt_mean', 'capacity_utilization']
        
        for kpi in kpis:
            response = client.post('/api/trend/driver', 
                json={
                    'batch_id': '20250915_20250921',
                    'entity_id': 'G000551001000110010',
                    'dimension': 'gantry',
                    'pattern_type': 'workday',
                    'kpi_name': kpi
                },
                content_type='application/json'
            )
            
            assert response.status_code == 200
            data = json.loads(response.data)
            assert data['code'] == 200

    def test_driver_batch_comparison_success(self, client):
        """Test successful batch comparison API call"""
        response = client.post('/api/trend/driver/batch-comparison', 
            json={
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean',
                'batch_ids': ['20250915_20250921', '20250922_20250928']
            },
            content_type='application/json'
        )
        
        assert response.status_code == 200
        data = json.loads(response.data)
        
        # Verify response structure
        assert data['code'] == 200
        assert 'data' in data
        
        # Verify data structure
        response_data = data['data']
        assert 'comparison_results' in response_data
        assert len(response_data['comparison_results']) == 2
        
        # Verify each batch result structure
        for result in response_data['comparison_results']:
            assert 'batch_id' in result
            assert 'drivers' in result
            assert 'is_normal' in result

    def test_driver_batch_comparison_insufficient_batches(self, client):
        """Test batch comparison with insufficient batch IDs"""
        response = client.post('/api/trend/driver/batch-comparison', 
            json={
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean',
                'batch_ids': ['20250915_20250921']  # Only 1 batch
            },
            content_type='application/json'
        )
        
        assert response.status_code == 400
        data = json.loads(response.data)
        assert data['code'] == 400
        assert 'At least 2 batch_ids are required' in data['message']

    def test_driver_batch_comparison_empty_batch_ids(self, client):
        """Test batch comparison with empty batch IDs"""
        response = client.post('/api/trend/driver/batch-comparison', 
            json={
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean',
                'batch_ids': []  # Empty list
            },
            content_type='application/json'
        )
        
        assert response.status_code == 400
        data = json.loads(response.data)
        assert data['code'] == 400
        assert 'At least 2 batch_ids are required' in data['message']

    def test_driver_analysis_response_structure(self, client):
        """Test detailed response structure validation"""
        response = client.post('/api/trend/driver', 
            json={
                'batch_id': '20250915_20250921',
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean'
            },
            content_type='application/json'
        )
        
        assert response.status_code == 200
        data = json.loads(response.data)
        
        response_data = data['data']
        
        # Verify drivers array structure
        drivers = response_data['drivers']
        assert isinstance(drivers, list)
        
        # If drivers exist, verify their structure
        if drivers:
            for driver in drivers:
                assert 'factor_name' in driver
                assert 'contribution_pct' in driver
                assert 'correlation_coefficient' in driver
                assert 'evidence_text' in driver
                
                # Verify data types
                assert isinstance(driver['factor_name'], str)
                assert isinstance(driver['contribution_pct'], (int, float))
                assert isinstance(driver['correlation_coefficient'], (int, float))
                assert isinstance(driver['evidence_text'], str)
                
                # Verify contribution percentage is valid
                assert 0 <= driver['contribution_pct'] <= 100

    def test_driver_analysis_error_handling(self, client):
        """Test API error handling with invalid data"""
        # Test with invalid entity_id format
        response = client.post('/api/trend/driver',
            json={
                'batch_id': 'invalid_batch',
                'entity_id': 'invalid_entity',
                'dimension': 'invalid_dimension',
                'pattern_type': 'invalid_pattern',
                'kpi_name': 'invalid_kpi'
            },
            content_type='application/json'
        )

        # Should still return 200 (API handles gracefully)
        assert response.status_code == 200
        data = json.loads(response.data)
        assert data['code'] == 200

        # Should return empty drivers array
        assert data['data']['drivers'] == []
        assert data['data']['is_normal'] == True

    def test_driver_analysis_top2_limit(self, client):
        """T029 - Verify API returns at most 2 drivers (符合spec.md FR-009)"""
        response = client.post('/api/trend/driver',
            json={
                'batch_id': '20250915_20250921',
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean'
            },
            content_type='application/json'
        )

        assert response.status_code == 200
        data = json.loads(response.data)

        # Verify at most 2 drivers returned
        drivers = data['data']['drivers']
        assert len(drivers) <= 2

    def test_driver_analysis_contribution_ordering(self, client):
        """T029 - Verify drivers are ordered by contribution descending (符合spec.md FR-009)"""
        response = client.post('/api/trend/driver',
            json={
                'batch_id': '20250915_20250921',
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean'
            },
            content_type='application/json'
        )

        assert response.status_code == 200
        data = json.loads(response.data)

        drivers = data['data']['drivers']

        # If 2 drivers returned, verify first has higher contribution than second
        if len(drivers) == 2:
            assert drivers[0]['contribution_pct'] >= drivers[1]['contribution_pct']

    def test_driver_analysis_is_normal_field(self, client):
        """T029 - Verify is_normal field correctness (符合spec.md FR-009)"""
        response = client.post('/api/trend/driver',
            json={
                'batch_id': '20250915_20250921',
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean'
            },
            content_type='application/json'
        )

        assert response.status_code == 200
        data = json.loads(response.data)

        drivers = data['data']['drivers']
        is_normal = data['data']['is_normal']

        # Verify is_normal is True when no drivers, False when drivers exist
        if len(drivers) == 0:
            assert is_normal == True
        else:
            assert is_normal == False

    def test_driver_analysis_p_value_present(self, client):
        """T029 - Verify p_value field present in driver response (符合spec.md FR-009)"""
        response = client.post('/api/trend/driver',
            json={
                'batch_id': '20250915_20250921',
                'entity_id': 'G000551001000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean'
            },
            content_type='application/json'
        )

        assert response.status_code == 200
        data = json.loads(response.data)

        drivers = data['data']['drivers']

        # If drivers exist, verify p_value field present
        if drivers:
            for driver in drivers:
                assert 'p_value' in driver
                assert isinstance(driver['p_value'], (int, float))
                # All returned drivers should have p<0.05 (符合spec.md FR-009)
                assert driver['p_value'] < 0.05


if __name__ == '__main__':
    pytest.main([__file__, '-v'])
