#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
验证SUMO路径的连续性
提取OD对之间的完整边缘序列，输出每条边的from/to节点和长度
"""

import sys
import xml.etree.ElementTree as ET
from pathlib import Path
import subprocess
import json

PROJECT_ROOT = Path(__file__).parent.parent.parent

class SUMOPathVerifier:
    """SUMO路径验证器"""

    def __init__(self, net_file: str, taz_file: str):
        self.net_file = Path(net_file)
        self.taz_file = Path(taz_file)

        # 加载边缘详细信息
        self.edge_details = self._load_edge_details()
        print(f"✅ 已加载 {len(self.edge_details)} 条边缘详细信息")

    def _load_edge_details(self):
        """加载所有边缘的详细信息（from/to节点、长度）"""
        edges = {}

        # 解析路网文件
        context = ET.iterparse(self.net_file, events=('end',))

        for event, elem in context:
            if elem.tag == 'edge':
                edge_id = elem.get('id')

                # 跳过内部边缘
                if edge_id and not edge_id.startswith(':'):
                    from_node = elem.get('from')
                    to_node = elem.get('to')

                    # 获取车道长度（取第一条车道）
                    lanes = elem.findall('lane')
                    length = 0
                    if lanes:
                        length = float(lanes[0].get('length', 0))

                    edges[edge_id] = {
                        'edge_id': edge_id,
                        'from_node': from_node,
                        'to_node': to_node,
                        'length_m': length,
                        'length_km': round(length / 1000.0, 3)
                    }

                elem.clear()

        return edges

    def calculate_route_with_duarouter(self, origin_taz: str, dest_taz: str):
        """使用duarouter计算路径"""
        output_dir = PROJECT_ROOT / "output" / "sumo_verify"
        output_dir.mkdir(parents=True, exist_ok=True)

        # 创建trip文件
        trip_file = output_dir / f"trip_{origin_taz}_{dest_taz}.xml"
        route_file = output_dir / f"route_{origin_taz}_{dest_taz}.xml"

        trip_xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<routes>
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
                return None

            # 解析路径
            return self._parse_route_file(route_file, origin_taz, dest_taz)

        except Exception as e:
            print(f"❌ duarouter失败: {e}")
            return None

    def _parse_route_file(self, route_file: Path, origin_taz: str, dest_taz: str):
        """解析路径文件并验证连续性"""
        if not route_file.exists():
            return None

        tree = ET.parse(route_file)
        root = tree.getroot()

        # 查找route元素
        route_elem = root.find('.//route')
        if route_elem is None:
            route_elem = root.find('.//vehicle/route')

        if route_elem is None:
            return None

        # 提取边缘列表
        edges_str = route_elem.get('edges', '')
        if not edges_str:
            return None

        edge_ids = edges_str.split()

        # 构建详细路径信息
        path_details = []
        total_length_km = 0

        for i, edge_id in enumerate(edge_ids):
            edge_info = self.edge_details.get(edge_id)

            if edge_info:
                path_details.append({
                    'seq': i + 1,
                    'edge_id': edge_id,
                    'from_node': edge_info['from_node'],
                    'to_node': edge_info['to_node'],
                    'length_m': edge_info['length_m'],
                    'length_km': edge_info['length_km']
                })
                total_length_km += edge_info['length_km']
            else:
                path_details.append({
                    'seq': i + 1,
                    'edge_id': edge_id,
                    'from_node': 'UNKNOWN',
                    'to_node': 'UNKNOWN',
                    'length_m': 0,
                    'length_km': 0,
                    'error': '边缘信息未找到'
                })

        # 验证连续性
        continuity_errors = []
        for i in range(len(path_details) - 1):
            current = path_details[i]
            next_edge = path_details[i + 1]

            if current['to_node'] != next_edge['from_node']:
                continuity_errors.append({
                    'position': i + 1,
                    'edge1': current['edge_id'],
                    'edge2': next_edge['edge_id'],
                    'gap': f"{current['to_node']} ≠ {next_edge['from_node']}"
                })

        return {
            'origin_taz': origin_taz,
            'dest_taz': dest_taz,
            'total_edges': len(edge_ids),
            'total_length_km': round(total_length_km, 2),
            'path_details': path_details,
            'continuity_check': {
                'is_continuous': len(continuity_errors) == 0,
                'errors': continuity_errors
            }
        }

    def print_path_report(self, path_info):
        """打印路径详细报告"""
        if not path_info:
            print("❌ 路径计算失败")
            return

        print(f"\n{'='*100}")
        print(f"OD对: {path_info['origin_taz']} → {path_info['dest_taz']}")
        print(f"总边缘数: {path_info['total_edges']}")
        print(f"总距离: {path_info['total_length_km']} km")
        print(f"连续性: {'✅ 连续' if path_info['continuity_check']['is_continuous'] else '❌ 不连续'}")
        print(f"{'='*100}")

        # 打印表头
        print(f"{'序号':<6} {'边缘ID':<15} {'起始节点':<15} {'终止节点':<15} {'长度(m)':<12} {'长度(km)':<10}")
        print("-" * 100)

        # 打印每条边缘
        for edge in path_info['path_details']:
            print(f"{edge['seq']:<6} {edge['edge_id']:<15} {edge['from_node']:<15} "
                  f"{edge['to_node']:<15} {edge['length_m']:<12.2f} {edge['length_km']:<10.3f}")

        # 打印连续性检查结果
        if not path_info['continuity_check']['is_continuous']:
            print(f"\n⚠️ 连续性错误:")
            for err in path_info['continuity_check']['errors']:
                print(f"  位置 {err['position']}: {err['edge1']} → {err['edge2']}")
                print(f"  问题: {err['gap']}")

        print(f"{'='*100}\n")


def main():
    """主函数 - 验证3个OD对的路径"""
    net_file = PROJECT_ROOT / "input" / "sichuan202508v7.net.xml"
    taz_file = PROJECT_ROOT / "input" / "TAZ_6.add.xml"

    print("初始化SUMO路径验证器...")
    verifier = SUMOPathVerifier(str(net_file), str(taz_file))

    # 选择3个有代表性的OD对
    test_od_pairs = [
        ('G420151001001010010', 'G420151002000310010'),  # Rank 4 - 中距离
        ('G42015100100501020', 'G420151001001020010'),   # Rank 1 - 短距离
        ('G420151001001010010', 'G42015100200502020'),   # Rank 8 - 长距离
    ]

    results = []

    for i, (origin, dest) in enumerate(test_od_pairs, 1):
        print(f"\n[{i}/3] 计算并验证路径: {origin} → {dest}")

        path_info = verifier.calculate_route_with_duarouter(origin, dest)

        if path_info:
            verifier.print_path_report(path_info)
            results.append(path_info)
        else:
            print(f"❌ 路径计算失败")

    # 保存详细结果到JSON
    output_file = PROJECT_ROOT / "output" / "sumo_path_verification.json"
    with open(output_file, 'w', encoding='utf-8') as f:
        json.dump(results, f, ensure_ascii=False, indent=2)

    print(f"\n✅ 详细结果已保存到: {output_file}")

    # 生成汇总
    print("\n" + "="*100)
    print("验证汇总:")
    print("-"*100)
    for i, result in enumerate(results, 1):
        origin_short = result['origin_taz'][-10:]
        dest_short = result['dest_taz'][-10:]
        status = "✅ 连续" if result['continuity_check']['is_continuous'] else "❌ 不连续"
        print(f"#{i} {origin_short}→{dest_short}: {result['total_edges']}条边, "
              f"{result['total_length_km']}km, {status}")
    print("="*100)


if __name__ == '__main__':
    main()
