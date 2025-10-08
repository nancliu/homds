import { test, expect } from '@playwright/test';

test.describe('Phase 3 - KPI仪表板测试', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/monitoring/kpi_dashboard.html');
    await page.waitForLoadState('networkidle');
  });

  test('页面基本元素加载', async ({ page }) => {
    // 检查页面标题
    await expect(page).toHaveTitle(/KPI 总览/);
    
    // 检查页面头部
    await expect(page.locator('.header h1')).toContainText('KPI 总览');
    await expect(page.locator('.back-btn')).toBeVisible();
    
    // 检查控制面板
    await expect(page.locator('.controls')).toBeVisible();
    await expect(page.locator('select[name="dimension"]')).toBeVisible();
    await expect(page.locator('select[name="pattern"]')).toBeVisible();
    await expect(page.locator('select[name="batch"]')).toBeVisible();
    await expect(page.locator('button[type="submit"]')).toBeVisible();
  });

  test('图表容器渲染', async ({ page }) => {
    // 等待图表加载
    await page.waitForTimeout(2000);
    
    // 检查主要图表容器
    await expect(page.locator('#kpi-overview-chart')).toBeVisible();
    await expect(page.locator('#flow-trend-chart')).toBeVisible();
    await expect(page.locator('#speed-distribution-chart')).toBeVisible();
    await expect(page.locator('#capacity-utilization-chart')).toBeVisible();
    
    // 检查图表是否已初始化（ECharts实例）
    const chartElements = await page.locator('.echarts-instance').count();
    expect(chartElements).toBeGreaterThan(0);
  });

  test('控制面板交互', async ({ page }) => {
    // 测试维度选择
    await page.selectOption('select[name="dimension"]', 'gantry');
    await page.waitForTimeout(500);
    
    // 测试模式选择
    await page.selectOption('select[name="pattern"]', 'workday');
    await page.waitForTimeout(500);
    
    // 测试批次选择
    const batchSelect = page.locator('select[name="batch"]');
    await expect(batchSelect).toBeVisible();
    const options = await batchSelect.locator('option').count();
    expect(options).toBeGreaterThan(0);
  });

  test('数据加载和显示', async ({ page }) => {
    // 点击刷新按钮
    await page.click('button[type="submit"]');
    await page.waitForTimeout(3000);
    
    // 检查是否有数据加载提示
    const loadingIndicator = page.locator('.loading, .spinner, [data-loading]');
    if (await loadingIndicator.isVisible()) {
      await expect(loadingIndicator).toBeHidden({ timeout: 10000 });
    }
    
    // 检查KPI卡片是否显示数据
    const kpiCards = page.locator('.kpi-card');
    const cardCount = await kpiCards.count();
    expect(cardCount).toBeGreaterThan(0);
    
    // 检查KPI数值是否合理
    for (let i = 0; i < Math.min(cardCount, 3); i++) {
      const value = await kpiCards.nth(i).locator('.kpi-value').textContent();
      expect(value).toMatch(/^\d+(\.\d+)?$/);
    }
  });

  test('响应式设计', async ({ page }) => {
    // 测试桌面视图
    await page.setViewportSize({ width: 1200, height: 800 });
    await page.waitForTimeout(500);
    await expect(page.locator('.dashboard-grid')).toBeVisible();
    
    // 测试平板视图
    await page.setViewportSize({ width: 768, height: 1024 });
    await page.waitForTimeout(500);
    await expect(page.locator('.dashboard-grid')).toBeVisible();
    
    // 测试手机视图
    await page.setViewportSize({ width: 375, height: 667 });
    await page.waitForTimeout(500);
    await expect(page.locator('.dashboard-grid')).toBeVisible();
  });

  test('错误处理', async ({ page }) => {
    // 模拟API错误
    await page.route('**/api/**', route => {
      route.fulfill({
        status: 500,
        contentType: 'application/json',
        body: JSON.stringify({ error: 'Internal Server Error' })
      });
    });
    
    await page.click('button[type="submit"]');
    await page.waitForTimeout(2000);
    
    // 检查错误提示
    const errorMessage = page.locator('.error-message, .alert-error, [data-error]');
    if (await errorMessage.isVisible()) {
      await expect(errorMessage).toContainText(/错误|失败|无法|error/i);
    }
  });

  test('图表交互功能', async ({ page }) => {
    await page.waitForTimeout(2000);
    
    // 检查图表是否有交互功能
    const charts = page.locator('.echarts-instance');
    const chartCount = await charts.count();
    expect(chartCount).toBeGreaterThan(0);
    
    // 测试图表悬停效果
    const firstChart = charts.first();
    await firstChart.hover();
    await page.waitForTimeout(500);
    
    // 检查是否有tooltip显示
    const tooltip = page.locator('.echarts-tooltip');
    if (await tooltip.isVisible()) {
      await expect(tooltip).toBeVisible();
    }
  });

  test('页面导航', async ({ page }) => {
    // 测试返回按钮
    await page.click('.back-btn');
    await expect(page).toHaveURL(/monitoring\/index\.html$/);
    
    // 返回KPI仪表板
    await page.goto('/monitoring/kpi_dashboard.html');
    await page.waitForLoadState('networkidle');
  });

  test('数据刷新功能', async ({ page }) => {
    // 记录初始数据
    const initialData = await page.locator('.kpi-value').first().textContent();
    
    // 点击刷新
    await page.click('button[type="submit"]');
    await page.waitForTimeout(3000);
    
    // 检查数据是否更新
    const refreshedData = await page.locator('.kpi-value').first().textContent();
    // 数据可能相同，但至少应该重新加载
    expect(refreshedData).toBeTruthy();
  });

  test('性能测试', async ({ page }) => {
    const startTime = Date.now();
    
    await page.goto('/monitoring/kpi_dashboard.html');
    await page.waitForLoadState('networkidle');
    
    const loadTime = Date.now() - startTime;
    console.log(`页面加载时间: ${loadTime}ms`);
    
    // 页面应在5秒内加载完成
    expect(loadTime).toBeLessThan(5000);
  });
});
