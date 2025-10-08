"""
API路由模块初始化
"""
from flask import Blueprint

# 创建各模块的Blueprint
overview_bp = Blueprint('overview', __name__)
nodes_bp = Blueprint('nodes', __name__)
facilities_bp = Blueprint('facilities', __name__)
network_bp = Blueprint('network', __name__)
risk_bp = Blueprint('risk', __name__)
recommendations_bp = Blueprint('recommendations', __name__)
trend_bp = Blueprint('trend', __name__)

# 导入路由处理函数
from . import overview, nodes, facilities, network, risk, recommendations, trend

def register_routes(app):
    """注册所有路由到Flask应用"""
    prefix = app.config.get('API_PREFIX', '/api')

    app.register_blueprint(overview_bp, url_prefix=f'{prefix}/overview')
    app.register_blueprint(nodes_bp, url_prefix=f'{prefix}/nodes')
    app.register_blueprint(facilities_bp, url_prefix=f'{prefix}/facilities')
    app.register_blueprint(network_bp, url_prefix=f'{prefix}/network')
    app.register_blueprint(risk_bp, url_prefix=f'{prefix}/risk')
    app.register_blueprint(recommendations_bp, url_prefix=f'{prefix}/recommendations')
    app.register_blueprint(trend_bp, url_prefix=f'{prefix}/trend')
