#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
基于SUMO路网计算OD对的精确路径距离
使用duarouter工具或直接解析路网XML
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


class SUMORouteCalculator:
    """SUMO路径计算器"""

    def __init__(self, net_file: str, taz_file: str):
        """
        初始化路径计算器

        Args:
            net_file: SUMO路网文件路径 (.net.xml)
            taz_file: TAZ定义文件路径 (.add.xml)
        """
        self.net_file = Path(net_file)
        self.taz_file = Path(taz_file)

        if not self.net_file.exists():
            raise FileNotFoundError(f"路网文件不存在: {self.net_file}")
        if not self.taz_file.exists():
            raise FileNotFoundError(f"TAZ文件不存在: {self.taz_file}")

        # 加载TAZ映射
        self.taz_edges = self._load_taz_edges()

        # 加载边缘长度
        self.edge_lengths = self._load_edge_lengths()

        print(f"✅ 已加载 {len(self.taz_edges)} 个TAZ")
        print(f"✅ 已加载 {len(self.edge_lengths)} 条边缘长度")

    def _load_taz_edges(self) -> Dict[str, List[str]]:
        """从TAZ文件加载TAZ到边缘的映射"""
        taz_edges = {}

        tree = ET.parse(self.taz_file)
        root = tree.getroot()

        for taz in root.findall('.//taz'):
            taz_id = taz.get('id')
            edges = []

            # 提取tazSource边缘（出发边）
            for source in taz.findall('tazSource'):
                edge_id = source.get('id')
                if edge_id:
                    edges.append(edge_id)

            # 提取tazSink边缘（到达边）
            for sink in taz.findall('tazSink'):
                edge_id = sink.get('id')
                if edge_id and edge_id not in edges:
                    edges.append(edge_id)

            if edges:
                taz_edges[taz_id] = edges

        return taz_edges

    def _load_edge_lengths(self) -> Dict[str, float]:
        """从路网文件加载边缘长度（单位：米）"""
        edge_lengths = {}

        # SUMO路网文件通常很大，使用iterparse逐步解析
        context = ET.iterparse(self.net_file, events=('end',))

        for event, elem in context:
            if elem.tag == 'edge':
                edge_id = elem.get('id')

                # 跳过内部边缘（以':'开头）
                if edge_id and not edge_id.startswith(':'):
                    # 计算所有车道的平均长度
                    lanes = elem.findall('lane')
                    if lanes:
                        total_length = sum(float(lane.get('length', 0)) for lane in lanes)
                        avg_length = total_length / len(lanes)
                        edge_lengths[edge_id] = avg_length

                # 清理元素以节省内存
                elem.clear()

        return edge_lengths

    def get_taz_edges(self, taz_id: str) -> List[str]:
        """获取TAZ关联的边缘列表"""
        return self.taz_edges.get(taz_id, [])

    def calculate_route_distance_simple(
        self,
        origin_taz: str,
        dest_taz: str
    ) -> Optional[Dict]:
        """
        简化版路径距离计算（基于TAZ边缘）

        注意：这只是估算，未使用真实路径搜索
        """
        origin_edges = self.get_taz_edges(origin_taz)
        dest_edges = self.get_taz_edges(dest_taz)

        if not origin_edges:
            return {
                'origin_taz': origin_taz,
                'dest_taz': dest_taz,
                'distance_km': None,
                'method': 'no_origin_edges',
                'error': f'TAZ {origin_taz} 没有关联边缘'
            }

        if not dest_edges:
            return {
                'origin_taz': origin_taz,
                'dest_taz': dest_taz,
                'distance_km': None,
                'method': 'no_dest_edges',
                'error': f'TAZ {dest_taz} 没有关联边缘'
            }

        # 简化方法：取第一条边缘
        origin_edge = origin_edges[0]
        dest_edge = dest_edges[0]

        origin_length = self.edge_lengths.get(origin_edge, 0)
        dest_length = self.edge_lengths.get(dest_edge, 0)

        # 这里应该使用SUMO的duarouter进行真实路径搜索
        # 当前只是示例，返回两个边缘的长度和
        total_length_m = origin_length + dest_length

        return {
            'origin_taz': origin_taz,
            'dest_taz': dest_taz,
            'origin_edges': origin_edges,
            'dest_edges': dest_edges,
            'distance_km': round(total_length_m / 1000.0, 2),
            'method': 'simple_edge_sum',
            'note': '仅为示例，未使用真实路径搜索'
        }

    def calculate_route_distance_duarouter(
        self,
        origin_taz: str,
        dest_taz: str,
        output_dir: Optional[Path] = None
    ) -> Optional[Dict]:
        """
        使用SUMO duarouter工具计算真实路径距离

        Args:
            origin_taz: 起点TAZ ID
            dest_taz: 终点TAZ ID
            output_dir: 输出目录

        Returns:
            路径信息字典，包含distance_km, edges等
        """
        if output_dir is None:
            output_dir = PROJECT_ROOT / "output" / "sumo_routes"
        output_dir.mkdir(parents=True, exist_ok=True)

        # 创建trips文件
        trip_file = output_dir / f"trip_{origin_taz}_{dest_taz}.xml"
        route_file = output_dir / f"route_{origin_taz}_{dest_taz}.xml"

        # 生成trip XML
        trip_xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<routes xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://sumo.dlr.de/xsd/routes_file.xsd">
    <trip id="od_{origin_taz}_{dest_taz}" fromTaz="{origin_taz}" toTaz="{dest_taz}" depart="0"/>
</routes>
"""

        with open(trip_file, 'w', encoding='utf-8') as f:
            f.write(trip_xml)

        # 调用duarouter
        duarouter_cmd = [
            'duarouter',
            '--net-file', str(self.net_file),
            '--additional-files', str(self.taz_file),
            '--trip-files', str(trip_file),
            '--output-file', str(route_file),
            '--ignore-errors', 'true',
            '--no-warnings', 'true'
        ]

        try:
            result = subprocess.run(
                duarouter_cmd,
                capture_output=True,
                text=True,
                timeout=30
            )

            if result.returncode != 0:
                return {
                    'origin_taz': origin_taz,
                    'dest_taz': dest_taz,
                    'distance_km': None,
                    'method': 'duarouter_failed',
                    'error': result.stderr
                }

            # 解析生成的路径文件
            route_info = self._parse_route_file(route_file)
            route_info['origin_taz'] = origin_taz
            route_info['dest_taz'] = dest_taz
            route_info['method'] = 'duarouter'

            return route_info

        except FileNotFoundError:
            return {
                'origin_taz': origin_taz,
                'dest_taz': dest_taz,
                'distance_km': None,
                'method': 'duarouter_not_found',
                'error': 'SUMO duarouter工具未安装或不在PATH中'
            }
        except subprocess.TimeoutExpired:
            return {
                'origin_taz': origin_taz,
                'dest_taz': dest_taz,
                'distance_km': None,
                'method': 'duarouter_timeout',
                'error': '路径计算超时'
            }

    def _parse_route_file(self, route_file: Path) -> Dict:
        """解析duarouter生成的路径文件"""
        if not route_file.exists():
            return {'distance_km': None, 'edges': [], 'error': '路径文件不存在'}

        tree = ET.parse(route_file)
        root = tree.getroot()

        # 查找vehicle或route元素
        route_elem = root.find('.//route')
        if route_elem is None:
            route_elem = root.find('.//vehicle')

        if route_elem is None:
            return {'distance_km': None, 'edges': [], 'error': '无法找到路径信息'}

        # 提取边缘列表
        edges_str = route_elem.get('edges', '')
        if not edges_str:
            edges_str = route_elem.get('route', '')

        edges = edges_str.split() if edges_str else []

        # 计算总距离
        total_length_m = sum(
            self.edge_lengths.get(edge, 0) for edge in edges
        )

        return {
            'distance_km': round(total_length_m / 1000.0, 2),
            'edges': edges,
            'edge_count': len(edges),
            'route_file': str(route_file)
        }


def batch_calculate_od_routes(
    calculator: SUMORouteCalculator,
    od_pairs: List[Tuple[str, str]],
    use_duarouter: bool = False
) -> List[Dict]:
    """
    批量计算OD对路径距离

    Args:
        calculator: SUMO路径计算器
        od_pairs: OD对列表 [(origin_taz, dest_taz), ...]
        use_duarouter: 是否使用duarouter（默认False，使用简化方法）

    Returns:
        路径信息列表
    """
    results = []

    for i, (origin, dest) in enumerate(od_pairs, 1):
        print(f"[{i}/{len(od_pairs)}] 计算 {origin} → {dest}...", end=' ')

        if use_duarouter:
            result = calculator.calculate_route_distance_duarouter(origin, dest)
        else:
            result = calculator.calculate_route_distance_simple(origin, dest)

        if result and result.get('distance_km'):
            print(f"✅ {result['distance_km']} km")
        else:
            print(f"❌ {result.get('error', '失败')}")

        results.append(result)

    return results


def main():
    """主函数示例"""
    # 文件路径
    net_file = PROJECT_ROOT / "input" / "sichuan202508v7.net.xml"
    taz_file = PROJECT_ROOT / "input" / "TAZ_6.add.xml"

    # 初始化计算器
    print("初始化SUMO路径计算器...")
    calculator = SUMORouteCalculator(str(net_file), str(taz_file))

    # 测试OD对（从Top-100中选择几个）
    test_od_pairs = [
        ('G42015100100501020', 'G420151001001020010'),
        ('G000551005003720010', 'G420151001001020010'),
        ('G420151001001010010', 'G42015100100402010'),
        ('G420151001001010010', 'G420151002000310010'),
        ('G420151002000320010', 'G000551005003710010'),
    ]

    print(f"\n开始计算 {len(test_od_pairs)} 个OD对...")
    print("=" * 70)

    # 方法1：简化计算（快速）
    print("\n方法1：简化边缘累加（快速）")
    print("-" * 70)
    results_simple = batch_calculate_od_routes(
        calculator,
        test_od_pairs,
        use_duarouter=False
    )

    # 方法2：duarouter精确计算（较慢，需要安装SUMO）
    print("\n方法2：SUMO duarouter精确计算（可选）")
    print("-" * 70)
    print("注意：需要安装SUMO并配置PATH环境变量")

    # 取消注释以使用duarouter
    # results_duarouter = batch_calculate_od_routes(
    #     calculator,
    #     test_od_pairs,
    #     use_duarouter=True
    # )

    # 输出结果
    print("\n" + "=" * 70)
    print("简化方法结果汇总:")
    for result in results_simple:
        if result.get('distance_km'):
            print(f"  {result['origin_taz'][:10]}... → {result['dest_taz'][:10]}...: "
                  f"{result['distance_km']} km ({result['method']})")

    # 保存结果
    output_file = PROJECT_ROOT / "output" / "od_routes_sumo.json"
    output_file.parent.mkdir(parents=True, exist_ok=True)

    with open(output_file, 'w', encoding='utf-8') as f:
        json.dump(results_simple, f, ensure_ascii=False, indent=2)

    print(f"\n✅ 结果已保存到: {output_file}")


if __name__ == '__main__':
    main()
