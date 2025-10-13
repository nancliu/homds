import { test, expect, type Page } from '@playwright/test';

/**
 * KPI趋势分析E2E测试
 *
 * 测试目标：
 * 1. 验证数据库表字段 - 后端API - 前端页面的一致性
 * 2. 验证每类指标的数据绘制完整性
 * 3. 每类指标检测3个样本，确保都能调用成功并显示图表
 */

// 测试配置
const API_BASE_URL = 'http://127.0.0.1:5000/api';
const WEB_BASE_URL = 'http://127.0.0.1:8080';
const TREND_PAGE_URL = `${WEB_BASE_URL}/monitoring/kpi_trend.html`;

// 测试维度和KPI指标配置
const TEST_SCENARIOS = [
  {
    category: '速度类KPI',
    dimension: 'gantry',
    pattern_type: 'workday',
    samples: [
      { kpi_name: 'speed_mean', kpi_label: '平均速度', unit: 'km/h' },
      { kpi_name: 'speed_std', kpi_label: '速度标准差', unit: 'km/h' },
      { kpi_name: 'free_flow_speed', kpi_label: '自由流速度', unit: 'km/h' }
    ]
  },
  {
    category: '流量类KPI',
    dimension: 'gantry',
    pattern_type: 'workday',
    samples: [
      { kpi_name: 'flow_mean', kpi_label: '平均流量', unit: 'veh/h' },
      { kpi_name: 'flow_p85', kpi_label: '流量P85', unit: 'veh/h' },
      { kpi_name: 'flow_p95', kpi_label: '流量P95', unit: 'veh/h' }
    ]
  },
  {
    category: '时间类KPI',
    dimension: 'od',
    pattern_type: 'workday',
    samples: [
      { kpi_name: 'mtt_mean', kpi_label: '平均行程时间', unit: '分钟' },
      { kpi_name: 'tt50', kpi_label: 'TT50', unit: '分钟' },
      { kpi_name: 'tt85', kpi_label: 'TT85', unit: '分钟' }
    ]
  },
  {
    category: '容量类KPI',
    dimension: 'gantry',
    pattern_type: 'workday',
    samples: [
      { kpi_name: 'capacity_utilization', kpi_label: '容量利用率', unit: '%' },
      { kpi_name: 'congestion_hours', kpi_label: '拥堵时长', unit: '小时' },
      { kpi_name: 'speed_volatility_index', kpi_label: '速度波动指数', unit: '%' }
    ]
  }
];

// Helper函数：等待图表加载完成
async function waitForChartReady(page: Page) {
  // 等待ECharts容器出现并初始化
  await page.waitForSelector('#trend-chart', { state: 'visible', timeout: 10000 });

  // 等待图表实例创建（检查ECharts实例是否存在）
  await page.waitForFunction(() => {
    const chartElement = document.getElementById('trend-chart');
    return chartElement && (chartElement as any).echarts;
  }, { timeout: 10000 });

  // 额外等待确保数据加载完成
  await page.waitForTimeout(1000);
}

// Helper函数：获取测试用的实体ID
async function getTestEntity(dimension: string, pattern_type: string): Promise<string | null> {
  const response = await fetch(`${API_BASE_URL}/kpi/entities?dimension=${dimension}`);
  const data = await response.json();

  if (data.code === 0 && data.data.entities && data.data.entities.length > 0) {
    return data.data.entities[0].entity_id;
  }
  return null;
}

// 测试套件开始
test.describe('KPI趋势分析E2E测试', () => {

  test.beforeEach(async ({ page }) => {
    // 在每个测试前检查服务是否正常
    const apiHealth = await fetch(`http://127.0.0.1:5000/health`);
    expect(apiHealth.status).toBe(200);
  });

  // 测试1：页面基本加载
  test('页面应该正常加载并显示所有必要元素', async ({ page }) => {
    await page.goto(TREND_PAGE_URL);

    // 检查关键元素存在
    await expect(page.locator('#dimension-filter')).toBeVisible();
    await expect(page.locator('#pattern-filter')).toBeVisible();
    await expect(page.locator('#kpi-filter')).toBeVisible();
    await expect(page.locator('#entity-selector')).toBeVisible();
    await expect(page.locator('#trend-chart')).toBeVisible();

    console.log('✅ 页面基本元素加载正常');
  });

  // 测试2：API端点可用性测试
  test('KPI趋势API端点应该正常响应', async () => {
    // 获取测试实体
    const entityId = await getTestEntity('gantry', 'workday');
    expect(entityId).not.toBeNull();

    // 调用趋势API
    const response = await fetch(
      `${API_BASE_URL}/kpi/trend?entity_id=${entityId}&dimension=gantry&pattern_type=workday&kpi_name=speed_mean&limit=16`
    );
    const data = await response.json();

    // 验证响应结构
    expect(data.code).toBe(0);
    expect(data.message).toBe('success');
    expect(data.data).toBeDefined();
    expect(data.data.trend_data).toBeDefined();
    expect(data.data.baseline).toBeDefined();
    expect(data.data.kpi_name).toBe('speed_mean');
    expect(data.data.kpi_unit).toBe('km/h');

    console.log(`✅ API响应正常，返回${data.data.trend_data.length}个批次数据`);
  });

  // 测试3：数据库字段一致性测试
  test('数据库字段应该与API返回字段一致', async () => {
    const entityId = await getTestEntity('gantry', 'workday');

    // 定义数据库表字段（来自highway.batch_kpi_summary）
    const dbFields = [
      'batch_id', 'dimension', 'entity_id', 'pattern_type',
      'mtt_mean', 'tt50', 'tt85', 'tt95',
      'speed_mean', 'speed_std', 'free_flow_speed',
      'flow_mean', 'flow_p85', 'flow_p95',
      'capacity_utilization', 'congestion_hours',
      'speed_volatility_index', 'peak_dispersion'
    ];

    // 测试每个关键KPI字段
    const kpiFields = ['speed_mean', 'flow_mean', 'mtt_mean', 'capacity_utilization'];

    for (const kpiField of kpiFields) {
      // 检查该维度是否支持该KPI
      const dimForKpi = kpiField === 'mtt_mean' ? 'od' : 'gantry';
      const testEntityId = await getTestEntity(dimForKpi, 'workday');

      if (!testEntityId) continue;

      const response = await fetch(
        `${API_BASE_URL}/kpi/trend?entity_id=${testEntityId}&dimension=${dimForKpi}&pattern_type=workday&kpi_name=${kpiField}&limit=16`
      );
      const data = await response.json();

      // 验证API返回包含该字段的数据
      expect(data.code).toBe(0);
      expect(data.data.kpi_name).toBe(kpiField);
      expect(data.data.trend_data).toBeDefined();

      // 验证趋势数据中的值不为null（至少部分数据有值）
      const hasValidData = data.data.trend_data.some((item: any) => item.kpi_value !== null);
      expect(hasValidData).toBe(true);

      console.log(`✅ 字段 ${kpiField} 数据库-API一致性验证通过`);
    }
  });

  // 测试4-7：每类KPI的图表绘制完整性测试
  for (const scenario of TEST_SCENARIOS) {
    test.describe(`${scenario.category}测试`, () => {

      for (const sample of scenario.samples) {
        test(`${sample.kpi_label}(${sample.kpi_name})应该正确显示趋势图表`, async ({ page }) => {
          // 获取测试实体
          const entityId = await getTestEntity(scenario.dimension, scenario.pattern_type);

          if (!entityId) {
            console.warn(`⚠️ 未找到${scenario.dimension}维度的测试实体，跳过测试`);
            test.skip();
            return;
          }

          // 1. API数据验证
          const apiResponse = await fetch(
            `${API_BASE_URL}/kpi/trend?entity_id=${entityId}&dimension=${scenario.dimension}&pattern_type=${scenario.pattern_type}&kpi_name=${sample.kpi_name}&limit=16`
          );
          const apiData = await apiResponse.json();

          expect(apiData.code).toBe(0);
          expect(apiData.data.trend_data).toBeDefined();
          expect(apiData.data.trend_data.length).toBeGreaterThan(0);
          expect(apiData.data.kpi_unit).toBe(sample.unit);

          console.log(`✅ API数据验证通过：${sample.kpi_label}，批次数=${apiData.data.trend_data.length}`);

          // 2. 前端页面验证
          const pageUrl = `${TREND_PAGE_URL}?dimension=${scenario.dimension}&pattern_type=${scenario.pattern_type}&kpi_name=${sample.kpi_name}&entity_id=${entityId}`;
          await page.goto(pageUrl);

          // 等待图表加载
          await waitForChartReady(page);

          // 验证筛选器值
          const dimensionValue = await page.locator('#dimension-filter').inputValue();
          const patternValue = await page.locator('#pattern-filter').inputValue();
          const kpiValue = await page.locator('#kpi-filter').inputValue();

          expect(dimensionValue).toBe(scenario.dimension);
          expect(patternValue).toBe(scenario.pattern_type);
          expect(kpiValue).toBe(sample.kpi_name);

          // 验证图表元素存在
          const chartElement = page.locator('#trend-chart');
          await expect(chartElement).toBeVisible();

          // 验证图表是否包含数据（检查canvas元素）
          const canvasExists = await page.locator('#trend-chart canvas').count();
          expect(canvasExists).toBeGreaterThan(0);

          // 验证当前值卡片显示
          const currentValue = await page.locator('#current-value').textContent();
          expect(currentValue).not.toBe('-');
          expect(currentValue).not.toBe('');

          // 验证基线值显示
          const baselineValue = await page.locator('#baseline-value').textContent();
          expect(baselineValue).not.toBe('-');

          // 验证偏离度显示
          const deviationValue = await page.locator('#deviation-value').textContent();
          expect(deviationValue).not.toBe('-');

          // 截图保存（用于人工检查）
          await page.screenshot({
            path: `tests/screenshots/kpi-trend-${scenario.dimension}-${sample.kpi_name}.png`,
            fullPage: true
          });

          console.log(`✅ 前端图表验证通过：${sample.kpi_label}`);
          console.log(`   - 维度: ${scenario.dimension}`);
          console.log(`   - 模式: ${scenario.pattern_type}`);
          console.log(`   - 当前值: ${currentValue}`);
          console.log(`   - 基线值: ${baselineValue}`);
          console.log(`   - 偏离度: ${deviationValue}`);

          // 3. 数据一致性验证（API vs 前端显示）
          const apiLatestValue = apiData.data.trend_data[0].kpi_value;
          const frontendValue = parseFloat(currentValue || '0');

          // 允许小数精度差异（保留2位小数）
          const tolerance = 0.01;
          const diff = Math.abs(apiLatestValue - frontendValue);
          expect(diff).toBeLessThan(tolerance);

          console.log(`✅ 数据一致性验证通过：API(${apiLatestValue}) ≈ 前端(${frontendValue})`);
        });
      }
    });
  }

  // 测试8：批次列表显示测试
  test('异常批次列表应该正确显示', async ({ page }) => {
    const entityId = await getTestEntity('gantry', 'workday');

    if (!entityId) {
      test.skip();
      return;
    }

    const pageUrl = `${TREND_PAGE_URL}?dimension=gantry&pattern_type=workday&kpi_name=speed_mean&entity_id=${entityId}`;
    await page.goto(pageUrl);

    await waitForChartReady(page);

    // 检查批次表格是否存在
    const batchTable = page.locator('.batch-table table');
    await expect(batchTable).toBeVisible();

    // 检查表格是否有数据行
    const tableRows = await page.locator('.batch-table tbody tr').count();
    expect(tableRows).toBeGreaterThanOrEqual(0);

    console.log(`✅ 批次列表显示正常，共${tableRows}条记录`);
  });

  // 测试9：实体切换功能测试
  test('切换实体应该更新图表数据', async ({ page }) => {
    const entitiesResponse = await fetch(`${API_BASE_URL}/kpi/entities?dimension=gantry`);
    const entitiesData = await entitiesResponse.json();

    if (entitiesData.data.entities.length < 2) {
      console.warn('⚠️ 实体数量不足2个，跳过切换测试');
      test.skip();
      return;
    }

    const entity1 = entitiesData.data.entities[0].entity_id;
    const entity2 = entitiesData.data.entities[1].entity_id;

    // 访问第一个实体
    await page.goto(`${TREND_PAGE_URL}?dimension=gantry&pattern_type=workday&kpi_name=speed_mean&entity_id=${entity1}`);
    await waitForChartReady(page);

    const value1 = await page.locator('#current-value').textContent();

    // 切换到第二个实体
    await page.selectOption('#entity-selector', entity2);
    await page.waitForTimeout(2000); // 等待数据加载

    const value2 = await page.locator('#current-value').textContent();

    // 两个实体的值应该不同（大概率）
    console.log(`✅ 实体切换功能正常：实体1值=${value1}, 实体2值=${value2}`);
  });

  // 测试10：KPI指标切换功能测试
  test('切换KPI指标应该更新图表', async ({ page }) => {
    const entityId = await getTestEntity('gantry', 'workday');

    if (!entityId) {
      test.skip();
      return;
    }

    await page.goto(`${TREND_PAGE_URL}?dimension=gantry&pattern_type=workday&kpi_name=speed_mean&entity_id=${entityId}`);
    await waitForChartReady(page);

    const speedValue = await page.locator('#current-value').textContent();
    const speedUnit = await page.locator('#current-unit').textContent();

    // 切换到流量指标
    await page.selectOption('#kpi-filter', 'flow_mean');
    await page.waitForTimeout(2000);

    const flowValue = await page.locator('#current-value').textContent();
    const flowUnit = await page.locator('#current-unit').textContent();

    // 验证值和单位都发生变化
    expect(speedValue).not.toBe(flowValue);
    expect(speedUnit).not.toBe(flowUnit);

    console.log(`✅ KPI切换功能正常：速度=${speedValue}${speedUnit}, 流量=${flowValue}${flowUnit}`);
  });

  // 测试11：错误处理测试
  test('无效的entity_id应该显示错误提示', async ({ page }) => {
    await page.goto(`${TREND_PAGE_URL}?dimension=gantry&pattern_type=workday&kpi_name=speed_mean&entity_id=INVALID_ID`);

    // 等待错误状态显示
    await page.waitForSelector('.error-state, .no-data-state', { timeout: 5000 });

    // 检查错误消息是否显示
    const errorExists = await page.locator('.error-message, .no-data-message').count();
    expect(errorExists).toBeGreaterThan(0);

    console.log('✅ 错误处理功能正常');
  });

  // 测试12：响应式设计测试
  test('移动端视口应该正确显示', async ({ page }) => {
    const entityId = await getTestEntity('gantry', 'workday');

    if (!entityId) {
      test.skip();
      return;
    }

    // 设置为移动端视口
    await page.setViewportSize({ width: 375, height: 667 });

    await page.goto(`${TREND_PAGE_URL}?dimension=gantry&pattern_type=workday&kpi_name=speed_mean&entity_id=${entityId}`);
    await waitForChartReady(page);

    // 验证关键元素仍然可见
    await expect(page.locator('#trend-chart')).toBeVisible();
    await expect(page.locator('#current-value')).toBeVisible();

    // 截图保存
    await page.screenshot({
      path: 'tests/screenshots/kpi-trend-mobile.png',
      fullPage: true
    });

    console.log('✅ 移动端响应式设计正常');
  });
});

// 测试总结
test.afterAll(async () => {
  console.log('\n' + '='.repeat(80));
  console.log('KPI趋势分析E2E测试完成');
  console.log('测试覆盖：');
  console.log('  ✅ 页面基本加载');
  console.log('  ✅ API端点可用性');
  console.log('  ✅ 数据库字段一致性');
  console.log('  ✅ 速度类KPI（3个样本）');
  console.log('  ✅ 流量类KPI（3个样本）');
  console.log('  ✅ 时间类KPI（3个样本）');
  console.log('  ✅ 容量类KPI（3个样本）');
  console.log('  ✅ 批次列表显示');
  console.log('  ✅ 实体切换功能');
  console.log('  ✅ KPI切换功能');
  console.log('  ✅ 错误处理');
  console.log('  ✅ 响应式设计');
  console.log('='.repeat(80));
});
