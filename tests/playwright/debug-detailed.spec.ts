import { test, expect } from '@playwright/test';

test('详细调试图表初始化', async ({ page }) => {
  // 监听控制台消息
  page.on('console', msg => console.log('CONSOLE:', msg.text()));
  
  await page.goto('/monitoring/kpi_dashboard.html', { timeout: 60000 });
  await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
  
  // 等待JavaScript执行
  await page.waitForTimeout(5000);
  
  // 检查loadCharts函数是否被调用
  const loadChartsCalled = await page.evaluate(() => {
    // 手动调用loadCharts函数
    if (typeof loadCharts === 'function') {
      try {
        loadCharts();
        return true;
      } catch (error) {
        console.error('loadCharts error:', error);
        return false;
      }
    }
    return false;
  });
  console.log('loadCharts called:', loadChartsCalled);
  
  // 再次检查ECharts实例
  await page.waitForTimeout(2000);
  const chartElements = await page.locator('.echarts-instance').count();
  console.log(`找到 ${chartElements} 个ECharts实例`);
  
  // 检查每个容器的状态
  const containers = await page.evaluate(() => {
    const containers = ['kpi-distribution', 'dimension-distribution', 'alert-trend', 'quality-gauge'];
    return containers.map(id => {
      const element = document.getElementById(id);
      return {
        id,
        exists: element !== null,
        hasECharts: element ? element.querySelector('.echarts-instance') !== null : false,
        innerHTML: element ? element.innerHTML.substring(0, 100) : 'not found'
      };
    });
  });
  console.log('Containers after loadCharts:', containers);
});
