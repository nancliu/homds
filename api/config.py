"""
G4202 HOMDS API 配置文件
"""
import os
from datetime import timedelta

class Config:
    """基础配置"""
    # Flask配置
    SECRET_KEY = os.environ.get('SECRET_KEY') or 'g4202-homds-secret-key-2025'

    # 数据库配置
    DB_HOST = os.environ.get('PGHOST') or os.environ.get('DB_HOST') or 'localhost'
    DB_PORT = os.environ.get('PGPORT') or os.environ.get('DB_PORT') or '5432'
    DB_NAME = os.environ.get('PGDATABASE') or os.environ.get('DB_NAME') or 'china_highway'
    DB_USER = os.environ.get('PGUSER') or os.environ.get('DB_USER') or 'postgres'
    DB_PASSWORD = os.environ.get('PGPASSWORD') or os.environ.get('DB_PASSWORD') or 'postgres'

    # 数据库连接字符串
    DATABASE_URI = f"postgresql://{DB_USER}:{DB_PASSWORD}@{DB_HOST}:{DB_PORT}/{DB_NAME}"

    # CORS配置
    CORS_ORIGINS = ['http://localhost:5000', 'http://127.0.0.1:5000', 'http://127.0.0.1:5500', 'http://localhost:5500', 'http://127.0.0.1:8080', 'http://localhost:8080', 'file://']

    # API配置
    API_PREFIX = '/api'
    API_VERSION = 'v1'

    # 分页配置
    DEFAULT_PAGE_SIZE = 20
    MAX_PAGE_SIZE = 100

    # 缓存配置
    CACHE_TIMEOUT = timedelta(minutes=5)

    # 日志配置
    LOG_LEVEL = 'INFO'
    LOG_FORMAT = '%(asctime)s - %(name)s - %(levelname)s - %(message)s'

class DevelopmentConfig(Config):
    """开发环境配置"""
    DEBUG = True
    TESTING = False

class ProductionConfig(Config):
    """生产环境配置"""
    DEBUG = False
    TESTING = False

class TestingConfig(Config):
    """测试环境配置"""
    DEBUG = True
    TESTING = True

# 配置字典
config = {
    'development': DevelopmentConfig,
    'production': ProductionConfig,
    'testing': TestingConfig,
    'default': DevelopmentConfig
}
