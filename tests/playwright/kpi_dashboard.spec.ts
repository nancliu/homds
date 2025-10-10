import { test, expect, Page } from '@playwright/test';

/**
 * KPI总览页面测试
 * 测试重构后的单页卡片式KPI总览功能
 */

test.describe('KPI总览页面测试', () => {
  let page: Page;

  test.beforeEach(async ({ browser }) => {
    page = await browser.newPage();
    
    // 设置超时时间
    test.setTimeout(60000);
    
    // 监听控制台错误
    page.on('console', msg => {
      if (msg.type() === 'error') {
        console.log('页面错误:', msg.text());
      }
    });
    
    // 监听页面错误
    page.on('pageerror', error => {
      console.log('页面异常:', error.message);
    });
  });

  test.afterEach(async () => {
    await page.close();
  });

  test('页面基本加载测试', async () => {
    // 访问KPI总览页面
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 检查页面标题
    await expect(page).toHaveTitle(/KPI 总览/);
    
    // 检查页面头部
    await expect(page.locator('.header h1')).toContainText('KPI 总览仪表盘');
    
    // 检查返回按钮
    await expect(page.locator('.back-btn')).toBeVisible();
  });

  test('模式切换按钮测试', async () => {
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 检查模式切换按钮组
    const patternToggle = page.locator('.pattern-toggle');
    await expect(patternToggle).toBeVisible();
    
    // 检查所有模式按钮
    const patternButtons = page.locator('.pattern-btn');
    await expect(patternButtons).toHaveCount(4);
    
    // 检查默认选中状态
    await expect(patternButtons.first()).toHaveClass(/active/);
    
    // 检查按钮文本
    const buttonTexts = await patternButtons.allTextContents();
    expect(buttonTexts).toContain('工作日');
    expect(buttonTexts).toContain('周末');
    expect(buttonTexts).toContain('节假日（免费）');
    expect(buttonTexts).toContain('节假日（收费）');
  });

  test('信息条显示测试', async () => {
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 检查信息条
    const infoBar = page.locator('.info-bar');
    await expect(infoBar).toBeVisible();
    
    // 检查信息文本
    const infoText = page.locator('#current-info');
    await expect(infoText).toBeVisible();
    
    // 检查对比批次选择器
    const batchSelector = page.locator('.batch-selector');
    await expect(batchSelector).toBeVisible();
    
    const batchSelect = page.locator('#comparison-batch');
    await expect(batchSelect).toBeVisible();
  });

  test('KPI卡片加载测试', async () => {
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 等待API调用完成（增加超时时间）
    try {
      await page.waitForResponse(response => 
        response.url().includes('/api/kpi/overview') && response.status() === 200,
        { timeout: 30000 }
      );
    } catch (error) {
      console.log('API调用超时，检查错误处理');
      // 检查是否有错误显示
      const errorElement = page.locator('.error');
      if (await errorElement.isVisible()) {
        console.log('显示错误信息:', await errorElement.textContent());
      }
      throw error;
    }
    
    // 等待卡片容器加载
    const cardsContainer = page.locator('#kpi-cards-container');
    await expect(cardsContainer).toBeVisible();
    
    // 检查是否有维度卡片
    const dimensionCards = page.locator('.dimension-card');
    await expect(dimensionCards).toHaveCount(4); // 应该有4个维度
    
    // 检查卡片标题
    const cardTitles = page.locator('.dimension-title');
    const titles = await cardTitles.allTextContents();
    expect(titles).toContain('门架');
    expect(titles).toContain('收费广场入口');
    expect(titles).toContain('收费广场出口');
    expect(titles).toContain('OD对');
  });

  test('模式切换功能测试', async () => {
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 点击周末模式
    const weekendButton = page.locator('.pattern-btn[data-pattern="weekend"]');
    await weekendButton.click();
    
    // 等待API调用（增加超时时间）
    try {
      await page.waitForResponse(response => 
        response.url().includes('/api/kpi/overview') && 
        response.url().includes('pattern_type=weekend') &&
        response.status() === 200,
        { timeout: 30000 }
      );
    } catch (error) {
      console.log('模式切换API调用超时');
      throw error;
    }
    
    // 检查按钮状态变化
    await expect(weekendButton).toHaveClass(/active/);
    
    // 检查信息条更新
    const infoText = page.locator('#current-info');
    await expect(infoText).toContainText('周末');
  });

  test('对比批次功能测试', async () => {
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 等待初始数据加载
    try {
      await page.waitForResponse(response => 
        response.url().includes('/api/kpi/overview') && response.status() === 200,
        { timeout: 30000 }
      );
    } catch (error) {
      console.log('初始数据加载超时');
      throw error;
    }
    
    // 检查对比批次下拉框是否有选项
    const batchSelect = page.locator('#comparison-batch');
    await expect(batchSelect).toBeVisible();
    
    // 获取选项
    const options = await batchSelect.locator('option').all();
    expect(options.length).toBeGreaterThan(1); // 至少应该有默认选项和一个对比选项
    
    // 如果有对比选项，选择它
    const hasComparisonOption = await batchSelect.locator('option[value!=""]').count() > 0;
    if (hasComparisonOption) {
      await batchSelect.selectOption({ index: 1 }); // 选择第一个非空选项
      
      // 等待对比数据加载
      try {
        await page.waitForResponse(response => 
          response.url().includes('/api/kpi/overview') && 
          response.url().includes('batch_id=') &&
          response.status() === 200,
          { timeout: 30000 }
        );
      } catch (error) {
        console.log('对比数据加载超时');
        throw error;
      }
    }
  });

  test('卡片点击跳转测试', async () => {
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 等待卡片加载
    try {
      await page.waitForResponse(response => 
        response.url().includes('/api/kpi/overview') && response.status() === 200,
        { timeout: 30000 }
      );
    } catch (error) {
      console.log('卡片数据加载超时');
      throw error;
    }
    
    // 点击第一个卡片（门架）
    const firstCard = page.locator('.dimension-card').first();
    await expect(firstCard).toBeVisible();
    
    // 监听新页面打开
    const [newPage] = await Promise.all([
      page.context().waitForEvent('page'),
      firstCard.click()
    ]);
    
    // 检查新页面URL
    await expect(newPage).toHaveURL(/kpi_trend\.html/);
    await expect(newPage).toHaveURL(/dimension=gantry/);
    await expect(newPage).toHaveURL(/pattern_type=workday/);
    
    await newPage.close();
  });

  test('数据格式化测试', async () => {
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 等待数据加载
    try {
      await page.waitForResponse(response => 
        response.url().includes('/api/kpi/overview') && response.status() === 200,
        { timeout: 30000 }
      );
    } catch (error) {
      console.log('数据加载超时');
      throw error;
    }
    
    // 检查门架卡片中的指标值
    const gantryCard = page.locator('.dimension-card').first();
    await expect(gantryCard).toBeVisible();
    
    // 检查指标值格式
    const metricValues = page.locator('.metric-value');
    const values = await metricValues.allTextContents();
    
    // 验证数值格式（应该包含数字和小数点）
    for (const value of values) {
      if (value && value !== '-') {
        expect(value).toMatch(/^\d+(\.\d+)?/); // 匹配数字格式
      }
    }
    
    // 检查单位显示
    const metricUnits = page.locator('.metric-unit');
    const units = await metricUnits.allTextContents();
    expect(units).toContain('km/h');
    expect(units).toContain('veh/h');
    expect(units).toContain('%');
  });

  test('错误处理测试', async () => {
    // 模拟API错误
    await page.route('**/api/kpi/overview*', route => {
      route.fulfill({
        status: 500,
        contentType: 'application/json',
        body: JSON.stringify({ code: 500, message: '服务器错误' })
      });
    });
    
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 检查错误显示
    const errorElement = page.locator('.error');
    await expect(errorElement).toBeVisible();
    await expect(errorElement).toContainText('加载KPI总览失败');
  });

  test('响应式设计测试', async () => {
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 测试移动端视图
    await page.setViewportSize({ width: 375, height: 667 });
    
    // 检查页面在移动端的显示
    await expect(page.locator('.header')).toBeVisible();
    await expect(page.locator('.pattern-toggle')).toBeVisible();
    await expect(page.locator('.info-bar')).toBeVisible();
    
    // 检查卡片网格在移动端的布局
    const cardsContainer = page.locator('#kpi-cards-container');
    await expect(cardsContainer).toBeVisible();
    
    // 恢复桌面视图
    await page.setViewportSize({ width: 1280, height: 720 });
    await expect(cardsContainer).toBeVisible();
  });

  test('性能测试', async () => {
    const startTime = Date.now();
    
    await page.goto('http://127.0.0.1:8080/monitoring/kpi_dashboard.html', {
      waitUntil: 'domcontentloaded',
      timeout: 30000
    });
    
    // 等待数据加载完成
    try {
      await page.waitForResponse(response => 
        response.url().includes('/api/kpi/overview') && response.status() === 200,
        { timeout: 30000 }
      );
    } catch (error) {
      console.log('性能测试数据加载超时');
      throw error;
    }
    
    const loadTime = Date.now() - startTime;
    
    // 页面加载时间应该在合理范围内（10秒内）
    expect(loadTime).toBeLessThan(10000);
    
    console.log(`页面加载时间: ${loadTime}ms`);
  });
});
