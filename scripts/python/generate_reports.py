#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
简化的报告生成脚本
基于导出的CSV数据生成分析报告
"""

import os
import pandas as pd
import json
import logging
from pathlib import Path
from datetime import datetime

# 配置日志
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler('output/08_deep_analysis/logs/generate_reports_simple.log', encoding='utf-8')
    ]
)
logger = logging.getLogger(__name__)

def load_data():
    """加载导出的数据"""
    data_dir = Path('output/08_deep_analysis/data')
    
    data = {}
    files = [
        'node_performance_analysis.csv',
        'facility_performance_analysis.csv',
        'network_performance_analysis.csv',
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
                table_name = file.replace('.csv', '')
                data[table_name] = df
                logger.info(f"✓ 加载数据: {table_name} ({len(df)} 条记录)")
            except Exception as e:
                logger.error(f"✗ 加载数据失败: {file} - {str(e)}")
        else:
            logger.warning(f"⚠ 文件不存在: {file}")
    
    return data

def generate_comprehensive_report(data):
    """生成综合分析报告"""
    report = {
        "报告标题": "第五阶段深度分析和应用综合报告",
        "生成时间": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "报告摘要": {
            "分析范围": "节点层、设施层、路网层多尺度分析",
            "主要功能": "性能分析、瓶颈识别、优化建议、决策支持",
            "数据规模": {
                "节点分析": len(data.get('node_performance_analysis', [])),
                "设施分析": len(data.get('facility_performance_analysis', [])),
                "路网分析": len(data.get('network_performance_analysis', [])),
                "瓶颈识别": len(data.get('critical_bottlenecks', [])),
                "优化建议": len(data.get('optimization_recommendations', []))
            }
        }
    }
    
    # 节点层分析结果
    if 'node_performance_analysis' in data:
        node_df = data['node_performance_analysis']
        report["节点层分析结果"] = {
            "总节点数": len(node_df),
            "高拥堵风险节点": len(node_df[node_df['congestion_risk_level'] == 'high']) if 'congestion_risk_level' in node_df.columns else 0,
            "优秀性能节点": len(node_df[node_df['efficiency_rating'] == 'excellent']) if 'efficiency_rating' in node_df.columns else 0,
            "平均重要性评分": node_df['importance_score'].mean() if 'importance_score' in node_df.columns else 0
        }
    
    # 设施层分析结果
    if 'facility_performance_analysis' in data:
        facility_df = data['facility_performance_analysis']
        report["设施层分析结果"] = {
            "总设施数": len(facility_df),
            "优秀效率设施": len(facility_df[facility_df['efficiency_rating'] == 'excellent']) if 'efficiency_rating' in facility_df.columns else 0,
            "高复杂度设施": len(facility_df[facility_df['complexity_level'] == 'high']) if 'complexity_level' in facility_df.columns else 0
        }
    
    # 路网层分析结果
    if 'network_performance_analysis' in data:
        network_df = data['network_performance_analysis']
        report["路网层分析结果"] = {
            "总路网数": len(network_df),
            "优秀连通性路网": len(network_df[network_df['connectivity_rating'] == 'excellent']) if 'connectivity_rating' in network_df.columns else 0,
            "优秀效率路网": len(network_df[network_df['efficiency_rating'] == 'excellent']) if 'efficiency_rating' in network_df.columns else 0
        }
    
    # 瓶颈识别结果
    if 'critical_bottlenecks' in data:
        bottleneck_df = data['critical_bottlenecks']
        report["瓶颈识别结果"] = {
            "总瓶颈数": len(bottleneck_df),
            "高优先级瓶颈": len(bottleneck_df[bottleneck_df['priority_level'] == 'high']) if 'priority_level' in bottleneck_df.columns else 0,
            "节点瓶颈": len(bottleneck_df[bottleneck_df['bottleneck_type'] == 'node']) if 'bottleneck_type' in bottleneck_df.columns else 0,
            "设施瓶颈": len(bottleneck_df[bottleneck_df['bottleneck_type'] == 'facility']) if 'bottleneck_type' in bottleneck_df.columns else 0
        }
    
    # 优化建议结果
    if 'optimization_recommendations' in data:
        opt_df = data['optimization_recommendations']
        report["优化建议结果"] = {
            "总建议数": len(opt_df),
            "高优先级建议": len(opt_df[opt_df['priority_level'] == 'high']) if 'priority_level' in opt_df.columns else 0,
            "高难度实施建议": len(opt_df[opt_df['implementation_difficulty'] == 'high']) if 'implementation_difficulty' in opt_df.columns else 0
        }
    
    # 政策建议结果
    if 'policy_recommendations' in data:
        policy_df = data['policy_recommendations']
        report["政策建议结果"] = {
            "总政策数": len(policy_df),
            "高优先级政策": len(policy_df[policy_df['priority'] == 'high']) if 'priority' in policy_df.columns else 0
        }
    
    return report

def generate_performance_report(data):
    """生成性能分析报告"""
    report = {
        "报告标题": "多尺度性能分析报告",
        "生成时间": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "性能指标": {}
    }
    
    # 节点性能指标
    if 'node_performance_analysis' in data:
        node_df = data['node_performance_analysis']
        if 'importance_score' in node_df.columns:
            report["性能指标"]["节点重要性评分"] = {
                "平均值": float(node_df['importance_score'].mean()),
                "最大值": float(node_df['importance_score'].max()),
                "最小值": float(node_df['importance_score'].min()),
                "标准差": float(node_df['importance_score'].std())
            }
    
    # 设施性能指标
    if 'facility_performance_analysis' in data:
        facility_df = data['facility_performance_analysis']
        if 'performance_score' in facility_df.columns:
            report["性能指标"]["设施性能评分"] = {
                "平均值": float(facility_df['performance_score'].mean()),
                "最大值": float(facility_df['performance_score'].max()),
                "最小值": float(facility_df['performance_score'].min())
            }
    
    # 路网性能指标
    if 'network_performance_analysis' in data:
        network_df = data['network_performance_analysis']
        if 'performance_score' in network_df.columns:
            report["性能指标"]["路网性能评分"] = {
                "平均值": float(network_df['performance_score'].mean()),
                "最大值": float(network_df['performance_score'].max()),
                "最小值": float(network_df['performance_score'].min())
            }
    
    return report

def generate_bottleneck_report(data):
    """生成瓶颈分析报告"""
    report = {
        "报告标题": "关键瓶颈识别报告",
        "生成时间": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "瓶颈分析": {}
    }
    
    if 'critical_bottlenecks' in data:
        bottleneck_df = data['critical_bottlenecks']
        
        # 按类型统计
        if 'bottleneck_type' in bottleneck_df.columns:
            type_counts = bottleneck_df['bottleneck_type'].value_counts()
            report["瓶颈分析"]["按类型分布"] = type_counts.to_dict()
        
        # 按优先级统计
        if 'priority_level' in bottleneck_df.columns:
            priority_counts = bottleneck_df['priority_level'].value_counts()
            report["瓶颈分析"]["按优先级分布"] = priority_counts.to_dict()
        
        # 按路线统计
        if 'route_code' in bottleneck_df.columns:
            route_counts = bottleneck_df['route_code'].value_counts()
            report["瓶颈分析"]["按路线分布"] = route_counts.head(10).to_dict()
    
    return report

def save_reports(reports):
    """保存报告"""
    reports_dir = Path('output/08_deep_analysis/reports')
    reports_dir.mkdir(parents=True, exist_ok=True)
    
    for report_name, report_data in reports.items():
        report_file = reports_dir / f"{report_name}.json"
        with open(report_file, 'w', encoding='utf-8') as f:
            json.dump(report_data, f, ensure_ascii=False, indent=2)
        logger.info(f"✓ 保存报告: {report_file}")

def main():
    """主函数"""
    logger.info("开始生成分析报告...")
    
    # 加载数据
    data = load_data()
    
    if not data:
        logger.error("没有可用的数据，无法生成报告")
        return
    
    # 生成各种报告
    reports = {
        "comprehensive_analysis_report": generate_comprehensive_report(data),
        "performance_analysis_report": generate_performance_report(data),
        "bottleneck_analysis_report": generate_bottleneck_report(data)
    }
    
    # 保存报告
    save_reports(reports)
    
    logger.info("=" * 50)
    logger.info("报告生成完成")
    logger.info("=" * 50)
    logger.info(f"生成报告数: {len(reports)}")
    logger.info(f"报告目录: output/08_deep_analysis/reports")
    logger.info("=" * 50)

if __name__ == "__main__":
    main()
