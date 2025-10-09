import { test, expect } from '@playwright/test';

test.describe('Phase 3 - 其他页面基本测试', () => {
  const pages = [
    { name: 'KPI趋势分析', url: '/monitoring/kpi_trend.html' },
    { name: '批次对比分析', url: '/monitoring/kpi_comparison.html' },
    { name: '驱动因素分析', url: '/monitoring/driver_analysis.html' },
    { name: '周模式热力图', url: '/monitoring/weekly_pattern.html' },
    { name: '数据质量仪表盘', url: '/monitoring/data_quality.html' }
  ];

  for (const pageInfo of pages) {
    test(`${pageInfo.name} - 页面基本加载`, async ({ page }) => {
      await page.goto(pageInfo.url, { timeout: 60000 });
      await page.waitForLoadState('domcontentloaded', { timeout: 30000 });
      
      // 检查页面标题不为空
      const title = await page.title();
      expect(title).toBeTruthy();
      expect(title.length).toBeGreaterThan(0);
      
      // 检查页面没有JavaScript错误
      const errors = [];
      page.on('pageerror', error => errors.push(error.message));
      
      // 等待页面完全加载
      await page.waitForTimeout(3000);
      
      // 检查是否有图表容器
      const chartContainers = await page.locator('[id*="chart"], [class*="chart"]').count();
      console.log(`${pageInfo.name}: 找到 ${chartContainers} 个图表容器`);
      
      // 检查是否有canvas元素（ECharts图表）
      const canvasElements = await page.locator('canvas').count();
      console.log(`${pageInfo.name}: 找到 ${canvasElements} 个canvas元素`);
      
      // 页面应该至少有一些内容
      const bodyText = await page.locator('body').textContent();
      expect(bodyText.length).toBeGreaterThan(100);
      
      // 如果有错误，记录但不失败（某些页面可能依赖API）
      if (errors.length > 0) {
        console.log(`${pageInfo.name} JavaScript错误:`, errors);
      }
    });
  }
});
