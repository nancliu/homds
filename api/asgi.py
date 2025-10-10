"""
ASGI 启动入口：用 Uvicorn 启动现有 Flask 应用（通过 WSGI 适配）
支持开发环境和生产环境的配置优化
"""
import os
import logging
from starlette.applications import Starlette
from starlette.middleware.wsgi import WSGIMiddleware
from starlette.middleware.base import BaseHTTPMiddleware

from .app import create_app


class LoggingMiddleware(BaseHTTPMiddleware):
    """开发环境请求日志中间件"""

    async def dispatch(self, request, call_next):
        # 只在开发环境下记录详细的请求日志
        if os.getenv('FLASK_ENV') == 'development':
            logging.info(f"Request: {request.method} {request.url}")
        response = await call_next(request)
        return response


def build_asgi_app() -> Starlette:
    """构建ASGI应用"""
    config_name = os.getenv('FLASK_ENV', 'development')
    flask_app = create_app(config_name)

    # 创建Starlette应用
    asgi_app = Starlette(debug=(config_name == 'development'))

    # 添加日志中间件（仅开发环境）
    if config_name == 'development':
        asgi_app.add_middleware(LoggingMiddleware)

    # 将整个 Flask 应用挂载到根路径
    asgi_app.mount('/', WSGIMiddleware(flask_app))

    return asgi_app


# 供 uvicorn 引用：uvicorn api.asgi:asgi_app --host 0.0.0.0 --port 5000
asgi_app = build_asgi_app()


