"""
G4202 HOMDS 前端 Playwright 测试脚本
版本: v1.0
日期: 2025-10-02
说明: 测试前端页面功能和交互
"""

import os
import re
from playwright.sync_api import sync_playwright, expect

# 测试配置
DASHBOARD_PATH = os.path.abspath("output/reports/g4202_homds_dashboard.html")
DASHBOARD_URL = f"file:///{DASHBOARD_PATH.replace(os.sep, '/')}"

def test_dashboard_loads(page):
    """测试 1: 页面加载测试"""
    print("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("📋 测试1: 页面加载测试")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    # 导航到页面
    page.goto(DASHBOARD_URL)

    # 检查标题
    expect(page).to_have_title(re.compile("G4202.*HOMDS"))
    print("  ✅ 页面标题正确")

    # 检查主标题
    h1 = page.locator("h1").first
    expect(h1).to_contain_text("高速公路运营管理决策支持系统")
    print("  ✅ 主标题显示正确")

    # 检查副标题
    subtitle = page.locator(".subtitle")
    expect(subtitle).to_contain_text("G4202 成都绕城高速专项")
    print("  ✅ 副标题显示正确")


def test_system_overview(page):
    """测试 2: 系统概览卡片测试"""
    print("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("📋 测试2: 系统概览卡片测试")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    page.goto(DASHBOARD_URL)

    # 检查系统概览区域
    overview = page.locator(".system-overview")
    expect(overview).to_be_visible()
    print("  ✅ 系统概览区域可见")

    # 检查四个关键指标卡片
    metrics = [
        ("门架总数", "54"),
        ("节点单元", "1,584"),
        ("设施单元", "1,056"),
        ("路网记录", "48")
    ]

    for metric_name, expected_value in metrics:
        metric_card = page.locator(f".metric-card:has-text('{metric_name}')")
        expect(metric_card).to_be_visible()

        # 检查数值
        value = metric_card.locator(".metric-value").text_content()
        assert expected_value in value, f"{metric_name}数值错误: 期望 {expected_value}, 实际 {value}"
        print(f"  ✅ {metric_name}: {expected_value}")


def test_module_cards(page):
    """测试 3: 模块功能卡片测试"""
    print("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("📋 测试3: 模块功能卡片测试")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    page.goto(DASHBOARD_URL)

    # 检查五个模块卡片
    modules = [
        "模块① 基准分析模块",
        "模块② 节点分析模块",
        "模块③ 设施分析模块",
        "模块④ 路网分析模块",
        "模块⑤ 决策支持模块"
    ]

    for module_name in modules:
        module_card = page.locator(f".module-card:has-text('{module_name}')")
        expect(module_card).to_be_visible()
        print(f"  ✅ {module_name} 卡片可见")

        # 检查卡片内有功能列表
        func_items = module_card.locator(".function-item")
        count = func_items.count()
        assert count > 0, f"{module_name} 没有功能项"
        print(f"     - 包含 {count} 个功能项")


def test_interactive_buttons(page):
    """测试 4: 交互按钮测试"""
    print("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("📋 测试4: 交互按钮测试")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    page.goto(DASHBOARD_URL)

    # 检查系统信息按钮
    info_btn = page.locator("button:has-text('系统信息')")
    expect(info_btn).to_be_visible()
    print("  ✅ 系统信息按钮可见")

    # 点击系统信息按钮
    info_btn.click()
    page.wait_for_timeout(500)  # 等待动画

    # 检查是否显示系统信息
    # (由于是alert，Playwright会自动处理，这里主要测试按钮可点击)
    print("  ✅ 系统信息按钮可点击")

    # 检查测试按钮
    test_btns = page.locator("button.test-btn")
    count = test_btns.count()
    assert count >= 5, f"测试按钮数量不足: {count}"
    print(f"  ✅ 找到 {count} 个测试按钮")


def test_responsive_layout(page):
    """测试 5: 响应式布局测试"""
    print("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("📋 测试5: 响应式布局测试")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    # 测试桌面视口
    page.set_viewport_size({"width": 1920, "height": 1080})
    page.goto(DASHBOARD_URL)

    metrics_grid = page.locator(".metrics-grid")
    expect(metrics_grid).to_be_visible()
    print("  ✅ 桌面视口 (1920x1080) 布局正常")

    # 测试平板视口
    page.set_viewport_size({"width": 768, "height": 1024})
    page.reload()
    expect(metrics_grid).to_be_visible()
    print("  ✅ 平板视口 (768x1024) 布局正常")

    # 测试移动视口
    page.set_viewport_size({"width": 375, "height": 667})
    page.reload()
    expect(metrics_grid).to_be_visible()
    print("  ✅ 移动视口 (375x667) 布局正常")


def test_styling_and_theme(page):
    """测试 6: 样式和主题测试"""
    print("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("📋 测试6: 样式和主题测试")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    page.goto(DASHBOARD_URL)

    # 检查背景渐变
    body = page.locator("body")
    background = body.evaluate("el => window.getComputedStyle(el).background")
    assert "gradient" in background.lower() or "linear" in background.lower(), "背景渐变未应用"
    print("  ✅ 背景渐变样式正常")

    # 检查卡片阴影
    metric_card = page.locator(".metric-card").first
    box_shadow = metric_card.evaluate("el => window.getComputedStyle(el).boxShadow")
    assert box_shadow != "none", "卡片阴影未应用"
    print("  ✅ 卡片阴影样式正常")

    # 检查主色调
    h1 = page.locator("h1").first
    color = h1.evaluate("el => window.getComputedStyle(el).color")
    print(f"  ✅ 主标题颜色: {color}")


def run_all_tests():
    """运行所有前端测试"""
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print("🧪 G4202 HOMDS 前端 Playwright 测试")
    print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    print(f"测试页面: {DASHBOARD_URL}\n")

    # 检查文件是否存在
    if not os.path.exists(DASHBOARD_PATH):
        print(f"❌ 错误: 找不到前端页面文件 {DASHBOARD_PATH}")
        return False

    with sync_playwright() as p:
        # 启动浏览器（无头模式）
        browser = p.chromium.launch(headless=True)
        context = browser.new_context()
        page = context.new_page()

        try:
            # 运行所有测试
            test_dashboard_loads(page)
            test_system_overview(page)
            test_module_cards(page)
            test_interactive_buttons(page)
            test_responsive_layout(page)
            test_styling_and_theme(page)

            print("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            print("📊 测试总结")
            print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            print("""
  ✅ 测试1: 页面加载测试 - 通过
  ✅ 测试2: 系统概览卡片测试 - 通过
  ✅ 测试3: 模块功能卡片测试 - 通过
  ✅ 测试4: 交互按钮测试 - 通过
  ✅ 测试5: 响应式布局测试 - 通过
  ✅ 测试6: 样式和主题测试 - 通过

  🎉 所有前端测试通过！
            """)

            return True

        except Exception as e:
            print(f"\n❌ 测试失败: {e}")
            import traceback
            traceback.print_exc()
            return False

        finally:
            context.close()
            browser.close()


if __name__ == "__main__":
    import sys
    success = run_all_tests()
    sys.exit(0 if success else 1)
