import { test, expect } from '@playwright/test';

const BASE_URL = 'http://127.0.0.1:5500';
const API_BASE = 'http://127.0.0.1:5000';

test.describe('HOMDS v0.8.0 Phase 3 前端可视化测试', () => {
  test.beforeEach(async ({ page }) => {
    // 等待页面加载完成
    await page.goto(`${BASE_URL}/monitoring/index.html`);
    await page.waitForLoadState('networkidle');
  });

  test('监控首页加载和导航', async ({ page }) => {
    // 检查页面标题
    await expect(page).toHaveTitle(/HOMDS 多维度监测系统/);
    
    // 检查主要元素
    await expect(page.locator('h1')).toContainText('HOMDS 多维度监测系统');
    await expect(page.locator('.version-badge')).toContainText('v0.7.0 Production');
    
    // 检查v0.8.0新增功能区域
    await expect(page.locator('text=v0.8.0 趋势监测系统')).toBeVisible();
    
    // 检查所有新增功能卡片
    const newFeatureCards = [
      'KPI 总览', '趋势分析', '批次对比', 
      '驱动因素', '周模式', '数据质量'
    ];
    
    for (const cardTitle of newFeatureCards) {
      await expect(page.locator(`text=${cardTitle}`)).toBeVisible();
    }
  });

  test('KPI 总览页面功能测试', async ({ page }) => {
    await page.goto(`${BASE_URL}/monitoring/kpi_dashboard.html?apiBase=${API_BASE}`);
    await page.waitForLoadState('networkidle');
    
    // 检查页面标题
    await expect(page).toHaveTitle(/KPI 总览/);
    
    // 检查统计卡片
    await expect(page.locator('#total-batches')).toBeVisible();
    await expect(page.locator('#total-entities')).toBeVisible();
    await expect(page.locator('#alert-count')).toBeVisible();
    await expect(page.locator('#quality-score')).toBeVisible();
    
    // 检查图表容器
    await expect(page.locator('#kpi-distribution')).toBeVisible();
    await expect(page.locator('#dimension-distribution')).toBeVisible();
    await expect(page.locator('#alert-trend')).toBeVisible();
    await expect(page.locator('#quality-gauge')).toBeVisible();
    
    // 等待图表加载
    await page.waitForTimeout(2000);
    
    // 检查图表是否渲染（通过检查SVG元素）
    const charts = await page.locator('canvas').count();
    expect(charts).toBeGreaterThan(0);
  });

  test('趋势分析页面功能测试', async ({ page }) => {
    await page.goto(`${BASE_URL}/monitoring/kpi_trend.html?apiBase=${API_BASE}`);
    await page.waitForLoadState('networkidle');
    
    // 检查页面标题
    await expect(page).toHaveTitle(/KPI 趋势分析/);
    
    // 检查控制面板
    await expect(page.locator('#dimension-select')).toBeVisible();
    await expect(page.locator('#kpi-select')).toBeVisible();
    await expect(page.locator('#time-range')).toBeVisible();
    await expect(page.locator('#entity-input')).toBeVisible();
    await expect(page.locator('#load-btn')).toBeVisible();
    
    // 检查统计信息
    await expect(page.locator('#current-value')).toBeVisible();
    await expect(page.locator('#baseline-value')).toBeVisible();
    await expect(page.locator('#deviation-value')).toBeVisible();
    await expect(page.locator('#z-score')).toBeVisible();
    
    // 测试加载趋势按钮
    await page.click('#load-btn');
    await page.waitForTimeout(2000);
    
    // 检查图表是否加载
    await expect(page.locator('#trend-chart')).toBeVisible();
    await expect(page.locator('#alert-chart')).toBeVisible();
  });

  test('批次对比页面功能测试', async ({ page }) => {
    await page.goto(`${BASE_URL}/monitoring/kpi_comparison.html?apiBase=${API_BASE}`);
    await page.waitForLoadState('networkidle');
    
    // 检查页面标题
    await expect(page).toHaveTitle(/批次对比分析/);
    
    // 检查控制面板
    await expect(page.locator('#dimension-select')).toBeVisible();
    await expect(page.locator('#metric-select')).toBeVisible();
    await expect(page.locator('#batch-selector')).toBeVisible();
    await expect(page.locator('#load-btn')).toBeVisible();
    
    // 检查批次选择器
    const batchItems = await page.locator('.batch-item').count();
    expect(batchItems).toBeGreaterThan(0);
    
    // 测试批次选择
    await page.click('.batch-item:first-child');
    await expect(page.locator('.batch-item:first-child')).toHaveClass(/selected/);
    
    // 测试加载对比按钮
    await page.click('#load-btn');
    await page.waitForTimeout(2000);
    
    // 检查图表和表格
    await expect(page.locator('#radar-chart')).toBeVisible();
    await expect(page.locator('#bar-chart')).toBeVisible();
    await expect(page.locator('#comparison-table')).toBeVisible();
  });

  test('驱动因素分析页面功能测试', async ({ page }) => {
    await page.goto(`${BASE_URL}/monitoring/driver_analysis.html?apiBase=${API_BASE}`);
    await page.waitForLoadState('networkidle');
    
    // 检查页面标题
    await expect(page).toHaveTitle(/驱动因素分析/);
    
    // 检查控制面板
    await expect(page.locator('#dimension-select')).toBeVisible();
    await expect(page.locator('#entity-input')).toBeVisible();
    await expect(page.locator('#kpi-select')).toBeVisible();
    await expect(page.locator('#load-btn')).toBeVisible();
    
    // 检查统计信息
    await expect(page.locator('#total-drivers')).toBeVisible();
    await expect(page.locator('#primary-driver')).toBeVisible();
    await expect(page.locator('#impact-score')).toBeVisible();
    await expect(page.locator('#confidence')).toBeVisible();
    
    // 测试分析驱动因素按钮
    await page.click('#load-btn');
    await page.waitForTimeout(2000);
    
    // 检查图表
    await expect(page.locator('#sunburst-chart')).toBeVisible();
    await expect(page.locator('#pie-chart')).toBeVisible();
    
    // 检查驱动因素列表
    await expect(page.locator('#driver-list-content')).toBeVisible();
    const driverItems = await page.locator('.driver-item').count();
    expect(driverItems).toBeGreaterThan(0);
  });

  test('周模式热力图页面功能测试', async ({ page }) => {
    await page.goto(`${BASE_URL}/monitoring/weekly_pattern.html?apiBase=${API_BASE}`);
    await page.waitForLoadState('networkidle');
    
    // 检查页面标题
    await expect(page).toHaveTitle(/周模式热力图/);
    
    // 检查控制面板
    await expect(page.locator('#dimension-select')).toBeVisible();
    await expect(page.locator('#entity-input')).toBeVisible();
    await expect(page.locator('#kpi-select')).toBeVisible();
    await expect(page.locator('#pattern-select')).toBeVisible();
    await expect(page.locator('#load-btn')).toBeVisible();
    
    // 检查摘要信息
    await expect(page.locator('#peak-hour')).toBeVisible();
    await expect(page.locator('#peak-day')).toBeVisible();
    await expect(page.locator('#avg-value')).toBeVisible();
    await expect(page.locator('#variation')).toBeVisible();
    
    // 测试加载热力图按钮
    await page.click('#load-btn');
    await page.waitForTimeout(2000);
    
    // 检查图表
    await expect(page.locator('#heatmap-chart')).toBeVisible();
    await expect(page.locator('#hourly-chart')).toBeVisible();
    
    // 检查图例
    await expect(page.locator('.heatmap-legend')).toBeVisible();
  });

  test('数据质量仪表盘页面功能测试', async ({ page }) => {
    await page.goto(`${BASE_URL}/monitoring/data_quality.html?apiBase=${API_BASE}`);
    await page.waitForLoadState('networkidle');
    
    // 检查页面标题
    await expect(page).toHaveTitle(/数据质量仪表盘/);
    
    // 检查控制面板
    await expect(page.locator('#dimension-select')).toBeVisible();
    await expect(page.locator('#time-range')).toBeVisible();
    await expect(page.locator('#load-btn')).toBeVisible();
    
    // 检查质量概览卡片
    await expect(page.locator('#overall-score')).toBeVisible();
    await expect(page.locator('#completeness')).toBeVisible();
    await expect(page.locator('#accuracy')).toBeVisible();
    await expect(page.locator('#consistency')).toBeVisible();
    
    // 测试加载质量报告按钮
    await page.click('#load-btn');
    await page.waitForTimeout(2000);
    
    // 检查图表
    await expect(page.locator('#quality-trend')).toBeVisible();
    await expect(page.locator('#quality-distribution')).toBeVisible();
    
    // 检查详细质量指标
    await expect(page.locator('#quality-metrics')).toBeVisible();
    const metricItems = await page.locator('.metric-item').count();
    expect(metricItems).toBeGreaterThan(0);
  });

  test('API 端点测试', async ({ page }) => {
    // 测试健康检查端点
    const healthResponse = await page.request.get(`${API_BASE}/health`);
    expect(healthResponse.status()).toBe(200);
    
    const healthData = await healthResponse.json();
    expect(healthData.status).toBe('healthy');
    
    // 测试趋势检测端点
    const trendResponse = await page.request.post(`${API_BASE}/api/trend/run`, {
      data: { limit: 5 }
    });
    expect(trendResponse.status()).toBe(200);
    
    const trendData = await trendResponse.json();
    expect(trendData.code).toBe(0);
    expect(trendData.results).toBeDefined();
    
    // 测试驱动因素分析端点
    const driverResponse = await page.request.post(`${API_BASE}/api/trend/driver`, {
      data: {
        batch_id: '20250922_20250928',
        entity_id: 'G000551005000320010',
        kpi_name: 'speed_mean'
      }
    });
    expect(driverResponse.status()).toBe(200);
    
    const driverData = await driverResponse.json();
    expect(driverData.code).toBe(0);
    expect(driverData.drivers).toBeDefined();
  });

  test('响应式设计测试', async ({ page }) => {
    // 测试桌面端
    await page.setViewportSize({ width: 1920, height: 1080 });
    await page.goto(`${BASE_URL}/monitoring/kpi_dashboard.html?apiBase=${API_BASE}`);
    await page.waitForLoadState('networkidle');
    
    // 检查桌面端布局
    await expect(page.locator('.dashboard-grid')).toBeVisible();
    
    // 测试平板端
    await page.setViewportSize({ width: 768, height: 1024 });
    await page.reload();
    await page.waitForLoadState('networkidle');
    
    // 检查平板端布局
    await expect(page.locator('.dashboard-grid')).toBeVisible();
    
    // 测试移动端
    await page.setViewportSize({ width: 375, height: 667 });
    await page.reload();
    await page.waitForLoadState('networkidle');
    
    // 检查移动端布局
    await expect(page.locator('.dashboard-grid')).toBeVisible();
  });

  test('错误处理测试', async ({ page }) => {
    // 测试无效API地址
    await page.goto(`${BASE_URL}/monitoring/kpi_dashboard.html?apiBase=http://invalid-api:9999`);
    await page.waitForLoadState('networkidle');
    
    // 页面应该仍然加载，但可能显示错误信息
    await expect(page.locator('h1')).toContainText('KPI 总览');
    
    // 测试无效参数
    await page.goto(`${BASE_URL}/monitoring/kpi_trend.html?apiBase=${API_BASE}`);
    await page.waitForLoadState('networkidle');
    
    // 输入无效实体ID
    await page.fill('#entity-input', 'INVALID_ENTITY');
    await page.click('#load-btn');
    await page.waitForTimeout(2000);
    
    // 页面应该处理错误并显示相应信息
    await expect(page.locator('#trend-chart')).toBeVisible();
  });

  test('性能测试', async ({ page }) => {
    const startTime = Date.now();
    
    await page.goto(`${BASE_URL}/monitoring/kpi_dashboard.html?apiBase=${API_BASE}`);
    await page.waitForLoadState('networkidle');
    
    const loadTime = Date.now() - startTime;
    
    // 页面加载时间应该在合理范围内（5秒内）
    expect(loadTime).toBeLessThan(5000);
    
    // 检查图表渲染时间
    const chartStartTime = Date.now();
    await page.waitForSelector('canvas', { timeout: 10000 });
    const chartRenderTime = Date.now() - chartStartTime;
    
    // 图表渲染时间应该在合理范围内（3秒内）
    expect(chartRenderTime).toBeLessThan(3000);
  });
});
