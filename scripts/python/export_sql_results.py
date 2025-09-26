#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
多尺度分析单元结果导出（第五阶段）：
从 PostgreSQL 导出各层分析单元为 CSV，并生成概要报告。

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

def export_node_units(conn: psycopg2.extensions.connection, output_dir: str) -> pd.DataFrame:
    """导出节点层分析单元。

    Args:
        conn: 数据库连接。
        output_dir: 输出目录。

    Returns:
        导出的 DataFrame。
    """
    logger.info("导出节点层分析单元…")
    
    query = """
    SELECT 
        unit_id,
        unit_name,
        junction_id,
        node_type,
        route_code,
        section_code,
        demonstration_id,
        stake_number,
        in_edge_count,
        out_edge_count,
        total_in_lanes,
        total_out_lanes,
        connected_edge_ids,
        connected_facilities,
        ST_X(geometric_center) as longitude,
        ST_Y(geometric_center) as latitude,
        analysis_metrics,
        created_at
    FROM dim.multiscale_node_units
    ORDER BY route_code, stake_number;
    """
    
    df = pd.read_sql_query(query, conn)
    
    # 保存为CSV
    output_file = os.path.join(output_dir, 'node_analysis_units.csv')
    df.to_csv(output_file, index=False, encoding='utf-8-sig')
    
    logger.info("节点层分析单元已导出: %s (记录数: %d)", output_file, len(df))
    
    return df

def export_facility_units(conn: psycopg2.extensions.connection, output_dir: str) -> pd.DataFrame:
    """导出设施层分析单元。"""
    logger.info("导出设施层分析单元…")
    
    query = """
    SELECT 
        facility_id,
        facility_name,
        facility_type,
        route_code,
        section_code,
        demonstration_id,
        start_stake,
        end_stake,
        node_count,
        edge_count,
        node_ids,
        edge_ids,
        ST_AsText(geometric_boundary) as boundary_wkt,
        facility_metrics,
        created_at
    FROM dim.multiscale_facility_units
    ORDER BY route_code, start_stake;
    """
    
    df = pd.read_sql_query(query, conn)
    
    # 保存为CSV
    output_file = os.path.join(output_dir, 'facility_analysis_units.csv')
    df.to_csv(output_file, index=False, encoding='utf-8-sig')
    
    logger.info("设施层分析单元已导出: %s (记录数: %d)", output_file, len(df))
    
    return df

def export_network_units(conn: psycopg2.extensions.connection, output_dir: str) -> pd.DataFrame:
    """导出路网层分析单元。"""
    logger.info("导出路网层分析单元…")
    
    query = """
    SELECT 
        network_id,
        network_name,
        network_type,
        route_codes,
        facility_count,
        facility_ids,
        total_length,
        start_stake,
        end_stake,
        connectivity_matrix,
        bottleneck_analysis,
        network_metrics,
        created_at
    FROM dim.multiscale_network_units
    ORDER BY network_type, network_id;
    """
    
    df = pd.read_sql_query(query, conn)
    
    # 保存为CSV
    output_file = os.path.join(output_dir, 'network_analysis_units.csv')
    df.to_csv(output_file, index=False, encoding='utf-8-sig')
    
    logger.info("路网层分析单元已导出: %s (记录数: %d)", output_file, len(df))
    
    return df

def generate_analysis_report(
    node_df: pd.DataFrame, facility_df: pd.DataFrame, network_df: pd.DataFrame, output_dir: str
) -> Dict[str, Any]:
    """生成分析报告。"""
    logger.info("生成分析报告…")
    
    # 创建报告目录
    report_dir = os.path.join(output_dir, 'reports')
    os.makedirs(report_dir, exist_ok=True)
    
    # 节点层统计
    node_stats = {
        'total_nodes': len(node_df),
        'node_type_distribution': node_df['node_type'].value_counts().to_dict(),
        'route_coverage': node_df['route_code'].nunique(),
        'nodes_with_stake': node_df['stake_number'].notna().sum(),
        'avg_health_score': node_df['analysis_metrics'].apply(
            lambda x: json.loads(x).get('health_metrics', {}).get('node_health_score', 0)
            if pd.notna(x) else 0
        ).mean()
    }
    
    # 设施层统计
    facility_stats = {
        'total_facilities': len(facility_df),
        'facility_type_distribution': facility_df['facility_type'].value_counts().to_dict(),
        'route_coverage': facility_df['route_code'].nunique(),
        'avg_nodes_per_facility': facility_df['node_count'].mean(),
        'avg_stake_range': (facility_df['end_stake'] - facility_df['start_stake']).mean()
    }
    
    # 路网层统计
    network_stats = {
        'total_networks': len(network_df),
        'network_type_distribution': network_df['network_type'].value_counts().to_dict(),
        'total_network_length': network_df['total_length'].sum(),
        'avg_facilities_per_network': network_df['facility_count'].mean()
    }
    
    # 综合报告
    report = {
        'generation_time': datetime.now().isoformat(),
        'node_layer_stats': node_stats,
        'facility_layer_stats': facility_stats,
        'network_layer_stats': network_stats,
        'summary': {
            'total_analysis_units': len(node_df) + len(facility_df) + len(network_df),
            'coverage_analysis': {
                'nodes_analyzed': len(node_df),
                'facilities_identified': len(facility_df),
                'networks_constructed': len(network_df)
            }
        }
    }
    
    # 保存报告
    report_file = os.path.join(report_dir, 'multiscale_analysis_report.json')
    with open(report_file, 'w', encoding='utf-8') as f:
        json.dump(report, f, ensure_ascii=False, indent=2)
    
    # 保存CSV格式的统计报告
    stats_data = []
    for layer, stats in [('节点层', node_stats), ('设施层', facility_stats), ('路网层', network_stats)]:
        for key, value in stats.items():
            if isinstance(value, dict):
                for sub_key, sub_value in value.items():
                    stats_data.append({
                        '层级': layer,
                        '指标': f"{key}_{sub_key}",
                        '值': sub_value
                    })
            else:
                stats_data.append({
                    '层级': layer,
                    '指标': key,
                    '值': value
                })
    
    stats_df = pd.DataFrame(stats_data)
    stats_file = os.path.join(report_dir, 'multiscale_analysis_report.csv')
    stats_df.to_csv(stats_file, index=False, encoding='utf-8-sig')
    
    logger.info("分析报告已生成: %s", report_file)
    logger.info("统计报告已生成: %s", stats_file)
    
    return report

def main() -> None:
    """主函数。"""
    # 切换到项目根目录，确保相对路径正确
    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.dirname(script_dir)
    os.chdir(project_root)

    logger.info("开始导出多尺度分析单元结果（第五阶段）…")

    # 创建输出目录
    output_dir = "output/07_multiscale_analysis"
    os.makedirs(output_dir, exist_ok=True)

    # 读取配置并连接数据库
    cfg = load_db_config()
    conn = connect_to_database(cfg)

    try:
        node_df = export_node_units(conn, output_dir)
        facility_df = export_facility_units(conn, output_dir)
        network_df = export_network_units(conn, output_dir)

        _ = generate_analysis_report(node_df, facility_df, network_df, output_dir)

        logger.info(
            "导出完成 | 输出目录: %s | 节点: %d | 设施: %d | 路网: %d | 总计: %d",
            output_dir,
            len(node_df),
            len(facility_df),
            len(network_df),
            len(node_df) + len(facility_df) + len(network_df),
        )
    except Exception as exc:  # noqa: BLE001
        logger.exception("导出过程中发生错误: %s", exc)
        raise
    finally:
        conn.close()


if __name__ == "__main__":
    main()
