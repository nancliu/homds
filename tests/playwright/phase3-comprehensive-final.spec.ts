import { test, expect } from '@playwright/test';

test.describe('Phase 3 - 综合功能测试', () => {
  test('Phase 3 完整功能验证', async ({ page }) => {
    // 1. 测试主页导航
    await page.goto('/monitoring/index.html', { timeout: 60000 });
    await page.waitForLoadState('domcontentloaded');
    
    // 检查主页是否正常加载
    const title = await page.title();
    expect(title).toBeTruthy();
    console.log('✅ 主页加载正常');
    
    // 2. 测试KPI仪表板
    await page.goto('/monitoring/kpi_dashboard.html', { timeout: 60000 });
    await page.waitForLoadState('domcontentloaded');
    await page.waitForTimeout(3000);
    
    // 检查KPI仪表板图表
    const kpiCharts = await page.locator('#kpi-distribution canvas').count();
    expect(kpiCharts).toBeGreaterThan(0);
    console.log('✅ KPI仪表板图表正常');
    
    // 3. 测试KPI趋势分析
    await page.goto('/monitoring/kpi_trend.html', { timeout: 60000 });
    await page.waitForLoadState('domcontentloaded');
    await page.waitForTimeout(2000);
    
    const trendCharts = await page.locator('canvas').count();
    expect(trendCharts).toBeGreaterThan(0);
    console.log('✅ KPI趋势分析图表正常');
    
    // 4. 测试批次对比分析
    await page.goto('/monitoring/kpi_comparison.html', { timeout: 60000 });
    await page.waitForLoadState('domcontentloaded');
    await page.waitForTimeout(2000);
    
    const comparisonCharts = await page.locator('canvas').count();
    expect(comparisonCharts).toBeGreaterThan(0);
    console.log('✅ 批次对比分析图表正常');
    
    // 5. 测试驱动因素分析
    await page.goto('/monitoring/driver_analysis.html', { timeout: 60000 });
    await page.waitForLoadState('domcontentloaded');
    await page.waitForTimeout(2000);
    
    const driverCharts = await page.locator('[id*="chart"]').count();
    expect(driverCharts).toBeGreaterThan(0);
    console.log('✅ 驱动因素分析页面正常');
    
    // 6. 测试周模式热力图
    await page.goto('/monitoring/weekly_pattern.html', { timeout: 60000 });
    await page.waitForLoadState('domcontentloaded');
    await page.waitForTimeout(2000);
    
    const weeklyCharts = await page.locator('canvas').count();
    expect(weeklyCharts).toBeGreaterThan(0);
    console.log('✅ 周模式热力图正常');
    
    // 7. 测试数据质量仪表盘
    await page.goto('/monitoring/data_quality.html', { timeout: 60000 });
    await page.waitForLoadState('domcontentloaded');
    await page.waitForTimeout(2000);
    
    const qualityCharts = await page.locator('canvas').count();
    expect(qualityCharts).toBeGreaterThan(0);
    console.log('✅ 数据质量仪表盘正常');
    
    console.log('🎉 Phase 3 所有页面功能验证完成！');
  });

  test('API服务连通性测试', async ({ page }) => {
    // 测试API服务是否正常响应
    const response = await page.request.get('http://127.0.0.1:5000/');
    expect(response.status()).toBe(200);
    
    const data = await response.json();
    expect(data.service).toBeTruthy();
    expect(data.endpoints).toBeTruthy();
    
    console.log('✅ API服务连通性正常');
  });

  test('性能基准测试', async ({ page }) => {
    const pages = [
      { name: 'KPI仪表板', url: '/monitoring/kpi_dashboard.html' },
      { name: 'KPI趋势分析', url: '/monitoring/kpi_trend.html' },
      { name: '批次对比分析', url: '/monitoring/kpi_comparison.html' }
    ];
    
    for (const pageInfo of pages) {
      const startTime = Date.now();
      await page.goto(pageInfo.url, { timeout: 60000 });
      await page.waitForLoadState('networkidle');
      const loadTime = Date.now() - startTime;
      
      console.log(`${pageInfo.name} 加载时间: ${loadTime}ms`);
      
      // 页面加载时间应该在合理范围内
      expect(loadTime).toBeLessThan(10000);
    }
    
    console.log('✅ 性能基准测试通过');
  });
});
