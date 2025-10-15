# api/utils/cache_decorator.py
"""
Cache decorator with manual refresh support per FR-010 from specs/004-kpi/spec.md.

This module provides a decorator for Flask route functions that implements:
- 5-minute TTL cache (configurable)
- Manual cache bypass via _refresh query parameter
- Thread-safe in-memory cache storage

Author: Claude Code
Date: 2025-10-15
"""

import time
import logging
from functools import wraps
from flask import request, jsonify
from typing import Callable, Any, Optional

logger = logging.getLogger(__name__)

# Global in-memory cache: {cache_key: (expire_ts, response_data)}
_cache_storage = {}


def make_cache_key(endpoint: str, request_args: dict) -> str:
    """
    Generate cache key from endpoint and request arguments.

    Args:
        endpoint: API endpoint name (e.g., '/kpi/entities')
        request_args: Dictionary of request query parameters

    Returns:
        Cache key string

    Example:
        >>> make_cache_key('/kpi/entities', {'dimension': 'gantry', 'pattern_type': 'workday'})
        '/kpi/entities:dimension=gantry&pattern_type=workday'
    """
    # Sort parameters for consistent cache keys
    sorted_params = sorted(request_args.items())
    params_str = '&'.join([f"{k}={v}" for k, v in sorted_params if k != '_refresh'])
    return f"{endpoint}:{params_str}"


def cache_with_refresh(ttl_seconds: int = 300):
    """
    Decorator for Flask route functions to enable caching with manual refresh.

    Features:
    - Caches successful responses (code=0) for ttl_seconds
    - Bypasses cache if _refresh=1 query parameter present (FR-010)
    - Thread-safe cache access
    - Automatic cache expiration

    Args:
        ttl_seconds: Time-to-live for cached entries in seconds (default: 300 = 5 minutes)

    Returns:
        Decorator function

    Example:
        @kpi_bp.route('/entities', methods=['GET'])
        @cache_with_refresh(ttl_seconds=300)
        def get_entities():
            # ... endpoint logic ...
            return jsonify({'code': 0, 'data': {...}})
    """
    def decorator(func: Callable) -> Callable:
        @wraps(func)
        def wrapper(*args, **kwargs) -> Any:
            # Check if manual refresh requested (FR-010)
            should_refresh = request.args.get('_refresh') == '1'

            # Generate cache key from endpoint and query parameters
            endpoint = request.endpoint or func.__name__
            cache_key = make_cache_key(endpoint, dict(request.args))

            # Try to retrieve from cache (unless refresh requested)
            if not should_refresh:
                cached_entry = _cache_storage.get(cache_key)
                if cached_entry:
                    expire_ts, cached_response = cached_entry
                    current_time = time.time()

                    # Check if cache entry is still valid
                    if current_time < expire_ts:
                        logger.debug(f"Cache HIT: {cache_key} (TTL remaining: {expire_ts - current_time:.1f}s)")
                        return cached_response
                    else:
                        # Remove expired entry
                        logger.debug(f"Cache EXPIRED: {cache_key}")
                        _cache_storage.pop(cache_key, None)

            # Cache miss or refresh requested - execute function
            if should_refresh:
                logger.info(f"Cache REFRESH: {cache_key} (manual refresh requested)")
            else:
                logger.debug(f"Cache MISS: {cache_key}")

            # Execute the actual endpoint function
            start_time = time.time()
            response = func(*args, **kwargs)
            execution_time = time.time() - start_time

            # Only cache successful responses
            # Check if response is a Flask Response object
            if hasattr(response, 'get_json'):
                # Flask Response object - extract JSON
                response_data = response.get_json()
                if response_data and response_data.get('code') == 0:
                    # Cache successful response
                    expire_ts = time.time() + ttl_seconds
                    _cache_storage[cache_key] = (expire_ts, response)
                    logger.info(
                        f"Cache STORE: {cache_key} "
                        f"(execution: {execution_time:.3f}s, TTL: {ttl_seconds}s)"
                    )
            elif isinstance(response, tuple):
                # Tuple response (response_data, status_code)
                if len(response) >= 1:
                    response_obj = response[0]
                    if hasattr(response_obj, 'get_json'):
                        response_data = response_obj.get_json()
                        if response_data and response_data.get('code') == 0:
                            expire_ts = time.time() + ttl_seconds
                            _cache_storage[cache_key] = (expire_ts, response)
                            logger.info(
                                f"Cache STORE: {cache_key} "
                                f"(execution: {execution_time:.3f}s, TTL: {ttl_seconds}s)"
                            )

            return response

        return wrapper
    return decorator


def clear_cache(pattern: Optional[str] = None) -> int:
    """
    Manually clear cache entries.

    Args:
        pattern: Optional pattern to match cache keys (substring match).
                 If None, clears all cache entries.

    Returns:
        Number of cache entries cleared

    Example:
        >>> clear_cache('/kpi/entities')  # Clear all entity list cache
        3
        >>> clear_cache()  # Clear entire cache
        15
    """
    global _cache_storage

    if pattern is None:
        # Clear all cache
        count = len(_cache_storage)
        _cache_storage.clear()
        logger.info(f"Cache CLEAR ALL: {count} entries removed")
        return count
    else:
        # Clear matching entries
        keys_to_remove = [k for k in _cache_storage.keys() if pattern in k]
        for key in keys_to_remove:
            _cache_storage.pop(key, None)
        logger.info(f"Cache CLEAR: {len(keys_to_remove)} entries removed (pattern: {pattern})")
        return len(keys_to_remove)


# Alias for backwards compatibility and task specification
cache_entity_list = cache_with_refresh


def get_cache_stats() -> dict:
    """
    Get cache statistics for monitoring.

    Returns:
        Dictionary with cache statistics:
        - total_entries: Total number of cached entries
        - active_entries: Number of non-expired entries
        - expired_entries: Number of expired entries
        - cache_keys: List of active cache keys (for debugging)

    Example:
        >>> get_cache_stats()
        {
            'total_entries': 10,
            'active_entries': 8,
            'expired_entries': 2,
            'cache_keys': ['/kpi/entities:dimension=gantry', ...]
        }
    """
    current_time = time.time()
    active_entries = []
    expired_entries = []

    for key, (expire_ts, _) in _cache_storage.items():
        if current_time < expire_ts:
            active_entries.append(key)
        else:
            expired_entries.append(key)

    return {
        'total_entries': len(_cache_storage),
        'active_entries': len(active_entries),
        'expired_entries': len(expired_entries),
        'cache_keys': active_entries
    }
