"""
G4202 HOMDS API 主应用
"""
from flask import Flask, jsonify
from flask_cors import CORS
import logging
import os

from .config import config
from .database import init_db
from .routes import register_routes

# 修改 api/app.py 的导入
from .config import config  # 相对导入
from .database import init_db
from .routes import register_routes

# 配置日志
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

def create_app(config_name='default'):
    """创建Flask应用"""
    app = Flask(__name__)

    # 加载配置
    app.config.from_object(config[config_name])

    # 配置CORS
    CORS(app, resources={
        r"/api/*": {
            "origins": app.config['CORS_ORIGINS'],            
            "methods": ["GET", "POST", "PUT", "PATCH", "DELETE"],
            "allow_headers": ["Content-Type"]
        }
    })

    # 初始化数据库
    try:
        init_db(app.config)
        logger.info("数据库初始化成功")
    except Exception as e:
        logger.warning(f"数据库初始化失败: {e}")
        logger.warning("API 将在无数据库模式下运行，部分功能可能不可用")

    # 注册路由
    register_routes(app)
    logger.info("API路由注册成功")

    # 健康检查端点
    @app.route('/health', methods=['GET'])
    def health_check():
        return jsonify({
            'status': 'healthy',
            'service': 'G4202 HOMDS API',
            'version': '1.0.0'
        })

    # 根路径
    @app.route('/', methods=['GET'])
    def index():
        return jsonify({
            'service': 'G4202 HOMDS API',
            'version': '1.0.0',
            'endpoints': {
                'overview': '/api/overview',
                'nodes': '/api/nodes',
                'facilities': '/api/facilities',
                'network': '/api/network',
                'risk': '/api/risk',
                'recommendations': '/api/recommendations'
            }
        })

    # 全局错误处理
    @app.errorhandler(404)
    def not_found(error):
        return jsonify({
            'code': 404,
            'message': 'Resource not found',
            'error': str(error)
        }), 404

    @app.errorhandler(500)
    def internal_error(error):
        return jsonify({
            'code': 500,
            'message': 'Internal server error',
            'error': str(error)
        }), 500

    logger.info(f"Flask应用创建成功 (配置: {config_name})")
    return app

if __name__ == '__main__':
    # 获取配置环境
    env = os.getenv('FLASK_ENV', 'development')
    app = create_app(env)

    # 运行应用
    port = int(os.getenv('PORT', 5000))
    app.run(
        host='0.0.0.0',
        port=port,
        debug=app.config['DEBUG']
    )
