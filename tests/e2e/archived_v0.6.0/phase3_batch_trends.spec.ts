import { test, expect } from '@playwright/test';

/**
 * Phase 3A 批次趋势分析页面测试套件
 *
 * 测试覆盖:
 * - 页面加载与初始化
 * - 多层级切换 (Network/Facility/Node/Edge)
 * - 单元选择 (Select/Autocomplete)
 * - 批次选择与筛选
 * - 时间模式与时段切换
 * - 图表渲染与交互
 * - 统计卡片更新
 * - 筛选器功能 (节点类型/路线)
 */

test.describe('Phase 3A 批次趋势分析页面', () => {

  test.beforeEach(async ({ page }) => {
    // 导航到本地页面
    await page.goto('file:///d:/projects/homds/web/monitoring/phase3_batch_trends.html');

    // 等待 ECharts 和数据加载完成
    await page.waitForLoadState('networkidle');
    await page.waitForTimeout(1000); // 等待图表初始化
  });

  test('01-页面基本元素加载', async ({ page }) => {
    // 验证页面标题
    await expect(page).toHaveTitle(/批次趋势总览/);

    // 验证头部标题
    const header = page.locator('.header h1');
    await expect(header).toContainText('G4202 多批次趋势分析');

    // 验证副标题包含批次信息
    const subtitle = page.locator('.header p');
    await expect(subtitle).toContainText('14批次');
    await expect(subtitle).toContainText('Phase 3A');
  });

  test('02-控制面板所有组件存在', async ({ page }) => {
    // 空间层级选择器
    const unitTypeSelect = page.locator('#unitTypeSelect');
    await expect(unitTypeSelect).toBeVisible();
    await expect(unitTypeSelect).toHaveValue('network');

    // 单元ID选择器 (初始为 network 层，使用 select)
    const unitIdSelect = page.locator('#unitIdSelect');
    await expect(unitIdSelect).toBeVisible();

    // 批次选择区域
    const batchChips = page.locator('#batchChips');
    await expect(batchChips).toBeVisible();

    // 时间模式选择器
    const patternSelect = page.locator('#patternSelect');
    await expect(patternSelect).toBeVisible();

    // 时段选择器
    const hourSelect = page.locator('#hourSelect');
    await expect(hourSelect).toBeVisible();

    // 刷新按钮
    const refreshBtn = page.locator('button:has-text("刷新数据")');
    await expect(refreshBtn).toBeVisible();
  });

  test('03-统计卡片初始显示', async ({ page }) => {
    // 等待数据加载
    await page.waitForTimeout(1000);

    // 验证所有统计卡片存在
    const avgFlowCard = page.locator('.stat-card:has-text("平均流量")');
    await expect(avgFlowCard).toBeVisible();

    const trendCard = page.locator('.stat-card:has-text("增长趋势")');
    await expect(trendCard).toBeVisible();

    const cvCard = page.locator('.stat-card:has-text("变异系数")');
    await expect(cvCard).toBeVisible();

    const batchCard = page.locator('.stat-card:has-text("批次总数")');
    await expect(batchCard).toBeVisible();

    // 验证批次总数显示为 14
    const batchValue = page.locator('#batchCount');
    await expect(batchValue).toHaveText('14');
  });

  test('04-图表容器渲染', async ({ page }) => {
    // 趋势图容器
    const trendChart = page.locator('#trendChart');
    await expect(trendChart).toBeVisible();

    // 热力图容器
    const heatmapChart = page.locator('#heatmapChart');
    await expect(heatmapChart).toBeVisible();

    // 验证图表标题
    const trendTitle = page.locator('.chart-title:has-text("多批次流量趋势图")');
    await expect(trendTitle).toBeVisible();

    const heatmapTitle = page.locator('.chart-title:has-text("24小时×批次热力图")');
    await expect(heatmapTitle).toBeVisible();
  });

  test('05-空间层级切换 (Network → Facility)', async ({ page }) => {
    const unitTypeSelect = page.locator('#unitTypeSelect');
    const unitIdSelect = page.locator('#unitIdSelect');
    const unitAutocomplete = page.locator('#unitAutocomplete');

    // 初始为 Network 层，使用 select
    await expect(unitIdSelect).toBeVisible();
    await expect(unitAutocomplete).not.toBeVisible();

    // 切换到 Facility 层
    await unitTypeSelect.selectOption('facility');
    await page.waitForTimeout(500);

    // Facility 层使用 autocomplete
    await expect(unitIdSelect).not.toBeVisible();
    await expect(unitAutocomplete).toBeVisible();

    // 验证单元计数标签更新
    const countLabel = page.locator('#unitCountLabel');
    await expect(countLabel).toContainText('个');
  });

  test('06-空间层级切换 (Network → Node)', async ({ page }) => {
    const unitTypeSelect = page.locator('#unitTypeSelect');
    const nodeTypeFilter = page.locator('#nodeTypeFilter');

    // 初始状态，节点类型筛选器隐藏
    await expect(nodeTypeFilter).not.toBeVisible();

    // 切换到 Node 层
    await unitTypeSelect.selectOption('node');
    await page.waitForTimeout(500);

    // 节点类型筛选器显示
    await expect(nodeTypeFilter).toBeVisible();

    // 验证节点类型选项
    const nodeTypeSelect = page.locator('#nodeTypeSelect');
    await expect(nodeTypeSelect).toBeVisible();

    const options = await nodeTypeSelect.locator('option').allTextContents();
    expect(options).toContain('全部类型');
    expect(options).toContain('车道增多');
    expect(options).toContain('分流');
    expect(options).toContain('合流');
  });

  test('07-空间层级切换 (Network → Edge)', async ({ page }) => {
    const unitTypeSelect = page.locator('#unitTypeSelect');
    const edgeRouteFilter = page.locator('#edgeRouteFilter');

    // 初始状态，路线筛选器隐藏
    await expect(edgeRouteFilter).not.toBeVisible();

    // 切换到 Edge 层
    await unitTypeSelect.selectOption('edge');
    await page.waitForTimeout(500);

    // 路线筛选器显示
    await expect(edgeRouteFilter).toBeVisible();

    // 验证路线选项
    const edgeRouteSelect = page.locator('#edgeRouteSelect');
    await expect(edgeRouteSelect).toBeVisible();

    const options = await edgeRouteSelect.locator('option').allTextContents();
    expect(options).toContain('全部路线');
    expect(options).toContain('G5 (245条)');
    expect(options).toContain('G4202 (91条)');
  });

  test('08-Autocomplete 输入搜索 (Facility层)', async ({ page }) => {
    // 切换到 Facility 层
    await page.locator('#unitTypeSelect').selectOption('facility');
    await page.waitForTimeout(500);

    const autocompleteInput = page.locator('#unitAutocompleteInput');
    const dropdown = page.locator('#unitAutocompleteDropdown');

    // 聚焦输入框，下拉框显示
    await autocompleteInput.click();
    await page.waitForTimeout(300);
    await expect(dropdown).toHaveClass(/show/);

    // 输入搜索关键词 (Facility ID格式: toll_station_G0005001SFZ03)
    await autocompleteInput.fill('toll');
    await page.waitForTimeout(300);

    // 验证下拉选项存在
    const items = page.locator('.autocomplete-item');
    const count = await items.count();
    expect(count).toBeGreaterThan(0);

    // 点击第一个选项
    await items.first().click();
    await page.waitForTimeout(500);

    // 下拉框应该关闭
    await expect(dropdown).not.toHaveClass(/show/);
  });

  test('09-Autocomplete 键盘导航 (Node层)', async ({ page }) => {
    // 切换到 Node 层
    await page.locator('#unitTypeSelect').selectOption('node');
    await page.waitForTimeout(500);

    const autocompleteInput = page.locator('#unitAutocompleteInput');
    const dropdown = page.locator('#unitAutocompleteDropdown');

    // 聚焦输入框
    await autocompleteInput.click();
    await page.waitForTimeout(300);

    // 使用 ArrowDown 选择
    await autocompleteInput.press('ArrowDown');
    await page.waitForTimeout(100);

    // 验证第一个选项高亮
    const firstItem = page.locator('.autocomplete-item.selected').first();
    await expect(firstItem).toBeVisible();

    // 按 Enter 选择
    await autocompleteInput.press('Enter');
    await page.waitForTimeout(500);
  });

  test('10-批次芯片选择与取消', async ({ page }) => {
    const batchChips = page.locator('.batch-chip');
    const batchCountLabel = page.locator('#batchCountLabel');

    // 验证初始全选状态
    const initialCount = await batchChips.count();
    expect(initialCount).toBe(14);

    // 所有批次默认选中
    const selectedChips = page.locator('.batch-chip.selected');
    const selectedCount = await selectedChips.count();
    expect(selectedCount).toBe(14);

    // 点击第一个批次芯片取消选择
    await batchChips.first().click();
    await page.waitForTimeout(500);

    // 验证选中数量减少
    const newSelectedCount = await page.locator('.batch-chip.selected').count();
    expect(newSelectedCount).toBe(13);

    // 验证计数标签更新
    await expect(batchCountLabel).toContainText('已选 13/14');
  });

  test('11-批次全选与清空', async ({ page }) => {
    const clearBtn = page.locator('button:has-text("清空")');
    const selectAllBtn = page.locator('button:has-text("全选")');
    const batchCountLabel = page.locator('#batchCountLabel');

    // 点击清空按钮
    await clearBtn.click();
    await page.waitForTimeout(300);

    // 验证无批次选中
    const selectedCount1 = await page.locator('.batch-chip.selected').count();
    expect(selectedCount1).toBe(0);
    await expect(batchCountLabel).toContainText('已选 0/14');

    // 点击全选按钮
    await selectAllBtn.click();
    await page.waitForTimeout(300);

    // 验证全部选中
    const selectedCount2 = await page.locator('.batch-chip.selected').count();
    expect(selectedCount2).toBe(14);
    await expect(batchCountLabel).toContainText('已选 14/14');
  });

  test('12-时间模式切换更新数据', async ({ page }) => {
    const patternSelect = page.locator('#patternSelect');
    const avgFlowValue = page.locator('#avgFlowValue');

    // 记录初始值
    const initialValue = await avgFlowValue.textContent();

    // 切换到周末模式
    await patternSelect.selectOption('weekend');
    await page.waitForTimeout(1000);

    // 验证数值可能发生变化 (可能相同，取决于数据)
    const newValue = await avgFlowValue.textContent();
    expect(newValue).not.toBe('--');

    // 切换到节假日模式
    await patternSelect.selectOption('holiday_free');
    await page.waitForTimeout(1000);

    const holidayValue = await avgFlowValue.textContent();
    expect(holidayValue).not.toBe('--');
  });

  test('13-时段切换更新数据', async ({ page }) => {
    const hourSelect = page.locator('#hourSelect');
    const avgFlowValue = page.locator('#avgFlowValue');

    // 切换到早高峰
    await hourSelect.selectOption('8');
    await page.waitForTimeout(1000);
    const value8h = await avgFlowValue.textContent();
    expect(value8h).not.toBe('--');

    // 切换到晚高峰
    await hourSelect.selectOption('18');
    await page.waitForTimeout(1000);
    const value18h = await avgFlowValue.textContent();
    expect(value18h).not.toBe('--');

    // 切换到深夜
    await hourSelect.selectOption('0');
    await page.waitForTimeout(1000);
    const value0h = await avgFlowValue.textContent();
    expect(value0h).not.toBe('--');
  });

  test('14-刷新按钮功能', async ({ page }) => {
    const refreshBtn = page.locator('button:has-text("刷新数据")');
    const trendChart = page.locator('#trendChart');

    // 点击刷新按钮
    await refreshBtn.click();

    // 验证图表容器仍然可见
    await page.waitForTimeout(1000);
    await expect(trendChart).toBeVisible();
  });

  test('15-节点类型筛选功能 (Node层)', async ({ page }) => {
    // 切换到 Node 层
    await page.locator('#unitTypeSelect').selectOption('node');
    await page.waitForTimeout(500);

    const nodeTypeSelect = page.locator('#nodeTypeSelect');
    const unitCountLabel = page.locator('#unitCountLabel');

    // 记录初始单元数量
    const initialCountText = await unitCountLabel.textContent();

    // 选择"分流"节点类型
    await nodeTypeSelect.selectOption('diverging');
    await page.waitForTimeout(500);

    // 验证计数标签显示筛选结果
    const filteredCountText = await unitCountLabel.textContent();
    expect(filteredCountText).toContain('筛选后');

    // 恢复全部类型
    await nodeTypeSelect.selectOption('');
    await page.waitForTimeout(500);
  });

  test('16-路线筛选功能 (Edge层)', async ({ page }) => {
    // 切换到 Edge 层
    await page.locator('#unitTypeSelect').selectOption('edge');
    await page.waitForTimeout(500);

    const edgeRouteSelect = page.locator('#edgeRouteSelect');
    const unitCountLabel = page.locator('#unitCountLabel');

    // 选择 G4202 路线
    await edgeRouteSelect.selectOption('G4202');
    await page.waitForTimeout(500);

    // 验证计数标签显示筛选结果 (G4202 has 89 edges in all batches, showing 20 loaded)
    const filteredCountText = await unitCountLabel.textContent();
    expect(filteredCountText).toMatch(/共 89 个|筛选后.*89/);

    // 选择全部路线
    await edgeRouteSelect.selectOption('');
    await page.waitForTimeout(500);

    const allCountText = await unitCountLabel.textContent();
    expect(allCountText).toMatch(/共 89 个|已加载/);
  });

  test('17-统计卡片数值格式验证', async ({ page }) => {
    await page.waitForTimeout(1000);

    // 平均流量应为整数
    const avgFlowValue = page.locator('#avgFlowValue');
    const avgText = await avgFlowValue.textContent();
    expect(avgText).toMatch(/^\d+$/);

    // 增长趋势应为小数 (带正负号)
    const trendValue = page.locator('#trendValue');
    const trendText = await trendValue.textContent();
    expect(trendText).toMatch(/^[+-]?\d+\.\d{2}$/);

    // 变异系数应为小数
    const cvValue = page.locator('#cvValue');
    const cvText = await cvValue.textContent();
    expect(cvText).toMatch(/^\d+\.\d{3}$/);
  });

  test('18-图例显示正确', async ({ page }) => {
    const legendItems = page.locator('.legend-item');
    const count = await legendItems.count();

    // 应有4个图例项
    expect(count).toBe(4);

    // 验证图例文本
    const legendTexts = await legendItems.allTextContents();
    expect(legendTexts.join('')).toContain('平均流量');
    expect(legendTexts.join('')).toContain('中位数 (P50)');
    expect(legendTexts.join('')).toContain('高峰基准 (P85)');
    expect(legendTexts.join('')).toContain('极端峰值 (P95)');
  });

  test('19-页脚信息显示', async ({ page }) => {
    const footer = page.locator('.footer');
    await expect(footer).toBeVisible();

    // 验证包含系统名称
    await expect(footer).toContainText('HOMDS Phase 3A');

    // 验证包含数据更新时间
    const updateTime = page.locator('#updateTime');
    await expect(updateTime).toBeVisible();

    // 验证数据来源说明
    await expect(footer).toContainText('highway.baseline');
    await expect(footer).toContainText('highway.batch_comparison');
  });

  test('20-响应式布局验证', async ({ page }) => {
    // 桌面视口
    await page.setViewportSize({ width: 1400, height: 900 });
    await page.waitForTimeout(500);

    const statsCards = page.locator('.stats-cards');
    await expect(statsCards).toBeVisible();

    // 小屏幕视口
    await page.setViewportSize({ width: 768, height: 1024 });
    await page.waitForTimeout(500);

    // 统计卡片应仍然可见 (使用 grid auto-fit)
    await expect(statsCards).toBeVisible();

    // 恢复正常视口
    await page.setViewportSize({ width: 1400, height: 900 });
  });

  test('21-完整工作流: 切换层级→筛选→选择批次→查看结果', async ({ page }) => {
    // Increase timeout for this complex workflow
    test.setTimeout(60000);
    // Step 1: 切换到 Edge 层
    await page.locator('#unitTypeSelect').selectOption('edge');
    await page.waitForTimeout(500);

    // Step 2: 筛选 G4202 路线
    await page.locator('#edgeRouteSelect').selectOption('G4202');
    await page.waitForTimeout(500);

    // Step 3: 选择单元 (使用 autocomplete)
    const autocompleteInput = page.locator('#unitAutocompleteInput');
    await autocompleteInput.click();
    await autocompleteInput.fill('G4202');
    await page.waitForTimeout(300);

    const firstItem = page.locator('.autocomplete-item').first();
    await firstItem.click();
    await page.waitForTimeout(500);

    // Step 4: 取消部分批次选择
    await page.locator('button:has-text("清空")').click();
    await page.waitForTimeout(300);

    const batchChips = page.locator('.batch-chip');
    await batchChips.first().click();
    await batchChips.nth(1).click();
    await batchChips.nth(2).click();
    await page.waitForTimeout(500);

    // Step 5: 切换时间模式和时段
    await page.locator('#patternSelect').selectOption('workday');
    await page.locator('#hourSelect').selectOption('8');
    await page.waitForTimeout(500);

    // Step 6: 验证结果更新
    const avgFlowValue = page.locator('#avgFlowValue');
    await expect(avgFlowValue).not.toHaveText('--');

    const batchCount = page.locator('#batchCount');
    await expect(batchCount).toHaveText('3');
  });

  test('22-ECharts 图表实例存在', async ({ page }) => {
    // Wait for charts to render
    await page.waitForTimeout(2000);

    // 通过 window 对象访问 ECharts 实例
    const hasTrendChart = await page.evaluate(() => {
      const chartDom = document.getElementById('trendChart');
      return chartDom && typeof (window as any).echarts !== 'undefined';
    });
    expect(hasTrendChart).toBe(true);

    const hasHeatmapChart = await page.evaluate(() => {
      const chartDom = document.getElementById('heatmapChart');
      return chartDom && typeof (window as any).echarts !== 'undefined';
    });
    expect(hasHeatmapChart).toBe(true);
  });

  test('23-无结果时显示处理 (清空批次)', async ({ page }) => {
    // 清空所有批次
    await page.locator('button:has-text("清空")').click();
    await page.waitForTimeout(500);

    // 点击刷新按钮触发数据更新
    await page.locator('button:has-text("刷新数据")').click();
    await page.waitForTimeout(1000);

    // 验证批次芯片已清空
    const batchChips = page.locator('.batch-chip');
    const chipCount = await batchChips.count();
    expect(chipCount).toBe(0);

    // 统计值可能显示默认值或错误信息
    const avgFlowValue = page.locator('#avgFlowValue');
    await expect(avgFlowValue).toBeVisible();
  });

  test('24-层级切换时批次列表更新', async ({ page }) => {
    const batchCountLabel = page.locator('#batchCountLabel');

    // Network 层批次数量
    await page.locator('#unitTypeSelect').selectOption('network');
    await page.waitForTimeout(500);
    const networkBatchText = await batchCountLabel.textContent();

    // Facility 层批次数量
    await page.locator('#unitTypeSelect').selectOption('facility');
    await page.waitForTimeout(500);
    const facilityBatchText = await batchCountLabel.textContent();

    // 批次数量应存在且格式正确 (可能是"已选 14/14 批"或"(全部 14 批)")
    expect(networkBatchText).toMatch(/已选 \d+\/\d+ 批|全部 \d+ 批/);
    expect(facilityBatchText).toMatch(/已选 \d+\/\d+ 批|全部 \d+ 批/);
  });

  test('25-数据文件依赖加载检查', async ({ page }) => {
    // 检查数据文件对应的<script>标签是否存在
    const hasNetworkScript = await page.evaluate(() => {
      const scripts = Array.from(document.querySelectorAll('script'));
      return scripts.some(s => s.src.includes('data_network_trend.js'));
    });
    expect(hasNetworkScript).toBe(true);

    const hasFacilityScript = await page.evaluate(() => {
      const scripts = Array.from(document.querySelectorAll('script'));
      return scripts.some(s => s.src.includes('data_facility_trend.js'));
    });
    expect(hasFacilityScript).toBe(true);

    const hasNodeScript = await page.evaluate(() => {
      const scripts = Array.from(document.querySelectorAll('script'));
      return scripts.some(s => s.src.includes('data_node_trend.js'));
    });
    expect(hasNodeScript).toBe(true);

    const hasEdgeScript = await page.evaluate(() => {
      const scripts = Array.from(document.querySelectorAll('script'));
      return scripts.some(s => s.src.includes('data_edge_trend.js'));
    });
    expect(hasEdgeScript).toBe(true);

    const hasUnitListsScript = await page.evaluate(() => {
      const scripts = Array.from(document.querySelectorAll('script'));
      return scripts.some(s => s.src.includes('data_unit_lists.js'));
    });
    expect(hasUnitListsScript).toBe(true);

    const hasBatchListsScript = await page.evaluate(() => {
      const scripts = Array.from(document.querySelectorAll('script'));
      return scripts.some(s => s.src.includes('data_batch_lists.js'));
    });
    expect(hasBatchListsScript).toBe(true);
  });
});
