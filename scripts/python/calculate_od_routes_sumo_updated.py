#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
基于SUMO路网计算OD对的精确路径距离 - 更新版
使用duarouter工具进行精确路径计算
"""

import sys
import os
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Tuple, Optional
import subprocess
import json

# 添加项目路径
PROJECT_ROOT = Path(__file__).parent.parent.parent
sys.path.append(str(PROJECT_ROOT))

# 导入原始计算器类
sys.path.append(str(PROJECT_ROOT / "scripts" / "python"))
from calculate_od_routes_sumo import SUMORouteCalculator, batch_calculate_od_routes


def main():
    """主函数 - 测试Top-10 OD对"""
    # 文件路径
    net_file = PROJECT_ROOT / "input" / "sichuan202508v7.net.xml"
    taz_file = PROJECT_ROOT / "input" / "TAZ_6.add.xml"

    # 初始化计算器
    print("初始化SUMO路径计算器...")
    calculator = SUMORouteCalculator(str(net_file), str(taz_file))

    # Top-10 OD对
    test_od_pairs = [
        ('G42015100100501020', 'G420151001001020010'),   # Rank 1
        ('G000551005003720010', 'G420151001001020010'),  # Rank 2
        ('G420151001001010010', 'G42015100100402010'),   # Rank 3
        ('G420151001001010010', 'G420151002000310010'),  # Rank 4
        ('G420151002000320010', 'G000551005003710010'),  # Rank 5
        ('G42015100200501020', 'G420151002000310010'),   # Rank 6
        ('G42015100200401020', 'G420151002000310010'),   # Rank 7
        ('G420151001001010010', 'G42015100200502020'),   # Rank 8
        ('G42015100200501010', 'G420151002000310010'),   # Rank 9
        ('G42015100100701020', 'G420151001001020010'),   # Rank 10
    ]

    print(f"\n开始计算 {len(test_od_pairs)} 个OD对...")
    print("=" * 80)

    # 方法1：简化计算（快速）
    print("\n方法1：简化边缘累加（快速）")
    print("-" * 80)
    results_simple = batch_calculate_od_routes(
        calculator,
        test_od_pairs,
        use_duarouter=False
    )

    # 方法2：duarouter精确计算
    print("\n方法2：SUMO duarouter精确计算")
    print("-" * 80)
    results_duarouter = batch_calculate_od_routes(
        calculator,
        test_od_pairs,
        use_duarouter=True
    )

    # 输出结果对比
    print("\n" + "=" * 80)
    print("结果对比汇总:")
    print(f"{'排名':<6} {'OD对':<30} {'简化(km)':<12} {'duarouter(km)':<15} {'差异(km)':<12}")
    print("-" * 80)

    for i, (simple, duarouter) in enumerate(zip(results_simple, results_duarouter), 1):
        origin_short = simple['origin_taz'][-10:]  # 取后10位
        dest_short = simple['dest_taz'][-10:]
        od_label = f"{origin_short}→{dest_short}"

        simple_dist = simple.get('distance_km', 0) or 0
        duarouter_dist = duarouter.get('distance_km', 0) or 0
        diff = duarouter_dist - simple_dist if (simple_dist and duarouter_dist) else None

        if diff is not None:
            print(f"#{i:<5} {od_label:<30} {simple_dist:<12.2f} {duarouter_dist:<15.2f} {diff:>+11.2f}")
        else:
            status = duarouter.get('error', 'FAILED')[:20]
            print(f"#{i:<5} {od_label:<30} {simple_dist:<12.2f} {status:<15} {'N/A':<12}")

    # 统计
    duarouter_success = sum(1 for r in results_duarouter if r.get('distance_km'))
    simple_success = sum(1 for r in results_simple if r.get('distance_km'))

    print("\n" + "=" * 80)
    print(f"简化方法成功率: {simple_success}/{len(test_od_pairs)} ({simple_success/len(test_od_pairs)*100:.1f}%)")
    print(f"duarouter成功率: {duarouter_success}/{len(test_od_pairs)} ({duarouter_success/len(test_od_pairs)*100:.1f}%)")

    if duarouter_success > 0:
        avg_duarouter = sum(r.get('distance_km', 0) for r in results_duarouter if r.get('distance_km')) / duarouter_success
        print(f"duarouter平均距离: {avg_duarouter:.2f} km")

        # 计算平均边缘数
        avg_edges = sum(r.get('edge_count', 0) for r in results_duarouter if r.get('edge_count')) / duarouter_success
        print(f"duarouter平均边缘数: {avg_edges:.1f} 条")

    # 保存结果
    output_file = PROJECT_ROOT / "output" / "od_routes_sumo_top10.json"
    output_file.parent.mkdir(parents=True, exist_ok=True)

    combined_results = []
    for i, (simple, duarouter) in enumerate(zip(results_simple, results_duarouter), 1):
        combined_results.append({
            'rank': i,
            'origin_taz': simple['origin_taz'],
            'dest_taz': simple['dest_taz'],
            'simple_distance_km': simple.get('distance_km'),
            'simple_method': simple.get('method'),
            'duarouter_distance_km': duarouter.get('distance_km'),
            'duarouter_edges': duarouter.get('edges', []),
            'duarouter_edge_count': duarouter.get('edge_count'),
            'duarouter_method': duarouter.get('method'),
            'duarouter_error': duarouter.get('error')
        })

    with open(output_file, 'w', encoding='utf-8') as f:
        json.dump(combined_results, f, ensure_ascii=False, indent=2)

    print(f"\n✅ 结果已保存到: {output_file}")

    # 如果有成功的结果，显示一个示例路径
    if duarouter_success > 0:
        for result in combined_results:
            if result.get('duarouter_edges'):
                print(f"\n示例路径（{result['origin_taz'][-10:]}→{result['dest_taz'][-10:]}）:")
                print(f"  边缘数: {result['duarouter_edge_count']}")
                print(f"  距离: {result['duarouter_distance_km']:.2f} km")
                print(f"  前5条边缘: {result['duarouter_edges'][:5]}")
                break


if __name__ == '__main__':
    main()
