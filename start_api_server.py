"""
HOMDS API服务启动脚本
解决直接运行api/app.py时的导入问题
"""
import sys
import os

# 添加项目根目录到Python路径
project_root = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, project_root)

# 添加api目录到Python路径
api_dir = os.path.join(project_root, 'api')
sys.path.insert(0, api_dir)

# 导入并运行Flask应用
if __name__ == '__main__':
    from api.app import app
    
    print("=" * 60)
    print("🚀 HOMDS API服务启动中...")
    print("=" * 60)
    print(f"📍 项目根目录: {project_root}")
    print(f"📍 API目录: {api_dir}")
    print(f"🌐 服务地址: http://127.0.0.1:5000")
    print(f"📊 API文档: http://127.0.0.1:5000/api/kpi/batches")
    print("=" * 60)
    print()
    
    # 启动Flask应用
    app.run(
        host='127.0.0.1',
        port=5000,
        debug=True,
        use_reloader=False  # 避免重复启动
    )

