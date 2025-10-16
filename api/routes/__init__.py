"""
API路由模块初始化
"""
from flask import Blueprint

# 创建各模块的Blueprint
overview_bp = Blueprint('overview', __name__)
risk_bp = Blueprint('risk', __name__)
recommendations_bp = Blueprint('recommendations', __name__)
trend_bp = Blueprint('trend', __name__)
kpi_bp = Blueprint('kpi', __name__)

# 导入路由处理函数
from . import overview, risk, recommendations, trend, kpi

# 导入KPI分组路由（新增：KPI分组展示功能）
from .kpi_group import kpi_group_bp

def register_routes(app):
    """注册所有路由到Flask应用"""
    prefix = app.config.get('API_PREFIX', '/api')

    app.register_blueprint(overview_bp, url_prefix=f'{prefix}/overview')
    app.register_blueprint(risk_bp, url_prefix=f'{prefix}/risk')
    app.register_blueprint(recommendations_bp, url_prefix=f'{prefix}/recommendations')
    app.register_blueprint(trend_bp, url_prefix=f'{prefix}/trend')
    app.register_blueprint(kpi_bp, url_prefix=f'{prefix}/kpi')
    app.register_blueprint(kpi_group_bp, url_prefix=f'{prefix}/kpi/group')  # 新增：KPI分组API
