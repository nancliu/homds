#!/usr/bin/env python3
"""
API服务器测试脚本
"""
import sys
import os

# 添加项目根目录到Python路径
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

try:
    print("正在导入API模块...")
    from api.app import app
    print("✓ API模块导入成功")
    
    print("正在启动API服务器...")
    print("服务器地址: http://127.0.0.1:5000")
    print("按 Ctrl+C 停止服务器")
    
    app.run(host='127.0.0.1', port=5000, debug=True)
    
except ImportError as e:
    print(f"✗ 导入错误: {e}")
    print("请检查依赖是否已安装:")
    print("pip install Flask Flask-CORS psycopg2-binary")
    sys.exit(1)
    
except Exception as e:
    print(f"✗ 启动错误: {e}")
    sys.exit(1)
