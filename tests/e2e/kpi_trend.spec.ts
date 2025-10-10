import { test, expect } from '@playwright/test';

test.describe('趋势分析页面端到端测试', () => {
  test.beforeEach(async ({ page }) => {
    // 访问趋势分析页面
    await page.goto('http://127.0.0.1:5000/web/monitoring/kpi_trend.html');
  });

  test('页面基本加载测试', async ({ page }) => {
    // 检查页面标题
    await expect(page).toHaveTitle(/KPI 趋势分析/);
    
    // 检查顶部信息条
    await expect(page.locator('.top-info-bar')).toBeVisible();
    await expect(page.locator('#dimension-display')).toContainText('门架');
    await expect(page.locator('#kpi-display')).toContainText('平均速度');
    
    // 检查主图表区域
    await expect(page.locator('.chart-area')).toBeVisible();
    await expect(page.locator('#trend-chart')).toBeVisible();
    
    // 检查右侧信息面板
    await expect(page.locator('.info-panel')).toBeVisible();
    await expect(page.locator('.current-value-card')).toBeVisible();
    
    // 检查底部批次列表
    await expect(page.locator('.bottom-panel')).toBeVisible();
    await expect(page.locator('#batch-table-body')).toBeVisible();
  });

  test('URL参数解析测试', async ({ page }) => {
    // 测试带参数的URL
    await page.goto('http://127.0.0.1:5000/web/monitoring/kpi_trend.html?dimension=gantry&pattern_type=workday&kpi_name=speed_mean&entity_id=G000551002000110010');
    
    // 检查参数是否正确显示
    await expect(page.locator('#dimension-display')).toContainText('门架');
    await expect(page.locator('#pattern-display')).toContainText('工作日');
    await expect(page.locator('#kpi-display')).toContainText('平均速度');
  });

  test('实体选择器功能测试', async ({ page }) => {
    // 等待实体选择器加载
    await page.waitForSelector('#entity-selector');
    
    // 检查实体选择器是否可见
    await expect(page.locator('#entity-selector')).toBeVisible();
    
    // 检查是否有实体选项
    const options = await page.locator('#entity-selector option').count();
    expect(options).toBeGreaterThan(1); // 至少有"选择实体..."和实际选项
  });

  test('图表渲染测试', async ({ page }) => {
    // 等待图表加载
    await page.waitForTimeout(2000);
    
    // 检查图表容器是否存在
    const chartContainer = page.locator('#trend-chart');
    await expect(chartContainer).toBeVisible();
    
    // 检查图表是否有内容（ECharts会创建canvas元素）
    const canvas = chartContainer.locator('canvas');
    await expect(canvas).toBeVisible();
  });

  test('右侧信息面板测试', async ({ page }) => {
    // 检查当前值卡片
    await expect(page.locator('.current-value-card')).toBeVisible();
    await expect(page.locator('#current-value')).toBeVisible();
    await expect(page.locator('#current-unit')).toBeVisible();
    await expect(page.locator('#baseline-value')).toBeVisible();
    await expect(page.locator('#deviation-value')).toBeVisible();
    
    // 检查统计摘要卡片
    await expect(page.locator('#stat-mean')).toBeVisible();
    await expect(page.locator('#stat-std')).toBeVisible();
    await expect(page.locator('#stat-max')).toBeVisible();
    await expect(page.locator('#stat-min')).toBeVisible();
    
    // 检查驱动因素分析区域
    await expect(page.locator('.driver-analysis')).toBeVisible();
    await expect(page.locator('#driver-placeholder')).toBeVisible();
  });

  test('底部批次列表测试', async ({ page }) => {
    // 等待表格加载
    await page.waitForTimeout(2000);
    
    // 检查表格标题
    await expect(page.locator('.bottom-title')).toContainText('异常批次列表');
    
    // 检查表格头部
    await expect(page.locator('th')).toContainText(['批次ID', 'KPI值', '基线值', '偏离度', 'Z-Score', '预警等级']);
    
    // 检查筛选控件
    await expect(page.locator('#alert-filter')).toBeVisible();
  });

  test('响应式布局测试', async ({ page }) => {
    // 测试桌面端布局
    await page.setViewportSize({ width: 1920, height: 1080 });
    await expect(page.locator('.main-content')).toBeVisible();
    
    // 测试移动端布局
    await page.setViewportSize({ width: 768, height: 1024 });
    await expect(page.locator('.main-content')).toBeVisible();
    
    // 测试小屏幕布局
    await page.setViewportSize({ width: 375, height: 667 });
    await expect(page.locator('.main-content')).toBeVisible();
  });

  test('错误处理测试', async ({ page }) => {
    // 测试无效URL参数
    await page.goto('http://127.0.0.1:5000/web/monitoring/kpi_trend.html?invalid_param=test');
    
    // 页面应该仍然加载，但可能显示错误状态
    await expect(page.locator('.top-info-bar')).toBeVisible();
  });

  test('返回按钮测试', async ({ page }) => {
    // 点击返回按钮
    await page.click('.back-btn');
    
    // 检查是否跳转到主页
    await expect(page).toHaveURL(/index\.html/);
  });
});
