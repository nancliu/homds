import { defineConfig, devices } from '@playwright/test';

/**
 * Playwright配置文件
 * 用于KPI总览页面的端到端测试
 */
export default defineConfig({
  testDir: './tests/playwright',
  
  // 全局测试配置
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: process.env.CI ? 1 : undefined,
  
  // 报告配置
  reporter: [
    ['html'],
    ['json', { outputFile: 'test-results/results.json' }],
    ['junit', { outputFile: 'test-results/results.xml' }]
  ],
  
  // 全局设置
  use: {
    // 基础URL
    baseURL: 'http://127.0.0.1:8080',
    
    // 浏览器设置
    trace: 'on-first-retry',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',
    
    // 超时设置
    actionTimeout: 10000,
    navigationTimeout: 30000,
  },

  // 项目配置（简化测试，只测试主要浏览器）
  projects: [
    {
      name: 'chromium',
      use: { ...devices['Desktop Chrome'] },
    },
    {
      name: 'firefox',
      use: { ...devices['Desktop Firefox'] },
    },
    {
      name: 'Mobile Chrome',
      use: { ...devices['Pixel 5'] },
    },
  ],

  // Web服务器配置
  webServer: [
    {
      command: 'python -m http.server 8080 --directory web',
      port: 8080,
      reuseExistingServer: !process.env.CI,
    },
    {
      command: 'python api/app.py',
      port: 5000,
      reuseExistingServer: !process.env.CI,
    },
  ],
});
