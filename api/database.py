"""
G4202 HOMDS 数据库连接模块
"""
import os
import psycopg2
import psycopg2.extras
from contextlib import contextmanager
from typing import List, Dict, Any, Optional
import logging

logger = logging.getLogger(__name__)

class Database:
    """数据库连接类"""

    def __init__(self, config):
        self.config = config
        self.connection = None

    def connect(self):
        """建立数据库连接"""
        try:
            # 从环境变量读取数据库配置
            host = os.environ.get('PGHOST') or os.environ.get('DB_HOST') or 'localhost'
            port = os.environ.get('PGPORT') or os.environ.get('DB_PORT') or '5432'
            database = os.environ.get('PGDATABASE') or os.environ.get('DB_NAME') or 'sdzg'
            user = os.environ.get('PGUSER') or os.environ.get('DB_USER') or 'postgres'
            password = os.environ.get('PGPASSWORD') or os.environ.get('DB_PASSWORD') or 'postgres'
            
            self.connection = psycopg2.connect(
                host=host,
                port=port,
                database=database,
                user=user,
                password=password
            )
            logger.info(f"数据库连接成功: {database}")
            return self.connection
        except Exception as e:
            logger.error(f"数据库连接失败: {e}")
            raise

    def close(self):
        """关闭数据库连接"""
        if self.connection:
            self.connection.close()
            logger.info("数据库连接已关闭")

    @contextmanager
    def get_cursor(self):
        """获取数据库游标（上下文管理器）"""
        # Always check connection status and reconnect if needed
        if not self.connection or self.connection.closed:
            logger.info("数据库连接已关闭，正在重新连接...")
            self.connect()

        # Test connection with a ping
        try:
            cursor_test = self.connection.cursor()
            cursor_test.execute("SELECT 1")
            cursor_test.close()
        except Exception as e:
            logger.warning(f"数据库连接测试失败: {e}，正在重新连接...")
            try:
                self.connection.close()
            except:
                pass
            self.connect()

        cursor = self.connection.cursor(cursor_factory=psycopg2.extras.RealDictCursor)
        try:
            yield cursor
            self.connection.commit()
        except Exception as e:
            self.connection.rollback()
            logger.error(f"数据库操作失败: {e}")
            raise
        finally:
            cursor.close()

    def execute_query(self, query: str, params: tuple = None) -> List[Dict[str, Any]]:
        """执行查询并返回结果"""
        with self.get_cursor() as cursor:
            cursor.execute(query, params)
            return cursor.fetchall()

    def execute_one(self, query: str, params: tuple = None) -> Optional[Dict[str, Any]]:
        """执行查询并返回单条结果"""
        with self.get_cursor() as cursor:
            cursor.execute(query, params)
            return cursor.fetchone()

    def execute_function(self, function_name: str, params: tuple = None) -> List[Dict[str, Any]]:
        """调用PostgreSQL函数"""
        placeholders = ', '.join(['%s'] * len(params)) if params else ''
        query = f"SELECT * FROM {function_name}({placeholders})"
        return self.execute_query(query, params)

    def execute_insert(self, query: str, params: tuple = None) -> int:
        """执行插入操作并返回插入的ID"""
        with self.get_cursor() as cursor:
            cursor.execute(query, params)
            if cursor.rowcount > 0:
                return cursor.fetchone()['id'] if cursor.description else cursor.rowcount
            return 0

    def execute_update(self, query: str, params: tuple = None) -> int:
        """执行更新操作并返回影响的行数"""
        with self.get_cursor() as cursor:
            cursor.execute(query, params)
            return cursor.rowcount

# 全局数据库实例
db_instance = None

def init_db(config):
    """初始化数据库连接"""
    global db_instance
    db_instance = Database(config)
    db_instance.connect()
    return db_instance

def get_db() -> Database:
    """获取数据库实例"""
    if db_instance is None:
        # 尝试重新初始化数据库
        try:
            from .config import config
            init_db(config['default'])
        except Exception as e:
            raise RuntimeError(f"数据库未初始化且无法重新连接: {e}")
    return db_instance
