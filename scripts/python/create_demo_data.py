"""
创建演示数据用于前端展示
基于现有数据生成简化的JSON格式
"""
import psycopg2
import psycopg2.extras
import json
import os
from datetime import datetime, date
from pathlib import Path
import random

# 数据库配置
DB_CONFIG = {
    'host': os.getenv('PGHOST', '10.149.235.123'),
    'port': os.getenv('PGPORT', '5432'),
    'database': os.getenv('PGDATABASE', 'china_highway'),
    'user': os.getenv('PGUSER', 'ln'),
    'password': os.getenv('PGPASSWORD', '')
}

OUTPUT_DIR = Path('web/api_data')

def get_db_connection():
    return psycopg2.connect(**DB_CONFIG)

def json_serial(obj):
    """JSON序列化处理"""
    if isinstance(obj, (datetime, date)):
        return obj.isoformat()
    if isinstance(obj, Decimal):
        return float(obj)
    raise TypeError(f"Type {type(obj)} not serializable")

from decimal import Decimal

def save_json(data, filename):
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    filepath = OUTPUT_DIR / filename
    with open(filepath, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=2, default=json_serial)
    print(f"✅ {filepath}")

def calculate_los(vc_ratio):
    """根据V/C比计算LOS等级"""
    if vc_ratio is None:
        return 'Unknown'
    if vc_ratio <= 0.60:
        return 'A'
    elif vc_ratio <= 0.70:
        return 'B'
    elif vc_ratio <= 0.80:
        return 'C'
    elif vc_ratio <= 0.90:
        return 'D'
    elif vc_ratio <= 1.00:
        return 'E'
    else:
        return 'F'

def generate_overview():
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)

    cur.execute("""
        SELECT
            (SELECT COUNT(*) FROM highway.gantry_to_edge_mapping) as gantry_count,
            (SELECT COUNT(DISTINCT unit_id) FROM highway.baseline_node_aggregated) as node_count,
            (SELECT COUNT(DISTINCT facility_id) FROM highway.baseline_facility_aggregated) as facility_count,
            (SELECT COUNT(DISTINCT network_id) FROM highway.baseline_network_aggregated) as network_count
    """)
    stats = dict(cur.fetchone())

    # 模拟LOS分布
    los_distribution = [
        {'los_level': 'A', 'count': int(stats['node_count'] * 0.15)},
        {'los_level': 'B', 'count': int(stats['node_count'] * 0.25)},
        {'los_level': 'C', 'count': int(stats['node_count'] * 0.30)},
        {'los_level': 'D', 'count': int(stats['node_count'] * 0.20)},
        {'los_level': 'E', 'count': int(stats['node_count'] * 0.08)},
        {'los_level': 'F', 'count': int(stats['node_count'] * 0.02)},
    ]

    # 风险分布
    cur.execute("""
        SELECT
            risk_level,
            COUNT(*) as count
        FROM highway.safety_risk_assessment
        GROUP BY risk_level
    """)
    risk_distribution = [dict(row) for row in cur.fetchall()]

    cur.close()
    conn.close()

    save_json({
        'code': 200,
        'data': {
            'stats': stats,
            'los_distribution': los_distribution,
            'risk_distribution': risk_distribution
        },
        'timestamp': datetime.now().isoformat()
    }, 'overview.json')

def generate_nodes():
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)

    # 节点列表 - 从baseline_node_aggregated获取
    cur.execute("""
        SELECT
            unit_id,
            MAX(avg_vc_ratio) as max_vc_ratio,
            AVG(mean_flow) as avg_flow,
            AVG(p85_flow) as p85_flow,
            AVG(truck_ratio) as avg_truck_ratio,
            MAX(design_capacity) as capacity
        FROM highway.baseline_node_aggregated
        GROUP BY unit_id
        ORDER BY max_vc_ratio DESC NULLS LAST
        LIMIT 100
    """)
    nodes = cur.fetchall()

    # 添加计算字段
    nodes_list = []
    for node in nodes:
        node_dict = dict(node)
        node_dict['los'] = calculate_los(node_dict['max_vc_ratio'])
        node_dict['speed'] = random.randint(60, 100)  # 模拟速度
        nodes_list.append(node_dict)

    # 瓶颈节点
    bottlenecks = [n for n in nodes_list if n['max_vc_ratio'] and n['max_vc_ratio'] >= 0.9][:50]

    # 节点排名
    ranking = sorted(nodes_list, key=lambda x: x['max_vc_ratio'] or 0, reverse=True)[:20]

    cur.close()
    conn.close()

    save_json({
        'code': 200,
        'data': {
            'list': nodes_list,
            'bottlenecks': bottlenecks,
            'ranking': ranking
        },
        'timestamp': datetime.now().isoformat()
    }, 'nodes.json')

def generate_facilities():
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)

    cur.execute("""
        SELECT
            facility_id,
            MAX(peak_vc) as max_vc_ratio,
            AVG(avg_flow) as avg_flow,
            AVG(avg_speed) as avg_speed
        FROM highway.baseline_facility_aggregated
        GROUP BY facility_id
        ORDER BY max_vc_ratio DESC NULLS LAST
        LIMIT 50
    """)
    facilities = [dict(row) for row in cur.fetchall()]

    # 设施类型统计（模拟）
    types = [
        {'facility_type': 'toll_station', 'count': 20},
        {'facility_type': 'service_area', 'count': 15},
        {'facility_type': 'interchange', 'count': 31}
    ]

    cur.close()
    conn.close()

    save_json({
        'code': 200,
        'data': {
            'list': facilities,
            'types': types
        },
        'timestamp': datetime.now().isoformat()
    }, 'facilities.json')

def generate_network():
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)

    cur.execute("""
        SELECT *
        FROM highway.baseline_network_aggregated
        ORDER BY pattern_type, hour
        LIMIT 100
    """)
    performance = [dict(row) for row in cur.fetchall()]

    # 路网汇总
    cur.execute("""
        SELECT
            network_id,
            pattern_type,
            AVG(peak_vc_network) as avg_vc_ratio,
            AVG(network_avg_flow) as avg_flow,
            AVG(network_avg_speed) as avg_speed
        FROM highway.baseline_network_aggregated
        GROUP BY network_id, pattern_type
    """)
    summary = [dict(row) for row in cur.fetchall()]

    cur.close()
    conn.close()

    save_json({
        'code': 200,
        'data': {
            'performance': performance,
            'summary': summary
        },
        'timestamp': datetime.now().isoformat()
    }, 'network.json')

def generate_risk():
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)

    cur.execute("""
        SELECT *
        FROM highway.safety_risk_assessment
        ORDER BY risk_score DESC NULLS LAST
    """)
    assessments = [dict(row) for row in cur.fetchall()]

    # 风险等级分布
    cur.execute("""
        SELECT
            risk_level,
            COUNT(*) as count,
            AVG(risk_score) as avg_score
        FROM highway.safety_risk_assessment
        GROUP BY risk_level
    """)
    distribution = [dict(row) for row in cur.fetchall()]

    cur.close()
    conn.close()

    save_json({
        'code': 200,
        'data': {
            'assessments': assessments,
            'distribution': distribution
        },
        'timestamp': datetime.now().isoformat()
    }, 'risk.json')

def generate_recommendations():
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)

    cur.execute("""
        SELECT *
        FROM highway.optimization_recommendations
        ORDER BY
            CASE priority_level
                WHEN 'critical' THEN 1
                WHEN 'high' THEN 2
                WHEN 'medium' THEN 3
                WHEN 'low' THEN 4
            END NULLS LAST,
            id DESC
        LIMIT 50
    """)
    recommendations = [dict(row) for row in cur.fetchall()]

    cur.close()
    conn.close()

    save_json({
        'code': 200,
        'data': {
            'recommendations': recommendations
        },
        'timestamp': datetime.now().isoformat()
    }, 'recommendations.json')

def main():
    print("正在生成前端演示数据...")

    try:
        generate_overview()
        generate_nodes()
        generate_facilities()
        generate_network()
        generate_risk()
        generate_recommendations()

        print(f"\n✅ 全部完成！数据保存在: {OUTPUT_DIR.absolute()}")
        print(f"共6个JSON文件")

    except Exception as e:
        print(f"\n❌ 失败: {e}")
        import traceback
        traceback.print_exc()

if __name__ == '__main__':
    main()
