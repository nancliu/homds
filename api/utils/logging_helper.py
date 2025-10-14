"""
Structured Logging Helper for HOMDS API

Provides utility functions to create structured log entries with context.
Implements NFR-011 (Observability) requirement for structured logging.

Usage:
    from api.utils.logging_helper import log_with_context
    
    log_with_context(logger, 'info', 'API request received', {
        'endpoint': '/api/kpi/trend',
        'dimension': 'gantry',
        'pattern_type': 'workday'
    })
"""

import logging


def log_with_context(logger, level, message, context=None):
    """
    Log a message with structured context data.
    
    Args:
        logger: logging.Logger instance
        level: str - log level ('debug', 'info', 'warning', 'error', 'critical')
        message: str - log message
        context: dict - contextual data (request params, query results, etc.)
    
    Example:
        log_with_context(logger, 'info', 'KPI trend query executed', {
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'result_count': 16,
            'query_time_ms': 234
        })
    """
    if context is None:
        context = {}
    
    # Get the logging function by level
    log_func = getattr(logger, level.lower(), logger.info)
    
    # Create a LogRecord with context
    extra = {'context': context}
    log_func(message, extra=extra)


def log_api_request(logger, endpoint, params):
    """
    Log an API request with parameters.
    
    Args:
        logger: logging.Logger instance
        endpoint: str - API endpoint path
        params: dict - request parameters
    """
    log_with_context(logger, 'info', f'API request: {endpoint}', {
        'endpoint': endpoint,
        'params': params
    })


def log_query_result(logger, query_name, result_count, query_time_ms=None):
    """
    Log a database query result.
    
    Args:
        logger: logging.Logger instance
        query_name: str - name or description of the query
        result_count: int - number of rows returned
        query_time_ms: float - query execution time in milliseconds (optional)
    """
    context = {
        'query': query_name,
        'result_count': result_count
    }
    if query_time_ms is not None:
        context['query_time_ms'] = query_time_ms
    
    log_with_context(logger, 'info', f'Query completed: {query_name}', context)


def log_error(logger, error_message, error_details=None):
    """
    Log an error with details.
    
    Args:
        logger: logging.Logger instance
        error_message: str - error description
        error_details: dict - additional error context (stack trace, input params, etc.)
    """
    context = error_details if error_details else {}
    log_with_context(logger, 'error', error_message, context)
