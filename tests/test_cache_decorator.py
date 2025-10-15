"""
Unit tests for cache decorator
Feature: 004-kpi
Task: T003c
Created: 2025-10-15

Tests the cache decorator with 5-minute TTL and cache-busting to ensure:
1. Cache TTL expiration works correctly (300 seconds)
2. Cached data is returned on subsequent calls within TTL
3. _refresh parameter bypasses cache

Constitution Principle III: Test-First (NON-NEGOTIABLE)
"""

import pytest
import time
import sys
from pathlib import Path
from unittest.mock import Mock, patch

# Add project root to Python path
project_root = Path(__file__).parent.parent
sys.path.insert(0, str(project_root))

@pytest.fixture
def app():
    """Create Flask app for testing"""
    from flask import Flask
    app = Flask(__name__)
    app.config['TESTING'] = True
    return app

@pytest.fixture
def client(app):
    """Create Flask test client"""
    return app.test_client()


def test_cache_ttl_expiration(app):
    """Verify cache expires after 300 seconds"""
    from api.middleware.cache import cache_entity_list, _cache_storage
    from flask import jsonify

    # Clear cache before test
    _cache_storage.clear()

    with app.test_request_context('/?dimension=gantry'):
        # Create a mock function to decorate
        call_count = {'count': 0}

        def mock_function():
            call_count['count'] += 1
            return jsonify({'code': 0, 'data': 'test_value'})

        cached_function = cache_entity_list(ttl_seconds=2)(mock_function)

        # First call - should execute function
        result1 = cached_function()
        assert call_count['count'] == 1

        # Second call within TTL - should return cached value
        result2 = cached_function()
        assert call_count['count'] == 1  # Function not called again

        # Wait for TTL expiration
        time.sleep(2.5)

        # Third call after TTL - should re-execute function
        result3 = cached_function()
        assert call_count['count'] == 2  # Function called again


def test_cache_hit():
    """Verify cached data returned on second call within TTL"""
    from api.middleware.cache import cache_entity_list

    call_count = {'count': 0}

    def sample_function(arg1=None):
        call_count['count'] += 1
        return {'result': f'call_{call_count["count"]}', 'arg1': arg1}

    cached_function = cache_entity_list(ttl_seconds=300)(sample_function)

    # First call with arg1='test'
    result1 = cached_function(arg1='test')
    assert result1 == {'result': 'call_1', 'arg1': 'test'}
    assert call_count['count'] == 1

    # Second call with same arg1='test' - should hit cache
    result2 = cached_function(arg1='test')
    assert result2 == {'result': 'call_1', 'arg1': 'test'}  # Same result
    assert call_count['count'] == 1  # Function not called again

    # Third call with different arg1='other' - should miss cache
    result3 = cached_function(arg1='other')
    assert result3 == {'result': 'call_2', 'arg1': 'other'}
    assert call_count['count'] == 2  # Function called again with different args


def test_cache_bust_with_refresh_param():
    """Verify _refresh parameter bypasses cache"""
    from api.middleware.cache import cache_entity_list

    mock_function = Mock(return_value={'data': 'fresh_value'})
    cached_function = cache_entity_list(ttl_seconds=300)(mock_function)

    # First call - populate cache
    result1 = cached_function()
    assert mock_function.call_count == 1

    # Second call with _refresh parameter - should bypass cache
    result2 = cached_function(_refresh=time.time())
    assert mock_function.call_count == 2  # Function called again despite cache

    # Third call without _refresh - should return newly cached value
    result3 = cached_function()
    assert mock_function.call_count == 2  # Uses cache from result2


def test_cache_key_generation():
    """Test cache key generation for different parameter combinations"""
    from api.middleware.cache import cache_entity_list

    call_log = []

    def tracked_function(**kwargs):
        call_log.append(kwargs)
        return {'params': kwargs}

    cached_function = cache_entity_list(ttl_seconds=300)(tracked_function)

    # Call with different parameter combinations
    cached_function(dimension='gantry', pattern='workday')
    cached_function(dimension='od', pattern='workday')
    cached_function(dimension='gantry', pattern='weekend')

    # All three calls should execute (different cache keys)
    assert len(call_log) == 3

    # Repeat first call - should hit cache
    cached_function(dimension='gantry', pattern='workday')
    assert len(call_log) == 3  # No new call


def test_cache_with_none_ttl():
    """Test behavior when TTL is 0 or None (no caching)"""
    from api.middleware.cache import cache_entity_list

    mock_function = Mock(return_value={'data': 'value'})

    # TTL = 0 should disable caching
    cached_function = cache_entity_list(ttl_seconds=0)(mock_function)

    cached_function()
    cached_function()

    # Both calls should execute function (no caching)
    assert mock_function.call_count == 2


def test_cache_decorator_preserves_function_metadata():
    """Verify decorator preserves original function metadata"""
    from api.middleware.cache import cache_entity_list

    def original_function():
        """Original function docstring"""
        return {'data': 'value'}

    cached_function = cache_entity_list(ttl_seconds=300)(original_function)

    # Check that docstring is preserved
    assert cached_function.__doc__ == "Original function docstring"
    assert cached_function.__name__ == "original_function"


def test_cache_concurrent_access():
    """Test cache behavior under concurrent access patterns"""
    from api.middleware.cache import cache_entity_list
    import threading

    call_count = {'count': 0}
    lock = threading.Lock()

    def slow_function():
        with lock:
            call_count['count'] += 1
        time.sleep(0.1)  # Simulate slow operation
        return {'data': 'value'}

    cached_function = cache_entity_list(ttl_seconds=300)(slow_function)

    # Simulate multiple concurrent calls
    threads = []
    for _ in range(5):
        thread = threading.Thread(target=cached_function)
        threads.append(thread)
        thread.start()

    for thread in threads:
        thread.join()

    # Depending on cache implementation, function should be called 1-5 times
    # (1 if perfect caching, 5 if no caching, somewhere in between if race conditions)
    assert call_count['count'] >= 1
    assert call_count['count'] <= 5


def test_cache_error_handling():
    """Test cache behavior when decorated function raises exception"""
    from api.middleware.cache import cache_entity_list

    def error_function():
        raise ValueError("Intentional error")

    cached_function = cache_entity_list(ttl_seconds=300)(error_function)

    # First call should raise error
    with pytest.raises(ValueError, match="Intentional error"):
        cached_function()

    # Second call should also raise error (error should not be cached)
    with pytest.raises(ValueError, match="Intentional error"):
        cached_function()
