"""
KPI分析API端点
"""
from flask import request, jsonify
from . import kpi_bp
from ..database import get_db
from datetime import datetime
import logging
import time

logger = logging.getLogger(__name__)

# 简单内存缓存（键: (endpoint, params_key) -> (expire_ts, data)）
_in_memory_cache = {}


def _validate_kpi_trend_params():
    """
    验证KPI趋势API参数（单一职责：参数验证）
    
    Returns:
        tuple: (entity_id, dimension, pattern_type, kpi_name, limit) 或错误响应
    """
    entity_id = request.args.get('entity_id')
    dimension = request.args.get('dimension', 'gantry')
    pattern_type = request.args.get('pattern_type', 'workday')
    kpi_name = request.args.get('kpi_name')
    limit_arg = request.args.get('limit', '16')
    
    # 参数验证
    if not entity_id:
        return jsonify({
            'code': 400,
            'message': 'entity_id参数必填'
        }), 400
        
    if not kpi_name:
        return jsonify({
            'code': 400,
            'message': 'kpi_name参数必填'
        }), 400
    
    # 检查KPI字段是否存在（完整列表，基于batch_kpi_summary表结构）
    valid_kpi_fields = [
        # 时间类KPI (OD维度)
        'mtt_mean', 'mtt_p85', 'mtt_std', 'tt50', 'tt85', 'tt95',
        # 速度类KPI (门架维度)
        'speed_mean', 'speed_std', 'speed_p50', 'speed_p85', 'free_flow_speed',
        # 流量类KPI (全维度)
        'flow_mean', 'flow_p50', 'flow_p85', 'flow_p95',
        # 容量与拥堵类KPI
        'capacity_utilization', 'congestion_hours', 'vc_ratio',
        'estimated_capacity', 'capacity_redundancy', 'throughput_capacity', 'throughput_total',
        # 数据质量类KPI
        'data_completeness', 'speed_coverage_pct', 'speed_data_quality',
        'data_points_count', 'sample_count', 'has_speed_gaps',
        # 其他KPI
        'speed_volatility_index', 'peak_dispersion', 'distance_km'
    ]
    
    if kpi_name not in valid_kpi_fields:
        return jsonify({
            'code': 400,
            'message': f'不支持的KPI指标: {kpi_name}'
        }), 400
    
    try:
        limit = int(limit_arg)
        limit = min(limit, 20)  # 最大限制20
    except ValueError:
        limit = 16
    
    return (entity_id, dimension, pattern_type, kpi_name, limit)


def _get_kpi_unit(kpi_name):
    """
    获取KPI单位（单一职责：单位映射）

    Args:
        kpi_name (str): KPI指标名称

    Returns:
        str: KPI单位
    """
    kpi_units = {
        # 时间类KPI
        'mtt_mean': '分钟', 'mtt_p85': '分钟', 'mtt_std': '分钟',
        'tt50': '分钟', 'tt85': '分钟', 'tt95': '分钟',
        # 速度类KPI
        'speed_mean': 'km/h', 'speed_std': 'km/h', 'speed_p50': 'km/h', 'speed_p85': 'km/h', 'free_flow_speed': 'km/h',
        # 流量类KPI
        'flow_mean': 'veh/h', 'flow_p50': 'veh/h', 'flow_p85': 'veh/h', 'flow_p95': 'veh/h',
        # 容量与拥堵类KPI
        'capacity_utilization': '%', 'congestion_hours': '小时', 'vc_ratio': '',
        'estimated_capacity': 'veh/h', 'capacity_redundancy': '%',
        'throughput_capacity': 'veh/h', 'throughput_total': 'veh',
        # 数据质量类KPI
        'data_completeness': '%', 'speed_coverage_pct': '%', 'speed_data_quality': '',
        'data_points_count': '', 'sample_count': '', 'has_speed_gaps': '',
        # 其他KPI
        'speed_volatility_index': '%', 'peak_dispersion': '%', 'distance_km': 'km'
    }

    return kpi_units.get(kpi_name, '')

def _cache_get(cache_key: str):
    entry = _in_memory_cache.get(cache_key)
    if not entry:
        return None
    expire_ts, data = entry
    if time.time() > expire_ts:
        _in_memory_cache.pop(cache_key, None)
        return None
    return data

def _cache_set(cache_key: str, data, ttl_seconds: int = 300):
    _in_memory_cache[cache_key] = (time.time() + ttl_seconds, data)

@kpi_bp.route('/dashboard', methods=['GET'])
def get_kpi_dashboard():
    """
    KPI仪表板数据
    查询参数:
    - dimension: 维度 (gantry/tollsquare_on/tollsquare_off/od)
    - pattern_type: 模式类型 (workday/weekend/holiday_free/holiday_nofree)
    - limit: 返回记录数限制
    """
    try:
        dimension = request.args.get('dimension', 'gantry')
        pattern_type = request.args.get('pattern_type', 'workday')
        # 生产阶段不限制行数；若传入limit则尊重，否则为None表示不加LIMIT
        limit_arg = request.args.get('limit')
        limit = int(limit_arg) if (limit_arg and limit_arg.isdigit()) else None

        db = get_db()

        # 指标适应维度矩阵（依据文档：速度/拥堵仅门架；时间类仅OD；流量全维度）
        applicability = {
            'time': True if dimension == 'od' else False,
            'speed': True if dimension == 'gantry' else False,
            'flow': True,
            'congestion': True if dimension == 'gantry' else False,
            'data_quality_speed': True if dimension == 'gantry' else False,
        }

        # 查询batch_kpi_summary表获取KPI数据
        base_query = """
            SELECT
                batch_id,
                entity_id,
                pattern_type,
                mtt_mean,
                mtt_p85,
                free_flow_speed,
                speed_p50,
                speed_p85,
                vc_ratio,
                speed_data_quality,
                speed_coverage_pct,
                flow_p85,
                capacity_utilization,
                speed_volatility_index,
                data_completeness,
                congestion_hours,
                speed_std,
                created_at
            FROM highway.batch_kpi_summary
            WHERE dimension = %s AND pattern_type = %s
            ORDER BY created_at DESC
        """

        params = [dimension, pattern_type]
        query = base_query + (" LIMIT %s" if limit is not None else "")
        if limit is not None:
            params.append(limit)
        results = db.execute_query(query, tuple(params))

        # 计算汇总统计（按适用性控制）
        summary = {}
        if results:
            # 计算平均速度（避免除零错误）
            if applicability['speed']:
                speed_values = [r['free_flow_speed'] for r in results if r['free_flow_speed'] is not None and r['free_flow_speed'] > 0]
                avg_speed = sum(speed_values) / len(speed_values) if speed_values else 0
            else:
                avg_speed = 0

            # 计算平均流量（避免除零错误）
            flow_values = [r['flow_p85'] for r in results if r['flow_p85'] is not None and r['flow_p85'] > 0]
            avg_flow = sum(flow_values) / len(flow_values) if flow_values else 0

            summary = {
                'total_entities': len(results),
                'high_quality_entities': (len([r for r in results if r.get('speed_data_quality') in ['A', 'B']]) if applicability['data_quality_speed'] else 0),
                'congested_entities': (len([r for r in results if r.get('vc_ratio') and r['vc_ratio'] > 0.8]) if applicability['congestion'] else 0),
                'avg_speed': avg_speed,
                'avg_flow': avg_flow
            }

            # KPI 概览（按维度适配，返回可用KPI的均值/总量）
            def safe_avg(values):
                return (sum(values) / len(values)) if values else None

            kpi_overview = {}

            # 速度类（仅门架）
            if applicability['speed']:
                kpi_overview['speed_mean'] = avg_speed  # 使用free_flow_speed均值作为速度概览
                speed_std_vals = [r['speed_std'] for r in results if r.get('speed_std') is not None]
                kpi_overview['speed_std'] = safe_avg(speed_std_vals)
                kpi_overview['free_flow_speed'] = avg_speed

            # 流量类（全维度）
            flow_p85_vals = [r['flow_p85'] for r in results if r.get('flow_p85') is not None and r['flow_p85'] > 0]
            kpi_overview['flow_mean'] = safe_avg(flow_p85_vals)  # 现有表未提供flow_mean，暂以P85作为概览参考
            kpi_overview['flow_p85'] = safe_avg(flow_p85_vals)
            flow_p95_vals = [r.get('flow_p95') for r in results if r.get('flow_p95') is not None]
            kpi_overview['flow_p95'] = safe_avg(flow_p95_vals) if flow_p95_vals else None

            # 通行能力/拥堵（门架有拥堵）
            cap_vals = [r['capacity_utilization'] for r in results if r.get('capacity_utilization') is not None]
            kpi_overview['capacity_utilization'] = safe_avg(cap_vals)
            if applicability['congestion']:
                cong_vals = [r['congestion_hours'] for r in results if r.get('congestion_hours') is not None]
                kpi_overview['congestion_hours'] = safe_avg(cong_vals)

            # 时间类（仅OD）
            if applicability['time']:
                mtt_vals = [r['mtt_mean'] for r in results if r.get('mtt_mean') is not None]
                kpi_overview['mtt_mean'] = safe_avg(mtt_vals)

        else:
            kpi_overview = {}

        # 获取最新批次列表
        batch_query = """
            SELECT DISTINCT batch_id
            FROM highway.batch_kpi_summary
            WHERE dimension = %s
            ORDER BY batch_id DESC
        """
        batch_results = db.execute_query(batch_query, (dimension,))
        batch_list = [b['batch_id'] for b in batch_results]

        # 近5批次火花线（仅汇总到实体层面的批次均值）
        sparklines = {}
        try:
            if batch_list:
                spark_batches = batch_list[:5]
                placeholders = ','.join(['%s'] * len(spark_batches))
                spark_query = f"""
                    SELECT
                        batch_id,
                        AVG(free_flow_speed) AS free_flow_speed,
                        AVG(flow_p85) AS flow_p85,
                        AVG(flow_p95) AS flow_p95,
                        AVG(capacity_utilization) AS capacity_utilization,
                        AVG(COALESCE(congestion_hours,0)) AS congestion_hours,
                        AVG(mtt_mean) AS mtt_mean
                    FROM highway.batch_kpi_summary
                    WHERE dimension = %s AND pattern_type = %s AND batch_id IN ({placeholders})
                    GROUP BY batch_id
                    ORDER BY batch_id DESC
                """
                spark_params = [dimension, pattern_type] + spark_batches
                spark_rows = db.execute_query(spark_query, tuple(spark_params))

                # 组装为每个KPI的序列
                def to_series(key: str):
                    return [
                        {'batch_id': r['batch_id'], 'value': r.get(key)}
                        for r in spark_rows if r.get(key) is not None
                    ]

                if applicability['speed']:
                    sparklines['speed_mean'] = to_series('free_flow_speed')
                    sparklines['free_flow_speed'] = to_series('free_flow_speed')
                # 流量类
                sparklines['flow_p85'] = to_series('flow_p85')
                sparklines['flow_p95'] = to_series('flow_p95')
                # 能力/拥堵
                sparklines['capacity_utilization'] = to_series('capacity_utilization')
                if applicability['congestion']:
                    sparklines['congestion_hours'] = to_series('congestion_hours')
                # 时间类
                if applicability['time']:
                    sparklines['mtt_mean'] = to_series('mtt_mean')
        except Exception as _e:
            # 火花线失败不影响主流程
            sparklines = {}

        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'kpi_data': results,
                'summary': summary,
                'batch_list': batch_list,
                'dimension': dimension,
                'pattern_type': pattern_type,
                'applicability': applicability
                ,
                'kpi_overview': kpi_overview,
                'sparklines': sparklines
            }
        })

    except Exception as e:
        logger.error(f"获取KPI仪表板数据失败: {e}")
        return jsonify({
            'code': 500,
            'message': f'获取KPI仪表板数据失败: {str(e)}'
        }), 500


@kpi_bp.route('/overview', methods=['GET'])
def get_kpi_overview():
    """
    KPI 总览聚合（只读）
    入参：
      - pattern_type: workday/weekend/holiday_free/holiday_nofree（默认 workday）
      - batch_id: 可选；不传则返回最新批次（基于 highway.v_kpi_overview_latest）
    出参：
      - data: 四维度数组（gantry/tollsquare_on/tollsquare_off/od），含适配字段
      - applicability: 指标适配矩阵
      - latest_batch_id: 最新批次ID
      - prev_batch_id: 上一批次ID（用于默认对比）
    说明：严格只读，基于视图 highway.v_kpi_overview_aggregate / highway.v_kpi_overview_latest。
    缓存：同一组合（pattern_type,batch_id）缓存5分钟。
    """
    try:
        pattern_type = request.args.get('pattern_type', 'workday')
        batch_id = request.args.get('batch_id')

        # 缓存键
        cache_key = f"overview:{pattern_type}:{batch_id or 'latest'}"
        cached = _cache_get(cache_key)
        if cached is not None:
            return jsonify(cached)

        db = get_db()

        # 计算最新批次与上一批次（按模式聚合后全维度统一批次序）
        batch_rows = db.execute_query(
            """
            SELECT DISTINCT batch_id
            FROM highway.batch_kpi_summary
            WHERE pattern_type = %s
            ORDER BY batch_id DESC
            LIMIT 2
            """,
            (pattern_type,)
        )
        latest_batch_id = batch_rows[0]['batch_id'] if batch_rows else None
        prev_batch_id = batch_rows[1]['batch_id'] if len(batch_rows) > 1 else None

        # 选择数据源视图
        if batch_id:
            # 指定批次：聚合视图
            rows = db.execute_query(
                """
                SELECT *
                FROM highway.v_kpi_overview_aggregate
                WHERE batch_id = %s AND pattern_type = %s
                ORDER BY dimension
                """,
                (batch_id, pattern_type)
            )
        else:
            # 最新批次：便捷视图
            rows = db.execute_query(
                """
                SELECT *
                FROM highway.v_kpi_overview_latest
                WHERE pattern_type = %s
                ORDER BY dimension
                """,
                (pattern_type,)
            )

        # 指标适配矩阵（供前端按维度控制显示）
        applicability = {
            'gantry': {
                'time': False,
                'speed': True,
                'flow': True,
                'congestion': True,
                'data_quality_speed': True
            },
            'tollsquare_on': {
                'time': False,
                'speed': False,
                'flow': True,
                'congestion': False,
                'data_quality_speed': False
            },
            'tollsquare_off': {
                'time': False,
                'speed': False,
                'flow': True,
                'congestion': False,
                'data_quality_speed': False
            },
            'od': {
                'time': True,
                'speed': False,
                'flow': True,
                'congestion': False,
                'data_quality_speed': False
            }
        }

        response = {
            'code': 0,
            'message': 'success',
            'data': rows,
            'applicability': applicability,
            'latest_batch_id': latest_batch_id,
            'prev_batch_id': prev_batch_id,
            'pattern_type': pattern_type,
            'batch_id': batch_id or latest_batch_id
        }

        # 写缓存
        _cache_set(cache_key, response, ttl_seconds=300)

        return jsonify(response)

    except Exception as e:
        logger.error(f"获取KPI总览失败: {e}")
        return jsonify({'code': 500, 'message': f'获取KPI总览失败: {str(e)}'}), 500


@kpi_bp.route('/comparison', methods=['GET'])
def get_kpi_comparison():
    """
    KPI批次对比数据
    查询参数:
    - batch_ids: 批次ID列表，用逗号分隔
    - dimension: 维度
    - pattern_type: 模式类型
    """
    try:
        batch_ids_str = request.args.get('batch_ids')
        dimension = request.args.get('dimension', 'gantry')
        pattern_type = request.args.get('pattern_type', 'workday')

        if not batch_ids_str:
            return jsonify({
                'code': 400,
                'message': 'batch_ids参数是必填的'
            }), 400

        batch_ids = [bid.strip() for bid in batch_ids_str.split(',')]

        db = get_db()

        # 查询多个批次的KPI数据
        placeholders = ','.join(['%s'] * len(batch_ids))
        comparison_query = f"""
            SELECT
                batch_id,
                entity_id,
                pattern_type,
                mtt_mean,
                free_flow_speed,
                flow_p85,
                vc_ratio,
                capacity_utilization,
                speed_volatility_index,
                data_completeness,
                congestion_hours
            FROM highway.batch_kpi_summary
            WHERE batch_id IN ({placeholders})
              AND dimension = %s
              AND pattern_type = %s
            ORDER BY batch_id, entity_id
        """

        results = db.execute_query(comparison_query, batch_ids + [dimension, pattern_type])

        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'comparison_data': results,
                'batch_ids': batch_ids,
                'dimension': dimension,
                'pattern_type': pattern_type
            }
        })

    except Exception as e:
        logger.error(f"获取KPI对比数据失败: {e}")
        return jsonify({
            'code': 500,
            'message': f'获取KPI对比数据失败: {str(e)}'
        }), 500

@kpi_bp.route('/weekly-pattern', methods=['GET'])
def get_weekly_pattern():
    """
    周模式数据
    查询参数:
    - dimension: 维度
    - entity_id: 实体ID（可选，不传则返回所有）
    - pattern_type: 模式类型
    - kpi_name: KPI指标名称
    """
    try:
        dimension = request.args.get('dimension', 'gantry')
        entity_id = request.args.get('entity_id')
        pattern_type = request.args.get('pattern_type', 'workday')
        kpi_name = request.args.get('kpi_name', 'speed_mean')

        db = get_db()

        # 构建查询条件（weekly_pattern_kpi表没有pattern_type字段）
        base_query = """
            SELECT
                batch_id,
                dimension,
                entity_id,
                monday_mtt, tuesday_mtt, wednesday_mtt, thursday_mtt,
                friday_mtt, saturday_mtt, sunday_mtt,
                monday_flow, tuesday_flow, wednesday_flow, thursday_flow,
                friday_flow, saturday_flow, sunday_flow,
                weekly_pattern_coef,
                weekday_avg_mtt,
                weekend_avg_mtt,
                created_at
            FROM highway.weekly_pattern_kpi
            WHERE dimension = %s
        """

        params = [dimension]

        if entity_id:
            base_query += " AND entity_id = %s"
            params.append(entity_id)

        base_query += " ORDER BY entity_id, batch_id DESC"

        results = db.execute_query(base_query, params)

        # 计算热力图数据（24小时 × 7天）
        heatmap_data = []
        max_value = 0

        for result in results:
            week_data = []
            for day in ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday']:
                day_key = f"{day}_mtt" if kpi_name == 'mtt_mean' else f"{day}_flow"
                value = result.get(day_key, 0)
                week_data.append(value)
                if value > max_value:
                    max_value = value
            heatmap_data.append(week_data)

        # 计算时段分布（24小时平均）
        hourly_data = [0] * 24
        for result in results:
            for i in range(24):
                hour_value = 0
                # 根据KPI类型选择对应的字段
                if kpi_name == 'mtt_mean':
                    # MTT数据需要从周模式中提取，这里简化为平均值
                    hour_value = sum([result.get(f"{day}_mtt", 0) for day in ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday']]) / 7
                else:
                    # 流量数据
                    hour_value = sum([result.get(f"{day}_flow", 0) for day in ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday']]) / 7

                hourly_data[i] += hour_value

        # 计算特征摘要（基于实际数据）
        avg_value = sum(hourly_data) / len(hourly_data) if hourly_data else 0

        # 计算高峰时段（基于时段分布数据）
        if hourly_data and max(hourly_data) > 0:
            peak_hour_index = hourly_data.index(max(hourly_data))
        else:
            peak_hour_index = 0
        peak_hour = f"{peak_hour_index:02d}:00"

        # 计算变异系数（标准差/平均值）
        if avg_value > 0 and len(hourly_data) > 1:
            # 手动计算标准差（将Decimal转换为float）
            mean = float(avg_value)
            hourly_floats = [float(x) for x in hourly_data]
            variance = sum([(x - mean) ** 2 for x in hourly_floats]) / len(hourly_floats)
            std_dev = variance ** 0.5
            variation = std_dev / mean
        else:
            variation = 0

        summary = {
            'peakHour': peak_hour,
            'peakDay': '工作日',  # 这里可以基于更多数据分析得出
            'avgValue': avg_value,
            'variation': variation
        }

        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'heatmapData': heatmap_data,
                'hourlyData': hourly_data,
                'maxValue': max_value,
                'summary': summary,
                'kpi_name': kpi_name,
                'dimension': dimension,
                'pattern_type': pattern_type
            }
        })

    except Exception as e:
        logger.error(f"获取周模式数据失败: {e}")
        return jsonify({
            'code': 500,
            'message': f'获取周模式数据失败: {str(e)}'
        }), 500

@kpi_bp.route('/data-quality', methods=['GET'])
def get_data_quality():
    """
    数据质量数据
    查询参数:
    - dimension: 维度
    - pattern_type: 模式类型
    """
    try:
        dimension = request.args.get('dimension', 'gantry')
        pattern_type = request.args.get('pattern_type', 'workday')

        db = get_db()

        # 查询数据质量统计
        quality_query = """
            SELECT
                speed_data_quality,
                COUNT(*) as count,
                AVG(speed_coverage_pct) as avg_coverage,
                AVG(free_flow_speed) as avg_speed
            FROM highway.batch_kpi_summary
            WHERE dimension = %s AND pattern_type = %s
              AND speed_data_quality IS NOT NULL
            GROUP BY speed_data_quality
            ORDER BY
                CASE speed_data_quality
                    WHEN 'A' THEN 1
                    WHEN 'B' THEN 2
                    WHEN 'C' THEN 3
                    WHEN 'D' THEN 4
                END
        """

        quality_results = db.execute_query(quality_query, (dimension, pattern_type))

        # 计算总体质量评分
        total_entities = sum([r['count'] for r in quality_results])
        high_quality_entities = sum([r['count'] for r in quality_results if r['speed_data_quality'] in ['A', 'B']])

        quality_score = (high_quality_entities / total_entities * 100) if total_entities > 0 else 0

        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'quality_distribution': quality_results,
                'quality_score': quality_score,
                'total_entities': total_entities,
                'high_quality_entities': high_quality_entities,
                'dimension': dimension,
                'pattern_type': pattern_type
            }
        })

    except Exception as e:
        logger.error(f"获取数据质量数据失败: {e}")
        return jsonify({
            'code': 500,
            'message': f'获取数据质量数据失败: {str(e)}'
        }), 500

@kpi_bp.route('/entities', methods=['GET'])
def get_entities():
    """
    FR-001: 获取实体列表（支持KPI数据可用性过滤）
    查询参数:
    - dimension: 维度 (gantry/tollsquare_on/tollsquare_off/od)
    - pattern_type: 模式类型 (workday/weekend/holiday_free/holiday_nofree)
    - kpi_name: KPI指标名称（可选）- 用于过滤有该KPI数据的实体
    - route_code: 路线编码（可选）
    - demonstration_id: 示范路线ID（可选）
    - direction: 方向（可选，仅收费广场）
    - od_type: OD类型（可选，仅OD对）
    - limit: 限制数量（可选，默认1000）
    - _refresh: 手动刷新缓存（可选，_refresh=1绕过缓存）
    """
    try:
        # FR-010: Check for manual cache refresh
        from ..utils.cache_decorator import cache_with_refresh

        dimension = request.args.get('dimension', 'gantry')
        pattern_type = request.args.get('pattern_type', 'workday')
        kpi_name = request.args.get('kpi_name')  # FR-001.1: KPI filtering
        route_code = request.args.get('route_code')
        section_code = request.args.get('section_code')
        demonstration_id = request.args.get('demonstration_id')
        direction = request.args.get('direction')
        od_type = request.args.get('od_type')
        limit_arg = request.args.get('limit', '1000')

        try:
            limit = int(limit_arg)
            limit = min(limit, 5000)  # 最大限制5000
        except ValueError:
            limit = 1000

        # FR-002.3: Validate KPI-dimension compatibility if kpi_name provided
        if kpi_name:
            from ..utils.kpi_matrix import validate_kpi_dimension
            try:
                validate_kpi_dimension(kpi_name, dimension)
            except ValueError as e:
                return jsonify({
                    'code': 400,
                    'message': str(e)
                }), 400

        db = get_db()

        if dimension == 'gantry':
            # FR-001.1: 查询门架实体列表（同时存在于静态表和KPI汇总表中的实体）
            # FR-001.2: 如果指定kpi_name，仅返回有该KPI数据的实体
            kpi_filter = f"AND kpi.{kpi_name} IS NOT NULL" if kpi_name else ""
            entities_query = f"""
                SELECT DISTINCT g.gantry_id as entity_id, g.gantry_name, g.route_code, g.route_name,
                       g.section_code, g.section_name, g.gantry_pos_desc, g.demonstration_id,
                       g.demonstration_route_code, g.demonstration_route_name,
                       COUNT(DISTINCT kpi.batch_id) as batch_count
                FROM dim.point_gantry g
                INNER JOIN highway.batch_kpi_summary kpi ON g.gantry_id = kpi.entity_id
                    AND kpi.dimension = 'gantry'
                    AND kpi.pattern_type = %s
                    {kpi_filter}
                WHERE 1=1
            """
            params = [pattern_type]

            if route_code:
                entities_query += " AND g.route_code = %s"
                params.append(route_code)

            if section_code:
                entities_query += " AND g.section_code = %s"
                params.append(section_code)

            if demonstration_id:
                entities_query += " AND g.demonstration_id = %s"
                params.append(demonstration_id)

            entities_query += " GROUP BY g.gantry_id, g.gantry_name, g.route_code, g.route_name, g.section_code, g.section_name, g.gantry_pos_desc, g.demonstration_id, g.demonstration_route_code, g.demonstration_route_name"
            entities_query += " ORDER BY g.route_code, g.section_code, g.gantry_id LIMIT %s"
            params.append(limit)
            
        elif dimension in ['tollsquare_on', 'tollsquare_off']:
            # FR-001.1: 查询收费广场实体列表（同时存在于静态表和KPI汇总表中的实体）
            # FR-001.2: 如果指定kpi_name，仅返回有该KPI数据的实体
            direction_filter = 'entrance' if dimension == 'tollsquare_on' else 'exit'
            kpi_filter = f"AND kpi.{kpi_name} IS NOT NULL" if kpi_name else ""
            entities_query = f"""
                SELECT DISTINCT s.square_code as entity_id, s.square_name, s.route_code, s.route_name,
                       s.section_code, s.section_name, s.direction, s.demonstration_id,
                       s.demonstration_route_code, s.demonstration_route_name,
                       COUNT(DISTINCT kpi.batch_id) as batch_count
                FROM dim.point_toll_square s
                INNER JOIN highway.batch_kpi_summary kpi ON s.square_code = kpi.entity_id
                    AND kpi.dimension = %s
                    AND kpi.pattern_type = %s
                    {kpi_filter}
                WHERE s.direction = %s
            """
            params = [dimension, pattern_type, direction_filter]

            if route_code:
                entities_query += " AND s.route_code = %s"
                params.append(route_code)

            if section_code:
                entities_query += " AND s.section_code = %s"
                params.append(section_code)

            if demonstration_id:
                entities_query += " AND s.demonstration_id = %s"
                params.append(demonstration_id)

            entities_query += " GROUP BY s.square_code, s.square_name, s.route_code, s.route_name, s.section_code, s.section_name, s.direction, s.demonstration_id, s.demonstration_route_code, s.demonstration_route_name"
            entities_query += " ORDER BY s.route_code, s.section_code, s.square_code LIMIT %s"
            params.append(limit)
            
        elif dimension == 'od':
            # FR-001.1: 查询OD对实体列表（考虑起点和终点的route信息）
            # FR-001.2: 如果指定kpi_name，仅返回有该KPI数据的实体
            kpi_filter = f"AND kpi.{kpi_name} IS NOT NULL" if kpi_name else ""
            entities_query = f"""
                SELECT DISTINCT kpi.entity_id, 
                       SUBSTRING(kpi.entity_id FROM 1 FOR POSITION('->' IN kpi.entity_id) - 1) as origin_id,
                       SUBSTRING(kpi.entity_id FROM POSITION('->' IN kpi.entity_id) + 2) as destination_id,
                       COALESCE(og.route_code, os.route_code) as origin_route_code,
                       COALESCE(og.route_name, os.route_name) as origin_route_name,
                       COALESCE(og.section_code, os.section_code) as origin_section_code,
                       COALESCE(og.section_name, os.section_name) as origin_section_name,
                       COALESCE(dg.route_code, ds.route_code) as destination_route_code,
                       COALESCE(dg.route_name, ds.route_name) as destination_route_name,
                       COALESCE(dg.section_code, ds.section_code) as destination_section_code,
                       COALESCE(dg.section_name, ds.section_name) as destination_section_name,
                       COUNT(DISTINCT kpi.batch_id) as batch_count
                FROM highway.batch_kpi_summary kpi
                LEFT JOIN dim.point_gantry og ON SUBSTRING(kpi.entity_id FROM 1 FOR POSITION('->' IN kpi.entity_id) - 1) = og.gantry_id
                LEFT JOIN dim.point_toll_square os ON SUBSTRING(kpi.entity_id FROM 1 FOR POSITION('->' IN kpi.entity_id) - 1) = os.square_code
                LEFT JOIN dim.point_gantry dg ON SUBSTRING(kpi.entity_id FROM POSITION('->' IN kpi.entity_id) + 2) = dg.gantry_id
                LEFT JOIN dim.point_toll_square ds ON SUBSTRING(kpi.entity_id FROM POSITION('->' IN kpi.entity_id) + 2) = ds.square_code
                WHERE kpi.dimension = %s AND kpi.pattern_type = %s {kpi_filter}
            """
            params = [dimension, pattern_type]

            if route_code:
                entities_query += " AND (COALESCE(og.route_code, os.route_code) = %s OR COALESCE(dg.route_code, ds.route_code) = %s)"
                params.extend([route_code, route_code])

            if section_code:
                entities_query += " AND (COALESCE(og.section_code, os.section_code) = %s OR COALESCE(dg.section_code, ds.section_code) = %s)"
                params.extend([section_code, section_code])

            entities_query += " GROUP BY kpi.entity_id, origin_id, destination_id, origin_route_code, origin_route_name, origin_section_code, origin_section_name, destination_route_code, destination_route_name, destination_section_code, destination_section_name"
            entities_query += " ORDER BY batch_count DESC, kpi.entity_id LIMIT %s"
            params.append(limit)
            
        else:
            return jsonify({
                'code': 400,
                'message': f'不支持的维度类型: {dimension}'
            }), 400

        results = db.execute_query(entities_query, params)
        entities = []
        
        for row in results:
            entity_info = {
                'entity_id': row['entity_id'],
                'name': row.get('gantry_name') or row.get('square_name') or row.get('name', ''),
                'route_code': row.get('route_code', ''),
                'route_name': row.get('route_name', ''),
                'section_code': row.get('section_code', ''),
                'section_name': row.get('section_name', ''),
                # FR-001.3: Add data availability indicator
                'has_data': True,  # All returned entities have data (by INNER JOIN)
                'batch_count': row.get('batch_count', 0)  # FR-001.4: Number of batches with data
            }

            # 添加维度特定信息
            if dimension == 'gantry':
                entity_info.update({
                    'gantry_pos_desc': row.get('gantry_pos_desc', ''),
                    'demonstration_id': row.get('demonstration_id'),
                    'demonstration_route_code': row.get('demonstration_route_code', ''),
                    'demonstration_route_name': row.get('demonstration_route_name', '')
                })
            elif dimension in ['tollsquare_on', 'tollsquare_off']:
                entity_info.update({
                    'direction': row.get('direction', ''),
                    'demonstration_id': row.get('demonstration_id'),
                    'demonstration_route_code': row.get('demonstration_route_code', ''),
                    'demonstration_route_name': row.get('demonstration_route_name', '')
                })
            elif dimension == 'od':
                # OD对有两个端点，需要处理起点和终点的route信息
                origin_route_code = row.get('origin_route_code', '')
                destination_route_code = row.get('destination_route_code', '')
                origin_section_name = row.get('origin_section_name', '')
                destination_section_name = row.get('destination_section_name', '')
                
                # 构建route信息：如果起点和终点在同一route，显示route信息；否则显示"跨路线"
                if origin_route_code == destination_route_code and origin_route_code:
                    entity_info['route_code'] = origin_route_code
                    entity_info['route_name'] = row.get('origin_route_name', '')
                    entity_info['section_code'] = row.get('origin_section_code', '')
                    entity_info['section_name'] = origin_section_name
                else:
                    entity_info['route_code'] = 'cross_route'
                    entity_info['route_name'] = '跨路线'
                    entity_info['section_code'] = ''
                    entity_info['section_name'] = f'{origin_section_name} → {destination_section_name}' if origin_section_name and destination_section_name else '跨路线'
                
                entity_info.update({
                    'origin_id': row.get('origin_id', ''),
                    'destination_id': row.get('destination_id', ''),
                    'origin_route_code': origin_route_code,
                    'destination_route_code': destination_route_code,
                    'origin_section_name': origin_section_name,
                    'destination_section_name': destination_section_name
                })

            entities.append(entity_info)

        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'entities': entities,
                'count': len(entities),  # FR-001.5: Total entity count
                'dimension': dimension,
                'pattern_type': pattern_type,
                'kpi_name': kpi_name,  # FR-001.6: Include KPI filter in response
                'filters_applied': {
                    'route_code': route_code,
                    'demonstration_id': demonstration_id,
                    'direction': direction,
                    'od_type': od_type,
                    'kpi_name': kpi_name
                }
            }
        })

    except Exception as e:
        logger.error(f"获取实体列表失败: {e}")
        return jsonify({
            'code': 500,
            'message': f'获取实体列表失败: {str(e)}'
        }), 500


@kpi_bp.route('/filter-options', methods=['GET'])
def get_filter_options():
    """
    T030-T032: 获取筛选器选项 (US4)
    查询参数:
    - dimension: 维度 (gantry/tollsquare_on/tollsquare_off/od) - 可选
    返回:
    - available_patterns: 可用模式列表
    - available_batches: 可用批次列表
    - available_routes: 可用路线列表（按维度去重）
    """
    try:
        dimension = request.args.get('dimension', 'gantry')
        db = get_db()
        
        filter_options = {}
        
        # T031: 获取可用模式（全局，不限维度）
        pattern_query = """
            SELECT DISTINCT pattern_type
            FROM highway.batch_kpi_summary
            ORDER BY pattern_type
        """
        pattern_results = db.execute_query(pattern_query)
        filter_options['available_patterns'] = [r['pattern_type'] for r in pattern_results]
        
        # T031: 获取可用批次（按维度筛选）
        batch_query = """
            SELECT DISTINCT batch_id
            FROM highway.batch_kpi_summary
            WHERE dimension = %s
            ORDER BY batch_id DESC
        """
        batch_results = db.execute_query(batch_query, (dimension,))
        filter_options['available_batches'] = [r['batch_id'] for r in batch_results]
        
        # T031: 获取可用路线（按维度筛选，使用DISTINCT避免重复）
        if dimension == 'gantry':
            # 获取路线选项
            route_query = """
                SELECT DISTINCT route_code, route_name, demonstration_id, demonstration_route_code, demonstration_route_name
                FROM dim.point_gantry
                WHERE route_code IS NOT NULL
                ORDER BY demonstration_id, route_code
            """
            route_results = db.execute_query(route_query)
            filter_options['routes'] = [
                {
                    'route_code': r['route_code'],
                    'route_name': r['route_name'],
                    'demonstration_id': r['demonstration_id'],
                    'demonstration_route_code': r['demonstration_route_code'],
                    'demonstration_route_name': r['demonstration_route_name']
                }
                for r in route_results
            ]
            
            # 获取路段选项（sections）
            section_query = """
                SELECT DISTINCT section_code, section_name, route_code, route_name
                FROM dim.point_gantry
                WHERE section_code IS NOT NULL AND section_name IS NOT NULL
                ORDER BY route_code, section_code
            """
            section_results = db.execute_query(section_query)
            filter_options['sections'] = [
                {
                    'section_code': s['section_code'],
                    'section_name': s['section_name'],
                    'route_code': s['route_code'],
                    'route_name': s['route_name']
                }
                for s in section_results
            ]
            
            # 获取方向选项
            filter_options['directions'] = [
                {'value': '1', 'label': '上行'},
                {'value': '2', 'label': '下行'}
            ]
            
        elif dimension in ['tollsquare_on', 'tollsquare_off']:
            # 获取路线选项
            route_query = """
                SELECT DISTINCT route_code, route_name, demonstration_id, demonstration_route_code, demonstration_route_name
                FROM dim.point_toll_square
                WHERE route_code IS NOT NULL
                ORDER BY demonstration_id, route_code
            """
            route_results = db.execute_query(route_query)
            filter_options['routes'] = [
                {
                    'route_code': r['route_code'],
                    'route_name': r['route_name'],
                    'demonstration_id': r['demonstration_id'],
                    'demonstration_route_code': r['demonstration_route_code'],
                    'demonstration_route_name': r['demonstration_route_name']
                }
                for r in route_results
            ]
            
            # 获取路段选项（sections）
            section_query = """
                SELECT DISTINCT section_code, section_name, route_code, route_name
                FROM dim.point_toll_square
                WHERE section_code IS NOT NULL AND section_name IS NOT NULL
                ORDER BY route_code, section_code
            """
            section_results = db.execute_query(section_query)
            filter_options['sections'] = [
                {
                    'section_code': s['section_code'],
                    'section_name': s['section_name'],
                    'route_code': s['route_code'],
                    'route_name': s['route_name']
                }
                for s in section_results
            ]
            
            # 获取方向选项
            filter_options['directions'] = [
                {'value': 'entrance', 'label': '入口'},
                {'value': 'exit', 'label': '出口'},
                {'value': 'bidir', 'label': '双向'}
            ]
            
        elif dimension == 'od':
            # 获取路线选项（从门架和收费广场合并）
            route_query = """
                SELECT DISTINCT route_code, route_name, demonstration_id, demonstration_route_code, demonstration_route_name
                FROM (
                    SELECT route_code, route_name, demonstration_id, demonstration_route_code, demonstration_route_name
                    FROM dim.point_gantry
                    WHERE route_code IS NOT NULL
                    UNION
                    SELECT route_code, route_name, demonstration_id, demonstration_route_code, demonstration_route_name
                    FROM dim.point_toll_square
                    WHERE route_code IS NOT NULL
                ) t
                ORDER BY demonstration_id, route_code
            """
            route_results = db.execute_query(route_query)
            filter_options['routes'] = [
                {
                    'route_code': r['route_code'],
                    'route_name': r['route_name'],
                    'demonstration_id': r['demonstration_id'],
                    'demonstration_route_code': r['demonstration_route_code'],
                    'demonstration_route_name': r['demonstration_route_name']
                }
                for r in route_results
            ]
            
            # 获取路段选项（sections）- 从门架和收费广场合并
            section_query = """
                SELECT DISTINCT section_code, section_name, route_code, route_name
                FROM (
                    SELECT section_code, section_name, route_code, route_name
                    FROM dim.point_gantry
                    WHERE section_code IS NOT NULL AND section_name IS NOT NULL
                    UNION
                    SELECT section_code, section_name, route_code, route_name
                    FROM dim.point_toll_square
                    WHERE section_code IS NOT NULL AND section_name IS NOT NULL
                ) t
                ORDER BY route_code, section_code
            """
            section_results = db.execute_query(section_query)
            filter_options['sections'] = [
                {
                    'section_code': s['section_code'],
                    'section_name': s['section_name'],
                    'route_code': s['route_code'],
                    'route_name': s['route_name']
                }
                for s in section_results
            ]
            
            # 获取OD类型选项
            od_type_query = """
                SELECT DISTINCT origin_type as od_type
                FROM highway.v_top3000_od_pairs
                WHERE origin_type IS NOT NULL
                UNION
                SELECT DISTINCT destination_type as od_type
                FROM highway.v_top3000_od_pairs
                WHERE destination_type IS NOT NULL
                ORDER BY od_type
            """
            od_type_results = db.execute_query(od_type_query)
            filter_options['od_types'] = [
                {'value': r['od_type'], 'label': r['od_type']}
                for r in od_type_results
            ]
            
            # 获取类型选项（门架/收费广场）
            filter_options['square_gantry_types'] = [
                {'value': 'gantry', 'label': '门架'},
                {'value': 'square', 'label': '收费广场'}
            ]
        
        # T032: 处理空结果情况（返回空数组，前端显示"暂无可用路线"）
        if not filter_options.get('routes'):
            filter_options['routes'] = []
        
        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'dimension': dimension,
                'available_patterns': filter_options.get('available_patterns', []),
                'available_batches': filter_options.get('available_batches', []),
                'available_routes': filter_options.get('routes', []),
                'filter_options': filter_options  # 保留完整filter_options以保持向后兼容
            }
        })

    except Exception as e:
        logger.error(f"获取筛选选项失败: {e}")
        return jsonify({
            'code': 500,
            'message': f'获取筛选选项失败: {str(e)}'
        }), 500


@kpi_bp.route('/batches', methods=['GET'])
def get_batches():
    """
    T040-T042: 获取批次清单（增强版，包含质量评分）(US3)
    查询参数:
    - pattern_type: 模式类型（可选，workday/weekend/holiday_free/holiday_nofree）
    - dimension: 维度（默认 gantry）
    返回：批次列表（批次ID、模式、质量评分、记录数等）
    """
    try:
        pattern_type = request.args.get('pattern_type')  # T042: 记录模式类型
        dimension = request.args.get('dimension', 'gantry')

        db = get_db()
        
        # T041: JOIN highway.batch_quality_summary获取质量评分
        # 注意：batch_quality_summary 按批次汇总，没有 dimension/pattern_type 字段
        # 根据 dimension 选择对应的质量评分列
        quality_score_col = {
            'gantry': 'bqs.gantry_quality_score',
            'tollsquare_on': 'bqs.tollsquare_on_quality_score',
            'tollsquare_off': 'bqs.tollsquare_off_quality_score',
            'od': 'bqs.od_quality_score'
        }.get(dimension, 'bqs.overall_quality_score')
        
        query = f"""
            SELECT 
                bks.batch_id,
                bks.pattern_type,
                COUNT(DISTINCT bks.entity_id) as total_records,
                COUNT(DISTINCT CASE WHEN bks.data_completeness >= 0.8 THEN bks.entity_id END) as valid_records,
                COALESCE(AVG({quality_score_col}), 0) as data_quality_score,
                MIN(bks.created_at) as created_at
            FROM highway.batch_kpi_summary bks
            LEFT JOIN highway.batch_quality_summary bqs 
                ON bks.batch_id = bqs.batch_id
            WHERE bks.dimension = %s
        """
        
        params = [dimension]
        
        # 如果指定了模式，添加筛选条件
        if pattern_type:
            query += " AND bks.pattern_type = %s"
            params.append(pattern_type)
        
        query += """
            GROUP BY bks.batch_id, bks.pattern_type
            ORDER BY bks.batch_id DESC
        """
        
        rows = db.execute_query(query, tuple(params))
        
        # T040: 格式化返回数据，包含data_quality_score, total_records, valid_records
        batches = []
        for row in rows:
            batches.append({
                'batch_id': row['batch_id'],
                'pattern_type': row['pattern_type'],
                'data_quality_score': round(float(row['data_quality_score']), 2) if row['data_quality_score'] else 0,
                'total_records': row['total_records'],
                'valid_records': row['valid_records'],
                'created_at': row['created_at'].isoformat() if row.get('created_at') else None
            })
        
        # T042: 添加批次日志（记录查询的模式类型、返回批次数量）
        logger.info(f"批次列表查询 - 维度:{dimension}, 模式:{pattern_type or '全部'}, 返回批次数:{len(batches)}")

        # 计算latest_batch_id和prev_batch_id（用于前端默认对比）
        latest_batch_id = batches[0]['batch_id'] if batches else None
        prev_batch_id = batches[1]['batch_id'] if len(batches) > 1 else None

        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'batches': batches,
                'latest_batch_id': latest_batch_id,
                'prev_batch_id': prev_batch_id,
                'dimension': dimension,
                'pattern_type': pattern_type,
                'count': len(batches)
            }
        })
    except Exception as e:
        logger.error(f"获取批次清单失败: {e}")
        return jsonify({
            'code': 500,
            'message': f'获取批次清单失败: {str(e)}'
        }), 500


@kpi_bp.route('/kpi-aggregates-by-batch', methods=['POST'])
def get_kpi_aggregates_by_batch():
    """
    OD 批次聚合接口
    请求(JSON):
      - dimension: 必须为 'od'
      - pattern_type: workday/weekend/holiday_*
      - batch_ids: 可选，数组；若不提供则使用 recent_n
      - recent_n: 可选，默认 5，最大 10
      - kpi_names: 可选，默认 ["mtt_mean","flow_p85","flow_p95","capacity_utilization"]
    返回: 每批次聚合后的KPI值，用于雷达/对比
    """
    try:
        from flask import request
        payload = request.get_json(silent=True) or {}
        dimension = payload.get('dimension') or 'od'
        if dimension != 'od':
            return jsonify({'code': 400, 'message': '仅支持dimension=od'}), 400
        pattern_type = payload.get('pattern_type') or 'workday'
        batch_ids = payload.get('batch_ids') or []
        recent_n = int(payload.get('recent_n') or 5)
        kpi_names = payload.get('kpi_names') or [
            'mtt_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'
        ]

        if recent_n > 10:
            recent_n = 10

        db = get_db()

        # 确定批次集合
        if not batch_ids:
            bid_rows = db.execute_query(
                """
                SELECT DISTINCT batch_id
                FROM highway.batch_kpi_summary
                WHERE dimension='od'
                ORDER BY batch_id DESC
                LIMIT %s
                """,
                (recent_n,)
            )
            batch_ids = [r['batch_id'] for r in bid_rows]

        placeholders = ','.join(['%s'] * len(batch_ids)) if batch_ids else "''"

        # 仅选择需要的列
        select_cols = []
        if 'mtt_mean' in kpi_names:
            select_cols.append('AVG(mtt_mean) AS mtt_mean')
        if 'flow_p85' in kpi_names:
            select_cols.append('AVG(flow_p85) AS flow_p85')
        if 'flow_p95' in kpi_names:
            select_cols.append('AVG(flow_p95) AS flow_p95')
        if 'capacity_utilization' in kpi_names:
            select_cols.append('AVG(capacity_utilization) AS capacity_utilization')

        if not select_cols:
            return jsonify({'code': 400, 'message': 'kpi_names 为空'}), 400

        query = f"""
            SELECT batch_id, {', '.join(select_cols)}
            FROM highway.batch_kpi_summary
            WHERE dimension = 'od' AND pattern_type = %s AND batch_id IN ({placeholders})
            GROUP BY batch_id
            ORDER BY batch_id DESC
        """

        params = [pattern_type] + batch_ids
        rows = db.execute_query(query, tuple(params))

        return jsonify({
            'code': 0,
            'message': 'success',
            'data': rows,
            'pattern_type': pattern_type,
            'dimension': 'od'
        })
    except Exception as e:
        logger.error(f"获取OD批次聚合失败: {e}")
        return jsonify({'code': 500, 'message': f'获取OD批次聚合失败: {str(e)}'}), 500


@kpi_bp.route('/trend', methods=['GET'])
def get_kpi_trend():
    """
    获取KPI趋势数据 - 重构版本（符合SRP原则）
    查询参数:
    - entity_id: 实体ID（必填，特殊值 '__AGG__' 表示聚合查询）
    - dimension: 维度类型 (gantry/tollsquare_on/tollsquare_off/od)
    - pattern_type: 模式类型 (workday/weekend/holiday_free/holiday_nofree)
    - kpi_name: KPI指标名称 (speed_mean/flow_p85/mtt_mean等)
    - limit: 返回记录数限制（默认16）
    """
    try:
        # 参数验证和提取
        validation_result = _validate_kpi_trend_params()

        # 检查是否为错误响应（包含Response对象和状态码的元组）
        if isinstance(validation_result, tuple) and len(validation_result) == 2:
            # 检查第一个元素是否为Response对象
            from flask import Response
            if hasattr(validation_result[0], '__class__') and 'Response' in validation_result[0].__class__.__name__:
                return validation_result

        # 正常情况：解包参数
        entity_id, dimension, pattern_type, kpi_name, limit = validation_result

        # FIXED: 检查是否为聚合查询请求（entity_id='__AGG__'）
        if entity_id == '__AGG__':
            # 聚合查询：返回维度级别的平均值趋势
            db = get_db()

            # 特殊处理：has_speed_gaps是布尔类型，使用COUNT计算比例
            # speed_data_quality是字符串类型，无法直接聚合
            if kpi_name == 'has_speed_gaps':
                aggregate_query = """
                    SELECT
                        batch_id,
                        (COUNT(CASE WHEN has_speed_gaps = true THEN 1 END)::float /
                         NULLIF(COUNT(*), 0) * 100) as kpi_value,
                        MIN(created_at) as created_at
                    FROM highway.batch_kpi_summary
                    WHERE dimension = %s
                      AND pattern_type = %s
                    GROUP BY batch_id
                    ORDER BY batch_id DESC
                    LIMIT %s
                """
            elif kpi_name == 'speed_data_quality':
                # speed_data_quality返回每个批次中A/B等级的比例（%）
                aggregate_query = """
                    SELECT
                        batch_id,
                        (COUNT(CASE WHEN speed_data_quality IN ('A', 'B') THEN 1 END)::float /
                         NULLIF(COUNT(*), 0) * 100) as kpi_value,
                        MIN(created_at) as created_at
                    FROM highway.batch_kpi_summary
                    WHERE dimension = %s
                      AND pattern_type = %s
                      AND speed_data_quality IS NOT NULL
                    GROUP BY batch_id
                    ORDER BY batch_id DESC
                    LIMIT %s
                """
            else:
                aggregate_query = f"""
                    SELECT
                        batch_id,
                        AVG({kpi_name}) as kpi_value,
                        MIN(created_at) as created_at
                    FROM highway.batch_kpi_summary
                    WHERE dimension = %s
                      AND pattern_type = %s
                      AND {kpi_name} IS NOT NULL
                    GROUP BY batch_id
                    ORDER BY batch_id DESC
                    LIMIT %s
                """

            trend_results = db.execute_query(aggregate_query, (dimension, pattern_type, limit))

            # 计算聚合基线统计
            if trend_results:
                kpi_values = [float(r['kpi_value']) for r in trend_results if r['kpi_value'] is not None]
                if kpi_values:
                    import statistics
                    baseline_mean = statistics.mean(kpi_values)
                    baseline_std = statistics.stdev(kpi_values) if len(kpi_values) > 1 else 0
                else:
                    baseline_mean, baseline_std = 0, 0
            else:
                baseline_mean, baseline_std = 0, 0

            baseline_stats = {
                'baseline_mean': baseline_mean,
                'baseline_std': baseline_std,
                'upper_threshold': baseline_mean + (2 * baseline_std),
                'lower_threshold': baseline_mean - (2 * baseline_std)
            }
            # 向后兼容：提供 mean/std 别名
            if 'mean' not in baseline_stats:
                baseline_stats['mean'] = baseline_stats['baseline_mean']
            if 'std' not in baseline_stats:
                baseline_stats['std'] = baseline_stats['baseline_std']

            # 格式化返回数据
            trend_data = [
                {
                    'batch_id': r['batch_id'],
                    'kpi_value': float(r['kpi_value']) if r['kpi_value'] is not None else None,
                    'created_at': r['created_at'].isoformat() if r.get('created_at') else None
                }
                for r in trend_results
            ]

            kpi_unit = _get_kpi_unit(kpi_name)

            return jsonify({
                'code': 0,
                'message': 'success',
                'data': {
                    'trend_data': trend_data,
                    'baseline': baseline_stats,
                    'kpi_name': kpi_name,
                    'kpi_unit': kpi_unit,
                    'entity_id': '__AGG__',
                    'dimension': dimension,
                    'pattern_type': pattern_type,
                    'limit': limit
                }
            })

        # 正常的实体级查询
        from ..services.kpi_service import fetch_trend_data, detect_anomalies
        from ..services.baseline_service import fetch_baseline_stats

        # 获取趋势数据
        trend_data = fetch_trend_data(entity_id, dimension, pattern_type, kpi_name, limit)

        # 获取基线统计
        baseline_stats = fetch_baseline_stats(entity_id, dimension, pattern_type, kpi_name)
        # 向后兼容：提供 mean/std 别名
        if isinstance(baseline_stats, dict):
            if 'baseline_mean' in baseline_stats and 'mean' not in baseline_stats:
                baseline_stats['mean'] = baseline_stats['baseline_mean']
            if 'baseline_std' in baseline_stats and 'std' not in baseline_stats:
                baseline_stats['std'] = baseline_stats['baseline_std']

        # 异常检测
        enhanced_trend_data = detect_anomalies(trend_data, baseline_stats)

        # 确定KPI单位
        kpi_unit = _get_kpi_unit(kpi_name)

        # 构建响应
        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'trend_data': enhanced_trend_data,
                'baseline': baseline_stats,
                'kpi_name': kpi_name,
                'kpi_unit': kpi_unit,
                'entity_id': entity_id,
                'dimension': dimension,
                'pattern_type': pattern_type,
                'limit': limit
            }
        })

    except Exception as e:
        logger.error(f"获取KPI趋势数据失败: {str(e)}")
        return jsonify({
            'code': 500,
            'message': f'获取KPI趋势数据失败: {str(e)}'
        }), 500


@kpi_bp.route('/entity-statistics', methods=['POST'])
def get_entity_statistics():
    """
    FR-006: 批量获取实体KPI统计数据（POST endpoint支持大量entity_ids）

    请求体 (JSON):
    - entity_ids: 实体ID数组 (required) - e.g., ["G000551001000110010", "G000551002000210010"]
    - dimension: 维度 (required) - gantry/tollsquare_on/tollsquare_off/od
    - pattern_type: 模式类型 (required) - workday/weekend/holiday_free/holiday_nofree
    - kpi_names: KPI指标名称数组 (optional) - e.g., ["speed_mean", "flow_p85"]
    - batch_id: 批次ID (optional) - 默认使用最新批次

    返回:
    - statistics: 实体统计数据数组，每个元素包含：
        - entity_id: 实体ID
        - entity_name: 实体名称
        - kpi_values: KPI值对象 (e.g., {"speed_mean": 85.5, "flow_p85": 120})
        - batch_id: 批次ID
        - has_all_kpis: 布尔值，是否所有请求的KPI都有数据

    安全性 (FR-008):
    - SQL注入防御：使用参数化查询
    - 使用KPI白名单验证 (validate_kpi_dimension)
    - 限制entity_ids数量上限 (1000)
    """
    try:
        # Parse request body
        payload = request.get_json()
        if not payload:
            return jsonify({
                'code': 400,
                'message': '请求体不能为空'
            }), 400

        entity_ids = payload.get('entity_ids', [])
        dimension = payload.get('dimension')
        pattern_type = payload.get('pattern_type')
        kpi_names = payload.get('kpi_names', [])
        batch_id = payload.get('batch_id')

        # Parameter validation
        if not entity_ids or not isinstance(entity_ids, list):
            return jsonify({
                'code': 400,
                'message': 'entity_ids必须是非空数组'
            }), 400

        if len(entity_ids) > 1000:
            return jsonify({
                'code': 400,
                'message': 'entity_ids数量不能超过1000'
            }), 400

        if not dimension:
            return jsonify({
                'code': 400,
                'message': 'dimension参数必填'
            }), 400

        if not pattern_type:
            return jsonify({
                'code': 400,
                'message': 'pattern_type参数必填'
            }), 400

        # FR-002.3: Validate KPI-dimension compatibility for each KPI
        if kpi_names:
            from ..utils.kpi_matrix import validate_kpi_dimension
            for kpi_name in kpi_names:
                try:
                    validate_kpi_dimension(kpi_name, dimension)
                except ValueError as e:
                    return jsonify({
                        'code': 400,
                        'message': f'KPI验证失败: {str(e)}'
                    }), 400

        db = get_db()

        # Get latest batch_id if not provided
        if not batch_id:
            batch_query = """
                SELECT batch_id
                FROM highway.batch_kpi_summary
                WHERE dimension = %s AND pattern_type = %s
                ORDER BY batch_id DESC
                LIMIT 1
            """
            batch_results = db.execute_query(batch_query, (dimension, pattern_type))
            if not batch_results:
                return jsonify({
                    'code': 404,
                    'message': f'未找到{dimension}维度的{pattern_type}模式批次数据'
                }), 404
            batch_id = batch_results[0]['batch_id']

        # Build KPI column selection (FR-008: SQL injection prevention via whitelist)
        # If no kpi_names specified, fetch all available KPIs for the dimension
        if not kpi_names:
            # Get applicable KPIs from matrix
            from ..utils.kpi_matrix import KPI_DIMENSION_MATRIX
            kpi_names = KPI_DIMENSION_MATRIX.get(dimension, [])

        # FR-008: Use whitelisted KPI columns (already validated above)
        # Build SELECT clause with explicit column names (no string interpolation from user input)
        select_columns = ['entity_id', 'batch_id'] + kpi_names
        select_clause = ', '.join(select_columns)

        # FR-008: SQL injection prevention - use parameterized query with placeholders
        placeholders = ','.join(['%s'] * len(entity_ids))

        query = f"""
            SELECT {select_clause}
            FROM highway.batch_kpi_summary
            WHERE dimension = %s
              AND pattern_type = %s
              AND batch_id = %s
              AND entity_id IN ({placeholders})
            ORDER BY entity_id
        """

        params = [dimension, pattern_type, batch_id] + entity_ids
        results = db.execute_query(query, tuple(params))

        # Build response with entity metadata
        statistics = []
        entity_ids_found = set()

        for row in results:
            entity_id = row['entity_id']
            entity_ids_found.add(entity_id)

            # Extract KPI values
            kpi_values = {}
            has_all_kpis = True

            for kpi_name in kpi_names:
                value = row.get(kpi_name)
                kpi_values[kpi_name] = float(value) if value is not None else None
                if value is None:
                    has_all_kpis = False

            # Get entity metadata based on dimension
            entity_name = None
            if dimension == 'gantry':
                meta_query = "SELECT gantry_name FROM dim.point_gantry WHERE gantry_id = %s"
                meta_result = db.execute_query(meta_query, (entity_id,))
                entity_name = meta_result[0]['gantry_name'] if meta_result else entity_id
            elif dimension in ['tollsquare_on', 'tollsquare_off']:
                meta_query = "SELECT square_name FROM dim.point_toll_square WHERE square_code = %s"
                meta_result = db.execute_query(meta_query, (entity_id,))
                entity_name = meta_result[0]['square_name'] if meta_result else entity_id
            elif dimension == 'od':
                meta_query = "SELECT taz_id FROM taz_demonstration_mapping WHERE source_id = %s LIMIT 1"
                meta_result = db.execute_query(meta_query, (entity_id,))
                entity_name = meta_result[0]['taz_id'] if meta_result else entity_id

            statistics.append({
                'entity_id': entity_id,
                'entity_name': entity_name or entity_id,
                'kpi_values': kpi_values,
                'batch_id': batch_id,
                'has_all_kpis': has_all_kpis
            })

        # Identify entities with no data
        missing_entity_ids = [eid for eid in entity_ids if eid not in entity_ids_found]

        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'statistics': statistics,
                'batch_id': batch_id,
                'dimension': dimension,
                'pattern_type': pattern_type,
                'kpi_names': kpi_names,
                'total_requested': len(entity_ids),
                'total_found': len(statistics),
                'missing_entity_ids': missing_entity_ids
            }
        })

    except Exception as e:
        logger.error(f"获取实体统计数据失败: {e}")
        return jsonify({
            'code': 500,
            'message': f'获取实体统计数据失败: {str(e)}'
        }), 500


@kpi_bp.route('/alerts', methods=['GET'])
def get_kpi_alerts():
    """
    获取异常批次列表
    查询参数:
    - entity_id: 实体ID（必填）
    - dimension: 维度类型 (gantry/tollsquare_on/tollsquare_off/od)
    - pattern_type: 模式类型 (workday/weekend/holiday_free/holiday_nofree)
    - kpi_name: KPI指标名称（可选，不传则返回所有KPI的异常）
    - limit: 返回记录数限制（默认20）
    """
    try:
        entity_id = request.args.get('entity_id')
        dimension = request.args.get('dimension', 'gantry')
        pattern_type = request.args.get('pattern_type', 'workday')
        kpi_name = request.args.get('kpi_name')
        limit_arg = request.args.get('limit', '20')
        
        # 参数验证
        if not entity_id:
            return jsonify({
                'code': 400,
                'message': 'entity_id参数必填'
            }), 400
        
        try:
            limit = int(limit_arg)
            limit = min(limit, 50)  # 最大限制50
        except ValueError:
            limit = 20
        
        db = get_db()
        
        # 构建查询条件
        where_conditions = [
            "entity_id = %s",
            "dimension = %s", 
            "pattern_type = %s"
        ]
        params = [entity_id, dimension, pattern_type]
        
        if kpi_name:
            where_conditions.append("kpi_name = %s")
            params.append(kpi_name)
        
        where_clause = " AND ".join(where_conditions)
        
        # 查询异常批次列表
        alerts_query = f"""
            SELECT 
                batch_id,
                kpi_name,
                current_value,
                baseline_mean,
                baseline_std,
                deviation_value,
                deviation_sigma,
                trend_direction,
                alert_level,
                alert_message,
                created_at
            FROM highway.kpi_trend_alert
            WHERE {where_clause}
            ORDER BY ABS(deviation_sigma) DESC, created_at DESC
            LIMIT %s
        """
        
        params.append(limit)
        alerts_results = db.execute_query(alerts_query, tuple(params))
        
        # 统计各等级数量
        stats_query = f"""
            SELECT 
                alert_level,
                COUNT(*) as count
            FROM highway.kpi_trend_alert
            WHERE {where_clause}
            GROUP BY alert_level
        """
        
        stats_results = db.execute_query(stats_query, tuple(params[:-1]))  # 去掉limit参数
        
        # 构建统计汇总
        total_count = 0
        critical_count = 0
        warning_count = 0
        normal_count = 0
        
        for stat in stats_results:
            count = stat['count']
            total_count += count
            if stat['alert_level'] == 'critical':
                critical_count = count
            elif stat['alert_level'] == 'warning':
                warning_count = count
            elif stat['alert_level'] == 'normal':
                normal_count = count
        
        # 构建响应数据
        alerts = []
        for row in alerts_results:
            alerts.append({
                'batch_id': row['batch_id'],
                'kpi_name': row['kpi_name'],
                'kpi_value': float(row['current_value']) if row['current_value'] is not None else None,
                'baseline_mean': float(row['baseline_mean']) if row['baseline_mean'] is not None else None,
                'baseline_std': float(row['baseline_std']) if row['baseline_std'] is not None else None,
                'deviation_value': float(row['deviation_value']) if row['deviation_value'] is not None else None,
                'deviation_sigma': float(row['deviation_sigma']) if row['deviation_sigma'] is not None else None,
                'trend_direction': row['trend_direction'],
                'alert_level': row['alert_level'],
                'alert_message': row['alert_message']
            })
        
        return jsonify({
            'code': 0,
            'message': 'success',
            'data': {
                'alerts': alerts,
                'total_count': total_count,
                'critical_count': critical_count,
                'warning_count': warning_count,
                'normal_count': normal_count,
                'entity_id': entity_id,
                'dimension': dimension,
                'pattern_type': pattern_type,
                'kpi_name': kpi_name,
                'limit': limit
            }
        })
        
    except Exception as e:
        logger.error(f"获取异常批次列表失败: {str(e)}")
        return jsonify({
            'code': 500,
            'message': f'获取异常批次列表失败: {str(e)}'
        }), 500