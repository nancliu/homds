import { test, expect } from '@playwright/test';

test('调试ECharts初始化问题', async ({ page }) => {
  // 监听控制台消息
  page.on('console', msg => console.log('CONSOLE:', msg.text()));
  
  await page.goto('/monitoring/kpi_dashboard.html', { timeout: 60000 });
  await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
  
  // 等待JavaScript执行
  await page.waitForTimeout(3000);
  
  // 检查是否有JavaScript错误
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  
  // 检查ECharts是否加载
  const echartsLoaded = await page.evaluate(() => {
    return typeof echarts !== 'undefined';
  });
  console.log('ECharts loaded:', echartsLoaded);
  
  // 检查HOMDSCharts是否初始化
  const homdsChartsLoaded = await page.evaluate(() => {
    return typeof homdsCharts !== 'undefined';
  });
  console.log('HOMDSCharts loaded:', homdsChartsLoaded);
  
  // 检查图表容器
  const containers = await page.evaluate(() => {
    const containers = ['kpi-distribution', 'dimension-distribution', 'alert-trend', 'quality-gauge'];
    return containers.map(id => ({
      id,
      exists: document.getElementById(id) !== null,
      hasECharts: document.querySelector(`#${id} .echarts-instance`) !== null
    }));
  });
  console.log('Containers:', containers);
  
  // 检查是否有ECharts实例
  const chartElements = await page.locator('.echarts-instance').count();
  console.log(`找到 ${chartElements} 个ECharts实例`);
  
  if (errors.length > 0) {
    console.log('JavaScript errors:', errors);
  }
});
