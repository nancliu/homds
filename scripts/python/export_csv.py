#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
使用 psql \copy 导出 result.* 表为 CSV（读取 env/TOML 配置）。
"""

from __future__ import annotations

import json
import logging
import os
import subprocess
from pathlib import Path
from typing import Iterable, List

from .common.db_config import load_db_config


logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler('output/08_deep_analysis/logs/export_data_simple.log', encoding='utf-8')
    ]
)
logger = logging.getLogger(__name__)


def export_table_to_csv(schema_table: str, output_file: Path) -> bool:
    """使用 psql 导出表数据到 CSV。

    Args:
        schema_table: 形如 "result.table"。
        output_file: 输出 CSV 路径。
    """
    cfg = load_db_config()
    env = os.environ.copy()
    env['PGPASSWORD'] = cfg.password

    cmd: List[str] = [
        'psql',
        '-h', cfg.host,
        '-p', str(cfg.port),
        '-U', cfg.user,
        '-d', cfg.database,
        '--set=ON_ERROR_STOP=1',
        '-P', 'pager=off',
        '-c', f"\\copy (SELECT * FROM {schema_table}) TO '{output_file.as_posix()}' WITH CSV HEADER"
    ]

    try:
        result = subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', env=env)
        if result.returncode == 0:
            logger.info("✓ 导出成功 %s -> %s", schema_table, output_file)
            return True
        logger.error("✗ 导出失败 %s: %s", schema_table, result.stderr)
        return False
    except Exception as exc:  # noqa: BLE001
        logger.exception("✗ 导出异常 %s: %s", schema_table, exc)
        return False


def export_many(tables: Iterable[str], out_dir: Path) -> int:
    """批量导出表。

    Args:
        tables: 表名集合（不含 schema）。
        out_dir: 输出目录。

    Returns:
        成功导出数量。
    """
    out_dir.mkdir(parents=True, exist_ok=True)
    success = 0
    for name in tables:
        if export_table_to_csv(f"result.{name}", out_dir / f"{name}.csv"):
            success += 1
    return success


def main() -> None:
    logger.info("开始导出第五阶段分析结果…")

    output_dir = Path('output/08_deep_analysis/data')
    tables_to_export = [
        'node_performance_analysis',
        'facility_performance_analysis',
        'network_performance_analysis',
        'critical_bottlenecks',
        'optimization_recommendations',
        'visualization_data',
        'chart_data',
        'scenario_analysis',
        'policy_recommendations',
    ]

    total = len(tables_to_export)
    ok = export_many(tables_to_export, output_dir)

    summary = {
        "export_time": "auto",
        "total_tables": total,
        "successful_exports": ok,
        "failed_exports": total - ok,
        "success_rate": f"{(ok/total)*100:.1f}%",
        "output_directory": str(output_dir),
    }
    summary_file = output_dir / 'export_summary.json'
    summary_file.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding='utf-8')

    logger.info("导出完成，总表: %d，成功: %d，失败: %d，目录: %s", total, ok, total - ok, output_dir)


if __name__ == "__main__":
    main()
