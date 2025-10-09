#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
生成分析报告脚本
"""

import json
import logging
from datetime import datetime
from pathlib import Path
from typing import Any, Dict

import pandas as pd

logger = logging.getLogger(__name__)
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s - %(levelname)s - %(message)s",
)


def load_data():
    """加载导出的数据"""
    data_dir = Path('output/08_deep_analysis/data')
    
    data = {}
    files = [
        'critical_bottlenecks.csv',
        'optimization_recommendations.csv',
        'visualization_data.csv',
        'chart_data.csv',
        'scenario_analysis.csv',
        'policy_recommendations.csv'
    ]
    
    for file in files:
        file_path = data_dir / file
        if file_path.exists():
            try:
                df = pd.read_csv(file_path)
                data[file.replace('.csv', '')] = df
                logger.info(f"已加载: {file}")
            except Exception as e:
                logger.warning(f"加载失败 {file}: {e}")
        else:
            logger.warning(f"文件不存在: {file}")
    
    return data


def generate_summary_report(data: Dict[str, pd.DataFrame]) -> Dict[str, Any]:
    """生成汇总报告"""
    report = {
        "报告标题": "深度分析和应用综合报告",
        "生成时间": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "报告摘要": {
            "分析范围": "瓶颈识别、优化建议、决策支持",
            "主要功能": "性能分析、瓶颈识别、优化建议、决策支持",
            "数据规模": {
                "瓶颈识别": len(data.get('critical_bottlenecks', [])),
                "优化建议": len(data.get('optimization_recommendations', []))
            }
        }
    }
    
    # 瓶颈识别结果
    if 'critical_bottlenecks' in data:
        bottlenecks_df = data['critical_bottlenecks']
        report["瓶颈识别结果"] = {
            "总瓶颈数": len(bottlenecks_df),
            "高优先级瓶颈": len(bottlenecks_df[bottlenecks_df['priority'] == 'high']) if 'priority' in bottlenecks_df.columns else 0,
            "平均影响评分": bottlenecks_df['impact_score'].mean() if 'impact_score' in bottlenecks_df.columns else 0
        }
    
    # 优化建议结果
    if 'optimization_recommendations' in data:
        recommendations_df = data['optimization_recommendations']
        report["优化建议结果"] = {
            "总建议数": len(recommendations_df),
            "高优先级建议": len(recommendations_df[recommendations_df['priority'] == 'high']) if 'priority' in recommendations_df.columns else 0,
            "平均预期效果": recommendations_df['expected_improvement'].mean() if 'expected_improvement' in recommendations_df.columns else 0
        }
    
    return report


def generate_performance_metrics(data: Dict[str, pd.DataFrame]) -> Dict[str, Any]:
    """生成性能指标报告"""
    report = {
        "性能指标": {
            "瓶颈识别": {
                "总数量": len(data.get('critical_bottlenecks', [])),
                "高优先级": len(data.get('critical_bottlenecks', []).query('priority == "high"')) if 'critical_bottlenecks' in data and 'priority' in data['critical_bottlenecks'].columns else 0
            },
            "优化建议": {
                "总数量": len(data.get('optimization_recommendations', [])),
                "高优先级": len(data.get('optimization_recommendations', []).query('priority == "high"')) if 'optimization_recommendations' in data and 'priority' in data['optimization_recommendations'].columns else 0
            }
        }
    }
    
    return report


def save_reports(summary_report: Dict[str, Any], performance_report: Dict[str, Any], output_dir: Path):
    """保存报告"""
    output_dir.mkdir(parents=True, exist_ok=True)
    
    # 保存汇总报告
    summary_file = output_dir / 'summary_report.json'
    with open(summary_file, 'w', encoding='utf-8') as f:
        json.dump(summary_report, f, ensure_ascii=False, indent=2)
    
    # 保存性能报告
    performance_file = output_dir / 'performance_report.json'
    with open(performance_file, 'w', encoding='utf-8') as f:
        json.dump(performance_report, f, ensure_ascii=False, indent=2)
    
    logger.info(f"报告已保存到: {output_dir}")


def main():
    """主函数"""
    logger.info("开始生成分析报告...")
    
    # 加载数据
    data = load_data()
    
    if not data:
        logger.warning("没有找到可用的数据文件")
        return
    
    # 生成报告
    summary_report = generate_summary_report(data)
    performance_report = generate_performance_metrics(data)
    
    # 保存报告
    output_dir = Path('output/08_deep_analysis/reports')
    save_reports(summary_report, performance_report, output_dir)
    
    logger.info("报告生成完成")


if __name__ == "__main__":
    main()