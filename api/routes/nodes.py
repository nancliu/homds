"""
节点分析API
"""
from flask import jsonify, request
from . import nodes_bp
from ..database import get_db
from datetime import datetime, timedelta
import logging

logger = logging.getLogger(__name__)

@nodes_bp.route('/performance', methods=['GET'])
def get_node_performance():
    """
    获取节点性能数据

    参数:
        - unit_id: 节点ID
        - start: 开始时间 (可选)
        - end: 结束时间 (可选)
    """
    try:
        unit_id = request.args.get('unit_id')
        start_time = request.args.get('start')
        end_time = request.args.get('end')

        if not unit_id:
            return jsonify({
                'code': 400,
                'message': 'Missing required parameter: unit_id',
                'timestamp': datetime.now().isoformat()
            }), 400

        db = get_db()

        # 如果没有指定时间范围，使用最新批次数据
        if not start_time or not end_time:
            query = """
                SELECT
                    unit_id,
                    pattern_type,
                    time_period,
                    avg_speed,
                    avg_volume,
                    avg_vc_ratio,
                    baseline_los,
                    peak_hour_vc_ratio
                FROM highway.baseline_node_aggregated
                WHERE unit_id = %s
                ORDER BY pattern_type, time_period
            """
            result = db.execute_query(query, (unit_id,))
        else:
            # 如果有时间范围，调用分析函数
            result = db.execute_function(
                'highway.analyze_node_performance',
                (unit_id, start_time, end_time)
            )

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取节点性能失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@nodes_bp.route('/ranking', methods=['GET'])
def get_node_ranking():
    """
    获取节点排名

    参数:
        - metric: 排序指标 (vc_ratio, speed, volume)
        - order: 排序方向 (asc, desc)
        - limit: 返回数量 (默认10)
        - pattern_type: 模式类型 (可选)
    """
    try:
        metric = request.args.get('metric', 'vc_ratio')
        order = request.args.get('order', 'desc')
        limit = int(request.args.get('limit', 10))
        pattern_type = request.args.get('pattern_type')

        # 验证参数
        valid_metrics = ['vc_ratio', 'speed', 'volume']
        if metric not in valid_metrics:
            return jsonify({
                'code': 400,
                'message': f'Invalid metric. Must be one of: {", ".join(valid_metrics)}',
                'timestamp': datetime.now().isoformat()
            }), 400

        db = get_db()

        # 构建查询
        metric_column_map = {
            'vc_ratio': 'avg_vc_ratio',
            'speed': 'avg_speed',
            'volume': 'avg_volume'
        }

        metric_column = metric_column_map[metric]
        order_clause = 'DESC' if order == 'desc' else 'ASC'

        query = f"""
            SELECT
                unit_id,
                pattern_type,
                time_period,
                avg_speed,
                avg_volume,
                avg_vc_ratio,
                baseline_los,
                peak_hour_vc_ratio
            FROM highway.baseline_node_aggregated
            {f"WHERE pattern_type = %s" if pattern_type else ""}
            ORDER BY {metric_column} {order_clause}
            LIMIT %s
        """

        params = (pattern_type, limit) if pattern_type else (limit,)
        result = db.execute_query(query, params)

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取节点排名失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@nodes_bp.route('/bottlenecks', methods=['GET'])
def get_bottleneck_nodes():
    """
    获取瓶颈节点列表

    参数:
        - vc_threshold: V/C比阈值 (默认0.9)
        - speed_threshold: 速度阈值 (默认60)
        - pattern_type: 模式类型 (可选)
    """
    try:
        vc_threshold = float(request.args.get('vc_threshold', 0.9))
        speed_threshold = float(request.args.get('speed_threshold', 60))
        pattern_type = request.args.get('pattern_type')

        db = get_db()

        query = """
            SELECT
                unit_id,
                pattern_type,
                time_period,
                avg_speed,
                avg_volume,
                avg_vc_ratio,
                baseline_los,
                peak_hour_vc_ratio
            FROM highway.baseline_node_aggregated
            WHERE avg_vc_ratio >= %s
               OR avg_speed <= %s
            {pattern_filter}
            ORDER BY avg_vc_ratio DESC, avg_speed ASC
        """.format(
            pattern_filter=f"AND pattern_type = '{pattern_type}'" if pattern_type else ""
        )

        result = db.execute_query(query, (vc_threshold, speed_threshold))

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'count': len(result),
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取瓶颈节点失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@nodes_bp.route('/list', methods=['GET'])
def get_node_list():
    """
    获取节点列表

    参数:
        - page: 页码 (默认1)
        - page_size: 每页数量 (默认20)
        - pattern_type: 模式类型 (可选)
    """
    try:
        page = int(request.args.get('page', 1))
        page_size = int(request.args.get('page_size', 20))
        pattern_type = request.args.get('pattern_type')

        # 限制最大page_size
        page_size = min(page_size, 100)
        offset = (page - 1) * page_size

        db = get_db()

        # 查询总数
        count_query = """
            SELECT COUNT(DISTINCT unit_id) as total
            FROM highway.baseline_node_aggregated
            {pattern_filter}
        """.format(
            pattern_filter=f"WHERE pattern_type = '{pattern_type}'" if pattern_type else ""
        )
        count_result = db.execute_one(count_query)
        total = count_result['total']

        # 查询数据
        data_query = """
            SELECT DISTINCT
                unit_id,
                MAX(avg_vc_ratio) as max_vc_ratio,
                MIN(avg_speed) as min_speed,
                MAX(baseline_los) as worst_los
            FROM highway.baseline_node_aggregated
            {pattern_filter}
            GROUP BY unit_id
            ORDER BY max_vc_ratio DESC
            LIMIT %s OFFSET %s
        """.format(
            pattern_filter=f"WHERE pattern_type = '{pattern_type}'" if pattern_type else ""
        )
        result = db.execute_query(data_query, (page_size, offset))

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'pagination': {
                'page': page,
                'page_size': page_size,
                'total': total,
                'total_pages': (total + page_size - 1) // page_size
            },
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取节点列表失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500
