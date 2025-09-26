#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
数据库配置加载工具（env 优先，其次 TOML）。

遵循用户 Python 代码规范：
- 缩进4、UTF-8、snake_case、类型标注、Google 风格 docstring
- 禁止 print，统一 logging
"""

from __future__ import annotations

import logging
import os
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, Optional

try:
    import tomllib  # Python 3.11+
except ModuleNotFoundError:  # Python 3.10
    import tomli as tomllib  # type: ignore


logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class DbConfig:
    """数据库连接配置。

    Attributes:
        host: 数据库主机名。
        port: 端口号。
        database: 数据库名。
        user: 用户名。
        password: 密码。
    """

    host: str
    port: int
    database: str
    user: str
    password: str


def _load_from_env() -> Optional[DbConfig]:
    """从环境变量读取数据库配置。

    Returns:
        读取成功返回 DbConfig，否则返回 None。
    """

    # 仅使用 DB_*
    env_map: Dict[str, Optional[str]] = {
        "host": os.getenv("DB_HOST"),
        "port": os.getenv("DB_PORT"),
        "database": os.getenv("DB_NAME"),
        "user": os.getenv("DB_USER"),
        "password": os.getenv("DB_PASSWORD"),
    }

    if all(env_map.values()):
        try:
            return DbConfig(
                host=str(env_map["host"]),
                port=int(env_map["port"]),
                database=str(env_map["database"]),
                user=str(env_map["user"]),
                password=str(env_map["password"]),
            )
        except Exception as exc:  # noqa: BLE001
            logger.warning("环境变量解析失败，将回退到 TOML: %s", exc)
    return None


def _load_from_toml(project_root: Optional[Path] = None) -> Optional[DbConfig]:
    """从 config/database.toml 读取配置。

    Args:
        project_root: 项目根目录；None 时以当前工作目录为根。

    Returns:
        读取成功返回 DbConfig，否则返回 None。
    """

    root = Path.cwd() if project_root is None else project_root
    toml_path = root / "config" / "database.toml"
    if not toml_path.exists():
        logger.debug("未找到 TOML 配置: %s", toml_path)
        return None

    try:
        with toml_path.open("rb") as f:
            data = tomllib.load(f)
        pg = data.get("postgres", {})
        return DbConfig(
            host=str(pg.get("host")),
            port=int(pg.get("port")),
            database=str(pg.get("database")),
            user=str(pg.get("user")),
            password=str(pg.get("password")),
        )
    except Exception as exc:  # noqa: BLE001
        logger.error("读取 TOML 配置失败: %s", exc)
        return None


def load_db_config(project_root: Optional[Path] = None) -> DbConfig:
    """加载数据库配置（env 优先，再 TOML）。

    Args:
        project_root: 项目根目录。

    Returns:
        DbConfig 实例。

    Raises:
        RuntimeError: 当无法从环境变量或 TOML 读取到完整配置时。
    """

    cfg = _load_from_env()
    if cfg is None:
        cfg = _load_from_toml(project_root=project_root)
    if cfg is None:
        raise RuntimeError(
            "缺少数据库配置，请设置 HOMDS_DB_* 环境变量或填写 config/database.toml"
        )
    return cfg


