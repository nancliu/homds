from flask import request, jsonify
from . import trend_bp
from ..database import get_db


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
    """触发：对单条异常项进行驱动因素分析（示例：货车/流量）"""
    payload = request.get_json(silent=True) or {}
    batch_id = payload.get('batch_id')
    entity_id = payload.get('entity_id')
    kpi_name = payload.get('kpi_name') or 'speed_mean'
    dimension = 'gantry'

    if not batch_id or not entity_id:
        return jsonify({
            'code': 400,
            'message': '参数缺失：batch_id / entity_id 必填'
        }), 400

    db = get_db()
    results = db.execute_query(
        "SELECT * FROM highway.analyze_trend_driver(%s, %s, %s, %s)",
        (batch_id, dimension, entity_id, kpi_name)
    )

    return jsonify({
        'code': 0,
        'batch_id': batch_id,
        'dimension': dimension,
        'entity_id': entity_id,
        'kpi_name': kpi_name,
        'drivers': results,
    })


