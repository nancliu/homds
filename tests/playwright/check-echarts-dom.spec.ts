import { test, expect } from '@playwright/test';

test('检查ECharts 5.4.3的实际DOM结构', async ({ page }) => {
  await page.goto('/monitoring/kpi_dashboard.html', { timeout: 60000 });
  await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
  
  // 等待图表加载
  await page.waitForTimeout(5000);
  
  // 检查ECharts 5.4.3的实际DOM结构
  const domStructure = await page.evaluate(() => {
    const container = document.getElementById('kpi-distribution');
    if (!container) return { error: 'Container not found' };
    
    // 检查所有可能的ECharts相关元素
    const elements = {
      canvas: container.querySelectorAll('canvas'),
      div: container.querySelectorAll('div'),
      svg: container.querySelectorAll('svg'),
      allElements: container.querySelectorAll('*')
    };
    
    // 检查每个元素的类名和属性
    const elementDetails = Array.from(elements.allElements).map(el => ({
      tagName: el.tagName,
      className: el.className,
      id: el.id,
      style: el.style.cssText.substring(0, 100)
    }));
    
    return {
      containerHTML: container.innerHTML.substring(0, 500),
      elementCounts: {
        canvas: elements.canvas.length,
        div: elements.div.length,
        svg: elements.svg.length,
        total: elements.allElements.length
      },
      elementDetails: elementDetails.slice(0, 10) // 只显示前10个元素
    };
  });
  
  console.log('DOM Structure:', JSON.stringify(domStructure, null, 2));
  
  // 检查是否有canvas元素（ECharts通常使用canvas）
  const hasCanvas = domStructure.elementCounts.canvas > 0;
  console.log('Has canvas elements:', hasCanvas);
  
  // 如果图表确实渲染了，更新测试策略
  if (hasCanvas) {
    console.log('✅ 图表已渲染，使用canvas元素检测');
    const canvasCount = await page.locator('#kpi-distribution canvas').count();
    expect(canvasCount).toBeGreaterThan(0);
  } else {
    console.log('❌ 图表未渲染');
    // 检查是否有错误
    const errors = await page.evaluate(() => {
      const errorElements = document.querySelectorAll('.error, [class*="error"]');
      return Array.from(errorElements).map(el => el.textContent);
    });
    console.log('Error messages:', errors);
  }
});
