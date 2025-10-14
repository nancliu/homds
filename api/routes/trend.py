from flask import request, jsonify
from . import trend_bp
from ..database import get_db
from ..services.driver_service import calculate_driver_contributions
from ..utils.logging_helper import log_api_request, log_error, log_query_result
import logging
import time

logger = logging.getLogger(__name__)


@trend_bp.route('/run', methods=['POST'])
def run_trend_detection():
    """触发：更新历史基线(gantry) + 指定/最新批次趋势检测，返回TOP N结果"""
    try:
        payload = request.get_json(silent=True) or {}
        batch_id = payload.get('batch_id')  # 可选，不传取最新
        top_n = int(payload.get('limit') or 10)

        db = get_db()

        # 更新历史基线（gantry）
        db.execute_query("SELECT highway.update_historical_baseline(%s)", ("gantry",))

        # 若无batch传入，取最新批次
        if not batch_id:
            row = db.execute_one("SELECT MAX(batch_id) AS batch_id FROM highway.batch_kpi_summary")
            batch_id = row['batch_id'] if row else None

        if not batch_id:
            return jsonify({
                'code': 400,
                'message': '未找到可用批次（batch_id 为空）'
            }), 400

        # 执行趋势检测（gantry）
        results = db.execute_query(
            "SELECT * FROM highway.detect_kpi_trend(%s, %s) LIMIT %s",
            (batch_id, "gantry", top_n)
        )

        return jsonify({
            'code': 0,
            'batch_id': batch_id,
            'dimension': 'gantry',
            'limit': top_n,
            'results': results,
        })
    except Exception as e:
        import traceback
        error_msg = f"趋势检测失败: {str(e)}"
        traceback_str = traceback.format_exc()
        print(f"ERROR: {error_msg}")
        print(f"TRACEBACK: {traceback_str}")
        
        return jsonify({
            'code': 500,
            'message': error_msg,
            'traceback': traceback_str
        }), 500


@trend_bp.route('/driver', methods=['POST'])
def analyze_driver():
    """
    驱动因素分析API - 计算异常批次的归因分析 (符合spec.md FR-009)

    Request Body:
        {
            "batch_id": "20250922_20250928",
            "entity_id": "G000551001000110010",
            "dimension": "gantry",
            "pattern_type": "workday",
            "kpi_name": "speed_mean"
        }

    Response:
        {
            "code": 200,
            "data": {
                "batch_id": "20250922_20250928",
                "drivers": [
                    {
                        "factor_name": "flow_p85",
                        "contribution_pct": 45.2,
                        "correlation_coefficient": 0.78,
                        "evidence_text": "流量P85与目标KPI呈强正相关关系"
                    }
                ],
                "is_normal": false
            }
        }
    """
    try:
        # Parse request data
        data = request.get_json()
        if not data:
            return jsonify({
                'code': 400,
                'message': 'Request body is required'
            }), 400

        # Extract parameters
        batch_id = data.get('batch_id')
        entity_id = data.get('entity_id')
        dimension = data.get('dimension')
        pattern_type = data.get('pattern_type')
        kpi_name = data.get('kpi_name')

        # Validate required parameters
        if not all([batch_id, entity_id, dimension, pattern_type, kpi_name]):
            return jsonify({
                'code': 400,
                'message': 'Missing required parameters: batch_id, entity_id, dimension, pattern_type, kpi_name'
            }), 400

        # Log API request
        log_api_request(logger, '/api/trend/driver', {
            'batch_id': batch_id,
            'entity_id': entity_id,
            'dimension': dimension,
            'pattern_type': pattern_type,
            'kpi_name': kpi_name
        })

        # Start timing for performance monitoring (T020)
        start_time = time.time()

        # Calculate driver contributions (符合spec.md FR-009)
        drivers = calculate_driver_contributions(
            batch_id=batch_id,
            entity_id=entity_id,
            dimension=dimension,
            pattern_type=pattern_type,
            kpi_name=kpi_name
        )

        # Calculate elapsed time
        elapsed_time = time.time() - start_time

        # Determine if batch is normal (no significant drivers)
        is_normal = len(drivers) == 0

        # Log calculation results (T020 - 记录计算耗时、因素数量、Top1因素名称)
        log_context = {
            'calculation_time_ms': round(elapsed_time * 1000, 2),
            'driver_count': len(drivers),
            'is_normal': is_normal
        }
        if drivers:
            log_context['top1_factor'] = drivers[0]['factor_name']
            log_context['top1_contribution'] = drivers[0]['contribution_pct']

        log_query_result(logger, f"Driver analysis for {entity_id} - {kpi_name}", log_context)

        # Build response
        response_data = {
            'batch_id': batch_id,
            'drivers': drivers,
            'is_normal': is_normal
        }

        return jsonify({
            'code': 200,
            'data': response_data
        })

    except Exception as e:
        log_error(logger, f"Driver analysis API failed", {
            'error': str(e),
            'request_data': request.get_json() if request.is_json else None
        })

        return jsonify({
            'code': 500,
            'message': 'Internal server error'
        }), 500


