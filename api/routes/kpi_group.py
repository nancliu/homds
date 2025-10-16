"""
KPI分组API端点

支持多KPI批量查询和分组展示
根据《KPI趋势分析基准线问题深度分析报告》第5.1节实现

Created: 2025-10-16
Feature: KPI分组展示功能
"""
from flask import request, jsonify, Blueprint
from ..database import get_db
from ..services.baseline_service import fetch_baseline_stats
from ..utils.kpi_groups import (
    get_group_config,
    get_kpi_groups_for_dimension,
    get_kpi_display_name,
    validate_group_dimension_compatibility
)
import logging

logger = logging.getLogger(__name__)

# 创建蓝图
kpi_group_bp = Blueprint('kpi_group', __name__)


@kpi_group_bp.route('/groups', methods=['GET'])
def get_available_groups():
    """
    获取可用的KPI分组列表

    Query Parameters:
        dimension (optional): 维度名称，如果提供则只返回适用于该维度的分组

    Returns:
        JSON: 可用分组列表
    """
    try:
        dimension = request.args.get('dimension')

        if dimension:
            groups = get_kpi_groups_for_dimension(dimension)
            return jsonify({
                'code': 0,
                'message': 'success',
                'data': {
                    'dimension': dimension,
                    'groups': groups
                }
            })
        else:
            # 返回所有分组
            from ..utils.kpi_groups import KPI_GROUPS
            all_groups = []
            for group_id, group_config in KPI_GROUPS.items():
                all_groups.append({
                    'id': group_id,
                    'name': group_config['name'],
                    'icon': group_config['icon'],
                    'kpis': group_config['kpis'],
                    'description': group_config['description'],
                    'applicable_dimensions': group_config['applicable_dimensions']
                })

            return jsonify({
                'code': 0,
                'message': 'success',
                'data': {
                    'groups': all_groups
                }
            })

    except Exception as e:
        logger.error(f"获取KPI分组列表失败: {e}")
        return jsonify({
            'code': 500,
            'message': f'获取KPI分组列表失败: {str(e)}'
        }), 500


@kpi_group_bp.route('/trend', methods=['GET'])
def get_group_trend():
    """
    获取KPI分组的趋势数据（支持多KPI批量查询）

    Query Parameters:
        entity_id (required): 实体ID
        dimension (required): 维度名称（gantry, od, tollsquare_on, tollsquare_off）
        pattern_type (required): 模式类型（workday, weekend, holiday_free, holiday_nofree）
        group_id (required): KPI分组ID（flow, speed, time, capacity, congestion, quality）
        limit (optional): 返回批次数量限制，默认16

    Returns:
        JSON: 包含多个KPI的趋势数据和各自基准线
    """
    try:
        # 参数验证
        entity_id = request.args.get('entity_id')
        dimension = request.args.get('dimension')
        pattern_type = request.args.get('pattern_type')
        group_id = request.args.get('group_id')
        limit = int(request.args.get('limit', 16))

        if not all([entity_id, dimension, pattern_type, group_id]):
            return jsonify({
                'code': 400,
                'message': '缺少必需参数: entity_id, dimension, pattern_type, group_id'
            }), 400

        # 验证分组和维度兼容性
        is_valid, error_msg = validate_group_dimension_compatibility(group_id, dimension)
        if not is_valid:
            return jsonify({
                'code': 400,
                'message': error_msg
            }), 400

        # 获取分组配置
        group_config = get_group_config(group_id)
        kpis = group_config['kpis']

        # 查询数据库获取每个KPI的趋势数据
        db = get_db()
        result_data = {
            'entity_id': entity_id,
            'dimension': dimension,
            'pattern_type': pattern_type,
            'group_id': group_id,
            'group_name': group_config['name'],
            'group_config': {
                'chart_type': group_config['chart_type'],
                'shared_y_axis': group_config['shared_y_axis'],
                'y_axis_unit': group_config['y_axis_unit'],
                'colors': group_config['colors']
            },
            'kpis': []
        }

        # 对每个KPI查询趋势数据
        for idx, kpi_name in enumerate(kpis):
            try:
                # 查询趋势数据（使用具体的KPI列名）
                trend_query = f"""
                    SELECT
                        batch_id,
                        {kpi_name} as kpi_value,
                        sample_count,
                        data_completeness
                    FROM highway.batch_kpi_summary
                    WHERE entity_id = %s
                      AND dimension = %s
                      AND pattern_type = %s
                      AND {kpi_name} IS NOT NULL
                    ORDER BY batch_id DESC
                    LIMIT %s
                """

                trend_results = db.execute_query(
                    trend_query,
                    (entity_id, dimension, pattern_type, limit)
                )

                # 反转顺序（从旧到新）
                trend_results = list(reversed(trend_results))

                # 获取该KPI的基准线
                baseline = fetch_baseline_stats(
                    entity_id=entity_id,
                    dimension=dimension,
                    pattern_type=pattern_type,
                    kpi_name=kpi_name
                )

                # 组装KPI数据
                kpi_data = {
                    'kpi_name': kpi_name,
                    'kpi_display_name': get_kpi_display_name(kpi_name),
                    'color': group_config['colors'][idx] if idx < len(group_config['colors']) else '#667eea',
                    'trend_data': [
                        {
                            'batch_id': row['batch_id'],
                            'kpi_value': float(row['kpi_value']) if row['kpi_value'] is not None else None,
                            'sample_count': row['sample_count'],
                            'data_completeness': float(row['data_completeness']) if row['data_completeness'] else None
                        }
                        for row in trend_results
                    ],
                    'baseline': {
                        'baseline_mean': float(baseline['baseline_mean']) if baseline.get('baseline_mean') is not None else None,
                        'baseline_std': float(baseline['baseline_std']) if baseline.get('baseline_std') is not None else None,
                        'upper_threshold': float(baseline['upper_threshold']) if baseline.get('upper_threshold') is not None else None,
                        'lower_threshold': float(baseline['lower_threshold']) if baseline.get('lower_threshold') is not None else None,
                        'batch_count': baseline.get('batch_count'),
                        'data_available': baseline.get('data_available'),
                        'baseline_type': baseline.get('baseline_type'),
                        'is_temporary_baseline': baseline.get('is_temporary_baseline', False)
                    }
                }

                result_data['kpis'].append(kpi_data)

            except Exception as kpi_error:
                logger.warning(f"查询KPI {kpi_name} 失败: {kpi_error}")
                # 即使单个KPI失败，也继续处理其他KPI
                result_data['kpis'].append({
                    'kpi_name': kpi_name,
                    'kpi_display_name': get_kpi_display_name(kpi_name),
                    'color': group_config['colors'][idx] if idx < len(group_config['colors']) else '#667eea',
                    'trend_data': [],
                    'baseline': {
                        'data_available': False,
                        'baseline_type': 'error',
                        'message': str(kpi_error)
                    },
                    'error': str(kpi_error)
                })

        return jsonify({
            'code': 0,
            'message': 'success',
            'data': result_data
        })

    except Exception as e:
        logger.error(f"获取KPI分组趋势数据失败: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({
            'code': 500,
            'message': f'获取KPI分组趋势数据失败: {str(e)}'
        }), 500


# 导出蓝图
__all__ = ['kpi_group_bp']
