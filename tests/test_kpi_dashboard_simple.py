#!/usr/bin/env python3
"""
简化的KPI总览页面测试脚本
用于验证页面基本功能，不依赖Playwright
"""
import requests
import time
import json
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.chrome.options import Options
from selenium.common.exceptions import TimeoutException, WebDriverException

class KPIDashboardTester:
    def __init__(self):
        self.api_url = "http://127.0.0.1:5000"
        self.frontend_url = "http://127.0.0.1:8080"
        self.driver = None

    def setup_driver(self):
        """设置Chrome浏览器驱动"""
        try:
            chrome_options = Options()
            chrome_options.add_argument('--headless')  # 无头模式
            chrome_options.add_argument('--no-sandbox')
            chrome_options.add_argument('--disable-dev-shm-usage')
            chrome_options.add_argument('--disable-gpu')
            chrome_options.add_argument('--window-size=1280,720')
            
            self.driver = webdriver.Chrome(options=chrome_options)
            self.driver.set_page_load_timeout(30)
            return True
        except Exception as e:
            print(f"浏览器驱动设置失败: {e}")
            return False

    def test_api_availability(self):
        """测试API可用性"""
        print("🔍 测试API可用性...")
        try:
            response = requests.get(f"{self.api_url}/api/kpi/overview?pattern_type=workday", timeout=10)
            if response.status_code == 200:
                data = response.json()
                print(f"✅ API正常，返回 {len(data.get('data', []))} 个维度")
                return True
            else:
                print(f"❌ API返回错误状态码: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ API调用失败: {e}")
            return False

    def test_frontend_loading(self):
        """测试前端页面加载"""
        print("🔍 测试前端页面加载...")
        try:
            response = requests.get(f"{self.frontend_url}/monitoring/kpi_dashboard.html", timeout=10)
            if response.status_code == 200:
                print("✅ 前端页面可访问")
                return True
            else:
                print(f"❌ 前端页面返回错误状态码: {response.status_code}")
                return False
        except Exception as e:
            print(f"❌ 前端页面访问失败: {e}")
            return False

    def test_page_elements(self):
        """测试页面元素"""
        print("🔍 测试页面元素...")
        if not self.driver:
            print("❌ 浏览器驱动未设置")
            return False

        try:
            # 访问页面
            self.driver.get(f"{self.frontend_url}/monitoring/kpi_dashboard.html")
            
            # 等待页面加载
            wait = WebDriverWait(self.driver, 20)
            
            # 检查页面标题
            title = self.driver.title
            if "KPI 总览" in title:
                print("✅ 页面标题正确")
            else:
                print(f"❌ 页面标题错误: {title}")
                return False
            
            # 检查头部元素
            header = wait.until(EC.presence_of_element_located((By.CLASS_NAME, "header")))
            if header:
                print("✅ 页面头部加载成功")
            else:
                print("❌ 页面头部加载失败")
                return False
            
            # 检查模式切换按钮
            pattern_buttons = self.driver.find_elements(By.CLASS_NAME, "pattern-btn")
            if len(pattern_buttons) == 4:
                print("✅ 模式切换按钮数量正确")
            else:
                print(f"❌ 模式切换按钮数量错误: {len(pattern_buttons)}")
                return False
            
            # 检查信息条
            info_bar = self.driver.find_element(By.CLASS_NAME, "info-bar")
            if info_bar:
                print("✅ 信息条加载成功")
            else:
                print("❌ 信息条加载失败")
                return False
            
            return True
            
        except TimeoutException:
            print("❌ 页面元素加载超时")
            return False
        except Exception as e:
            print(f"❌ 页面元素测试失败: {e}")
            return False

    def test_data_loading(self):
        """测试数据加载"""
        print("🔍 测试数据加载...")
        if not self.driver:
            print("❌ 浏览器驱动未设置")
            return False

        try:
            # 等待数据加载
            wait = WebDriverWait(self.driver, 30)
            
            # 检查卡片容器
            cards_container = wait.until(EC.presence_of_element_located((By.ID, "kpi-cards-container")))
            if cards_container:
                print("✅ 卡片容器加载成功")
            else:
                print("❌ 卡片容器加载失败")
                return False
            
            # 等待一段时间让数据加载
            time.sleep(5)
            
            # 检查是否有维度卡片
            dimension_cards = self.driver.find_elements(By.CLASS_NAME, "dimension-card")
            if len(dimension_cards) > 0:
                print(f"✅ 维度卡片加载成功，共 {len(dimension_cards)} 个")
            else:
                print("❌ 维度卡片加载失败")
                return False
            
            # 检查卡片标题
            card_titles = self.driver.find_elements(By.CLASS_NAME, "dimension-title")
            titles = [title.text for title in card_titles]
            expected_titles = ['门架', '收费广场入口', '收费广场出口', 'OD对']
            
            for expected in expected_titles:
                if expected in titles:
                    print(f"✅ 找到维度: {expected}")
                else:
                    print(f"❌ 缺少维度: {expected}")
            
            return True
            
        except TimeoutException:
            print("❌ 数据加载超时")
            return False
        except Exception as e:
            print(f"❌ 数据加载测试失败: {e}")
            return False

    def test_pattern_switching(self):
        """测试模式切换"""
        print("🔍 测试模式切换...")
        if not self.driver:
            print("❌ 浏览器驱动未设置")
            return False

        try:
            # 点击周末模式按钮
            weekend_button = self.driver.find_element(By.CSS_SELECTOR, '.pattern-btn[data-pattern="weekend"]')
            weekend_button.click()
            
            # 等待一段时间
            time.sleep(3)
            
            # 检查按钮状态
            if "active" in weekend_button.get_attribute("class"):
                print("✅ 模式切换成功")
                return True
            else:
                print("❌ 模式切换失败")
                return False
                
        except Exception as e:
            print(f"❌ 模式切换测试失败: {e}")
            return False

    def test_error_handling(self):
        """测试错误处理"""
        print("🔍 测试错误处理...")
        if not self.driver:
            print("❌ 浏览器驱动未设置")
            return False

        try:
            # 模拟API错误
            self.driver.execute_script("""
                // 模拟API错误
                window.apiClient = {
                    getKPIOverview: function() {
                        return Promise.reject(new Error('模拟API错误'));
                    }
                };
                // 重新加载数据
                if (typeof loadOverviewData === 'function') {
                    loadOverviewData();
                }
            """)
            
            # 等待错误显示
            time.sleep(3)
            
            # 检查错误元素
            error_elements = self.driver.find_elements(By.CLASS_NAME, "error")
            if error_elements:
                print("✅ 错误处理正常")
                return True
            else:
                print("❌ 错误处理异常")
                return False
                
        except Exception as e:
            print(f"❌ 错误处理测试失败: {e}")
            return False

    def run_all_tests(self):
        """运行所有测试"""
        print("🚀 开始KPI总览页面测试...")
        print("=" * 50)
        
        results = {}
        
        # 测试API可用性
        results['api_available'] = self.test_api_availability()
        print()
        
        # 测试前端可用性
        results['frontend_available'] = self.test_frontend_loading()
        print()
        
        if not results['api_available'] or not results['frontend_available']:
            print("⚠️ 服务不可用，跳过页面测试")
            return results
        
        # 设置浏览器驱动
        if not self.setup_driver():
            print("⚠️ 浏览器驱动设置失败，跳过页面测试")
            return results
        
        try:
            # 测试页面元素
            results['page_elements'] = self.test_page_elements()
            print()
            
            # 测试数据加载
            results['data_loading'] = self.test_data_loading()
            print()
            
            # 测试模式切换
            results['pattern_switching'] = self.test_pattern_switching()
            print()
            
            # 测试错误处理
            results['error_handling'] = self.test_error_handling()
            print()
            
        finally:
            if self.driver:
                self.driver.quit()
        
        return results

    def print_summary(self, results):
        """打印测试摘要"""
        print("=" * 50)
        print("📊 测试摘要")
        print("=" * 50)
        
        # 服务可用性
        api_ok = results.get('api_available', False)
        frontend_ok = results.get('frontend_available', False)
        
        print(f"API服务: {'✅ 可用' if api_ok else '❌ 不可用'}")
        print(f"前端服务: {'✅ 可用' if frontend_ok else '❌ 不可用'}")
        
        if not api_ok or not frontend_ok:
            print("\n⚠️ 建议: 请先启动服务")
            print("   .\\start_v0.8.0.ps1 start")
            return
        
        # 功能测试结果
        page_elements_ok = results.get('page_elements', False)
        data_loading_ok = results.get('data_loading', False)
        pattern_switching_ok = results.get('pattern_switching', False)
        error_handling_ok = results.get('error_handling', False)
        
        print(f"\n页面元素: {'✅ 正常' if page_elements_ok else '❌ 异常'}")
        print(f"数据加载: {'✅ 正常' if data_loading_ok else '❌ 异常'}")
        print(f"模式切换: {'✅ 正常' if pattern_switching_ok else '❌ 异常'}")
        print(f"错误处理: {'✅ 正常' if error_handling_ok else '❌ 异常'}")
        
        if all([page_elements_ok, data_loading_ok, pattern_switching_ok, error_handling_ok]):
            print("\n🎉 所有功能测试通过！")
            print("   可以访问 http://127.0.0.1:8080/monitoring/kpi_dashboard.html 查看页面")
        else:
            print("\n⚠️ 部分功能测试失败，请检查相关服务")

def main():
    """主函数"""
    tester = KPIDashboardTester()
    results = tester.run_all_tests()
    tester.print_summary(results)

if __name__ == '__main__':
    main()
