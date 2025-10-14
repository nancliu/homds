"""
G4202 HOMDS API 主应用
"""
from flask import Flask, jsonify
from flask_cors import CORS
import logging
import os

try:
    from .config import config
    from .database import init_db
    from .routes import register_routes
except ImportError:
    # 处理直接运行时的导入问题
    import sys
    import os
    sys.path.append(os.path.dirname(os.path.abspath(__file__)))
    from config import config
    from database import init_db
    from routes import register_routes

# 配置结构化日志 (NFR-011: Observability)
# JSON格式输出: timestamp/level/component/message/context
import json
from datetime import datetime, timezone

class StructuredFormatter(logging.Formatter):
    """
    Structured JSON formatter for logging.
    Outputs: {"timestamp": "...", "level": "...", "component": "...", "message": "...", "context": {...}}
    """
    def format(self, record):
        log_data = {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "level": record.levelname,
            "component": record.name,
            "message": record.getMessage(),
        }

        # Add context if available
        if hasattr(record, 'context'):
            log_data["context"] = record.context

        # Add exception info if present
        if record.exc_info:
            log_data["exception"] = self.formatException(record.exc_info)

        return json.dumps(log_data, ensure_ascii=False)

# Configure structured logging
handler = logging.StreamHandler()
handler.setFormatter(StructuredFormatter())

logging.basicConfig(
    level=logging.INFO,
    handlers=[handler]
)
logger = logging.getLogger(__name__)

def create_app(config_name='default'):
    """创建Flask应用"""
    app = Flask(__name__, static_folder='../web', static_url_path='/web')

    # 加载配置
    app.config.from_object(config[config_name])

    # 配置CORS（更宽泛，便于迁移与跨域访问）
    CORS(
        app,
        resources={r"/api/*": {"origins": "*"}},
        methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["*"],
        expose_headers=["Content-Type", "Authorization"],
        max_age=86400,  # 预检缓存1天
        supports_credentials=False,
        send_wildcard=True
    )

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
                'risk': '/api/risk',
                'recommendations': '/api/recommendations',
                'trend': '/api/trend',
                'kpi': '/api/kpi'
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

# 创建默认应用实例
env = os.getenv('FLASK_ENV', 'development')
app = create_app(env)

if __name__ == '__main__':
    # 运行应用
    port = int(os.getenv('PORT', 5000))
    app.run(
        host='0.0.0.0',
        port=port,
        debug=app.config['DEBUG']
    )
