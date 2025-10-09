"""
生成前端所需的API数据（JSON文件）
当Flask API不可用时，使用此脚本直接从数据库生成静态JSON数据
"""
import psycopg2
import psycopg2.extras
import json
import os
from datetime import datetime, date
from pathlib import Path

# 数据库配置（从环境变量读取，或使用默认值）
import os
DB_CONFIG = {
    'host': os.getenv('PGHOST', '10.149.235.123'),
    'port': os.getenv('PGPORT', '5432'),
    'database': os.getenv('PGDATABASE', 'china_highway'),
    'user': os.getenv('PGUSER', 'ln'),
    'password': os.getenv('PGPASSWORD', '')
}

# 输出目录
OUTPUT_DIR = Path('web/api_data')

def get_db_connection():
    """获取数据库连接"""
    return psycopg2.connect(**DB_CONFIG)

def json_serial(obj):
    """JSON序列化日期和datetime对象"""
    if isinstance(obj, (datetime, date)):
        return obj.isoformat()
    raise TypeError(f"Type {type(obj)} not serializable")

def save_json(data, filename):
    """保存数据为JSON文件"""
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    filepath = OUTPUT_DIR / filename
    with open(filepath, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=2, default=json_serial)
    print(f"✅ 已生成: {filepath}")

def generate_overview_data():
    """生成系统概览数据"""
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)

    # 统计数据
    cur.execute("""
        SELECT
            (SELECT COUNT(*) FROM highway.baseline_gantry_aggregated) as gantry_count,
            (SELECT COUNT(DISTINCT batch_id) FROM highway.baseline_gantry_aggregated) as batch_count,
            (SELECT COUNT(DISTINCT route_code) FROM highway.baseline_gantry_aggregated) as route_count,
            CURRENT_TIMESTAMP as last_update
    """)
    stats = cur.fetchone()

    # LOS分布
    cur.execute("""
        SELECT
            baseline_los as los_level,
            COUNT(*) as count
        FROM highway.baseline_node_aggregated
        WHERE baseline_los IS NOT NULL
        GROUP BY baseline_los
        ORDER BY baseline_los
    """)
    los_distribution = cur.fetchall()

    # 风险分布
    cur.execute("""
        SELECT
            risk_level,
            COUNT(*) as count
        FROM highway.safety_risk_assessment
        GROUP BY risk_level
    """)
    risk_distribution = cur.fetchall()

    cur.close()
    conn.close()

    data = {
        'code': 200,
        'message': 'success',
        'data': {
            'stats': dict(stats),
            'los_distribution': [dict(row) for row in los_distribution],
            'risk_distribution': [dict(row) for row in risk_distribution]
        },
        'timestamp': datetime.now().isoformat()
    }

    save_json(data, 'overview.json')

def generate_risk_data():
    """生成风险评估数据"""
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)

    # 风险评估列表
    cur.execute("""
        SELECT *
        FROM highway.safety_risk_assessment
        ORDER BY risk_score DESC
    """)
    risk_assessments = cur.fetchall()

    # 风险等级分布
    cur.execute("""
        SELECT
            risk_level,
            COUNT(*) as count,
            AVG(risk_score) as avg_score
        FROM highway.safety_risk_assessment
        GROUP BY risk_level
    """)
    risk_distribution = cur.fetchall()

    cur.close()
    conn.close()

    data = {
        'code': 200,
        'message': 'success',
        'data': {
            'assessments': [dict(row) for row in risk_assessments],
            'distribution': [dict(row) for row in risk_distribution]
        },
        'timestamp': datetime.now().isoformat()
    }

    save_json(data, 'risk.json')

def generate_recommendations_data():
    """生成优化建议数据"""
    conn = get_db_connection()
    cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)

    # 优化建议列表
    cur.execute("""
        SELECT *
        FROM highway.optimization_recommendations
        ORDER BY
            CASE priority_level
                WHEN 'critical' THEN 1
                WHEN 'high' THEN 2
                WHEN 'medium' THEN 3
                WHEN 'low' THEN 4
            END,
            created_at DESC
        LIMIT 50
    """)
    recommendations = cur.fetchall()

    cur.close()
    conn.close()

    data = {
        'code': 200,
        'message': 'success',
        'data': {
            'recommendations': [dict(row) for row in recommendations]
        },
        'timestamp': datetime.now().isoformat()
    }

    save_json(data, 'recommendations.json')

def main():
    """生成所有API数据"""
    print("开始生成API数据文件...")

    try:
        generate_overview_data()
        generate_risk_data()
        generate_recommendations_data()

        print(f"\n✅ 所有API数据已生成到: {OUTPUT_DIR.absolute()}")
        print(f"共生成 3 个JSON文件")

    except Exception as e:
        print(f"\n❌ 生成失败: {e}")
        import traceback
        traceback.print_exc()

if __name__ == '__main__':
    main()
