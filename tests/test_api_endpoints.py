#!/usr/bin/env python3
"""
API端点测试脚本
用于验证v0.8.0 KPI系统的API端点功能
"""
import requests
import json
import sys
from typing import Dict, Any

class APITester:
    def __init__(self, base_url: str = "http://127.0.0.1:5000"):
        self.base_url = base_url
        self.session = requests.Session()
        self.session.headers.update({
            'Content-Type': 'application/json',
            'Accept': 'application/json'
        })

    def test_endpoint(self, endpoint: str, method: str = 'GET', data: Dict[Any, Any] = None) -> Dict[Any, Any]:
        """测试单个API端点"""
        url = f"{self.base_url}{endpoint}"
        
        try:
            if method.upper() == 'GET':
                response = self.session.get(url, params=data)
            elif method.upper() == 'POST':
                response = self.session.post(url, json=data)
            else:
                raise ValueError(f"不支持的HTTP方法: {method}")
            
            response.raise_for_status()
            return {
                'success': True,
                'status_code': response.status_code,
                'data': response.json()
            }
        except requests.exceptions.RequestException as e:
            return {
                'success': False,
                'error': str(e),
                'status_code': getattr(e.response, 'status_code', None) if hasattr(e, 'response') else None
            }

    def test_kpi_dashboard(self) -> Dict[Any, Any]:
        """测试KPI仪表板端点"""
        print("🔍 测试KPI仪表板端点...")
        return self.test_endpoint('/api/kpi/dashboard', 'GET', {
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'limit': 10
        })

    def test_kpi_trend(self) -> Dict[Any, Any]:
        """测试KPI趋势端点"""
        print("🔍 测试KPI趋势端点...")
        return self.test_endpoint('/api/kpi/trend', 'GET', {
            'entity_id': 'G000551002000110010',
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'kpi_name': 'speed_mean',
            'limit': 10
        })

    def test_kpi_comparison(self) -> Dict[Any, Any]:
        """测试批次对比端点"""
        print("🔍 测试批次对比端点...")
        return self.test_endpoint('/api/kpi/comparison', 'GET', {
            'batch_ids': '20250922_20250928,20250915_20250921',
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'entity_limit': 5
        })

    def test_weekly_pattern(self) -> Dict[Any, Any]:
        """测试周模式端点"""
        print("🔍 测试周模式端点...")
        return self.test_endpoint('/api/kpi/weekly-pattern', 'GET', {
            'dimension': 'gantry',
            'entity_limit': 5
        })

    def test_data_quality(self) -> Dict[Any, Any]:
        """测试数据质量端点"""
        print("🔍 测试数据质量端点...")
        return self.test_endpoint('/api/kpi/data-quality', 'GET', {
            'dimension': 'gantry'
        })

    def test_entities(self) -> Dict[Any, Any]:
        """测试实体列表端点"""
        print("🔍 测试实体列表端点...")
        return self.test_endpoint('/api/kpi/entities', 'GET', {
            'dimension': 'gantry',
            'limit': 10
        })

    def test_trend_detection(self) -> Dict[Any, Any]:
        """测试趋势检测端点"""
        print("🔍 测试趋势检测端点...")
        return self.test_endpoint('/api/trend/run', 'POST', {
            'batch_id': '20250922_20250928',
            'limit': 5
        })

    def test_driver_analysis(self) -> Dict[Any, Any]:
        """测试驱动因素分析端点"""
        print("🔍 测试驱动因素分析端点...")
        return self.test_endpoint('/api/trend/driver', 'POST', {
            'batch_id': '20250922_20250928',
            'entity_id': 'G000551002000110010',
            'kpi_name': 'speed_mean'
        })

    def test_kpi_overview(self) -> Dict[Any, Any]:
        """测试KPI总览端点"""
        print("🔍 测试KPI总览端点...")
        return self.test_endpoint('/api/kpi/overview', 'GET', {
            'pattern_type': 'workday'
        })
    
    def test_filter_options(self) -> Dict[Any, Any]:
        """T038: 测试筛选器选项端点（US4）"""
        print("🔍 测试筛选器选项端点...")
        return self.test_endpoint('/api/kpi/filter-options', 'GET', {
            'dimension': 'gantry'
        })
    
    def test_batches_with_quality_score(self) -> Dict[Any, Any]:
        """T048: 测试批次列表端点（增强版，包含质量评分）(US3)"""
        print("🔍 测试批次列表端点（增强版）...")
        return self.test_endpoint('/api/kpi/batches', 'GET', {
            'dimension': 'gantry',
            'pattern_type': 'workday'
        })

    def test_kpi_dashboard_includes_speed_percentiles(self) -> Dict[Any, Any]:
        """T010: 测试KPI仪表板包含速度百分位数 (US1)"""
        print("🔍 测试KPI仪表板包含speed_p50和speed_p85...")
        result = self.test_endpoint('/api/kpi/dashboard', 'GET', {
            'dimension': 'gantry',
            'pattern_type': 'workday',
            'limit': 10
        })

        if result['success'] and 'data' in result:
            response_data = result['data']
            # Check for code 0 (success) and nested data structure
            if response_data.get('code') == 0 and 'data' in response_data:
                nested_data = response_data['data']
                # Check kpi_data array
                if 'kpi_data' in nested_data and nested_data['kpi_data']:
                    records = nested_data['kpi_data']
                    if len(records) > 0:
                        first_record = records[0]
                        # Check if speed_p50 and speed_p85 are in the response
                        has_speed_p50 = 'speed_p50' in first_record
                        has_speed_p85 = 'speed_p85' in first_record

                        if has_speed_p50 and has_speed_p85:
                            print(f"   ✅ speed_p50和speed_p85字段存在")
                            print(f"   示例值: speed_p50={first_record.get('speed_p50')}, speed_p85={first_record.get('speed_p85')}")
                            result['speed_percentiles_present'] = True
                        else:
                            print(f"   ❌ 缺少字段: speed_p50={has_speed_p50}, speed_p85={has_speed_p85}")
                            result['speed_percentiles_present'] = False
                            result['success'] = False
                            result['error'] = "Missing speed_p50 or speed_p85 fields"
                    else:
                        print(f"   ⚠️ kpi_data数组为空")
                        result['speed_percentiles_present'] = False
                else:
                    print(f"   ⚠️ 无kpi_data字段")
                    result['speed_percentiles_present'] = False
            else:
                print(f"   ⚠️ API返回格式异常 (code={response_data.get('code')})")
                result['speed_percentiles_present'] = False

        return result

    def run_all_tests(self) -> Dict[str, Dict[Any, Any]]:
        """运行所有测试"""
        print("🚀 开始API端点测试...")
        print("=" * 50)
        
        tests = {
            'kpi_dashboard': self.test_kpi_dashboard,
            'kpi_trend': self.test_kpi_trend,
            'kpi_comparison': self.test_kpi_comparison,
            'weekly_pattern': self.test_weekly_pattern,
            'data_quality': self.test_data_quality,
            'entities': self.test_entities,
            'trend_detection': self.test_trend_detection,
            'driver_analysis': self.test_driver_analysis,
            'kpi_overview': self.test_kpi_overview,
            'filter_options': self.test_filter_options,  # T038: 筛选器选项测试
            'batches_with_quality': self.test_batches_with_quality_score,  # T048: 批次质量评分测试
            'speed_percentiles': self.test_kpi_dashboard_includes_speed_percentiles  # T010: 速度百分位数测试 (US1)
        }
        
        results = {}
        for test_name, test_func in tests.items():
            try:
                result = test_func()
                results[test_name] = result
                
                if result['success']:
                    print(f"✅ {test_name}: 成功 (状态码: {result['status_code']})")
                    if 'data' in result and 'code' in result['data']:
                        print(f"   响应代码: {result['data']['code']}")
                        if 'data' in result['data']:
                            data_keys = list(result['data']['data'].keys()) if isinstance(result['data']['data'], dict) else 'N/A'
                            print(f"   数据字段: {data_keys}")
                else:
                    print(f"❌ {test_name}: 失败")
                    print(f"   错误: {result['error']}")
                    if result['status_code']:
                        print(f"   状态码: {result['status_code']}")
                
                print()
                
            except Exception as e:
                print(f"❌ {test_name}: 异常 - {str(e)}")
                results[test_name] = {'success': False, 'error': str(e)}
                print()
        
        return results

    def print_summary(self, results: Dict[str, Dict[Any, Any]]):
        """打印测试摘要"""
        print("=" * 50)
        print("📊 测试摘要")
        print("=" * 50)
        
        total_tests = len(results)
        successful_tests = sum(1 for r in results.values() if r['success'])
        failed_tests = total_tests - successful_tests
        
        print(f"总测试数: {total_tests}")
        print(f"成功: {successful_tests}")
        print(f"失败: {failed_tests}")
        print(f"成功率: {(successful_tests/total_tests)*100:.1f}%")
        
        if failed_tests > 0:
            print("\n❌ 失败的测试:")
            for test_name, result in results.items():
                if not result['success']:
                    print(f"  - {test_name}: {result.get('error', '未知错误')}")
        
        print("\n🎯 建议:")
        if successful_tests == total_tests:
            print("  所有API端点测试通过！可以开始前端集成测试。")
        elif successful_tests > 0:
            print("  部分API端点工作正常，请检查失败的端点。")
        else:
            print("  所有API端点测试失败，请检查后端服务是否正常运行。")

def main():
    """主函数"""
    import argparse
    
    parser = argparse.ArgumentParser(description='HOMDS v0.8.0 API端点测试工具')
    parser.add_argument('--url', default='http://127.0.0.1:5000', help='API服务器地址')
    parser.add_argument('--test', help='运行特定测试 (kpi_dashboard, kpi_trend, etc.)')
    
    args = parser.parse_args()
    
    tester = APITester(args.url)
    
    if args.test:
        # 运行特定测试
        test_method = getattr(tester, f'test_{args.test}', None)
        if test_method:
            result = test_method()
            print(json.dumps(result, indent=2, ensure_ascii=False))
        else:
            print(f"❌ 未找到测试: {args.test}")
            sys.exit(1)
    else:
        # 运行所有测试
        results = tester.run_all_tests()
        tester.print_summary(results)
        
        # 如果有失败的测试，退出码为1
        if any(not r['success'] for r in results.values()):
            sys.exit(1)

if __name__ == '__main__':
    main()

