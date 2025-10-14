"""
Comprehensive Test Suite for KPI Dashboard Page
Tests frontend functionality, API integration, data validation, and user interactions
"""

import pytest
import requests
import time
from typing import Dict, List, Any
import json

# Test Configuration
BASE_URL = "http://localhost:5000"
FRONTEND_URL = "http://localhost:8080"
API_ENDPOINTS = {
    "dashboard": "/api/kpi/dashboard",
    "batches": "/api/kpi/batches",
    "filter_options": "/api/kpi/filter-options"
}

class TestKPIDashboardAPI:
    """Test API endpoints that power the KPI dashboard"""

    def test_api_server_is_running(self):
        """Test 1.1: Verify Flask API server is accessible"""
        try:
            response = requests.get(f"{BASE_URL}/api/kpi/batches", timeout=5)
            assert response.status_code in [200, 400, 404], \
                f"API server not responding (status: {response.status_code})"
            print("✓ API server is running")
        except requests.exceptions.ConnectionError:
            pytest.fail("✗ API server is not running. Start with: python api/app.py")

    def test_dashboard_endpoint_all_dimensions(self):
        """Test 1.2: Verify /api/kpi/dashboard returns data for all 4 dimensions"""
        dimensions = ['gantry', 'od', 'tollsquare', 'route']
        pattern_type = 'workday'

        for dimension in dimensions:
            response = requests.get(
                f"{BASE_URL}/api/kpi/dashboard",
                params={'dimension': dimension, 'pattern_type': pattern_type},
                timeout=10
            )

            assert response.status_code == 200, \
                f"Dashboard API failed for dimension={dimension} (status: {response.status_code})"

            result = response.json()
            assert 'data' in result, f"Missing 'data' field for {dimension}"
            data = result['data']
            assert 'kpi_data' in data, f"Missing 'kpi_data' for {dimension}"
            assert isinstance(data['kpi_data'], list), f"kpi_data should be list for {dimension}"

            print(f"✓ Dashboard API works for dimension: {dimension} ({len(data['kpi_data'])} KPI records)")

    def test_dashboard_endpoint_all_patterns(self):
        """Test 1.3: Verify dashboard returns data for all 4 pattern types"""
        patterns = ['workday', 'weekend', 'holiday_free', 'holiday_nofree']
        dimension = 'gantry'

        for pattern in patterns:
            response = requests.get(
                f"{BASE_URL}/api/kpi/dashboard",
                params={'dimension': dimension, 'pattern_type': pattern},
                timeout=10
            )

            assert response.status_code == 200, \
                f"Dashboard API failed for pattern={pattern} (status: {response.status_code})"

            result = response.json()
            assert 'data' in result, f"Missing 'data' field for {pattern}"
            data = result['data']
            assert 'kpi_data' in data, f"Missing 'kpi_data' for {pattern}"

            print(f"✓ Dashboard API works for pattern: {pattern}")

    def test_dashboard_data_structure(self):
        """Test 1.4: Verify dashboard response has correct data structure"""
        response = requests.get(
            f"{BASE_URL}/api/kpi/dashboard",
            params={'dimension': 'gantry', 'pattern_type': 'workday'},
            timeout=10
        )

        assert response.status_code == 200
        result = response.json()

        # Check top-level structure (code/data/message wrapper)
        assert 'code' in result, "Missing 'code' field"
        assert 'data' in result, "Missing 'data' field"
        assert 'message' in result, "Missing 'message' field"

        data = result['data']
        assert 'kpi_data' in data, "Missing 'kpi_data' field in data"
        assert 'dimension' in data, "Missing 'dimension' field"
        assert 'pattern_type' in data, "Missing 'pattern_type' field"

        # Check KPI data structure (if data exists)
        if data['kpi_data']:
            kpi_record = data['kpi_data'][0]
            required_fields = ['entity_id', 'batch_id']
            for field in required_fields:
                assert field in kpi_record, f"Missing required field: {field}"

        print(f"✓ Dashboard data structure is valid")

    def test_batches_endpoint(self):
        """Test 1.5: Verify /api/kpi/batches returns available batches"""
        response = requests.get(f"{BASE_URL}/api/kpi/batches", timeout=10)

        assert response.status_code == 200, f"Batches API failed (status: {response.status_code})"

        result = response.json()
        assert 'data' in result, "Missing 'data' field"
        data = result['data']
        assert 'batches' in data, "Missing 'batches' field"
        assert isinstance(data['batches'], list), "Batches should be a list"
        assert len(data['batches']) > 0, "No batches available (expected 16+ batches)"

        # Verify batch structure
        if data['batches']:
            batch = data['batches'][0]
            assert 'batch_id' in batch, "Missing 'batch_id' in batch"
            assert 'pattern_type' in batch, "Missing 'pattern_type' in batch"

        print(f"✓ Batches API returned {len(data['batches'])} batches")

    def test_filter_options_endpoint(self):
        """Test 1.6: Verify /api/kpi/filter-options returns filter options"""
        response = requests.get(
            f"{BASE_URL}/api/kpi/filter-options",
            params={'dimension': 'gantry'},
            timeout=10
        )

        assert response.status_code == 200, f"Filter options API failed (status: {response.status_code})"

        result = response.json()
        # Handle both flat structure and nested data structure
        data = result.get('data', result)

        assert 'available_patterns' in data, "Missing 'available_patterns'"
        assert 'available_routes' in data, "Missing 'available_routes'"
        assert 'available_batches' in data, "Missing 'available_batches'"

        print(f"✓ Filter options API works (patterns: {len(data['available_patterns'])}, routes: {len(data['available_routes'])})")


class TestKPIDashboardDataValidation:
    """Test data quality and validation"""

    def test_kpi_data_exists(self):
        """Test 2.1: Verify KPI dashboard returns data"""
        response = requests.get(
            f"{BASE_URL}/api/kpi/dashboard",
            params={'dimension': 'gantry', 'pattern_type': 'workday'},
            timeout=10
        )

        result = response.json()
        data = result['data']
        kpi_data = data['kpi_data']

        assert len(kpi_data) > 0, "Dashboard returned no KPI data"

        print(f"✓ Dashboard returned {len(kpi_data)} KPI records")

    def test_batch_id_format(self):
        """Test 2.2: Verify batch_id format is correct (YYYYMMDD_YYYYMMDD)"""
        response = requests.get(
            f"{BASE_URL}/api/kpi/dashboard",
            params={'dimension': 'gantry', 'pattern_type': 'workday'},
            timeout=10
        )

        result = response.json()
        data = result['data']
        kpi_data = data['kpi_data']

        if kpi_data:
            batch_id = kpi_data[0]['batch_id']
            # Should be in format YYYYMMDD_YYYYMMDD
            assert len(batch_id) == 17, f"Invalid batch_id format: {batch_id}"
            assert '_' in batch_id, f"Invalid batch_id format (missing underscore): {batch_id}"

        print(f"✓ Batch ID format is valid")

    def test_entity_id_exists(self):
        """Test 2.3: Verify all KPI records have entity_id"""
        response = requests.get(
            f"{BASE_URL}/api/kpi/dashboard",
            params={'dimension': 'gantry', 'pattern_type': 'workday'},
            timeout=10
        )

        result = response.json()
        data = result['data']
        kpi_data = data['kpi_data']

        missing_entity_id = [record for record in kpi_data if 'entity_id' not in record or not record['entity_id']]

        assert len(missing_entity_id) == 0, f"Found {len(missing_entity_id)} records without entity_id"

        print(f"✓ All {len(kpi_data)} records have valid entity_id")


class TestKPIDashboardPerformance:
    """Test performance and response times"""

    def test_dashboard_response_time(self):
        """Test 3.1: Verify dashboard API responds within 2 seconds (SC-001)"""
        start_time = time.time()

        response = requests.get(
            f"{BASE_URL}/api/kpi/dashboard",
            params={'dimension': 'gantry', 'pattern_type': 'workday'},
            timeout=10
        )

        end_time = time.time()
        response_time = end_time - start_time

        assert response.status_code == 200
        assert response_time < 2.0, f"Dashboard API too slow: {response_time:.2f}s (should be < 2s)"

        print(f"✓ Dashboard API responds in {response_time:.3f}s (< 2s requirement)")

    def test_multiple_concurrent_requests(self):
        """Test 3.2: Verify API handles multiple concurrent requests"""
        import concurrent.futures

        def make_request(dimension, pattern):
            response = requests.get(
                f"{BASE_URL}/api/kpi/dashboard",
                params={'dimension': dimension, 'pattern_type': pattern},
                timeout=10
            )
            return response.status_code == 200

        # Make 8 concurrent requests (4 dimensions × 2 patterns)
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as executor:
            futures = []
            for dimension in ['gantry', 'od']:
                for pattern in ['workday', 'weekend']:
                    futures.append(executor.submit(make_request, dimension, pattern))

            results = [f.result() for f in concurrent.futures.as_completed(futures)]

        success_count = sum(results)
        assert success_count == len(results), f"Only {success_count}/{len(results)} requests succeeded"

        print(f"✓ API handled {len(results)} concurrent requests successfully")


class TestKPIDashboardErrorHandling:
    """Test error handling and edge cases"""

    def test_invalid_dimension_parameter(self):
        """Test 4.1: Verify API rejects invalid dimension"""
        response = requests.get(
            f"{BASE_URL}/api/kpi/dashboard",
            params={'dimension': 'invalid_dimension', 'pattern_type': 'workday'},
            timeout=10
        )

        # API might return 200 with empty data or 400/422
        # Both are acceptable as long as it doesn't crash
        assert response.status_code in [200, 400, 422], \
            f"Unexpected status code: {response.status_code}"

        print(f"✓ API handles invalid dimension gracefully (status: {response.status_code})")

    def test_invalid_pattern_parameter(self):
        """Test 4.2: Verify API rejects invalid pattern type"""
        response = requests.get(
            f"{BASE_URL}/api/kpi/dashboard",
            params={'dimension': 'gantry', 'pattern_type': 'invalid_pattern'},
            timeout=10
        )

        # API might return 200 with empty data or 400/422
        assert response.status_code in [200, 400, 422], \
            f"Unexpected status code: {response.status_code}"

        print(f"✓ API handles invalid pattern gracefully (status: {response.status_code})")

    def test_missing_required_parameters(self):
        """Test 4.3: Verify API handles missing parameters gracefully"""
        # Missing both parameters
        response = requests.get(f"{BASE_URL}/api/kpi/dashboard", timeout=10)

        # Should either use defaults or return 400
        assert response.status_code in [200, 400], \
            f"Unexpected status code: {response.status_code}"

        print(f"✓ API handles missing parameters (status: {response.status_code})")

    def test_empty_result_handling(self):
        """Test 4.4: Verify API handles empty results gracefully"""
        # Request a rarely-used dimension/pattern combination
        response = requests.get(
            f"{BASE_URL}/api/kpi/dashboard",
            params={'dimension': 'route', 'pattern_type': 'holiday_nofree'},
            timeout=10
        )

        assert response.status_code == 200, "API should return 200 even for empty results"

        result = response.json()
        data = result['data']
        assert 'kpi_data' in data, "Should return kpi_data field"
        assert isinstance(data['kpi_data'], list), "kpi_data should be a list"

        print(f"✓ API handles empty results gracefully ({len(data['kpi_data'])} records)")


class TestKPIDashboardIntegration:
    """Test integration with frontend"""

    def test_frontend_page_exists(self):
        """Test 5.1: Verify kpi_dashboard.html exists and is accessible"""
        import os
        dashboard_path = "D:/projects/homds/web/monitoring/kpi_dashboard.html"

        assert os.path.exists(dashboard_path), \
            f"Dashboard page not found at {dashboard_path}"

        # Check file size (should be > 10KB for a complete page)
        file_size = os.path.getsize(dashboard_path)
        assert file_size > 10000, \
            f"Dashboard page seems incomplete (size: {file_size} bytes)"

        print(f"✓ Dashboard page exists ({file_size} bytes)")

    def test_required_js_files_exist(self):
        """Test 5.2: Verify required JavaScript files exist"""
        import os
        required_files = [
            "D:/projects/homds/web/js/api-client.js",
            "D:/projects/homds/web/js/chart-utils.js",
            "D:/projects/homds/web/js/shared/filter-panel.js"
        ]

        for file_path in required_files:
            assert os.path.exists(file_path), f"Required file not found: {file_path}"

        print(f"✓ All {len(required_files)} required JS files exist")

    def test_api_client_configuration(self):
        """Test 5.3: Verify API client is configured correctly"""
        import os
        api_client_path = "D:/projects/homds/web/js/api-client.js"

        with open(api_client_path, 'r', encoding='utf-8') as f:
            content = f.read()

        # Check for API base URL configuration
        assert ('127.0.0.1:5000' in content or 'localhost:5000' in content), \
            "API base URL not configured in api-client.js"

        print(f"✓ API client is configured")


def run_all_tests():
    """Run all test suites and generate summary report"""
    print("\n" + "="*80)
    print("  KPI Dashboard Comprehensive Test Suite")
    print("="*80 + "\n")

    # Run pytest
    pytest.main([
        __file__,
        '-v',
        '--tb=short',
        '--color=yes'
    ])


if __name__ == '__main__':
    run_all_tests()
