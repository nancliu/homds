"""
优化建议API
"""
from flask import jsonify, request
from . import recommendations_bp
from ..database import get_db
from datetime import datetime
import logging

logger = logging.getLogger(__name__)

@recommendations_bp.route('', methods=['GET'])
@recommendations_bp.route('/', methods=['GET'])
def get_recommendations():
    """
    获取优化建议列表

    参数:
        - priority: 优先级 (可选)
        - status: 状态 (可选)
        - category: 类别 (可选)
        - limit: 返回数量 (默认20)
    """
    try:
        priority = request.args.get('priority')
        status = request.args.get('status')
        category = request.args.get('category')
        limit = int(request.args.get('limit', 20))

        db = get_db()

        # 构建WHERE条件
        conditions = []
        params = []

        if priority:
            conditions.append("priority_level = %s")
            params.append(priority)
        if status:
            conditions.append("status = %s")
            params.append(status)
        if category:
            conditions.append("category = %s")
            params.append(category)

        where_clause = f"WHERE {' AND '.join(conditions)}" if conditions else ""
        params.append(limit)

        query = f"""
            SELECT *
            FROM highway.optimization_recommendations
            {where_clause}
            ORDER BY
                CASE priority_level
                    WHEN 'critical' THEN 1
                    WHEN 'high' THEN 2
                    WHEN 'medium' THEN 3
                    WHEN 'low' THEN 4
                END,
                created_at DESC
            LIMIT %s
        """

        result = db.execute_query(query, tuple(params))

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取优化建议失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@recommendations_bp.route('/<int:rec_id>', methods=['GET'])
def get_recommendation(rec_id):
    """获取单条优化建议详情"""
    try:
        db = get_db()

        query = """
            SELECT *
            FROM highway.optimization_recommendations
            WHERE id = %s
        """

        result = db.execute_one(query, (rec_id,))

        if not result:
            return jsonify({
                'code': 404,
                'message': f'Recommendation {rec_id} not found',
                'timestamp': datetime.now().isoformat()
            }), 404

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取优化建议详情失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@recommendations_bp.route('', methods=['POST'])
@recommendations_bp.route('/', methods=['POST'])
def create_recommendation():
    """
    创建优化建议

    参数 (JSON):
        - target_type: 目标类型 (node/facility/network)
        - target_id: 目标ID
        - category: 类别
        - priority_level: 优先级
    """
    try:
        data = request.get_json()

        required_fields = ['target_type', 'target_id', 'category', 'priority_level']
        for field in required_fields:
            if field not in data:
                return jsonify({
                    'code': 400,
                    'message': f'Missing required field: {field}',
                    'timestamp': datetime.now().isoformat()
                }), 400

        db = get_db()

        # 调用生成建议函数
        result = db.execute_function(
            'highway.generate_optimization_recommendation',
            (data['target_type'], data['target_id'], data['category'], data['priority_level'])
        )

        return jsonify({
            'code': 201,
            'message': 'Recommendation created',
            'data': result[0] if result else None,
            'timestamp': datetime.now().isoformat()
        }), 201

    except Exception as e:
        logger.error(f"创建优化建议失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@recommendations_bp.route('/<int:rec_id>/status', methods=['PATCH'])
def update_recommendation_status(rec_id):
    """
    更新建议状态

    参数 (JSON):
        - status: 新状态 (pending/in_progress/completed/cancelled)
    """
    try:
        data = request.get_json()

        if not data or 'status' not in data:
            return jsonify({
                'code': 400,
                'message': 'Missing required field: status',
                'timestamp': datetime.now().isoformat()
            }), 400

        valid_statuses = ['pending', 'in_progress', 'completed', 'cancelled']
        if data['status'] not in valid_statuses:
            return jsonify({
                'code': 400,
                'message': f'Invalid status. Must be one of: {", ".join(valid_statuses)}',
                'timestamp': datetime.now().isoformat()
            }), 400

        db = get_db()

        query = """
            UPDATE highway.optimization_recommendations
            SET status = %s
            WHERE id = %s
            RETURNING *
        """

        with db.get_cursor() as cursor:
            cursor.execute(query, (data['status'], rec_id))
            result = cursor.fetchone()

            if not result:
                return jsonify({
                    'code': 404,
                    'message': f'Recommendation {rec_id} not found',
                    'timestamp': datetime.now().isoformat()
                }), 404

        return jsonify({
            'code': 200,
            'message': 'Status updated',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"更新建议状态失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500
