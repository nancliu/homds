import { test, expect } from '@playwright/test';

test.describe('批次分析系统 E2E Tests', () => {

  test('1. 批次分析页面加载成功', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await expect(page).toHaveTitle(/批次分析/);

    // 等待数据加载
    await page.waitForTimeout(2000);

    // 检查页面标题
    await expect(page.locator('.header h1')).toContainText('批次分析系统');

    // 检查三个分析模式标签存在
    await expect(page.locator('.mode-tab[data-mode="comparison"]')).toBeVisible();
    await expect(page.locator('.mode-tab[data-mode="trend"]')).toBeVisible();
    await expect(page.locator('.mode-tab[data-mode="aggregated"]')).toBeVisible();
  });

  test('2. 批次芯片选择器功能测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    // 检查批次芯片容器存在
    const batchChips = page.locator('.batch-chips');
    await expect(batchChips).toBeVisible();

    // 检查至少有10个批次芯片
    const chipCount = await page.locator('.batch-chip').count();
    expect(chipCount).toBeGreaterThanOrEqual(10);

    // 默认应该全选
    const selectedCount = await page.locator('.batch-chip.selected').count();
    expect(selectedCount).toBe(chipCount);

    // 测试清空按钮
    await page.locator('button:has-text("清空")').click();
    await page.waitForTimeout(300);
    const selectedAfterClear = await page.locator('.batch-chip.selected').count();
    expect(selectedAfterClear).toBe(0);

    // 测试全选按钮
    await page.locator('button:has-text("全选")').click();
    await page.waitForTimeout(300);
    const selectedAfterSelectAll = await page.locator('.batch-chip.selected').count();
    expect(selectedAfterSelectAll).toBe(chipCount);
  });

  test('3. 单个批次芯片点击切换状态', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    const firstChip = page.locator('.batch-chip').first();

    // 默认应该是选中状态
    await expect(firstChip).toHaveClass(/selected/);

    // 点击取消选中
    await firstChip.click();
    await page.waitForTimeout(200);
    const classAfterClick = await firstChip.getAttribute('class');
    expect(classAfterClick).not.toContain('selected');

    // 再次点击重新选中
    await firstChip.click();
    await page.waitForTimeout(200);
    await expect(firstChip).toHaveClass(/selected/);
  });

  test('4. 维度切换功能测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    const dimensionSelect = page.locator('#dimension-select');

    // 切换到路段维度
    await dimensionSelect.selectOption('section');
    await page.waitForTimeout(1500);

    // 等待新数据加载
    const newChipCount = await page.locator('.batch-chip').count();
    expect(newChipCount).toBeGreaterThan(0);

    // 切换到路线维度
    await dimensionSelect.selectOption('route');
    await page.waitForTimeout(1500);

    // 切换到示范段维度
    await dimensionSelect.selectOption('demonstration');
    await page.waitForTimeout(1500);

    // 切换回门架维度
    await dimensionSelect.selectOption('gantry');
    await page.waitForTimeout(1500);
  });

  test('5. 时间模式筛选器测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    const patternSelect = page.locator('#pattern-select');

    // 测试各种时间模式
    await patternSelect.selectOption('workday');
    await page.waitForTimeout(500);

    await patternSelect.selectOption('weekend');
    await page.waitForTimeout(500);

    await patternSelect.selectOption('holiday_free');
    await page.waitForTimeout(500);

    await patternSelect.selectOption('all');
    await page.waitForTimeout(500);
  });

  test('6. 时段筛选器测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    const hourSelect = page.locator('#hour-select');

    // 测试高峰时段筛选
    await hourSelect.selectOption('peak');
    await page.waitForTimeout(500);

    // 测试单个小时筛选
    await hourSelect.selectOption('8');
    await page.waitForTimeout(500);

    // 恢复全天
    await hourSelect.selectOption('all');
    await page.waitForTimeout(500);
  });

  test('7. 批次对比模式测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    // 确保在批次对比模式
    await page.locator('.mode-tab[data-mode="comparison"]').click();
    await page.waitForTimeout(500);

    // 检查批次对比模式内容显示
    await expect(page.locator('#mode-comparison')).toBeVisible();
    await expect(page.locator('#mode-comparison')).toHaveClass(/active/);

    // 检查两个对比图表容器存在
    await expect(page.locator('#chart-comparison-flow')).toBeVisible();
    await expect(page.locator('#chart-comparison-truck')).toBeVisible();
  });

  test('8. 趋势分析模式测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    // 切换到趋势分析模式
    await page.locator('.mode-tab[data-mode="trend"]').click();
    await page.waitForTimeout(500);

    // 检查趋势分析模式内容显示
    await expect(page.locator('#mode-trend')).toBeVisible();
    await expect(page.locator('#mode-trend')).toHaveClass(/active/);

    // 检查趋势图表容器存在
    await expect(page.locator('#chart-trend-24h')).toBeVisible();
  });

  test('9. 聚合指标模式测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    // 切换到聚合指标模式
    await page.locator('.mode-tab[data-mode="aggregated"]').click();
    await page.waitForTimeout(500);

    // 检查聚合指标模式内容显示
    await expect(page.locator('#mode-aggregated')).toBeVisible();
    await expect(page.locator('#mode-aggregated')).toHaveClass(/active/);

    // 检查统计卡片存在
    await expect(page.locator('#agg-avg-flow')).toBeVisible();
    await expect(page.locator('#agg-median-flow')).toBeVisible();
    await expect(page.locator('#agg-p85-flow')).toBeVisible();
    await expect(page.locator('#agg-truck-ratio')).toBeVisible();

    // 检查统计值不是默认值
    const avgFlow = await page.locator('#agg-avg-flow').textContent();
    expect(avgFlow).not.toBe('--');
  });

  test('10. 筛选器组合测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    // 组合筛选: 工作日 + 高峰时段
    await page.locator('#pattern-select').selectOption('workday');
    await page.locator('#hour-select').selectOption('peak');
    await page.waitForTimeout(1000);

    // 切换到聚合指标模式查看结果
    await page.locator('.mode-tab[data-mode="aggregated"]').click();
    await page.waitForTimeout(500);

    // 验证数据已更新
    const avgFlow = await page.locator('#agg-avg-flow').textContent();
    expect(avgFlow).not.toBe('--');
    expect(parseFloat(avgFlow || '0')).toBeGreaterThan(0);
  });

  test('11. 批次数量显示测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(2000);

    const batchCountLabel = page.locator('#batch-count-label');

    // 初始状态应该显示批次数量
    const initialText = await batchCountLabel.textContent();
    expect(initialText).toMatch(/\(\d+个\)/);

    // 清空批次
    await page.locator('button:has-text("清空")').click();
    await page.waitForTimeout(300);

    const afterClearText = await batchCountLabel.textContent();
    expect(afterClearText).toBe('(0个)');

    // 全选批次
    await page.locator('button:has-text("全选")').click();
    await page.waitForTimeout(300);

    const afterSelectText = await batchCountLabel.textContent();
    expect(afterSelectText).toMatch(/\(\d+个\)/);
    expect(afterSelectText).not.toBe('(0个)');
  });

  test('12. ECharts图表容器验证', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(3000);

    // 验证批次对比图表容器存在且可见
    const flowChartDiv = page.locator('#chart-comparison-flow');
    await expect(flowChartDiv).toBeVisible();

    const truckChartDiv = page.locator('#chart-comparison-truck');
    await expect(truckChartDiv).toBeVisible();

    // 切换到趋势分析模式
    await page.locator('.mode-tab[data-mode="trend"]').click();
    await page.waitForTimeout(1000);

    // 验证趋势图表容器存在且可见
    const trendChartDiv = page.locator('#chart-trend-24h');
    await expect(trendChartDiv).toBeVisible();

    const evolutionChartDiv = page.locator('#chart-trend-evolution');
    await expect(evolutionChartDiv).toBeVisible();

    // 切换到聚合指标模式
    await page.locator('.mode-tab[data-mode="aggregated"]').click();
    await page.waitForTimeout(1000);

    // 验证聚合图表容器存在且可见
    const aggChartDiv = page.locator('#chart-aggregated');
    await expect(aggChartDiv).toBeVisible();
  });

  test('13. 返回主页链接测试', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');

    // 检查是否有返回链接(如果添加了的话)
    const backLink = page.locator('a:has-text("返回")');
    if (await backLink.count() > 0) {
      await backLink.click();
      await expect(page).toHaveURL(/index\.html/);
    }
  });

  test('14. 数据完整性验证', async ({ page }) => {
    await page.goto('/monitoring/batch_analysis.html');
    await page.waitForTimeout(3000);

    // 切换到聚合指标模式
    await page.locator('.mode-tab[data-mode="aggregated"]').click();
    await page.waitForTimeout(500);

    // 验证所有统计指标都有数值
    const avgFlow = await page.locator('#agg-avg-flow').textContent();
    const medianFlow = await page.locator('#agg-median-flow').textContent();
    const p85Flow = await page.locator('#agg-p85-flow').textContent();
    const truckRatio = await page.locator('#agg-truck-ratio').textContent();

    expect(avgFlow).not.toBe('--');
    expect(medianFlow).not.toBe('--');
    expect(p85Flow).not.toBe('--');
    expect(truckRatio).not.toBe('--');

    // 验证数值格式合理
    expect(parseFloat(avgFlow || '0')).toBeGreaterThan(0);
    expect(parseFloat(medianFlow || '0')).toBeGreaterThan(0);
    expect(parseFloat(p85Flow || '0')).toBeGreaterThan(0);
  });
});
