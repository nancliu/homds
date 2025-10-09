import { test, expect } from '@playwright/test';

test('修复驱动因素分析页面 - 简化测试', async ({ page }) => {
  await page.goto('/monitoring/driver_analysis.html', { timeout: 60000 });
  await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
  
  // 等待页面完全加载
  await page.waitForTimeout(3000);
  
  // 检查页面基本元素
  await expect(page).toHaveTitle(/驱动因素分析/);
  
  // 检查控制面板
  await expect(page.locator('.controls')).toBeVisible();
  await expect(page.locator('#load-btn')).toBeVisible();
  
  // 点击加载按钮触发图表渲染
  await page.click('#load-btn');
  await page.waitForTimeout(3000);
  
  // 检查图表容器是否存在（使用更宽松的选择器）
  const chartContainers = await page.locator('.chart-container').count();
  console.log(`找到 ${chartContainers} 个图表容器`);
  expect(chartContainers).toBeGreaterThan(0);
  
  // 检查是否有canvas元素
  const canvasElements = await page.locator('canvas').count();
  console.log(`找到 ${canvasElements} 个canvas元素`);
  
  // 检查驱动因素列表是否更新
  const driverItems = await page.locator('.driver-item').count();
  console.log(`驱动因素项目数量: ${driverItems}`);
  expect(driverItems).toBeGreaterThan(0);
  
  // 检查统计数据是否更新
  const totalDrivers = await page.locator('#total-drivers').textContent();
  expect(totalDrivers).not.toBe('-');
  
  console.log('✅ 驱动因素分析页面基本功能正常！');
});
