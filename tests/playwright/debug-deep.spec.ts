import { test, expect } from '@playwright/test';

test('深度调试图表初始化问题', async ({ page }) => {
  // 监听所有控制台消息
  page.on('console', msg => console.log('CONSOLE:', msg.text()));
  page.on('pageerror', error => console.log('PAGE ERROR:', error.message));
  
  await page.goto('/monitoring/kpi_dashboard.html', { timeout: 60000 });
  await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
  
  // 等待JavaScript执行
  await page.waitForTimeout(3000);
  
  // 检查ECharts和HOMDSCharts的状态
  const status = await page.evaluate(() => {
    const result = {
      echartsLoaded: typeof echarts !== 'undefined',
      homdsChartsLoaded: typeof homdsCharts !== 'undefined',
      containers: [],
      errors: []
    };
    
    // 检查每个容器
    const containerIds = ['kpi-distribution', 'dimension-distribution', 'alert-trend', 'quality-gauge'];
    containerIds.forEach(id => {
      const container = document.getElementById(id);
      result.containers.push({
        id,
        exists: container !== null,
        hasECharts: container ? container.querySelector('.echarts-instance') !== null : false,
        innerHTML: container ? container.innerHTML.substring(0, 200) : 'not found'
      });
    });
    
    return result;
  });
  
  console.log('Status:', JSON.stringify(status, null, 2));
  
  // 手动尝试创建图表
  const manualTest = await page.evaluate(() => {
    try {
      const container = document.getElementById('kpi-distribution');
      if (!container) return { success: false, error: 'Container not found' };
      
      // 清空容器
      container.innerHTML = '';
      
      // 创建ECharts实例
      const chart = echarts.init(container);
      
      // 设置简单的配置
      const option = {
        title: { text: 'Test Chart' },
        series: [{
          type: 'pie',
          data: [{ value: 1, name: 'test' }]
        }]
      };
      
      chart.setOption(option);
      
      // 检查结果
      const hasInstance = container.querySelector('.echarts-instance') !== null;
      
      return {
        success: true,
        hasInstance,
        containerHTML: container.innerHTML.substring(0, 200)
      };
    } catch (error) {
      return { success: false, error: error.message };
    }
  });
  
  console.log('Manual test result:', JSON.stringify(manualTest, null, 2));
  
  // 检查最终的ECharts实例数量
  const chartElements = await page.locator('.echarts-instance').count();
  console.log(`最终找到 ${chartElements} 个ECharts实例`);
  
  // 如果手动测试成功，说明ECharts可以工作
  if (manualTest.success && manualTest.hasInstance) {
    console.log('✅ ECharts可以正常工作，问题在于HOMDSCharts的实现');
  } else {
    console.log('❌ ECharts本身有问题');
  }
});
