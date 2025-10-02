"""
风险评估API
"""
from flask import jsonify, request
from . import risk_bp
from ..database import get_db
from datetime import datetime, date
import logging

logger = logging.getLogger(__name__)

@risk_bp.route('/assessment', methods=['GET'])
def get_risk_assessment():
    """
    获取风险评估数据

    参数:
        - unit_id: 节点ID (可选)
        - date: 评估日期 (可选，默认今天)
    """
    try:
        unit_id = request.args.get('unit_id')
        assessment_date = request.args.get('date', date.today().isoformat())

        db = get_db()

        if unit_id:
            # 查询特定节点的风险评估
            query = """
                SELECT *
                FROM highway.safety_risk_assessment
                WHERE unit_id = %s AND assessment_date = %s
            """
            result = db.execute_query(query, (unit_id, assessment_date))
        else:
            # 查询所有风险评估
            query = """
                SELECT *
                FROM highway.safety_risk_assessment
                WHERE assessment_date = %s
                ORDER BY risk_score DESC
            """
            result = db.execute_query(query, (assessment_date,))

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取风险评估失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@risk_bp.route('/distribution', methods=['GET'])
def get_risk_distribution():
    """获取风险等级分布"""
    try:
        assessment_date = request.args.get('date', date.today().isoformat())

        db = get_db()

        query = """
            SELECT
                risk_level,
                COUNT(*) as count,
                AVG(risk_score) as avg_score
            FROM highway.safety_risk_assessment
            WHERE assessment_date = %s
            GROUP BY risk_level
            ORDER BY
                CASE risk_level
                    WHEN 'critical' THEN 1
                    WHEN 'high' THEN 2
                    WHEN 'medium' THEN 3
                    WHEN 'low' THEN 4
                END
        """

        result = db.execute_query(query, (assessment_date,))

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取风险分布失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@risk_bp.route('/create', methods=['POST'])
def create_risk_assessment():
    """
    创建风险评估

    参数 (JSON):
        - unit_id: 节点ID
        - date: 评估日期 (可选)
    """
    try:
        data = request.get_json()

        if not data or 'unit_id' not in data:
            return jsonify({
                'code': 400,
                'message': 'Missing required field: unit_id',
                'timestamp': datetime.now().isoformat()
            }), 400

        unit_id = data['unit_id']
        assessment_date = data.get('date', date.today().isoformat())

        db = get_db()

        # 调用风险评估函数
        result = db.execute_function(
            'highway.assess_safety_risk',
            (unit_id, assessment_date)
        )

        return jsonify({
            'code': 201,
            'message': 'Risk assessment created',
            'data': result[0] if result else None,
            'timestamp': datetime.now().isoformat()
        }), 201

    except Exception as e:
        logger.error(f"创建风险评估失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500
