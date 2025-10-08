#!/usr/bin/env python3
"""
批量计算Top-N OD对的SUMO路径距离
支持断点续传、并行计算、进度保存
"""

import os
import sys
import json
import argparse
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Optional, Tuple
from datetime import datetime
import psycopg2
from psycopg2.extras import execute_batch

# 项目根目录
PROJECT_ROOT = Path(__file__).parent.parent.parent
NET_FILE = PROJECT_ROOT / "input" / "sichuan202508v7.net.xml"
TAZ_FILE = PROJECT_ROOT / "input" / "TAZ_6.add.xml"
OUTPUT_DIR = PROJECT_ROOT / "output" / "sumo_routes"

class BatchSUMOCalculator:
    """批量SUMO路径计算器"""

    def __init__(self, net_file: Path, taz_file: Path):
        self.net_file = net_file
        self.taz_file = taz_file
        self.edge_lengths = {}
        self._load_edge_lengths()
        print(f"✅ 已加载 {len(self.edge_lengths)} 条边缘长度")

    def _load_edge_lengths(self):
        """从路网文件加载边缘长度"""
        tree = ET.parse(self.net_file)
        root = tree.getroot()

        for edge in root.findall(".//edge"):
            edge_id = edge.get('id')
            for lane in edge.findall("lane"):
                length = float(lane.get('length', 0))
                self.edge_lengths[edge_id] = length
                break  # 只取第一个lane的长度

    def calculate_route_with_duarouter(
        self,
        origin_taz: str,
        dest_taz: str,
        verbose: bool = False
    ) -> Optional[Dict]:
        """
        使用duarouter计算单个OD对的路径

        Returns:
            {
                'origin_taz': str,
                'dest_taz': str,
                'distance_km': float,
                'edge_count': int,
                'edges': list,
                'success': bool,
                'error': str (if failed)
            }
        """
        with tempfile.TemporaryDirectory() as tmpdir:
            tmpdir = Path(tmpdir)
            trip_file = tmpdir / "trip.xml"
            route_file = tmpdir / "route.xml"

            # 1. 创建trip.xml
            trip_xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<routes>
    <trip id="od_1" fromTaz="{origin_taz}" toTaz="{dest_taz}" depart="0"/>
</routes>
"""
            trip_file.write_text(trip_xml, encoding='utf-8')

            # 2. 调用duarouter
            cmd = [
                "duarouter",
                "--net-file", str(self.net_file),
                "--additional-files", str(self.taz_file),
                "--trip-files", str(trip_file),
                "--output-file", str(route_file),
                "--ignore-errors", "true",
                "--no-warnings", "true"
            ]

            try:
                result = subprocess.run(
                    cmd,
                    capture_output=True,
                    text=True,
                    timeout=30
                )

                if result.returncode != 0:
                    error_msg = result.stderr if result.stderr else "Unknown error"
                    if verbose:
                        print(f"  ❌ duarouter失败: {error_msg[:100]}")
                    return {
                        'origin_taz': origin_taz,
                        'dest_taz': dest_taz,
                        'success': False,
                        'error': error_msg[:200]
                    }

                # 3. 解析route.xml
                if not route_file.exists():
                    return {
                        'origin_taz': origin_taz,
                        'dest_taz': dest_taz,
                        'success': False,
                        'error': 'Route file not generated'
                    }

                tree = ET.parse(route_file)
                root = tree.getroot()

                # 查找route edges
                route_elem = root.find(".//route")
                if route_elem is None:
                    return {
                        'origin_taz': origin_taz,
                        'dest_taz': dest_taz,
                        'success': False,
                        'error': 'No route found in output'
                    }

                edges_str = route_elem.get('edges', '')
                if not edges_str:
                    return {
                        'origin_taz': origin_taz,
                        'dest_taz': dest_taz,
                        'success': False,
                        'error': 'Empty edge list'
                    }

                edges = edges_str.split()

                # 4. 计算总距离
                total_distance_m = sum(
                    self.edge_lengths.get(edge_id, 0)
                    for edge_id in edges
                )
                distance_km = round(total_distance_m / 1000, 2)

                if verbose:
                    print(f"  ✅ {len(edges)}条边, {distance_km} km")

                return {
                    'origin_taz': origin_taz,
                    'dest_taz': dest_taz,
                    'distance_km': distance_km,
                    'edge_count': len(edges),
                    'edges': edges,
                    'success': True
                }

            except subprocess.TimeoutExpired:
                return {
                    'origin_taz': origin_taz,
                    'dest_taz': dest_taz,
                    'success': False,
                    'error': 'Timeout (30s)'
                }
            except Exception as e:
                return {
                    'origin_taz': origin_taz,
                    'dest_taz': dest_taz,
                    'success': False,
                    'error': str(e)[:200]
                }


def get_db_connection():
    """获取数据库连接"""
    return psycopg2.connect(
        dbname=os.getenv('PGDATABASE', 'homds'),
        user=os.getenv('PGUSER', 'ln'),
        password=os.getenv('PGPASSWORD', ''),
        host=os.getenv('PGHOST', 'localhost'),
        port=os.getenv('PGPORT', '5432')
    )


def fetch_od_pairs(top_n: int = 3000, skip_calculated: bool = True) -> List[Tuple[str, str, int]]:
    """
    从数据库获取待计算的OD对

    Returns:
        List of (origin_id, destination_id, priority_rank)
    """
    conn = get_db_connection()
    cur = conn.cursor()

    if skip_calculated:
        # 仅获取未计算SUMO距离的OD对
        query = """
            SELECT origin_id, destination_id, priority_rank
            FROM highway.od_route_distance
            WHERE priority_rank <= %s
              AND sumo_distance_km IS NULL
            ORDER BY priority_rank
        """
    else:
        # 获取所有Top-N OD对
        query = """
            SELECT origin_id, destination_id, priority_rank
            FROM highway.od_route_distance
            WHERE priority_rank <= %s
            ORDER BY priority_rank
        """

    cur.execute(query, (top_n,))
    results = cur.fetchall()

    cur.close()
    conn.close()

    return results


def update_od_distance(results: List[Dict]):
    """
    批量更新OD距离到数据库

    Args:
        results: List of calculation results
    """
    conn = get_db_connection()
    cur = conn.cursor()

    # 准备更新数据（仅成功的结果）
    successful = [r for r in results if r['success']]

    if not successful:
        print("  ⚠️ 没有成功的结果需要更新")
        cur.close()
        conn.close()
        return

    update_data = [
        (
            r['distance_km'],
            r['edge_count'],
            json.dumps(r['edges']),
            datetime.now(),
            r['origin_taz'],
            r['dest_taz']
        )
        for r in successful
    ]

    update_query = """
        UPDATE highway.od_route_distance
        SET
            sumo_distance_km = %s,
            sumo_edge_count = %s,
            sumo_edges = %s,
            sumo_calculated_at = %s
        WHERE origin_id = %s
          AND destination_id = %s
    """

    execute_batch(cur, update_query, update_data, page_size=100)
    conn.commit()

    print(f"  ✅ 已更新 {len(successful)} 条OD距离")

    cur.close()
    conn.close()


def main():
    parser = argparse.ArgumentParser(description='批量计算Top-N OD对的SUMO路径距离')
    parser.add_argument('--top', type=int, default=100,
                        help='计算Top-N OD对 (默认: 100)')
    parser.add_argument('--batch-size', type=int, default=50,
                        help='批次大小 (默认: 50)')
    parser.add_argument('--skip-calculated', action='store_true', default=True,
                        help='跳过已计算的OD对 (默认: True)')
    parser.add_argument('--verbose', action='store_true',
                        help='显示详细输出')

    args = parser.parse_args()

    print("="*60)
    print(f"批量SUMO路径计算 - Top-{args.top} OD对")
    print("="*60)

    # 验证文件存在
    if not NET_FILE.exists():
        print(f"❌ 路网文件不存在: {NET_FILE}")
        sys.exit(1)

    if not TAZ_FILE.exists():
        print(f"❌ TAZ文件不存在: {TAZ_FILE}")
        sys.exit(1)

    # 创建输出目录
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    # 初始化计算器
    print("\n初始化SUMO计算器...")
    calculator = BatchSUMOCalculator(NET_FILE, TAZ_FILE)

    # 获取待计算OD对
    print(f"\n获取Top-{args.top} OD对...")
    od_pairs = fetch_od_pairs(args.top, args.skip_calculated)

    if not od_pairs:
        print("✅ 所有OD对均已计算完成!")
        sys.exit(0)

    print(f"待计算: {len(od_pairs)} 个OD对")

    # 分批计算
    total_success = 0
    total_failed = 0
    batch_size = args.batch_size

    for i in range(0, len(od_pairs), batch_size):
        batch = od_pairs[i:i+batch_size]
        batch_num = i // batch_size + 1
        total_batches = (len(od_pairs) + batch_size - 1) // batch_size

        print(f"\n批次 {batch_num}/{total_batches} ({len(batch)} 个OD对)...")

        results = []
        for origin_id, dest_id, rank in batch:
            if args.verbose:
                print(f"  [{rank}] {origin_id} → {dest_id}")

            result = calculator.calculate_route_with_duarouter(
                origin_id, dest_id, verbose=args.verbose
            )
            results.append(result)

            if result['success']:
                total_success += 1
            else:
                total_failed += 1

        # 更新数据库
        update_od_distance(results)

        # 保存批次结果
        batch_file = OUTPUT_DIR / f"batch_{batch_num:04d}.json"
        with open(batch_file, 'w', encoding='utf-8') as f:
            json.dump(results, f, indent=2, ensure_ascii=False)

        print(f"  ✓ 批次完成: {sum(r['success'] for r in results)}/{len(results)} 成功")

    # 统计汇总
    print("\n" + "="*60)
    print("计算完成!")
    print("="*60)
    print(f"总计: {len(od_pairs)} 个OD对")
    print(f"成功: {total_success} ({total_success/len(od_pairs)*100:.1f}%)")
    print(f"失败: {total_failed} ({total_failed/len(od_pairs)*100:.1f}%)")
    print(f"\n结果已保存到: {OUTPUT_DIR}")
    print("="*60)


if __name__ == '__main__':
    main()
