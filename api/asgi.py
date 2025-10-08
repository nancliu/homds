"""
ASGI 启动入口：用 Uvicorn 启动现有 Flask 应用（通过 WSGI 适配）
"""
import os
from starlette.applications import Starlette
from starlette.middleware.wsgi import WSGIMiddleware

from .app import create_app


def build_asgi_app() -> Starlette:
    config_name = os.getenv('FLASK_ENV', 'development')
    flask_app = create_app(config_name)
    asgi_app = Starlette()
    # 将整个 Flask 应用挂载到根路径
    asgi_app.mount('/', WSGIMiddleware(flask_app))
    return asgi_app


# 供 uvicorn 引用：uvicorn api.asgi:asgi_app --host 0.0.0.0 --port 5000
asgi_app = build_asgi_app()


