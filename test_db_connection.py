#!/usr/bin/env python3
"""
数据库连接测试脚本
用于验证数据库连接配置是否正确
"""

import os
import sys
import psycopg2

def test_db_connection():
    """测试数据库连接"""

    # 从环境变量获取数据库配置
    host = os.environ.get('PGHOST') or os.environ.get('DB_HOST') or 'localhost'
    port = os.environ.get('PGPORT') or os.environ.get('DB_PORT') or '5432'
    database = os.environ.get('PGDATABASE') or os.environ.get('DB_NAME') or 'china_highway'
    user = os.environ.get('PGUSER') or os.environ.get('DB_USER') or 'postgres'
    password = os.environ.get('PGPASSWORD') or os.environ.get('DB_PASSWORD') or 'postgres'

    print(f"尝试连接数据库: {host}:{port}/{database}")
    print(f"用户名: {user}")

    try:
        # 尝试连接数据库
        conn = psycopg2.connect(
            host=host,
            port=port,
            database=database,
            user=user,
            password=password
        )

        print("✅ 数据库连接成功!")

        # 测试查询
        cur = conn.cursor()
        cur.execute("SELECT version()")
        version = cur.fetchone()[0]
        print(f"数据库版本: {version}")

        # 检查是否有KPI数据
        cur.execute("""
            SELECT
                dimension,
                COUNT(*) as record_count
            FROM highway.batch_kpi_summary
            GROUP BY dimension
            ORDER BY dimension
        """)

        results = cur.fetchall()
        if results:
            print("\n📊 KPI数据统计:")
            for row in results:
                print(f"  {row[0]}: {row[1]} 条记录")
        else:
            print("\n⚠️  警告: highway.batch_kpi_summary 表为空")

        cur.close()
        conn.close()

    except psycopg2.OperationalError as e:
        print(f"❌ 数据库连接失败: {e}")
        print("\n请检查:")
        print("1. PostgreSQL 服务是否运行")
        print("2. 数据库是否存在")
        print("3. 用户名和密码是否正确")
        print("4. 网络连接是否正常")
        return False

    except Exception as e:
        print(f"❌ 数据库查询失败: {e}")
        return False

    return True

if __name__ == "__main__":
    success = test_db_connection()
    sys.exit(0 if success else 1)
