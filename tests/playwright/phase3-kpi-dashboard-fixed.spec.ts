import { test, expect } from '@playwright/test';

test.describe('Phase 3 - KPI仪表板测试', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/monitoring/kpi_dashboard.html', { timeout: 60000 });
    await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
    await page.waitForTimeout(3000); // 等待图表渲染
  });

  test('页面基本元素加载', async ({ page }) => {
    // 检查页面标题
    await expect(page).toHaveTitle(/KPI 总览/);
    
    // 检查页面头部
    await expect(page.locator('.header h1')).toContainText('KPI 总览');
    await expect(page.locator('.back-btn')).toBeVisible();
    
    // 检查统计卡片
    await expect(page.locator('.stat-card')).toHaveCount(4);
    await expect(page.locator('#total-batches')).toBeVisible();
    await expect(page.locator('#total-entities')).toBeVisible();
    await expect(page.locator('#alert-count')).toBeVisible();
    await expect(page.locator('#quality-score')).toBeVisible();
  });

  test('图表容器渲染', async ({ page }) => {
    // 检查主要图表容器
    await expect(page.locator('#kpi-distribution')).toBeVisible();
    await expect(page.locator('#dimension-distribution')).toBeVisible();
    await expect(page.locator('#alert-trend')).toBeVisible();
    await expect(page.locator('#quality-gauge')).toBeVisible();
    
    // 检查图表是否已渲染（使用canvas元素检测）
    const chartElements = await page.locator('#kpi-distribution canvas').count();
    expect(chartElements).toBeGreaterThan(0);
    
    const dimensionChart = await page.locator('#dimension-distribution canvas').count();
    expect(dimensionChart).toBeGreaterThan(0);
    
    const trendChart = await page.locator('#alert-trend canvas').count();
    expect(trendChart).toBeGreaterThan(0);
    
    const gaugeChart = await page.locator('#quality-gauge canvas').count();
    expect(gaugeChart).toBeGreaterThan(0);
  });

  test('数据加载和显示', async ({ page }) => {
    // 检查统计数据是否加载
    const totalBatches = await page.locator('#total-batches').textContent();
    expect(totalBatches).not.toBe('-');
    
    const totalEntities = await page.locator('#total-entities').textContent();
    expect(totalEntities).not.toBe('-');
    
    const alertCount = await page.locator('#alert-count').textContent();
    expect(alertCount).not.toBe('-');
    
    const qualityScore = await page.locator('#quality-score').textContent();
    expect(qualityScore).not.toBe('-');
  });

  test('图表交互功能', async ({ page }) => {
    // 检查图表是否有交互功能
    const charts = page.locator('canvas');
    const chartCount = await charts.count();
    expect(chartCount).toBeGreaterThan(0);
    
    // 测试第一个图表的交互
    const firstChart = charts.first();
    await firstChart.hover();
    
    // 等待一下让悬停效果生效
    await page.waitForTimeout(500);
    
    // 验证图表仍然可见
    await expect(firstChart).toBeVisible();
  });

  test('响应式设计', async ({ page }) => {
    // 测试不同屏幕尺寸
    await page.setViewportSize({ width: 1200, height: 800 });
    await page.waitForTimeout(1000);
    
    await expect(page.locator('#kpi-distribution')).toBeVisible();
    
    await page.setViewportSize({ width: 768, height: 1024 });
    await page.waitForTimeout(1000);
    
    await expect(page.locator('#kpi-distribution')).toBeVisible();
  });

  test('页面导航', async ({ page }) => {
    // 测试返回按钮
    await page.click('.back-btn');
    await page.waitForLoadState('networkidle');
    
    // 验证导航到主页
    await expect(page).toHaveURL(/index\.html/);
  });

  test('性能测试', async ({ page }) => {
    // 记录页面加载时间
    const startTime = Date.now();
    await page.goto('/monitoring/kpi_dashboard.html');
    await page.waitForLoadState('networkidle');
    const loadTime = Date.now() - startTime;
    
    console.log(`页面加载时间: ${loadTime}ms`);
    
    // 页面加载时间应该在合理范围内（小于10秒）
    expect(loadTime).toBeLessThan(10000);
  });
});
