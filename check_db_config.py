#!/usr/bin/env python3
"""
数据库连接配置检查脚本
检查系统环境变量和数据库连接配置
"""

import os
import sys

def check_env_vars():
    """检查环境变量配置"""
    print("🔍 检查数据库环境变量配置...")

    # PostgreSQL标准环境变量
    pg_vars = {
        'PGHOST': os.environ.get('PGHOST', 'localhost'),
        'PGPORT': os.environ.get('PGPORT', '5432'),
        'PGDATABASE': os.environ.get('PGDATABASE', 'china_highway'),
        'PGUSER': os.environ.get('PGUSER', 'postgres'),
        'PGPASSWORD': os.environ.get('PGPASSWORD', 'postgres')
    }

    # 通用环境变量
    db_vars = {
        'DB_HOST': os.environ.get('DB_HOST', 'localhost'),
        'DB_PORT': os.environ.get('DB_PORT', '5432'),
        'DB_NAME': os.environ.get('DB_NAME', 'china_highway'),
        'DB_USER': os.environ.get('DB_USER', 'postgres'),
        'DB_PASSWORD': os.environ.get('DB_PASSWORD', 'postgres')
    }

    print("\n📋 当前环境变量配置:")
    print("PostgreSQL标准变量:")
    for key, value in pg_vars.items():
        if key == 'PGPASSWORD' and value != 'postgres':
            print(f"  {key} = [已设置，非默认值]")
        else:
            print(f"  {key} = {value}")

    print("\n通用变量:")
    for key, value in db_vars.items():
        if key == 'DB_PASSWORD' and value != 'postgres':
            print(f"  {key} = [已设置，非默认值]")
        else:
            print(f"  {key} = {value}")

    # 确定最终使用的连接参数
    final_config = {}
    for key in ['HOST', 'PORT', 'DATABASE', 'USER', 'PASSWORD']:
        pg_key = f'PG{key}'
        db_key = f'DB_{key}'

        if os.environ.get(pg_key):
            final_config[key.lower()] = os.environ.get(pg_key)
        elif os.environ.get(db_key):
            final_config[key.lower()] = os.environ.get(db_key)
        else:
            # 使用默认值
            defaults = {
                'host': 'localhost',
                'port': '5432',
                'database': 'china_highway',
                'user': 'postgres',
                'password': 'postgres'
            }
            final_config[key.lower()] = defaults[key.lower()]

    print("\n🎯 最终使用的连接参数:")
    for key, value in final_config.items():
        if key == 'password' and value != 'postgres':
            print(f"  {key} = [已设置，非默认值]")
        else:
            print(f"  {key} = {value}")

    return final_config

def check_database_connection(config):
    """检查数据库连接"""
    print("\n🔗 测试数据库连接...")

    try:
        import psycopg2

        conn = psycopg2.connect(
            host=config['host'],
            port=config['port'],
            database=config['database'],
            user=config['user'],
            password=config['password']
        )

        print("✅ 数据库连接成功!")

        # 测试查询
        cur = conn.cursor()
        cur.execute("SELECT version()")
        version = cur.fetchone()[0]
        print(f"📊 数据库版本: {version}")

        # 检查KPI数据表
        cur.execute("""
            SELECT
                dimension,
                COUNT(*) as record_count,
                COUNT(CASE WHEN free_flow_speed IS NOT NULL AND free_flow_speed > 0 THEN 1 END) as valid_speed_count,
                COUNT(CASE WHEN flow_p85 IS NOT NULL AND flow_p85 > 0 THEN 1 END) as valid_flow_count
            FROM highway.batch_kpi_summary
            GROUP BY dimension
            ORDER BY dimension
        """)

        results = cur.fetchall()
        if results:
            print("\n📈 KPI数据统计:")
            for row in results:
                print(f"  {row[0]}: {row[1]} 条记录 (速度有效: {row[2]}, 流量有效: {row[3]})")
        else:
            print("\n⚠️  警告: highway.batch_kpi_summary 表为空")

        cur.close()
        conn.close()

        return True

    except ImportError:
        print("❌ 错误: 未安装 psycopg2 库")
        print("请安装: pip install psycopg2-binary")
        return False

    except psycopg2.OperationalError as e:
        print(f"❌ 数据库连接失败: {e}")
        print("\n请检查:")
        print(f"1. PostgreSQL 服务是否运行 (主机: {config['host']}, 端口: {config['port']})")
        print(f"2. 数据库 '{config['database']}' 是否存在")
        print(f"3. 用户 '{config['user']}' 和密码是否正确")
        print("4. 网络连接是否正常")
        return False

    except Exception as e:
        print(f"❌ 数据库查询失败: {e}")
        return False

def check_api_endpoints():
    """检查API端点"""
    print("\n🌐 检查API端点...")

    import requests

    base_url = "http://127.0.0.1:5000"

    # 测试健康检查端点
    try:
        response = requests.get(f"{base_url}/health", timeout=5)
        if response.status_code == 200:
            data = response.json()
            print(f"✅ 健康检查端点正常: {data.get('status', 'unknown')}")
        else:
            print(f"❌ 健康检查端点异常: HTTP {response.status_code}")
    except Exception as e:
        print(f"❌ 健康检查端点不可访问: {e}")

    # 测试KPI仪表板端点
    try:
        response = requests.get(f"{base_url}/api/kpi/dashboard?dimension=gantry&pattern_type=workday&limit=1", timeout=10)
        if response.status_code == 200:
            data = response.json()
            if data.get('code') == 0:
                kpi_count = len(data.get('data', {}).get('kpi_data', []))
                print(f"✅ KPI仪表板端点正常: 返回 {kpi_count} 条记录")
            else:
                print(f"❌ KPI仪表板端点返回错误: {data.get('message', 'unknown error')}")
        else:
            print(f"❌ KPI仪表板端点异常: HTTP {response.status_code}")
    except Exception as e:
        print(f"❌ KPI仪表板端点不可访问: {e}")

if __name__ == "__main__":
    print("🚀 HOMDS 数据库连接配置检查工具")
    print("=" * 50)

    # 检查环境变量
    config = check_env_vars()

    # 检查数据库连接
    db_ok = check_database_connection(config)

    # 检查API端点（仅在数据库连接成功时）
    if db_ok:
        check_api_endpoints()

    print("\n" + "=" * 50)
    if db_ok:
        print("✅ 配置检查完成，一切正常!")
    else:
        print("❌ 配置检查发现问题，请修复后再试")

    sys.exit(0 if db_ok else 1)
