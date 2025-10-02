"""
设施分析API
"""
from flask import jsonify, request
from . import facilities_bp
from ..database import get_db
from datetime import datetime
import logging

logger = logging.getLogger(__name__)

@facilities_bp.route('/performance', methods=['GET'])
def get_facility_performance():
    """
    获取设施性能数据

    参数:
        - facility_id: 设施ID
        - start: 开始时间 (可选)
        - end: 结束时间 (可选)
    """
    try:
        facility_id = request.args.get('facility_id')
        start_time = request.args.get('start')
        end_time = request.args.get('end')

        if not facility_id:
            return jsonify({
                'code': 400,
                'message': 'Missing required parameter: facility_id',
                'timestamp': datetime.now().isoformat()
            }), 400

        db = get_db()

        # 查询设施基准数据
        query = """
            SELECT
                facility_id,
                facility_type,
                pattern_type,
                time_period,
                avg_speed,
                avg_volume,
                avg_vc_ratio,
                baseline_los,
                peak_hour_vc_ratio
            FROM highway.baseline_facility_aggregated
            WHERE facility_id = %s
            ORDER BY pattern_type, time_period
        """

        result = db.execute_query(query, (facility_id,))

        # 如果指定了时间范围，可以调用分析函数
        if start_time and end_time:
            # TODO: 调用 highway.analyze_facility_performance 函数
            pass

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取设施性能失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@facilities_bp.route('/ranking', methods=['GET'])
def get_facility_ranking():
    """
    获取设施排名

    参数:
        - type: 设施类型 (可选)
        - metric: 排序指标 (默认vc_ratio)
        - limit: 返回数量 (默认10)
    """
    try:
        facility_type = request.args.get('type')
        metric = request.args.get('metric', 'vc_ratio')
        limit = int(request.args.get('limit', 10))

        db = get_db()

        metric_column_map = {
            'vc_ratio': 'avg_vc_ratio',
            'speed': 'avg_speed',
            'volume': 'avg_volume'
        }

        metric_column = metric_column_map.get(metric, 'avg_vc_ratio')

        query = f"""
            SELECT
                facility_id,
                facility_type,
                pattern_type,
                AVG(avg_speed) as avg_speed,
                AVG(avg_volume) as avg_volume,
                AVG(avg_vc_ratio) as avg_vc_ratio,
                MAX(baseline_los) as worst_los
            FROM highway.baseline_facility_aggregated
            {f"WHERE facility_type = %s" if facility_type else ""}
            GROUP BY facility_id, facility_type, pattern_type
            ORDER BY {metric_column} DESC
            LIMIT %s
        """

        params = (facility_type, limit) if facility_type else (limit,)
        result = db.execute_query(query, params)

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取设施排名失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@facilities_bp.route('/types', methods=['GET'])
def get_facility_types():
    """获取所有设施类型"""
    try:
        db = get_db()

        query = """
            SELECT DISTINCT facility_type, COUNT(*) as count
            FROM highway.baseline_facility_aggregated
            GROUP BY facility_type
            ORDER BY facility_type
        """

        result = db.execute_query(query)

        return jsonify({
            'code': 200,
            'message': 'success',
            'data': result,
            'timestamp': datetime.now().isoformat()
        })

    except Exception as e:
        logger.error(f"获取设施类型失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500

@facilities_bp.route('/list', methods=['GET'])
def get_facility_list():
    """
    获取设施列表

    参数:
        - page: 页码
        - page_size: 每页数量
        - type: 设施类型 (可选)
    """
    try:
        page = int(request.args.get('page', 1))
        page_size = int(request.args.get('page_size', 20))
        facility_type = request.args.get('type')

        page_size = min(page_size, 100)
        offset = (page - 1) * page_size

        db = get_db()

        # 查询总数
        count_query = """
            SELECT COUNT(DISTINCT facility_id) as total
            FROM highway.baseline_facility_aggregated
            {type_filter}
        """.format(
            type_filter=f"WHERE facility_type = '{facility_type}'" if facility_type else ""
        )
        count_result = db.execute_one(count_query)
        total = count_result['total']

        # 查询数据
        data_query = """
            SELECT DISTINCT
                facility_id,
                facility_type,
                MAX(avg_vc_ratio) as max_vc_ratio,
                MIN(avg_speed) as min_speed
            FROM highway.baseline_facility_aggregated
            {type_filter}
            GROUP BY facility_id, facility_type
            ORDER BY max_vc_ratio DESC
            LIMIT %s OFFSET %s
        """.format(
            type_filter=f"WHERE facility_type = '{facility_type}'" if facility_type else ""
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
        logger.error(f"获取设施列表失败: {e}")
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(e),
            'timestamp': datetime.now().isoformat()
        }), 500
