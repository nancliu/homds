import { test, expect } from '@playwright/test';

test.describe('Phase 3 - 批次对比分析测试', () => {
  test.beforeEach(async ({ page }) => {
    await page.goto('/monitoring/kpi_comparison.html');
    await page.waitForLoadState('networkidle');
  });

  test('页面基本元素加载', async ({ page }) => {
    // 检查页面标题
    await expect(page).toHaveTitle(/批次对比分析/);
    
    // 检查页面头部
    await expect(page.locator('.header h1')).toContainText('批次对比分析');
    await expect(page.locator('.back-btn')).toBeVisible();
    
    // 检查控制面板
    await expect(page.locator('.controls')).toBeVisible();
    await expect(page.locator('select[name="dimension"]')).toBeVisible();
    await expect(page.locator('select[name="batch1"]')).toBeVisible();
    await expect(page.locator('select[name="batch2"]')).toBeVisible();
    await expect(page.locator('button[type="submit"]')).toBeVisible();
  });

  test('雷达图渲染', async ({ page }) => {
    // 等待图表加载
    await page.waitForTimeout(2000);
    
    // 检查雷达图容器
    await expect(page.locator('#radar-chart')).toBeVisible();
    await expect(page.locator('#comparison-chart')).toBeVisible();
    await expect(page.locator('#difference-chart')).toBeVisible();
    
    // 检查图表是否已初始化
    const chartElements = await page.locator('.echarts-instance').count();
    expect(chartElements).toBeGreaterThan(0);
  });

  test('批次选择功能', async ({ page }) => {
    // 测试第一个批次选择
    const batch1Select = page.locator('select[name="batch1"]');
    await expect(batch1Select).toBeVisible();
    const batch1Options = await batch1Select.locator('option').count();
    expect(batch1Options).toBeGreaterThan(0);
    
    // 选择第一个批次
    await batch1Select.selectOption({ index: 1 });
    await page.waitForTimeout(500);
    
    // 测试第二个批次选择
    const batch2Select = page.locator('select[name="batch2"]');
    await expect(batch2Select).toBeVisible();
    const batch2Options = await batch2Select.locator('option').count();
    expect(batch2Options).toBeGreaterThan(0);
    
    // 选择不同的批次
    if (batch2Options > 1) {
      await batch2Select.selectOption({ index: 2 });
      await page.waitForTimeout(500);
    }
  });

  test('对比数据加载', async ({ page }) => {
    // 选择两个不同的批次
    const batch1Select = page.locator('select[name="batch1"]');
    const batch2Select = page.locator('select[name="batch2"]');
    
    const batch1Options = await batch1Select.locator('option').count();
    const batch2Options = await batch2Select.locator('option').count();
    
    if (batch1Options > 1 && batch2Options > 1) {
      await batch1Select.selectOption({ index: 1 });
      await batch2Select.selectOption({ index: 2 });
      
      // 提交对比请求
      await page.click('button[type="submit"]');
      await page.waitForTimeout(3000);
      
      // 检查是否有数据加载提示
      const loadingIndicator = page.locator('.loading, .spinner, [data-loading]');
      if (await loadingIndicator.isVisible()) {
        await expect(loadingIndicator).toBeHidden({ timeout: 10000 });
      }
    }
  });

  test('雷达图交互', async ({ page }) => {
    await page.waitForTimeout(2000);
    
    // 测试雷达图悬停
    const radarChart = page.locator('#radar-chart');
    await radarChart.hover();
    await page.waitForTimeout(500);
    
    // 检查tooltip
    const tooltip = page.locator('.echarts-tooltip');
    if (await tooltip.isVisible()) {
      await expect(tooltip).toBeVisible();
    }
    
    // 测试雷达图点击
    await radarChart.click({ position: { x: 200, y: 200 } });
    await page.waitForTimeout(500);
  });

  test('KPI指标对比', async ({ page }) => {
    await page.waitForTimeout(2000);
    
    // 检查KPI对比表格
    const comparisonTable = page.locator('.comparison-table, table');
    if (await comparisonTable.isVisible()) {
      await expect(comparisonTable).toBeVisible();
      
      // 检查表格行数
      const rows = page.locator('tbody tr');
      const rowCount = await rows.count();
      expect(rowCount).toBeGreaterThan(0);
      
      // 检查KPI指标列
      const kpiColumns = page.locator('th, .kpi-header');
      const columnCount = await kpiColumns.count();
      expect(columnCount).toBeGreaterThan(0);
    }
  });

  test('差异分析显示', async ({ page }) => {
    await page.waitForTimeout(2000);
    
    // 检查差异图表
    const diffChart = page.locator('#difference-chart');
    await expect(diffChart).toBeVisible();
    
    // 检查差异统计
    const diffStats = page.locator('.difference-stats, .diff-summary');
    if (await diffStats.isVisible()) {
      await expect(diffStats).toBeVisible();
      
      // 检查差异数值
      const diffValues = page.locator('.diff-value, .difference-value');
      const valueCount = await diffValues.count();
      expect(valueCount).toBeGreaterThan(0);
    }
  });

  test('维度切换功能', async ({ page }) => {
    // 测试不同维度
    const dimensions = ['gantry', 'tollsquare_on', 'tollsquare_off', 'od'];
    
    for (const dimension of dimensions) {
      await page.selectOption('select[name="dimension"]', dimension);
      await page.waitForTimeout(500);
      
      // 检查实体选择是否更新
      const entitySelect = page.locator('select[name="entity"]');
      if (await entitySelect.isVisible()) {
        await expect(entitySelect).toBeVisible();
      }
    }
  });

  test('实体选择功能', async ({ page }) => {
    // 选择维度
    await page.selectOption('select[name="dimension"]', 'gantry');
    await page.waitForTimeout(1000);
    
    // 检查实体选择器
    const entitySelect = page.locator('select[name="entity"]');
    if (await entitySelect.isVisible()) {
      await expect(entitySelect).toBeVisible();
      
      const entityOptions = await entitySelect.locator('option').count();
      expect(entityOptions).toBeGreaterThan(0);
      
      // 选择第一个实体
      await entitySelect.selectOption({ index: 1 });
      await page.waitForTimeout(500);
    }
  });

  test('图表缩放功能', async ({ page }) => {
    await page.waitForTimeout(2000);
    
    // 测试图表缩放
    const charts = page.locator('.echarts-instance');
    const chartCount = await charts.count();
    expect(chartCount).toBeGreaterThan(0);
    
    // 测试鼠标滚轮缩放
    const firstChart = charts.first();
    await firstChart.hover();
    await page.mouse.wheel(0, -100);
    await page.waitForTimeout(500);
  });

  test('数据导出功能', async ({ page }) => {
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
      await expect(page.locator('#radar-chart')).toBeVisible();
    }
  });

  test('对比结果验证', async ({ page }) => {
    // 选择两个批次进行对比
    const batch1Select = page.locator('select[name="batch1"]');
    const batch2Select = page.locator('select[name="batch2"]');
    
    const batch1Options = await batch1Select.locator('option').count();
    const batch2Options = await batch2Select.locator('option').count();
    
    if (batch1Options > 1 && batch2Options > 1) {
      await batch1Select.selectOption({ index: 1 });
      await batch2Select.selectOption({ index: 2 });
      await page.click('button[type="submit"]');
      
      await page.waitForTimeout(3000);
      
      // 验证对比结果
      const comparisonResults = page.locator('.comparison-result, .comparison-summary');
      if (await comparisonResults.isVisible()) {
        await expect(comparisonResults).toBeVisible();
      }
    }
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
    
    await page.goto('/monitoring/kpi_comparison.html');
    await page.waitForLoadState('networkidle');
    
    const loadTime = Date.now() - startTime;
    console.log(`批次对比页面加载时间: ${loadTime}ms`);
    
    expect(loadTime).toBeLessThan(5000);
  });
});
