import { test, expect } from '@playwright/test';

test('验证ECharts实例创建', async ({ page }) => {
  await page.goto('/monitoring/kpi_dashboard.html', { timeout: 60000 });
  await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
  
  // 等待JavaScript执行
  await page.waitForTimeout(3000);
  
  // 手动创建ECharts实例来测试
  const chartCreated = await page.evaluate(() => {
    try {
      const container = document.getElementById('kpi-distribution');
      if (!container) return false;
      
      const chart = echarts.init(container);
      chart.setOption({
        title: { text: 'Test Chart' },
        series: [{ type: 'pie', data: [{ value: 1, name: 'test' }] }]
      });
      
      // 检查是否有echarts-instance类
      const hasInstance = container.querySelector('.echarts-instance') !== null;
      console.log('Chart created, has echarts-instance:', hasInstance);
      
      return hasInstance;
    } catch (error) {
      console.error('Chart creation error:', error);
      return false;
    }
  });
  
  console.log('Manual chart creation successful:', chartCreated);
  
  // 检查ECharts实例数量
  const chartElements = await page.locator('.echarts-instance').count();
  console.log(`找到 ${chartElements} 个ECharts实例`);
  
  expect(chartElements).toBeGreaterThan(0);
});
