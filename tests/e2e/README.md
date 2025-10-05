# E2E 测试套件

Phase 3A Dashboard 端到端测试，使用 Playwright 框架。

## 测试文件

- **phase3_batch_trends.spec.ts** - 批次趋势分析页面测试 (25个用例)

## 快速开始

### 1. 安装依赖

```bash
npm install -D @playwright/test
npx playwright install
```

### 2. 运行测试

```bash
# 运行所有测试
npx playwright test

# 运行特定文件
npx playwright test phase3_batch_trends.spec.ts

# 使用 UI 模式
npx playwright test --ui

# 调试模式
npx playwright test --debug
```

### 3. 查看报告

```bash
npx playwright show-report test-results/html-report
```

## 测试覆盖

### phase3_batch_trends.spec.ts (25 用例)

**基础功能** (1-7):
- 页面加载与初始化
- 控制面板组件
- 统计卡片显示
- 图表渲染
- 层级切换 (Network/Facility/Node/Edge)

**交互功能** (8-14):
- Autocomplete 搜索
- 键盘导航
- 批次选择/取消/全选/清空
- 时间模式切换
- 时段切换
- 刷新按钮

**筛选功能** (15-16):
- 节点类型筛选 (Node层)
- 路线筛选 (Edge层)

**数据验证** (17-19):
- 统计卡片数值格式
- 图例显示
- 页脚信息

**综合测试** (20-25):
- 响应式布局
- 完整工作流
- ECharts 实例检查
- 边界情况处理
- 层级切换时批次更新
- 数据文件依赖检查

## 测试配置

配置文件: `playwright.config.ts`

- **浏览器**: Chromium, Firefox, WebKit
- **视口**: 1400x900 (桌面)
- **超时**: 30s (全局), 5s (断言)
- **重试**: CI环境 2次
- **报告**: HTML, JSON, List

## 注意事项

1. **本地文件访问**: 当前测试使用 `file://` 协议访问页面，适合开发环境
2. **HTTP Server**: 生产环境建议启用 webServer 配置:
   ```bash
   npx http-server web -p 8080
   ```
   然后在测试中使用 `http://localhost:8080/monitoring/phase3_batch_trends.html`

3. **数据依赖**: 确保数据文件已生成:
   - `data_network_trend.js`
   - `data_facility_trend.js`
   - `data_node_trend.js`
   - `data_edge_trend.js`
   - `data_unit_lists.js`
   - `data_batch_lists.js`

## CI/CD 集成

GitHub Actions 示例:

```yaml
- name: Install Playwright
  run: |
    npm install -D @playwright/test
    npx playwright install --with-deps

- name: Run E2E Tests
  run: npx playwright test

- name: Upload Report
  if: always()
  uses: actions/upload-artifact@v3
  with:
    name: playwright-report
    path: test-results/html-report
```
