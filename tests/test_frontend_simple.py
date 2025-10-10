#!/usr/bin/env python3
"""
简化的前端功能测试脚本
验证KPI总览页面的基本功能
"""
import requests
import time
import json

class FrontendTester:
    def __init__(self):
        self.api_url = "http://127.0.0.1:5000"
        self.frontend_url = "http://127.0.0.1:8080"

    def test_api_availability(self):
        """测试API可用性"""
        print("🔍 测试API可用性...")
        try:
            response = requests.get(f"{self.api_url}/health", timeout=10)
            if response.status_code == 200:
                data = response.json()
                print(f"✅ API正常: {data['service']} v{data['version']}")
                return True
            else:
                print(f"❌ API返回错误状态码: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ API调用失败: {e}")
            return False

    def test_kpi_api(self):
        """测试KPI总览API"""
        print("🔍 测试KPI总览API...")
        try:
            response = requests.get(f"{self.api_url}/api/kpi/overview?pattern_type=workday", timeout=10)
            if response.status_code == 200:
                data = response.json()
                print(f"✅ KPI API正常，返回 {len(data.get('data', []))} 个维度")
                
                # 检查数据结构
                if 'data' in data and len(data['data']) == 4:
                    dimensions = [item['dimension'] for item in data['data']]
                    print(f"   维度: {', '.join(dimensions)}")
                    
                    # 检查门架数据
                    gantry_data = next((item for item in data['data'] if item['dimension'] == 'gantry'), None)
                    if gantry_data:
                        print(f"   门架数据: 速度={gantry_data.get('speed_mean', 'N/A')}, 流量={gantry_data.get('flow_mean', 'N/A')}")
                    
                    return True
                else:
                    print("❌ KPI数据结构异常")
                    return False
            else:
                print(f"❌ KPI API返回错误状态码: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ KPI API调用失败: {e}")
            return False

    def test_frontend_page(self):
        """测试前端页面"""
        print("🔍 测试前端页面...")
        try:
            response = requests.get(f"{self.frontend_url}/monitoring/kpi_dashboard.html", timeout=10)
            if response.status_code == 200:
                content = response.text
                
                # 检查关键元素
                checks = [
                    ("页面标题", "KPI" in content),
                    ("模式切换按钮", "pattern-btn" in content),
                    ("信息条", "info-bar" in content),
                    ("卡片容器", "kpi-cards-container" in content),
                    ("API客户端", "api-client.js" in content),
                    ("ECharts库", "echarts" in content.lower())
                ]
                
                all_passed = True
                for name, check in checks:
                    if check:
                        print(f"✅ {name}: 正常")
                    else:
                        print(f"❌ {name}: 异常")
                        all_passed = False
                
                return all_passed
            else:
                print(f"❌ 前端页面返回错误状态码: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ 前端页面访问失败: {e}")
            return False

    def test_mode_switching(self):
        """测试模式切换API"""
        print("🔍 测试模式切换...")
        patterns = ['workday', 'weekend', 'holiday_free', 'holiday_nofree']
        
        for pattern in patterns:
            try:
                response = requests.get(f"{self.api_url}/api/kpi/overview?pattern_type={pattern}", timeout=10)
                if response.status_code == 200:
                    data = response.json()
                    print(f"✅ {pattern}: 正常 (批次: {data.get('batch_id', 'N/A')})")
                else:
                    print(f"❌ {pattern}: 错误状态码 {response.status_code}")
                    return False
            except Exception as e:
                print(f"❌ {pattern}: 调用失败 - {e}")
                return False
        
        return True

    def test_batch_api(self):
        """测试批次列表API"""
        print("🔍 测试批次列表API...")
        try:
            response = requests.get(f"{self.api_url}/api/kpi/batches?pattern_type=workday", timeout=10)
            if response.status_code == 200:
                data = response.json()
                if data['code'] == 0:
                    batches = data['data']['batches']
                    print(f"✅ 批次API正常，返回 {len(batches)} 个批次")
                    print(f"   当前批次: {data['data']['current_batch']}")
                    print(f"   批次列表: {', '.join(batches[:3])}...")
                    return True
                else:
                    print(f"❌ 批次API返回错误: {data['message']}")
                    return False
            else:
                print(f"❌ 批次API返回错误状态码: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ 批次API调用失败: {e}")
            return False

    def test_batch_comparison(self):
        """测试批次对比功能"""
        print("🔍 测试批次对比...")
        try:
            # 获取当前批次
            current_response = requests.get(f"{self.api_url}/api/kpi/overview?pattern_type=workday", timeout=10)
            if current_response.status_code != 200:
                print("❌ 无法获取当前批次数据")
                return False
            
            current_data = current_response.json()
            current_batch = current_data.get('batch_id')
            prev_batch = current_data.get('prev_batch_id')
            
            print(f"   当前批次: {current_batch}")
            print(f"   对比批次: {prev_batch}")
            
            if prev_batch:
                # 测试对比批次API
                compare_response = requests.get(f"{self.api_url}/api/kpi/overview?pattern_type=workday&batch_id={prev_batch}", timeout=10)
                if compare_response.status_code == 200:
                    print("✅ 批次对比API正常")
                    return True
                else:
                    print(f"❌ 批次对比API错误: {compare_response.status_code}")
                    return False
            else:
                print("⚠️ 没有可对比的批次")
                return True
                
        except Exception as e:
            print(f"❌ 批次对比测试失败: {e}")
            return False

    def run_all_tests(self):
        """运行所有测试"""
        print("🚀 开始KPI总览功能测试...")
        print("=" * 50)
        
        results = {}
        
        # 测试API可用性
        results['api_available'] = self.test_api_availability()
        print()
        
        # 测试KPI API
        results['kpi_api'] = self.test_kpi_api()
        print()
        
        # 测试前端页面
        results['frontend_page'] = self.test_frontend_page()
        print()
        
        # 测试模式切换
        results['mode_switching'] = self.test_mode_switching()
        print()
        
        # 测试批次API
        results['batch_api'] = self.test_batch_api()
        print()
        
        # 测试批次对比
        results['batch_comparison'] = self.test_batch_comparison()
        print()
        
        return results

    def print_summary(self, results):
        """打印测试摘要"""
        print("=" * 50)
        print("📊 测试摘要")
        print("=" * 50)
        
        # 服务可用性
        api_ok = results.get('api_available', False)
        kpi_api_ok = results.get('kpi_api', False)
        frontend_ok = results.get('frontend_page', False)
        
        print(f"API服务: {'✅ 可用' if api_ok else '❌ 不可用'}")
        print(f"KPI API: {'✅ 正常' if kpi_api_ok else '❌ 异常'}")
        print(f"前端页面: {'✅ 正常' if frontend_ok else '❌ 异常'}")
        
        if not api_ok or not frontend_ok:
            print("\n⚠️ 建议: 请先启动服务")
            print("   .\\start_v0.8.0.ps1 start")
            return
        
        # 功能测试结果
        mode_ok = results.get('mode_switching', False)
        batch_api_ok = results.get('batch_api', False)
        batch_ok = results.get('batch_comparison', False)
        
        print(f"\n模式切换: {'✅ 正常' if mode_ok else '❌ 异常'}")
        print(f"批次API: {'✅ 正常' if batch_api_ok else '❌ 异常'}")
        print(f"批次对比: {'✅ 正常' if batch_ok else '❌ 异常'}")
        
        if all([api_ok, kpi_api_ok, frontend_ok, mode_ok, batch_api_ok, batch_ok]):
            print("\n🎉 所有功能测试通过！")
            print("   可以访问 http://127.0.0.1:8080/monitoring/kpi_dashboard.html 查看页面")
            print("   页面功能包括:")
            print("   - 模式切换 (工作日/周末/节假日)")
            print("   - 批次对比")
            print("   - KPI卡片展示")
            print("   - 点击跳转到趋势分析")
        else:
            print("\n⚠️ 部分功能测试失败，请检查相关服务")

def main():
    """主函数"""
    tester = FrontendTester()
    results = tester.run_all_tests()
    tester.print_summary(results)

if __name__ == '__main__':
    main()