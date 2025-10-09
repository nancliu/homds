import { test, expect } from '@playwright/test';

test('调试驱动因素分析页面', async ({ page }) => {
  await page.goto('/monitoring/driver_analysis.html', { timeout: 60000 });
  await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
  
  // 等待页面完全加载
  await page.waitForTimeout(3000);
  
  // 检查页面基本元素
  const title = await page.title();
  console.log('页面标题:', title);
  
  // 检查页面内容
  const bodyText = await page.locator('body').textContent();
  console.log('页面内容长度:', bodyText.length);
  
  // 检查所有可能的图表容器
  const allContainers = await page.evaluate(() => {
    const containers = document.querySelectorAll('[id*="chart"], [class*="chart"]');
    return Array.from(containers).map(el => ({
      id: el.id,
      className: el.className,
      tagName: el.tagName
    }));
  });
  
  console.log('找到的图表容器:', allContainers);
  
  // 检查sunburst-chart是否存在
  const sunburstExists = await page.evaluate(() => {
    return document.getElementById('sunburst-chart') !== null;
  });
  
  console.log('sunburst-chart存在:', sunburstExists);
  
  // 检查pie-chart是否存在
  const pieExists = await page.evaluate(() => {
    return document.getElementById('pie-chart') !== null;
  });
  
  console.log('pie-chart存在:', pieExists);
  
  // 如果容器存在，检查是否有canvas
  if (sunburstExists) {
    const sunburstCanvas = await page.locator('#sunburst-chart canvas').count();
    console.log('sunburst-chart canvas数量:', sunburstCanvas);
  }
  
  if (pieExists) {
    const pieCanvas = await page.locator('#pie-chart canvas').count();
    console.log('pie-chart canvas数量:', pieCanvas);
  }
  
  // 检查是否有JavaScript错误
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  
  // 点击加载按钮
  const loadBtn = page.locator('#load-btn');
  if (await loadBtn.isVisible()) {
    await loadBtn.click();
    await page.waitForTimeout(3000);
    
    // 再次检查canvas
    const sunburstCanvasAfter = await page.locator('#sunburst-chart canvas').count();
    const pieCanvasAfter = await page.locator('#pie-chart canvas').count();
    
    console.log('点击后sunburst canvas数量:', sunburstCanvasAfter);
    console.log('点击后pie canvas数量:', pieCanvasAfter);
  }
  
  if (errors.length > 0) {
    console.log('JavaScript错误:', errors);
  }
});
