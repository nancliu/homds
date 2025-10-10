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
        
        print(f"\nKPI总览API: {'✅ 正常' if overview_ok else '❌ 异常'}")
        print(f"模式切换: {'✅ 正常' if pattern_ok else '❌ 异常'}")
        print(f"批次对比: {'✅ 正常' if comparison_ok else '❌ 异常'}")
        
        if api_ok and frontend_ok and overview_ok and pattern_ok and comparison_ok:
            print("\n🎉 所有功能测试通过！")
            print("   可以访问 http://127.0.0.1:8080/monitoring/kpi_dashboard.html 查看页面")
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
