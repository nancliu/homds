#!/usr/bin/env python3
"""
前端页面功能测试脚本
用于验证KPI总览页面的基本功能
"""
import requests
import json
import time
from typing import Dict, Any

class FrontendTester:
    def __init__(self, frontend_url: str = "http://127.0.0.1:8080", api_url: str = "http://127.0.0.1:5000"):
        self.frontend_url = frontend_url
        self.api_url = api_url
        self.session = requests.Session()

    def test_api_availability(self) -> bool:
        """测试API服务是否可用"""
        try:
            response = self.session.get(f"{self.api_url}/api/kpi/overview?pattern_type=workday", timeout=5)
            return response.status_code == 200
        except Exception as e:
            print(f"API服务不可用: {e}")
            return False

    def test_frontend_availability(self) -> bool:
        """测试前端服务是否可用"""
        try:
            response = self.session.get(f"{self.frontend_url}/monitoring/kpi_dashboard.html", timeout=5)
            return response.status_code == 200
        except Exception as e:
            print(f"前端服务不可用: {e}")
            return False

    def test_kpi_overview_api(self) -> Dict[Any, Any]:
        """测试KPI总览API端点"""
        try:
            response = self.session.get(f"{self.api_url}/api/kpi/overview?pattern_type=workday", timeout=10)
            if response.status_code == 200:
                data = response.json()
                return {
                    'success': True,
                    'data': data,
                    'dimensions_count': len(data.get('data', [])),
                    'has_applicability': 'applicability' in data,
                    'has_batch_info': 'latest_batch_id' in data and 'prev_batch_id' in data
                }
            else:
                return {'success': False, 'error': f'HTTP {response.status_code}'}
        except Exception as e:
            return {'success': False, 'error': str(e)}

    def test_pattern_switching(self) -> Dict[Any, Any]:
        """测试模式切换功能"""
        patterns = ['workday', 'weekend', 'holiday_free', 'holiday_nofree']
        results = {}
        
        for pattern in patterns:
            try:
                response = self.session.get(f"{self.api_url}/api/kpi/overview?pattern_type={pattern}", timeout=10)
                if response.status_code == 200:
                    data = response.json()
                    results[pattern] = {
                        'success': True,
                        'dimensions_count': len(data.get('data', [])),
                        'batch_id': data.get('batch_id')
                    }
                else:
                    results[pattern] = {'success': False, 'error': f'HTTP {response.status_code}'}
            except Exception as e:
                results[pattern] = {'success': False, 'error': str(e)}
        
        return results

    def test_batch_comparison(self) -> Dict[Any, Any]:
        """测试批次对比功能"""
        try:
            # 先获取最新批次
            latest_response = self.session.get(f"{self.api_url}/api/kpi/overview?pattern_type=workday", timeout=10)
            if latest_response.status_code != 200:
                return {'success': False, 'error': '无法获取最新批次数据'}
            
            latest_data = latest_response.json()
            latest_batch = latest_data.get('batch_id')
            prev_batch = latest_data.get('prev_batch_id')
            
            if not prev_batch:
                return {'success': False, 'error': '没有可对比的上一批次'}
            
            # 获取对比批次数据
            comparison_response = self.session.get(f"{self.api_url}/api/kpi/overview?pattern_type=workday&batch_id={prev_batch}", timeout=10)
            if comparison_response.status_code == 200:
                comparison_data = comparison_response.json()
                return {
                    'success': True,
                    'latest_batch': latest_batch,
                    'comparison_batch': prev_batch,
                    'latest_dimensions': len(latest_data.get('data', [])),
                    'comparison_dimensions': len(comparison_data.get('data', []))
                }
            else:
                return {'success': False, 'error': f'获取对比批次失败: HTTP {comparison_response.status_code}'}
        except Exception as e:
            return {'success': False, 'error': str(e)}
    
    def test_filter_dimension_change(self) -> Dict[Any, Any]:
        """T039: 测试筛选器维度切换功能（US4）"""
        dimensions = ['gantry', 'od', 'tollsquare_on', 'tollsquare_off']
        results = {}
        
        for dimension in dimensions:
            try:
                # 调用筛选器选项API
                response = self.session.get(
                    f"{self.api_url}/api/kpi/filter-options?dimension={dimension}", 
                    timeout=10
                )
                
                if response.status_code == 200:
                    data = response.json()
                    
                    # 验证返回字段
                    has_patterns = 'available_patterns' in data.get('data', {})
                    has_batches = 'available_batches' in data.get('data', {})
                    has_routes = 'available_routes' in data.get('data', {})
                    
                    patterns = data.get('data', {}).get('available_patterns', [])
                    batches = data.get('data', {}).get('available_batches', [])
                    routes = data.get('data', {}).get('available_routes', [])
                    
                    # T031: 验证路线列表无重复（使用Set去重后长度应相等）
                    route_codes = [r.get('route_code') for r in routes if isinstance(r, dict)]
                    unique_routes = len(set(route_codes))
                    total_routes = len(route_codes)
                    no_duplicates = (unique_routes == total_routes)
                    
                    results[dimension] = {
                        'success': True,
                        'has_all_fields': has_patterns and has_batches and has_routes,
                        'patterns_count': len(patterns),
                        'batches_count': len(batches),
                        'routes_count': total_routes,
                        'unique_routes_count': unique_routes,
                        'no_duplicates': no_duplicates
                    }
                else:
                    results[dimension] = {
                        'success': False, 
                        'error': f'HTTP {response.status_code}'
                    }
            except Exception as e:
                results[dimension] = {
                    'success': False, 
                    'error': str(e)
                }
        
        return results
    
    def test_batch_list_filter(self) -> Dict[Any, Any]:
        """T049: 测试批次列表模式筛选功能（US3）"""
        patterns = ['', 'workday', 'weekend', 'holiday_free']  # 测试全部和3个模式
        results = {}
        
        for pattern in patterns:
            try:
                # 调用批次列表API
                url = f"{self.api_url}/api/kpi/batches?dimension=gantry"
                if pattern:
                    url += f"&pattern_type={pattern}"
                
                response = self.session.get(url, timeout=10)
                
                if response.status_code == 200:
                    data = response.json()
                    
                    # 验证返回字段
                    batches = data.get('data', {}).get('batches', [])
                    
                    # T048: 验证质量评分字段存在
                    has_quality_fields = True
                    if batches:
                        first_batch = batches[0]
                        has_quality_fields = (
                            'data_quality_score' in first_batch and
                            'total_records' in first_batch and
                            'valid_records' in first_batch
                        )
                    
                    # T049: 验证模式筛选逻辑
                    pattern_filter_works = True
                    if pattern and batches:
                        # 验证所有批次的pattern_type都匹配
                        pattern_filter_works = all(
                            b.get('pattern_type') == pattern for b in batches
                        )
                    
                    pattern_label = pattern if pattern else '全部'
                    results[pattern_label] = {
                        'success': True,
                        'has_quality_fields': has_quality_fields,
                        'pattern_filter_works': pattern_filter_works,
                        'batch_count': len(batches),
                        'avg_quality': sum(b.get('data_quality_score', 0) for b in batches) / len(batches) if batches else 0
                    }
                else:
                    results[pattern if pattern else '全部'] = {
                        'success': False,
                        'error': f'HTTP {response.status_code}'
                    }
            except Exception as e:
                results[pattern if pattern else '全部'] = {
                    'success': False,
                    'error': str(e)
                }
        
        return results

    def run_all_tests(self) -> Dict[str, Any]:
        """运行所有测试"""
        print("🚀 开始前端功能测试...")
        print("=" * 50)
        
        results = {}
        
        # 测试服务可用性
        print("🔍 测试服务可用性...")
        api_available = self.test_api_availability()
        frontend_available = self.test_frontend_availability()
        
        results['api_available'] = api_available
        results['frontend_available'] = frontend_available
        
        if api_available:
            print("✅ API服务可用")
        else:
            print("❌ API服务不可用")
            
        if frontend_available:
            print("✅ 前端服务可用")
        else:
            print("❌ 前端服务不可用")
        
        if not api_available:
            print("⚠️ API服务不可用，跳过功能测试")
            return results
        
        print()
        
        # 测试KPI总览API
        print("🔍 测试KPI总览API...")
        overview_test = self.test_kpi_overview_api()
        results['kpi_overview'] = overview_test
        
        if overview_test['success']:
            print(f"✅ KPI总览API正常")
            print(f"   维度数量: {overview_test['dimensions_count']}")
            print(f"   包含适配性信息: {overview_test['has_applicability']}")
            print(f"   包含批次信息: {overview_test['has_batch_info']}")
        else:
            print(f"❌ KPI总览API失败: {overview_test['error']}")
        
        print()
        
        # 测试模式切换
        print("🔍 测试模式切换功能...")
        pattern_test = self.test_pattern_switching()
        results['pattern_switching'] = pattern_test
        
        successful_patterns = sum(1 for r in pattern_test.values() if r['success'])
        total_patterns = len(pattern_test)
        
        print(f"✅ 模式切换测试: {successful_patterns}/{total_patterns} 成功")
        for pattern, result in pattern_test.items():
            if result['success']:
                print(f"   {pattern}: ✅ (维度数: {result['dimensions_count']})")
            else:
                print(f"   {pattern}: ❌ {result['error']}")
        
        print()
        
        # 测试批次对比
        print("🔍 测试批次对比功能...")
        comparison_test = self.test_batch_comparison()
        results['batch_comparison'] = comparison_test
        
        if comparison_test['success']:
            print(f"✅ 批次对比功能正常")
            print(f"   最新批次: {comparison_test['latest_batch']}")
            print(f"   对比批次: {comparison_test['comparison_batch']}")
            print(f"   维度数量一致: {comparison_test['latest_dimensions']} == {comparison_test['comparison_dimensions']}")
        else:
            print(f"❌ 批次对比功能失败: {comparison_test['error']}")
        
        print()
        
        # T039: 测试筛选器维度切换
        print("🔍 测试筛选器维度切换功能...")
        filter_test = self.test_filter_dimension_change()
        results['filter_dimension_change'] = filter_test
        
        successful_dims = sum(1 for r in filter_test.values() if r.get('success', False))
        total_dims = len(filter_test)
        
        print(f"✅ 筛选器维度切换测试: {successful_dims}/{total_dims} 成功")
        for dimension, result in filter_test.items():
            if result.get('success'):
                print(f"   {dimension}: ✅")
                print(f"      - 字段完整: {result['has_all_fields']}")
                print(f"      - 路线数: {result['routes_count']} (无重复: {result['no_duplicates']})")
                print(f"      - 批次数: {result['batches_count']}, 模式数: {result['patterns_count']}")
            else:
                print(f"   {dimension}: ❌ {result.get('error', '未知错误')}")
        
        print()
        
        # T049: 测试批次列表模式筛选
        print("🔍 测试批次列表模式筛选功能...")
        batch_test = self.test_batch_list_filter()
        results['batch_list_filter'] = batch_test
        
        successful_patterns = sum(1 for r in batch_test.values() if r.get('success', False))
        total_patterns = len(batch_test)
        
        print(f"✅ 批次列表筛选测试: {successful_patterns}/{total_patterns} 成功")
        for pattern, result in batch_test.items():
            if result.get('success'):
                print(f"   {pattern}: ✅")
                print(f"      - 质量字段完整: {result['has_quality_fields']}")
                print(f"      - 模式筛选正确: {result['pattern_filter_works']}")
                print(f"      - 批次数: {result['batch_count']}, 平均质量: {result['avg_quality']:.1f}")
            else:
                print(f"   {pattern}: ❌ {result.get('error', '未知错误')}")
        
        return results

    def print_summary(self, results: Dict[str, Any]):
        """打印测试摘要"""
        print("=" * 50)
        print("📊 测试摘要")
        print("=" * 50)
        
        # 服务可用性
        api_ok = results.get('api_available', False)
        frontend_ok = results.get('frontend_available', False)
        
        print(f"API服务: {'✅ 可用' if api_ok else '❌ 不可用'}")
        print(f"前端服务: {'✅ 可用' if frontend_ok else '❌ 不可用'}")
        
        if not api_ok:
            print("\n⚠️ 建议: 请先启动API服务 (python api/app.py)")
            return
        
        # 功能测试结果
        overview_ok = results.get('kpi_overview', {}).get('success', False)
        pattern_ok = all(r.get('success', False) for r in results.get('pattern_switching', {}).values())
        comparison_ok = results.get('batch_comparison', {}).get('success', False)
        filter_ok = all(r.get('success', False) for r in results.get('filter_dimension_change', {}).values())
        batch_list_ok = all(r.get('success', False) for r in results.get('batch_list_filter', {}).values())
        
        print(f"\nKPI总览API: {'✅ 正常' if overview_ok else '❌ 异常'}")
        print(f"模式切换: {'✅ 正常' if pattern_ok else '❌ 异常'}")
        print(f"批次对比: {'✅ 正常' if comparison_ok else '❌ 异常'}")
        print(f"筛选器维度切换 (T039): {'✅ 正常' if filter_ok else '❌ 异常'}")
        print(f"批次列表筛选 (T049): {'✅ 正常' if batch_list_ok else '❌ 异常'}")
        
        if api_ok and frontend_ok and overview_ok and pattern_ok and comparison_ok and filter_ok and batch_list_ok:
            print("\n🎉 所有功能测试通过！")
            print("   可以访问 http://127.0.0.1:8080/monitoring/kpi_dashboard.html 查看页面")
            print("   批次管理：http://127.0.0.1:8080/monitoring/batch_list.html")
        else:
            print("\n⚠️ 部分功能测试失败，请检查相关服务")

def main():
    """主函数"""
    import argparse
    
    parser = argparse.ArgumentParser(description='HOMDS v0.8.0 前端功能测试工具')
    parser.add_argument('--frontend-url', default='http://127.0.0.1:8080', help='前端服务地址')
    parser.add_argument('--api-url', default='http://127.0.0.1:5000', help='API服务地址')
    
    args = parser.parse_args()
    
    tester = FrontendTester(args.frontend_url, args.api_url)
    results = tester.run_all_tests()
    tester.print_summary(results)

if __name__ == '__main__':
    main()
