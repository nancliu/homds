#!/usr/bin/env python3
"""
详细的前端批次选择器测试脚本
验证不同模式下的批次选择器功能
"""
import requests
import time
import json

class BatchSelectorTester:
    def __init__(self):
        self.api_url = "http://127.0.0.1:5000"
        self.frontend_url = "http://127.0.0.1:8080"

    def test_all_pattern_batches(self):
        """测试所有模式的批次数据"""
        print("🔍 测试所有模式的批次数据...")
        
        patterns = ['workday', 'weekend', 'holiday_free', 'holiday_nofree']
        results = {}
        
        for pattern in patterns:
            try:
                response = requests.get(f"{self.api_url}/api/kpi/batches?pattern_type={pattern}", timeout=10)
                if response.status_code == 200:
                    data = response.json()
                    if data['code'] == 0:
                        batches = data['data']['batches']
                        current_batch = data['data']['current_batch']
                        total_count = data['data']['total_count']
                        
                        results[pattern] = {
                            'batches': batches,
                            'current_batch': current_batch,
                            'total_count': total_count
                        }
                        
                        print(f"✅ {pattern}:")
                        print(f"   总批次数: {total_count}")
                        print(f"   当前批次: {current_batch}")
                        print(f"   批次列表: {batches}")
                        
                        # 计算可对比批次（排除当前批次）
                        if current_batch and batches:
                            available_for_comparison = [b for b in batches if b != current_batch]
                            print(f"   可对比批次: {available_for_comparison}")
                        else:
                            print(f"   可对比批次: 无")
                        
                        print()
                    else:
                        print(f"❌ {pattern}: API返回错误 - {data['message']}")
                        results[pattern] = None
                else:
                    print(f"❌ {pattern}: HTTP错误 - {response.status_code}")
                    results[pattern] = None
            except Exception as e:
                print(f"❌ {pattern}: 调用失败 - {e}")
                results[pattern] = None
        
        return results

    def test_overview_data(self):
        """测试总览数据"""
        print("🔍 测试总览数据...")
        
        patterns = ['workday', 'weekend', 'holiday_free', 'holiday_nofree']
        
        for pattern in patterns:
            try:
                response = requests.get(f"{self.api_url}/api/kpi/overview?pattern_type={pattern}", timeout=10)
                if response.status_code == 200:
                    data = response.json()
                    if data['code'] == 0:
                        batch_id = data.get('batch_id')
                        prev_batch_id = data.get('prev_batch_id')
                        data_count = len(data.get('data', []))
                        
                        print(f"✅ {pattern}:")
                        print(f"   批次ID: {batch_id}")
                        print(f"   上一批次: {prev_batch_id}")
                        print(f"   数据维度数: {data_count}")
                        print()
                    else:
                        print(f"❌ {pattern}: API返回错误 - {data['message']}")
                else:
                    print(f"❌ {pattern}: HTTP错误 - {response.status_code}")
            except Exception as e:
                print(f"❌ {pattern}: 调用失败 - {e}")

    def test_batch_comparison_api(self):
        """测试批次对比API"""
        print("🔍 测试批次对比API...")
        
        # 测试节假日收费模式的对比
        try:
            # 获取当前批次
            current_response = requests.get(f"{self.api_url}/api/kpi/overview?pattern_type=holiday_nofree", timeout=10)
            if current_response.status_code == 200:
                current_data = current_response.json()
                current_batch = current_data.get('batch_id')
                
                if current_batch:
                    print(f"节假日收费当前批次: {current_batch}")
                    
                    # 获取批次列表
                    batches_response = requests.get(f"{self.api_url}/api/kpi/batches?pattern_type=holiday_nofree", timeout=10)
                    if batches_response.status_code == 200:
                        batches_data = batches_response.json()
                        batches = batches_data['data']['batches']
                        
                        # 测试每个批次的对比
                        for batch_id in batches:
                            if batch_id != current_batch:
                                try:
                                    compare_response = requests.get(f"{self.api_url}/api/kpi/overview?pattern_type=holiday_nofree&batch_id={batch_id}", timeout=10)
                                    if compare_response.status_code == 200:
                                        compare_data = compare_response.json()
                                        if compare_data['code'] == 0:
                                            print(f"✅ 对比批次 {batch_id}: 成功")
                                        else:
                                            print(f"❌ 对比批次 {batch_id}: {compare_data['message']}")
                                    else:
                                        print(f"❌ 对比批次 {batch_id}: HTTP错误 {compare_response.status_code}")
                                except Exception as e:
                                    print(f"❌ 对比批次 {batch_id}: 调用失败 - {e}")
                else:
                    print("❌ 节假日收费模式没有当前批次")
            else:
                print("❌ 无法获取节假日收费模式数据")
        except Exception as e:
            print(f"❌ 测试失败: {e}")

    def test_frontend_page_content(self):
        """测试前端页面内容"""
        print("🔍 测试前端页面内容...")
        
        try:
            response = requests.get(f"{self.frontend_url}/monitoring/kpi_dashboard.html", timeout=10)
            if response.status_code == 200:
                content = response.text
                
                # 检查关键功能
                checks = [
                    ("updateBatchSelector函数", "updateBatchSelector" in content),
                    ("getAvailableBatches调用", "getAvailableBatches" in content),
                    ("批次选择器HTML", "comparison-batch" in content),
                    ("模式切换逻辑", "currentPattern" in content),
                    ("异步等待", "await updateBatchSelector" in content),
                    ("空批次处理", "暂无其他批次可对比" in content or "暂无其他批次" in content)
                ]
                
                all_passed = True
                for name, check in checks:
                    if check:
                        print(f"✅ {name}: 存在")
                    else:
                        print(f"❌ {name}: 缺失")
                        all_passed = False
                
                return all_passed
            else:
                print(f"❌ 前端页面访问失败: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ 前端页面测试失败: {e}")
            return False

    def run_all_tests(self):
        """运行所有测试"""
        print("🚀 开始批次选择器详细测试...")
        print("=" * 60)
        
        # 测试批次数据
        batch_results = self.test_all_pattern_batches()
        print()
        
        # 测试总览数据
        self.test_overview_data()
        print()
        
        # 测试对比API
        self.test_batch_comparison_api()
        print()
        
        # 测试前端页面
        frontend_ok = self.test_frontend_page_content()
        print()
        
        return batch_results, frontend_ok

    def print_summary(self, batch_results, frontend_ok):
        """打印测试摘要"""
        print("=" * 60)
        print("📊 批次选择器测试摘要")
        print("=" * 60)
        
        patterns = ['workday', 'weekend', 'holiday_free', 'holiday_nofree']
        pattern_names = {
            'workday': '工作日',
            'weekend': '周末', 
            'holiday_free': '节假日（免费）',
            'holiday_nofree': '节假日（收费）'
        }
        
        for pattern in patterns:
            if batch_results.get(pattern):
                data = batch_results[pattern]
                total_count = data['total_count']
                current_batch = data['current_batch']
                batches = data['batches']
                
                if current_batch and batches:
                    available_count = len([b for b in batches if b != current_batch])
                else:
                    available_count = 0
                
                print(f"{pattern_names[pattern]}:")
                print(f"  总批次: {total_count}")
                print(f"  当前批次: {current_batch}")
                print(f"  可对比批次: {available_count}")
                
                if available_count > 0:
                    print(f"  ✅ 有批次可对比")
                else:
                    print(f"  ⚠️ 无批次可对比")
                print()
            else:
                print(f"{pattern_names[pattern]}: ❌ 数据获取失败")
                print()
        
        print(f"前端页面: {'✅ 正常' if frontend_ok else '❌ 异常'}")
        
        if frontend_ok:
            print("\n🎉 批次选择器功能正常！")
            print("   可以访问 http://127.0.0.1:8080/monitoring/kpi_dashboard.html 测试功能")
        else:
            print("\n⚠️ 前端页面存在问题，请检查代码")

def main():
    """主函数"""
    tester = BatchSelectorTester()
    batch_results, frontend_ok = tester.run_all_tests()
    tester.print_summary(batch_results, frontend_ok)

if __name__ == '__main__':
    main()
