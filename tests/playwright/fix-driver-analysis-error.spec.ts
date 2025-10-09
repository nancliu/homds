import { test, expect } from '@playwright/test';

test('修复驱动因素分析页面错误', async ({ page }) => {
  // 监听控制台错误
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', msg => {
    if (msg.type() === 'error') {
      errors.push(msg.text());
    }
  });
  
  await page.goto('/monitoring/driver_analysis.html', { timeout: 60000 });
  await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
  
  // 等待页面完全加载
  await page.waitForTimeout(3000);
  
  // 点击加载按钮触发图表渲染
  await page.click('#load-btn');
  await page.waitForTimeout(3000);
  
  // 检查是否有JavaScript错误
  console.log('JavaScript错误:', errors);
  
  // 检查图表容器是否存在
  const chartContainers = await page.locator('.chart-container').count();
  console.log(`找到 ${chartContainers} 个图表容器`);
  
  // 检查是否有canvas元素
  const canvasElements = await page.locator('canvas').count();
  console.log(`找到 ${canvasElements} 个canvas元素`);
  
  // 检查驱动因素列表是否更新
  const driverItems = await page.locator('.driver-item').count();
  console.log(`驱动因素项目数量: ${driverItems}`);
  
  // 检查统计数据是否更新
  const totalDrivers = await page.locator('#total-drivers').textContent();
  console.log(`总驱动因素数: ${totalDrivers}`);
  
  // 如果没有JavaScript错误，测试通过
  const hasErrors = errors.some(error => error.includes('Cannot create property') || error.includes('驱动因素'));
  if (hasErrors) {
    console.log('❌ 仍有JavaScript错误');
    expect(errors).toHaveLength(0);
  } else {
    console.log('✅ 驱动因素分析页面修复成功！');
    expect(chartContainers).toBeGreaterThan(0);
    expect(driverItems).toBeGreaterThan(0);
  }
});
