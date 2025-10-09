import { test, expect } from '@playwright/test';

test('修复驱动因素分析页面', async ({ page }) => {
  await page.goto('/monitoring/driver_analysis.html', { timeout: 60000 });
  await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
  
  // 等待页面完全加载
  await page.waitForTimeout(5000);
  
  // 检查页面基本元素
  await expect(page).toHaveTitle(/驱动因素分析/);
  await expect(page.locator('.header h1')).toContainText('驱动因素分析');
  
  // 检查控制面板
  await expect(page.locator('.controls')).toBeVisible();
  await expect(page.locator('#dimension-select')).toBeVisible();
  await expect(page.locator('#entity-input')).toBeVisible();
  await expect(page.locator('#kpi-select')).toBeVisible();
  await expect(page.locator('#load-btn')).toBeVisible();
  
  // 检查图表容器
  await expect(page.locator('#sunburst-chart')).toBeVisible();
  await expect(page.locator('#pie-chart')).toBeVisible();
  
  // 点击加载按钮触发图表渲染
  await page.click('#load-btn');
  await page.waitForTimeout(3000);
  
  // 检查图表是否渲染（使用canvas元素检测）
  const sunburstCanvas = await page.locator('#sunburst-chart canvas').count();
  const pieCanvas = await page.locator('#pie-chart canvas').count();
  
  console.log(`旭日图canvas数量: ${sunburstCanvas}`);
  console.log(`饼图canvas数量: ${pieCanvas}`);
  
  // 至少应该有一个图表渲染
  const totalCanvas = sunburstCanvas + pieCanvas;
  expect(totalCanvas).toBeGreaterThan(0);
  
  // 检查驱动因素列表是否更新
  const driverItems = await page.locator('.driver-item').count();
  console.log(`驱动因素项目数量: ${driverItems}`);
  expect(driverItems).toBeGreaterThan(0);
  
  console.log('✅ 驱动因素分析页面修复成功！');
});
