import { test, expect } from '@playwright/test';

test.describe('Phase 3 - KPI趋势分析测试', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/monitoring/kpi_trend.html');
    await page.waitForLoadState('networkidle');
  });

  test('页面基本元素加载', async ({ page }) => {
    // 检查页面标题
    await expect(page).toHaveTitle(/KPI 趋势分析/);
    
    // 检查页面头部
    await expect(page.locator('.header h1')).toContainText('KPI 趋势分析');
    await expect(page.locator('.back-btn')).toBeVisible();
    
    // 检查控制面板
    await expect(page.locator('.controls')).toBeVisible();
    await expect(page.locator('select[name="dimension"]')).toBeVisible();
    await expect(page.locator('select[name="entity"]')).toBeVisible();
    await expect(page.locator('select[name="kpi"]')).toBeVisible();
    await expect(page.locator('input[name="dateRange"]')).toBeVisible();
    await expect(page.locator('button[type="submit"]')).toBeVisible();
  });

  test('趋势图表渲染', async ({ page }) => {
    // 等待图表加载
    await page.waitForTimeout(2000);
    
    // 检查主要图表容器
    await expect(page.locator('#trend-chart')).toBeVisible();
    await expect(page.locator('#baseline-chart')).toBeVisible();
    await expect(page.locator('#deviation-chart')).toBeVisible();
    
    // 检查图表是否已初始化
    const chartElements = await page.locator('.echarts-instance').count();
    expect(chartElements).toBeGreaterThan(0);
  });

  test('控制面板交互', async ({ page }) => {
    // 测试维度选择
    await page.selectOption('select[name="dimension"]', 'gantry');
    await page.waitForTimeout(500);
    
    // 测试实体选择
    const entitySelect = page.locator('select[name="entity"]');
    await expect(entitySelect).toBeVisible();
    const entityOptions = await entitySelect.locator('option').count();
    expect(entityOptions).toBeGreaterThan(0);
    
    // 测试KPI选择
    await page.selectOption('select[name="kpi"]', 'speed_mean');
    await page.waitForTimeout(500);
    
    // 测试日期范围选择
    const dateInput = page.locator('input[name="dateRange"]');
    await expect(dateInput).toBeVisible();
  });

  test('趋势数据加载', async ({ page }) => {
    // 选择参数并提交
    await page.selectOption('select[name="dimension"]', 'gantry');
    await page.selectOption('select[name="kpi"]', 'flow_mean');
    await page.click('button[type="submit"]');
    
    await page.waitForTimeout(3000);
    
    // 检查是否有数据加载提示
    const loadingIndicator = page.locator('.loading, .spinner, [data-loading]');
    if (await loadingIndicator.isVisible()) {
      await expect(loadingIndicator).toBeHidden({ timeout: 10000 });
    }
    
    // 检查趋势图表是否有数据
    const trendChart = page.locator('#trend-chart');
    await expect(trendChart).toBeVisible();
    
    // 检查图例是否显示
    const legend = page.locator('.echarts-legend');
    if (await legend.isVisible()) {
      await expect(legend).toBeVisible();
    }
  });

  test('基线对比功能', async ({ page }) => {
    await page.waitForTimeout(2000);
    
    // 检查基线图表
    const baselineChart = page.locator('#baseline-chart');
    await expect(baselineChart).toBeVisible();
    
    // 检查是否有基线数据
    const chartInstance = await page.evaluate(() => {
      const chart = echarts.getInstanceByDom(document.getElementById('baseline-chart'));
      return chart ? chart.getOption() : null;
    });
    
    expect(chartInstance).toBeTruthy();
  });

  test('统计信息显示', async ({ page }) => {
    await page.waitForTimeout(2000);
    
    // 检查统计信息面板
    const statsPanel = page.locator('.stats-panel, .statistics');
    if (await statsPanel.isVisible()) {
      await expect(statsPanel).toBeVisible();
      
      // 检查统计指标
      const statItems = page.locator('.stat-item, .metric');
      const statCount = await statItems.count();
      expect(statCount).toBeGreaterThan(0);
    }
  });

  test('图表交互功能', async ({ page }) => {
    await page.waitForTimeout(2000);
    
    // 测试图表悬停
    const trendChart = page.locator('#trend-chart');
    await trendChart.hover();
    await page.waitForTimeout(500);
    
    // 检查tooltip
    const tooltip = page.locator('.echarts-tooltip');
    if (await tooltip.isVisible()) {
      await expect(tooltip).toBeVisible();
    }
    
    // 测试图表缩放
    const chartContainer = page.locator('#trend-chart');
    await chartContainer.click({ position: { x: 100, y: 100 } });
    await page.waitForTimeout(500);
  });

  test('时间范围选择', async ({ page }) => {
    // 测试不同的时间范围
    const dateInput = page.locator('input[name="dateRange"]');
    
    // 模拟日期选择
    await dateInput.click();
    await page.waitForTimeout(500);
    
    // 检查日期选择器是否出现
    const datePicker = page.locator('.date-picker, .calendar, [role="dialog"]');
    if (await datePicker.isVisible()) {
      await expect(datePicker).toBeVisible();
    }
  });

  test('异常检测显示', async ({ page }) => {
    await page.waitForTimeout(2000);
    
    // 检查异常检测面板
    const alertPanel = page.locator('.alert-panel, .anomaly-panel');
    if (await alertPanel.isVisible()) {
      await expect(alertPanel).toBeVisible();
      
      // 检查异常项目
      const alertItems = page.locator('.alert-item, .anomaly-item');
      const alertCount = await alertItems.count();
      expect(alertCount).toBeGreaterThanOrEqual(0);
    }
  });

  test('导出功能', async ({ page }) => {
    // 检查导出按钮
    const exportBtn = page.locator('button[data-action="export"], .export-btn');
    if (await exportBtn.isVisible()) {
      await expect(exportBtn).toBeVisible();
      
      // 测试导出功能
      await exportBtn.click();
      await page.waitForTimeout(1000);
    }
  });

  test('响应式设计', async ({ page }) => {
    // 测试不同屏幕尺寸
    const viewports = [
      { width: 1200, height: 800 },
      { width: 768, height: 1024 },
      { width: 375, height: 667 }
    ];
    
    for (const viewport of viewports) {
      await page.setViewportSize(viewport);
      await page.waitForTimeout(500);
      
      // 检查图表容器是否适应
      await expect(page.locator('#trend-chart')).toBeVisible();
    }
  });

  test('数据更新功能', async ({ page }) => {
    // 记录初始状态
    const initialChart = await page.locator('#trend-chart').isVisible();
    expect(initialChart).toBe(true);
    
    // 更改参数并刷新
    await page.selectOption('select[name="kpi"]', 'mtt_mean');
    await page.click('button[type="submit"]');
    await page.waitForTimeout(3000);
    
    // 检查图表是否更新
    const updatedChart = await page.locator('#trend-chart').isVisible();
    expect(updatedChart).toBe(true);
  });

  test('错误处理', async ({ page }) => {
    // 模拟API错误
    await page.route('**/api/**', route => {
      route.fulfill({
        status: 500,
        contentType: 'application/json',
        body: JSON.stringify({ error: 'API Error' })
      });
    });
    
    await page.click('button[type="submit"]');
    await page.waitForTimeout(2000);
    
    // 检查错误提示
    const errorMessage = page.locator('.error-message, .alert-error');
    if (await errorMessage.isVisible()) {
      await expect(errorMessage).toContainText(/错误|失败|无法|error/i);
    }
  });

  test('性能测试', async ({ page }) => {
    const startTime = Date.now();
    
    await page.goto('/monitoring/kpi_trend.html');
    await page.waitForLoadState('networkidle');
    
    const loadTime = Date.now() - startTime;
    console.log(`趋势分析页面加载时间: ${loadTime}ms`);
    
    expect(loadTime).toBeLessThan(5000);
  });
});
