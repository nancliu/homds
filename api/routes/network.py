"""
路网分析API
"""
from flask import jsonify, request
from . import network_bp
from ..database import get_db
from datetime import datetime
import logging

logger = logging.getLogger(__name__)

@network_bp.route('/performance', methods=['GET'])
def get_network_performance():
    """获取路网性能数据"""
    try:
        network_id = request.args.get('network_id', 'G4202')
        pattern_type = request.args.get('pattern_type')

        db = get_db()

        query = """
            SELECT *
            FROM highway.baseline_network_aggregated
            WHERE network_id = %s
            {pattern_filter}
            ORDER BY pattern_type, time_period
        """.format(
            pattern_filter=f"AND pattern_type = '{pattern_type}'" if pattern_type else ""
        )

        result = db.execute_query(query, (network_id,))

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取路网性能失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@network_bp.route('/summary', methods=['GET'])
def get_network_summary():
    """获取路网汇总统计"""
    try:
        db = get_db()

        query = """
            SELECT
                network_id,
                pattern_type,
                AVG(avg_speed) as overall_avg_speed,
                AVG(avg_vc_ratio) as overall_avg_vc_ratio,
                MAX(peak_hour_vc_ratio) as max_vc_ratio
            FROM highway.baseline_network_aggregated
            GROUP BY network_id, pattern_type
            ORDER BY pattern_type
        """

        result = db.execute_query(query)

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取路网汇总失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500
