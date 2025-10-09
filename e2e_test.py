#!/usr/bin/env python3
"""
端到端测试脚本
验证HOMDS v0.8.0前后端集成
"""
import requests
import json
import time
from pathlib import Path

class E2ETester:
    def __init__(self, api_base_url="http://127.0.0.1:5000"):
        self.api_base_url = api_base_url
        self.session = requests.Session()
        self.session.proxies = {'http': None, 'https': None}
        
    def test_api_endpoints(self):
        """测试所有API端点"""
        print("🔍 测试API端点...")
        
        endpoints = [
            {
                'name': 'KPI仪表板',
                'url': '/api/kpi/dashboard',
                'params': {'dimension': 'gantry', 'pattern_type': 'workday', 'limit': 5}
            },
            {
                'name': 'KPI趋势',
                'url': '/api/kpi/trend',
                'params': {'entity_id': 'G420151001001220010', 'dimension': 'gantry', 'pattern_type': 'workday', 'kpi_name': 'speed_mean', 'limit': 5}
            },
            {
                'name': '周模式',
                'url': '/api/kpi/weekly-pattern',
                'params': {'dimension': 'gantry', 'entity_limit': 5}
            },
            {
                'name': '数据质量',
                'url': '/api/kpi/data-quality',
                'params': {'dimension': 'gantry'}
            },
            {
                'name': '实体列表',
                'url': '/api/kpi/entities',
                'params': {'dimension': 'gantry', 'limit': 10}
            }
        ]
        
        results = {}
        for endpoint in endpoints:
            try:
                response = self.session.get(
                    f"{self.api_base_url}{endpoint['url']}",
                    params=endpoint['params'],
                    timeout=10
                )
                
                if response.status_code == 200:
                    data = response.json()
                    if data.get('code') == 0:
                        results[endpoint['name']] = {
                            'status': 'success',
                            'data_count': len(data.get('data', {}).get('kpi_data', [])) if 'kpi_data' in data.get('data', {}) else 'N/A'
                        }
                        print(f"✅ {endpoint['name']}: 成功")
                    else:
                        results[endpoint['name']] = {'status': 'error', 'message': data.get('message')}
                        print(f"❌ {endpoint['name']}: {data.get('message')}")
                else:
                    results[endpoint['name']] = {'status': 'error', 'message': f'HTTP {response.status_code}'}
                    print(f"❌ {endpoint['name']}: HTTP {response.status_code}")
                    
            except Exception as e:
                results[endpoint['name']] = {'status': 'error', 'message': str(e)}
                print(f"❌ {endpoint['name']}: {str(e)}")
        
        return results
    
    def test_frontend_pages(self):
        """测试前端页面"""
        print("\n🌐 测试前端页面...")
        
        # 检查前端页面文件是否存在
        web_dir = Path("web/monitoring")
        pages = [
            'kpi_dashboard.html',
            'kpi_trend.html',
            'api_test.html'
        ]
        
        results = {}
        for page in pages:
            page_path = web_dir / page
            if page_path.exists():
                results[page] = {'status': 'exists', 'size': page_path.stat().st_size}
                print(f"✅ {page}: 存在 ({page_path.stat().st_size} bytes)")
            else:
                results[page] = {'status': 'missing'}
                print(f"❌ {page}: 不存在")
        
        return results
    
    def test_data_quality(self):
        """测试数据质量"""
        print("\n📊 测试数据质量...")
        
        try:
            # 获取KPI仪表板数据
            response = self.session.get(
                f"{self.api_base_url}/api/kpi/dashboard",
                params={'dimension': 'gantry', 'pattern_type': 'workday', 'limit': 100},
                timeout=10
            )
            
            if response.status_code == 200:
                data = response.json()
                if data.get('code') == 0:
                    kpi_data = data.get('data', {}).get('kpi_data', [])
                    summary = data.get('data', {}).get('summary', {})
                    
                    # 分析数据质量
                    total_entities = summary.get('total_entities', 0)
                    avg_speed = summary.get('avg_speed', 0)
                    avg_flow = summary.get('avg_peak_flow', 0)
                    
                    # 检查数据完整性
                    complete_records = len([item for item in kpi_data if item.get('speed_mean') is not None])
                    completeness = (complete_records / len(kpi_data) * 100) if kpi_data else 0
                    
                    quality_report = {
                        'total_entities': total_entities,
                        'avg_speed': round(float(avg_speed), 2) if avg_speed else 0,
                        'avg_flow': round(float(avg_flow), 2) if avg_flow else 0,
                        'completeness': round(completeness, 2),
                        'sample_records': len(kpi_data)
                    }
                    
                    print(f"📈 数据质量报告:")
                    print(f"   总实体数: {total_entities}")
                    print(f"   平均速度: {quality_report['avg_speed']} km/h")
                    print(f"   平均流量: {quality_report['avg_flow']} veh/h")
                    print(f"   数据完整性: {quality_report['completeness']}%")
                    print(f"   样本记录数: {quality_report['sample_records']}")
                    
                    return quality_report
                else:
                    print(f"❌ 数据获取失败: {data.get('message')}")
                    return None
            else:
                print(f"❌ API请求失败: HTTP {response.status_code}")
                return None
                
        except Exception as e:
            print(f"❌ 数据质量测试失败: {str(e)}")
            return None
    
    def run_comprehensive_test(self):
        """运行综合测试"""
        print("🚀 HOMDS v0.8.0 端到端测试")
        print("=" * 50)
        
        # 测试API端点
        api_results = self.test_api_endpoints()
        
        # 测试前端页面
        frontend_results = self.test_frontend_pages()
        
        # 测试数据质量
        data_quality = self.test_data_quality()
        
        # 生成测试报告
        print("\n📋 测试报告")
        print("=" * 50)
        
        # API测试结果
        api_success = sum(1 for r in api_results.values() if r['status'] == 'success')
        api_total = len(api_results)
        print(f"API端点测试: {api_success}/{api_total} 成功 ({api_success/api_total*100:.1f}%)")
        
        # 前端测试结果
        frontend_success = sum(1 for r in frontend_results.values() if r['status'] == 'exists')
        frontend_total = len(frontend_results)
        print(f"前端页面测试: {frontend_success}/{frontend_total} 成功 ({frontend_success/frontend_total*100:.1f}%)")
        
        # 数据质量评估
        if data_quality:
            print(f"数据质量评估: 完整性 {data_quality['completeness']}%")
            if data_quality['completeness'] >= 90:
                print("✅ 数据质量: 优秀")
            elif data_quality['completeness'] >= 80:
                print("⚠️  数据质量: 良好")
            else:
                print("❌ 数据质量: 需要改进")
        
        # 总体评估
        overall_score = (api_success/api_total * 0.6 + frontend_success/frontend_total * 0.4) * 100
        print(f"\n🎯 总体评分: {overall_score:.1f}%")
        
        if overall_score >= 90:
            print("🎉 端到端测试: 优秀！系统运行正常")
        elif overall_score >= 75:
            print("✅ 端到端测试: 良好，系统基本正常")
        else:
            print("⚠️  端到端测试: 需要改进")
        
        return {
            'api_results': api_results,
            'frontend_results': frontend_results,
            'data_quality': data_quality,
            'overall_score': overall_score
        }

def main():
    """主函数"""
    tester = E2ETester()
    results = tester.run_comprehensive_test()
    
    # 保存测试结果
    with open('e2e_test_results.json', 'w', encoding='utf-8') as f:
        json.dump(results, f, ensure_ascii=False, indent=2)
    
    print(f"\n📄 测试结果已保存到: e2e_test_results.json")

if __name__ == '__main__':
    main()
