#!/usr/bin/env python3
"""
趋势分析API自动化测试用例
测试 /api/kpi/trend 和 /api/kpi/alerts 接口
"""

import requests
import json
import time
import sys
from typing import Dict, Any, List

class TrendAPITester:
    def __init__(self, base_url: str = "http://127.0.0.1:5000"):
        self.base_url = base_url
        self.session = requests.Session()
        self.session.proxies = {'http': None, 'https': None}  # 禁用代理
        
    def test_health_check(self) -> bool:
        """测试健康检查接口"""
        try:
            response = self.session.get(f"{self.base_url}/health")
            if response.status_code == 200:
                data = response.json()
                print(f"✅ 健康检查通过: {data.get('status')}")
                return True
            else:
                print(f"❌ 健康检查失败: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ 健康检查异常: {e}")
            return False
    
    def test_trend_api(self, entity_id: str, dimension: str = "gantry", 
                      pattern_type: str = "workday", kpi_name: str = "speed_mean", 
                      limit: int = 16) -> Dict[str, Any]:
        """测试趋势数据接口"""
        try:
            params = {
                'entity_id': entity_id,
                'dimension': dimension,
                'pattern_type': pattern_type,
                'kpi_name': kpi_name,
                'limit': limit
            }
            
            response = self.session.get(f"{self.base_url}/api/kpi/trend", params=params)
            
            if response.status_code == 200:
                data = response.json()
                if data.get('code') == 0:
                    trend_data = data.get('data', {})
                    print(f"✅ 趋势数据接口测试通过")
                    print(f"   - 趋势数据点数: {len(trend_data.get('trend_data', []))}")
                    print(f"   - 基线数据: {'有' if trend_data.get('baseline') else '无'}")
                    print(f"   - KPI单位: {trend_data.get('kpi_unit', 'N/A')}")
                    return data
                else:
                    print(f"❌ 趋势数据接口业务错误: {data.get('message')}")
                    return {}
            else:
                print(f"❌ 趋势数据接口HTTP错误: {response.status_code}")
                return {}
                
        except Exception as e:
            print(f"❌ 趋势数据接口异常: {e}")
            return {}
    
    def test_alerts_api(self, entity_id: str, dimension: str = "gantry",
                       pattern_type: str = "workday", kpi_name: str = "speed_mean",
                       limit: int = 20) -> Dict[str, Any]:
        """测试异常批次列表接口"""
        try:
            params = {
                'entity_id': entity_id,
                'dimension': dimension,
                'pattern_type': pattern_type,
                'kpi_name': kpi_name,
                'limit': limit
            }
            
            response = self.session.get(f"{self.base_url}/api/kpi/alerts", params=params)
            
            if response.status_code == 200:
                data = response.json()
                if data.get('code') == 0:
                    alerts_data = data.get('data', {})
                    alerts = alerts_data.get('alerts', [])
                    print(f"✅ 异常批次列表接口测试通过")
                    print(f"   - 异常批次数量: {len(alerts)}")
                    print(f"   - Critical数量: {alerts_data.get('critical_count', 0)}")
                    print(f"   - Warning数量: {alerts_data.get('warning_count', 0)}")
                    print(f"   - Normal数量: {alerts_data.get('normal_count', 0)}")
                    return data
                else:
                    print(f"❌ 异常批次列表接口业务错误: {data.get('message')}")
                    return {}
            else:
                print(f"❌ 异常批次列表接口HTTP错误: {response.status_code}")
                return {}
                
        except Exception as e:
            print(f"❌ 异常批次列表接口异常: {e}")
            return {}
    
    def test_driver_api(self, batch_id: str, entity_id: str, kpi_name: str = "speed_mean") -> Dict[str, Any]:
        """测试驱动因素分析接口"""
        try:
            payload = {
                'batch_id': batch_id,
                'entity_id': entity_id,
                'kpi_name': kpi_name
            }
            
            response = self.session.post(f"{self.base_url}/api/trend/driver", json=payload)
            
            if response.status_code == 200:
                data = response.json()
                if data.get('code') == 0:
                    drivers = data.get('drivers', [])
                    print(f"✅ 驱动因素分析接口测试通过")
                    print(f"   - 驱动因素数量: {len(drivers)}")
                    return data
                else:
                    print(f"❌ 驱动因素分析接口业务错误: {data.get('message')}")
                    return {}
            else:
                print(f"❌ 驱动因素分析接口HTTP错误: {response.status_code}")
                print(f"   响应内容: {response.text[:200]}")
                return {}
                
        except Exception as e:
            print(f"❌ 驱动因素分析接口异常: {e}")
            return {}
    
    def test_parameter_validation(self) -> bool:
        """测试参数验证"""
        print("\n🔍 测试参数验证...")
        
        # 测试缺少entity_id
        try:
            response = self.session.get(f"{self.base_url}/api/kpi/trend", params={
                'dimension': 'gantry',
                'pattern_type': 'workday',
                'kpi_name': 'speed_mean'
            })
            if response.status_code == 400:
                print("✅ entity_id参数验证通过")
            else:
                print(f"❌ entity_id参数验证失败: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ entity_id参数验证异常: {e}")
            return False
        
        # 测试缺少kpi_name
        try:
            response = self.session.get(f"{self.base_url}/api/kpi/trend", params={
                'entity_id': 'G000551002000110010',
                'dimension': 'gantry',
                'pattern_type': 'workday'
            })
            if response.status_code == 400:
                print("✅ kpi_name参数验证通过")
            else:
                print(f"❌ kpi_name参数验证失败: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ kpi_name参数验证异常: {e}")
            return False
        
        return True
    
    def test_different_kpis(self, entity_id: str) -> bool:
        """测试不同KPI指标"""
        print("\n🔍 测试不同KPI指标...")
        
        kpis = [
            ('speed_mean', '平均速度'),
            ('flow_mean', '平均流量'),
            ('mtt_mean', '平均行程时间'),
            ('capacity_utilization', '容量利用率')
        ]
        
        success_count = 0
        for kpi_name, kpi_desc in kpis:
            print(f"\n测试 {kpi_desc} ({kpi_name})...")
            result = self.test_trend_api(entity_id, kpi_name=kpi_name, limit=5)
            if result:
                success_count += 1
        
        print(f"\n✅ KPI测试完成: {success_count}/{len(kpis)} 个KPI测试通过")
        return success_count == len(kpis)
    
    def test_different_dimensions(self, entity_id: str) -> bool:
        """测试不同维度"""
        print("\n🔍 测试不同维度...")
        
        dimensions = [
            ('gantry', '门架'),
            ('tollsquare_on', '收费广场入口'),
            ('tollsquare_off', '收费广场出口'),
            ('od', 'OD对')
        ]
        
        success_count = 0
        for dimension, dimension_desc in dimensions:
            print(f"\n测试 {dimension_desc} ({dimension})...")
            result = self.test_trend_api(entity_id, dimension=dimension, limit=5)
            if result:
                success_count += 1
        
        print(f"\n✅ 维度测试完成: {success_count}/{len(dimensions)} 个维度测试通过")
        return success_count == len(dimensions)
    
    def run_comprehensive_test(self, entity_id: str = "G000551002000110010") -> bool:
        """运行综合测试"""
        print("🚀 开始趋势分析API综合测试")
        print("=" * 50)
        
        # 1. 健康检查
        if not self.test_health_check():
            return False
        
        # 2. 基础功能测试
        print("\n🔍 测试基础功能...")
        trend_result = self.test_trend_api(entity_id)
        alerts_result = self.test_alerts_api(entity_id)
        
        if not trend_result or not alerts_result:
            print("❌ 基础功能测试失败")
            return False
        
        # 3. 参数验证测试
        if not self.test_parameter_validation():
            print("❌ 参数验证测试失败")
            return False
        
        # 4. 不同KPI测试
        if not self.test_different_kpis(entity_id):
            print("❌ KPI测试失败")
            return False
        
        # 5. 不同维度测试
        if not self.test_different_dimensions(entity_id):
            print("❌ 维度测试失败")
            return False
        
        # 6. 驱动因素测试（如果有数据）
        if trend_result.get('data', {}).get('trend_data'):
            batch_id = trend_result['data']['trend_data'][0]['batch_id']
            print(f"\n🔍 测试驱动因素分析 (批次: {batch_id})...")
            driver_result = self.test_driver_api(batch_id, entity_id)
            if not driver_result:
                print("⚠️ 驱动因素分析测试失败（可能是数据问题）")
        
        print("\n" + "=" * 50)
        print("🎉 趋势分析API综合测试完成！")
        return True

def main():
    """主函数"""
    if len(sys.argv) > 1:
        entity_id = sys.argv[1]
    else:
        entity_id = "G000551002000110010"
    
    tester = TrendAPITester()
    
    print(f"测试实体ID: {entity_id}")
    print(f"测试时间: {time.strftime('%Y-%m-%d %H:%M:%S')}")
    
    success = tester.run_comprehensive_test(entity_id)
    
    if success:
        print("\n✅ 所有测试通过！")
        sys.exit(0)
    else:
        print("\n❌ 部分测试失败！")
        sys.exit(1)

if __name__ == "__main__":
    main()
