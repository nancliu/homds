"""
系统概览API
"""
from flask import jsonify, request
from . import overview_bp
from ..database import get_db
from datetime import datetime
import logging

logger = logging.getLogger(__name__)

@overview_bp.route('', methods=['GET'])
@overview_bp.route('/', methods=['GET'])
def get_overview():
    """
    获取系统概览数据

    返回:
        - 门架数量
        - 节点单元数量
        - 设施单元数量
        - 路网记录数量
        - 最后更新时间
    """
    try:
        db = get_db()

        # 查询各项统计数据
        stats_query = """
            SELECT
                (SELECT COUNT(*) FROM highway.gantry_to_edge_mapping) as gantry_count,
                (SELECT COUNT(*) FROM highway.baseline_node_aggregated) as node_count,
                (SELECT COUNT(*) FROM highway.baseline_facility_aggregated) as facility_count,
                (SELECT COUNT(*) FROM highway.baseline_network_aggregated) as network_count,
                (SELECT MAX(created_at) FROM highway.baseline_node_aggregated) as last_update
        """

        result = db.execute_one(stats_query)

        # 查询最新批次信息
        batch_query = """
            SELECT DISTINCT batch_id
            FROM highway.baseline_node_aggregated
            ORDER BY batch_id DESC
            LIMIT 1
        """
        batch_result = db.execute_one(batch_query)

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': {
                'gantry_count': result['gantry_count'],
                'node_count': result['node_count'],
                'facility_count': result['facility_count'],
                'network_count': result['network_count'],
                'last_update': result['last_update'].isoformat() if result['last_update'] else None,
                'current_batch': batch_result['batch_id'] if batch_result else None
            },
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取系统概览失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@overview_bp.route('/stats', methods=['GET'])
def get_detailed_stats():
    """
    获取详细统计信息

    返回:
        - 各批次数据量
        - LOS等级分布
        - 风险等级分布
    """
    try:
        db = get_db()

        # 批次统计
        batch_stats_query = """
            SELECT
                batch_id,
                COUNT(*) as record_count,
                AVG(avg_speed) as avg_speed,
                AVG(avg_vc_ratio) as avg_vc_ratio
            FROM highway.baseline_node_aggregated
            GROUP BY batch_id
            ORDER BY batch_id DESC
            LIMIT 10
        """
        batch_stats = db.execute_query(batch_stats_query)

        # LOS等级分布
        los_dist_query = """
            SELECT
                baseline_los as los_level,
                COUNT(*) as count
            FROM highway.baseline_node_aggregated
            WHERE baseline_los IS NOT NULL
            GROUP BY baseline_los
            ORDER BY baseline_los
        """
        los_distribution = db.execute_query(los_dist_query)

        # 风险等级分布
        risk_dist_query = """
            SELECT
                risk_level,
                COUNT(*) as count
            FROM highway.safety_risk_assessment
            GROUP BY risk_level
            ORDER BY
                CASE risk_level
                    WHEN 'critical' THEN 1
                    WHEN 'high' THEN 2
                    WHEN 'medium' THEN 3
                    WHEN 'low' THEN 4
                END
        """
        risk_distribution = db.execute_query(risk_dist_query)

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': {
                'batch_stats': batch_stats,
                'los_distribution': los_distribution,
                'risk_distribution': risk_distribution
            },
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取详细统计失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500
