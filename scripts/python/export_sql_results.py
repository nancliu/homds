#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
数据导出脚本：
从 PostgreSQL 导出数据为 CSV，并生成概要报告。

符合项目规范：
- env/TOML 统一配置、logging、类型标注、Google docstring、禁止 print。
"""

from __future__ import annotations

import json
import logging
import os
from datetime import datetime
from pathlib import Path
from typing import Any, Dict

import pandas as pd
import psycopg2

from .common.db_config import DbConfig, load_db_config


logger = logging.getLogger(__name__)
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(levelname)s - %(message)s",
)


def connect_to_database(cfg: DbConfig) -> psycopg2.extensions.connection:
    """建立数据库连接。

    Args:
        cfg: 数据库配置。

    Returns:
        psycopg2 连接对象。

    Raises:
        psycopg2.Error: 连接失败时抛出。
    """

    conn = psycopg2.connect(
        host=cfg.host,
        port=cfg.port,
        dbname=cfg.database,
        user=cfg.user,
        password=cfg.password,
    )
    return conn


def export_baseline_data(conn: psycopg2.extensions.connection, output_dir: str) -> pd.DataFrame:
    """导出基准数据。

    Args:
        conn: 数据库连接。
        output_dir: 输出目录。

    Returns:
        导出的DataFrame。
    """
    logger.info("导出基准数据…")
    
    query = """
        SELECT 
            batch_id,
            route_code,
            pattern_type,
            time_period,
            avg_speed,
            avg_volume,
            avg_vc_ratio,
            baseline_los
        FROM highway.baseline_gantry_aggregated
        ORDER BY batch_id, route_code, pattern_type, time_period
        LIMIT 1000
    """
    
    df = pd.read_sql_query(query, conn)
    
    # 保存CSV
    output_file = os.path.join(output_dir, 'baseline_data.csv')
    df.to_csv(output_file, index=False, encoding='utf-8-sig')
    
    logger.info("基准数据已导出: %s (记录数: %d)", output_file, len(df))
    
    return df


def generate_summary_report(df: pd.DataFrame, output_dir: str) -> Dict[str, Any]:
    """生成汇总报告。

    Args:
        df: 导出的数据。
        output_dir: 输出目录。

    Returns:
        报告字典。
    """
    logger.info("生成汇总报告…")
    
    report_dir = os.path.join(output_dir, 'reports')
    os.makedirs(report_dir, exist_ok=True)
    
    # 基础统计
    stats = {
        'total_records': len(df),
        'batch_count': df['batch_id'].nunique(),
        'route_count': df['route_code'].nunique(),
        'pattern_types': df['pattern_type'].value_counts().to_dict(),
        'avg_speed': df['avg_speed'].mean(),
        'avg_volume': df['avg_volume'].mean(),
        'avg_vc_ratio': df['avg_vc_ratio'].mean()
    }
    
    # 报告
    report = {
        'generation_time': datetime.now().isoformat(),
        'data_summary': stats,
        'export_info': {
            'total_records_exported': len(df),
            'output_directory': output_dir
        }
    }
    
    # 保存报告
    report_file = os.path.join(report_dir, 'data_export_report.json')
    with open(report_file, 'w', encoding='utf-8') as f:
        json.dump(report, f, ensure_ascii=False, indent=2)
    
    logger.info("汇总报告已生成: %s", report_file)
    
    return report


def main() -> None:
    """主函数。"""
    # 切换到项目根目录，确保相对路径正确
    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.dirname(script_dir)
    os.chdir(project_root)

    logger.info("开始导出数据…")

    # 创建输出目录
    output_dir = "output/data_export"
    os.makedirs(output_dir, exist_ok=True)

    # 读取配置并连接数据库
    cfg = load_db_config()
    conn = connect_to_database(cfg)

    try:
        df = export_baseline_data(conn, output_dir)
        _ = generate_summary_report(df, output_dir)

        logger.info(
            "导出完成 | 输出目录: %s | 记录数: %d",
            output_dir,
            len(df),
        )
    except Exception as exc:  # noqa: BLE001
        logger.exception("导出过程中发生错误: %s", exc)
        raise
    finally:
        conn.close()


if __name__ == "__main__":
    main()