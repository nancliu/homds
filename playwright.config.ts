import { defineConfig, devices } from '@playwright/test';

/**
 * Playwright Configuration for HOMDS Project
 *
 * E2E Testing for Phase 3A Dashboard Pages
 */

export default defineConfig({
  // 测试目录
  testDir: './tests/e2e',

  // 全局超时设置
  timeout: 30 * 1000,
  expect: {
    timeout: 5000
  },

  // 失败重试
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: process.env.CI ? 1 : undefined,

  // 报告配置
  reporter: [
    ['html', { outputFolder: 'test-results/html-report' }],
    ['json', { outputFile: 'test-results/results.json' }],
    ['list']
  ],

  // 全局配置
  use: {
    // Base URL (使用本地HTTP服务器)
    baseURL: 'http://127.0.0.1:8080',

    // 浏览器上下文
    trace: 'on-first-retry',
    screenshot: 'only-on-failure',
    video: 'retain-on-failure',

    // 视口大小
    viewport: { width: 1400, height: 900 },
  },

  // 浏览器项目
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
      name: 'webkit',
      use: { ...devices['Desktop Safari'] },
    },

    // 移动端测试 (可选)
    // {
    //   name: 'Mobile Chrome',
    //   use: { ...devices['Pixel 5'] },
    // },
  ],

  // Web Server (自动启动本地服务器)
  webServer: {
    command: 'npx http-server web -p 8080 -c-1 --cors',
    port: 8080,
    timeout: 120 * 1000,
    reuseExistingServer: !process.env.CI,
  },
});
