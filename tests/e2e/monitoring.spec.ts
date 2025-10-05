import { test, expect } from '@playwright/test';

test.describe('HOMDS v0.7.0 E2E Tests', () => {
  test('1. Monitoring Index Page loads successfully', async ({ page }) => {
    await page.goto('/monitoring/index.html');

    // Check title
    await expect(page).toHaveTitle(/HOMDS 多维度监测系统 v0.7.0/);

    // Check main header
    await expect(page.locator('h1')).toContainText('HOMDS 多维度监测系统');

    // Check version badge
    await expect(page.locator('.version-badge')).toContainText('v0.7.0');

    // Check all 4 dimension cards exist
    await expect(page.locator('.card').filter({ hasText: '门架层监测' })).toBeVisible();
    await expect(page.locator('.card').filter({ hasText: '路段层分析' })).toBeVisible();
    await expect(page.locator('.card').filter({ hasText: '路线层分析' })).toBeVisible();
    await expect(page.locator('.card').filter({ hasText: '示范段分析' })).toBeVisible();

    // Check stats load (wait for data fetch)
    await page.waitForTimeout(1500);
    const gantryCount = await page.locator('#gantry-count').textContent();
    expect(parseInt(gantryCount || '0')).toBeGreaterThan(0);
  });

  test('2. Gantry Overview Page displays data correctly', async ({ page }) => {
    await page.goto('/monitoring/gantry_overview.html');

    // Check page title
    await expect(page.locator('h1')).toContainText('门架层监测');

    // Check back button exists
    await expect(page.locator('.back-btn')).toBeVisible();

    // Wait for data to load
    await page.waitForTimeout(2000);

    // Check stats are populated
    const totalGantries = await page.locator('#total-gantries').textContent();
    expect(totalGantries).not.toBe('-');

    const totalRecords = await page.locator('#total-records').textContent();
    expect(totalRecords).not.toBe('-');

    // Check table loaded
    await expect(page.locator('#gantry-table')).toBeVisible();

    // Check at least one row in table
    const rowCount = await page.locator('#table-body tr').count();
    expect(rowCount).toBeGreaterThan(0);

    // Check filters work
    await page.selectOption('#pattern-filter', 'workday');
    await page.waitForTimeout(500);
    const filteredRowCount = await page.locator('#table-body tr').count();
    expect(filteredRowCount).toBeGreaterThan(0);
  });

  test('3. Section Analysis Page displays data correctly', async ({ page }) => {
    await page.goto('/monitoring/section_analysis.html');

    await expect(page.locator('h1')).toContainText('路段层分析');

    // Wait for data to load
    await page.waitForTimeout(2000);

    const totalSections = await page.locator('#total-sections').textContent();
    expect(totalSections).not.toBe('-');
    expect(parseInt(totalSections || '0')).toBeGreaterThan(0);

    // Check table has data
    const rowCount = await page.locator('#table-body tr').count();
    expect(rowCount).toBeGreaterThan(0);
  });

  test('3a. Section Page - filter by batch and pattern', async ({ page }) => {
    await page.goto('/monitoring/section_analysis.html');
    await page.waitForTimeout(2000);

    // Check filters exist
    await expect(page.locator('#batch-filter')).toBeVisible();
    await expect(page.locator('#pattern-filter')).toBeVisible();
    await expect(page.locator('#hour-filter')).toBeVisible();

    // Apply pattern filter
    await page.selectOption('#pattern-filter', 'workday');
    await page.waitForTimeout(500);

    // Check table still has data after filtering
    const rowCount = await page.locator('#table-body tr').count();
    expect(rowCount).toBeGreaterThan(0);

    // Apply hour filter
    await page.selectOption('#hour-filter', 'peak');
    await page.waitForTimeout(500);

    const peakRowCount = await page.locator('#table-body tr').count();
    expect(peakRowCount).toBeGreaterThan(0);
  });

  test('4. Route Analysis Page displays data correctly', async ({ page }) => {
    await page.goto('/monitoring/route_analysis.html');

    await expect(page.locator('h1')).toContainText('路线层分析');

    // Wait for data to load
    await page.waitForTimeout(2000);

    const totalRoutes = await page.locator('#total-routes').textContent();
    expect(totalRoutes).not.toBe('-');
    expect(parseInt(totalRoutes || '0')).toBeGreaterThan(0);

    // Check table has data
    const rowCount = await page.locator('#table-body tr').count();
    expect(rowCount).toBeGreaterThan(0);
  });

  test('4a. Route Page - filter by batch and pattern', async ({ page }) => {
    await page.goto('/monitoring/route_analysis.html');
    await page.waitForTimeout(2000);

    // Check filters exist
    await expect(page.locator('#batch-filter')).toBeVisible();
    await expect(page.locator('#pattern-filter')).toBeVisible();
    await expect(page.locator('#hour-filter')).toBeVisible();

    // Apply pattern filter
    await page.selectOption('#pattern-filter', 'weekend');
    await page.waitForTimeout(500);

    // Check table still has data after filtering
    const rowCount = await page.locator('#table-body tr').count();
    expect(rowCount).toBeGreaterThan(0);

    // Apply hour filter
    await page.selectOption('#hour-filter', 'peak');
    await page.waitForTimeout(500);

    const peakRowCount = await page.locator('#table-body tr').count();
    expect(peakRowCount).toBeGreaterThan(0);
  });

  test('5. Demonstration Analysis Page displays data correctly', async ({ page }) => {
    await page.goto('/monitoring/demonstration_analysis.html');

    await expect(page.locator('h1')).toContainText('示范段分析');

    // Wait for data to load
    await page.waitForTimeout(2000);

    const totalDemos = await page.locator('#total-demos').textContent();
    expect(totalDemos).not.toBe('-');
    expect(parseInt(totalDemos || '0')).toBeGreaterThan(0);

    // Check table has data
    const rowCount = await page.locator('#table-body tr').count();
    expect(rowCount).toBeGreaterThan(0);
  });

  test('5a. Demonstration Page - filter by batch and pattern', async ({ page }) => {
    await page.goto('/monitoring/demonstration_analysis.html');
    await page.waitForTimeout(2000);

    // Check filters exist
    await expect(page.locator('#batch-filter')).toBeVisible();
    await expect(page.locator('#pattern-filter')).toBeVisible();
    await expect(page.locator('#hour-filter')).toBeVisible();

    // Apply pattern filter
    await page.selectOption('#pattern-filter', 'workday');
    await page.waitForTimeout(500);

    // Check table still has data after filtering
    const rowCount = await page.locator('#table-body tr').count();
    expect(rowCount).toBeGreaterThan(0);

    // Apply hour filter
    await page.selectOption('#hour-filter', 'offpeak');
    await page.waitForTimeout(500);

    const offpeakRowCount = await page.locator('#table-body tr').count();
    expect(offpeakRowCount).toBeGreaterThan(0);
  });

  test('6. Batch History Page displays all batches', async ({ page }) => {
    await page.goto('/baseline/batch_history.html');

    await expect(page.locator('h1')).toContainText('批次历程');

    // Wait for data to load
    await page.waitForTimeout(2000);

    // Check batch items exist
    const batchCount = await page.locator('.batch-item').count();
    expect(batchCount).toBeGreaterThanOrEqual(14);

    // Check first batch has correct structure
    await expect(page.locator('.batch-item').first()).toContainText('20');
    await expect(page.locator('.batch-status').first()).toBeVisible();

    // Check date range is displayed (no longer N/A)
    const firstBatch = page.locator('.batch-item').first();
    await expect(firstBatch).toContainText('日期范围:');
    const dateRangeText = await firstBatch.textContent();
    expect(dateRangeText).toMatch(/\d{4}-\d{2}-\d{2}/); // Should contain YYYY-MM-DD format
  });

  test('7. Navigation between pages works correctly', async ({ page }) => {
    // Start from index
    await page.goto('/monitoring/index.html');

    // Navigate to Gantry page
    await page.locator('.card').filter({ hasText: '门架层监测' }).click();
    await expect(page).toHaveURL(/gantry_overview\.html/);

    // Navigate back
    await page.locator('.back-btn').click();
    await expect(page).toHaveURL(/monitoring\/index\.html/);

    // Navigate to Section page
    await page.locator('.card').filter({ hasText: '路段层分析' }).click();
    await expect(page).toHaveURL(/section_analysis\.html/);
  });

  test('8. Data files are accessible via HTTP', async ({ page }) => {
    // Visit a page that loads data
    await page.goto('/monitoring/gantry_overview.html');

    // Wait for data to load
    await page.waitForTimeout(2000);

    // Check that data loaded successfully (table has rows)
    const rowCount = await page.locator('#table-body tr').count();
    expect(rowCount).toBeGreaterThan(0);

    // Check stats populated
    const totalGantries = await page.locator('#total-gantries').textContent();
    expect(parseInt(totalGantries || '0')).toBeGreaterThan(0);
  });
});
