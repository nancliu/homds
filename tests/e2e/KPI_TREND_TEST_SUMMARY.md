# KPI趋势分析E2E测试 - 执行摘要

## 测试状态

✅ **测试脚本已完成**
✅ **测试框架已配置**
✅ **测试运行脚本已创建**
⏸️ **等待服务启动后执行**

## 测试文件

### 主测试文件
- **文件路径**: `tests/e2e/kpi-trend.spec.ts`
- **测试用例数**: 12个核心测试 + 12个KPI样本测试 = 24个测试
- **覆盖范围**: 数据库→API→前端完整链路

### 测试配置
- **Playwright配置**: `playwright.config.ts`
- **Package.json**: 已添加test:trend等脚本
- **运行脚本**: `run_kpi_trend_tests.ps1`

## 执行步骤

### 方式1: 使用PowerShell脚本（推荐）

```powershell
# 1. 启动服务
.\service_manager.ps1 start

# 2. 运行测试
.\run_kpi_trend_tests.ps1

# 可选参数：
.\run_kpi_trend_tests.ps1 ui              # UI模式
.\run_kpi_trend_tests.ps1 debug           # 调试模式
.\run_kpi_trend_tests.ps1 chromium-only   # 仅Chromium
.\run_kpi_trend_tests.ps1 -KeepServices   # 测试后保持服务运行
```

### 方式2: 使用npm命令

```bash
# 1. 启动服务
.\service_manager.ps1 start

# 2. 运行测试
npm run test:trend              # 运行趋势测试
npm run test:trend:ui           # UI模式
npm run test:trend:debug        # 调试模式
npm run test:trend:chromium     # 仅Chromium浏览器
npm run test:screenshots        # 生成截图

# 3. 查看报告
npm run test:report
```

### 方式3: 手动分步执行

```bash
# 1. 启动API服务 (Terminal 1)
python api/app.py

# 2. 启动Web服务 (Terminal 2)
npx http-server web -p 8080 -c-1

# 3. 运行测试 (Terminal 3)
npx playwright test tests/e2e/kpi-trend.spec.ts

# 4. 查看报告
npx playwright show-report test-results/html-report
```

## 测试覆盖清单

### 1. 基础功能测试 (4个)
- [x] 页面基本加载
- [x] API端点可用性
- [x] 数据库字段一致性
- [x] 响应式设计

### 2. 速度类KPI (3个样本)
- [x] speed_mean (平均速度)
- [x] speed_std (速度标准差)
- [x] free_flow_speed (自由流速度)

### 3. 流量类KPI (3个样本)
- [x] flow_mean (平均流量)
- [x] flow_p85 (流量P85)
- [x] flow_p95 (流量P95)

### 4. 时间类KPI (3个样本)
- [x] mtt_mean (平均行程时间)
- [x] tt50 (TT50)
- [x] tt85 (TT85)

### 5. 容量类KPI (3个样本)
- [x] capacity_utilization (容量利用率)
- [x] congestion_hours (拥堵时长)
- [x] speed_volatility_index (速度波动指数)

### 6. 交互功能测试 (3个)
- [x] 批次列表显示
- [x] 实体切换功能
- [x] KPI指标切换

### 7. 错误处理测试 (1个)
- [x] 无效entity_id错误提示

## 验证点

### 数据一致性
```typescript
// 1. 数据库字段 (highway.batch_kpi_summary)
const dbFields = [
  'speed_mean', 'flow_mean', 'mtt_mean',
  'capacity_utilization', 'congestion_hours', ...
];

// 2. API返回 (/api/kpi/trend)
{
  trend_data: [{ batch_id, kpi_value, ... }],
  baseline: { baseline_mean, upper_threshold, ... },
  kpi_name, kpi_unit
}

// 3. 前端显示 (kpi_trend.html)
#current-value, #baseline-value, #deviation-value
```

### 数值精度
```typescript
// 允许0.01的浮点数误差
const tolerance = 0.01;
expect(Math.abs(apiValue - frontendValue)).toBeLessThan(tolerance);
```

### 图表验证
```typescript
// 检查ECharts实例存在
await page.waitForFunction(() => {
  const chartElement = document.getElementById('trend-chart');
  return chartElement && (chartElement as any).echarts;
});

// 检查canvas元素存在
const canvasCount = await page.locator('#trend-chart canvas').count();
expect(canvasCount).toBeGreaterThan(0);
```

## 输出文件

### 1. 测试报告
- **HTML报告**: `test-results/html-report/index.html`
  - 包含所有测试用例的执行结果
  - 每个失败用例的错误详情
  - 测试执行时间统计

- **JSON报告**: `test-results/results.json`
  - 机器可读的测试结果
  - 适用于CI/CD集成

- **JUnit报告**: `test-results/junit.xml`
  - 适用于Jenkins等CI工具

### 2. 截图文件
目录: `tests/screenshots/`

预期截图（每个KPI指标一张）:
```
kpi-trend-gantry-speed_mean.png
kpi-trend-gantry-speed_std.png
kpi-trend-gantry-free_flow_speed.png
kpi-trend-gantry-flow_mean.png
kpi-trend-gantry-flow_p85.png
kpi-trend-gantry-flow_p95.png
kpi-trend-od-mtt_mean.png
kpi-trend-od-tt50.png
kpi-trend-od-tt85.png
kpi-trend-gantry-capacity_utilization.png
kpi-trend-gantry-congestion_hours.png
kpi-trend-gantry-speed_volatility_index.png
kpi-trend-mobile.png
```

### 3. 视频录制
- 目录: `test-results/artifacts/`
- 条件: 仅失败的测试会录制视频
- 格式: .webm

## 预期执行时间

基于12个样本×3个浏览器（Chromium/Firefox/WebKit）:

| 测试阶段 | 预估时间 |
|---------|---------|
| 页面加载 | 5-10秒/测试 |
| API调用 | 1-2秒/测试 |
| 图表渲染 | 2-3秒/测试 |
| 截图保存 | 1秒/测试 |
| **总计** | **约10-15分钟** |

优化建议:
- 使用`--project=chromium`仅测试Chrome浏览器: 约5分钟
- 使用`--workers=4`并行执行: 减少50%时间

## 常见问题

### Q1: API服务未启动
**错误信息**:
```
Error: connect ECONNREFUSED 127.0.0.1:5000
```

**解决方案**:
```bash
.\service_manager.ps1 start
# 或
python api/app.py
```

### Q2: 数据库无数据
**错误信息**:
```
AssertionError: expected 0 to be greater than 0
```

**解决方案**:
检查`highway.batch_kpi_summary`表是否有数据:
```sql
SELECT COUNT(*) FROM highway.batch_kpi_summary;
SELECT DISTINCT dimension, pattern_type FROM highway.batch_kpi_summary;
```

### Q3: Playwright浏览器未安装
**错误信息**:
```
browserType.launch: Executable doesn't exist
```

**解决方案**:
```bash
npx playwright install
```

### Q4: 测试超时
**错误信息**:
```
Test timeout of 30000ms exceeded
```

**解决方案**:
1. 检查网络连接
2. 检查API响应速度
3. 增加timeout配置 (playwright.config.ts)

## 成功标准

### 全部测试通过
```
✅ 24/24 tests passed
⏱️ 执行时间: ~10分钟
📸 截图生成: 13张
📊 报告生成: HTML + JSON + JUnit
```

### 部分测试失败
- 检查失败用例的截图
- 查看HTML报告中的错误详情
- 检查trace记录定位问题

## 下一步

测试通过后:
1. ✅ 验证数据库-API-前端完整链路
2. ✅ 确认12个KPI指标都能正确显示
3. ✅ 生成完整的测试报告
4. ✅ 将测试集成到CI/CD流程

如有问题:
1. 查看 `tests/e2e/README.md` 详细文档
2. 检查 `test-results/html-report/` 测试报告
3. 参考 `docs/API集成完成报告.md` API文档

---

**创建时间**: 2025-10-10
**版本**: v0.8.0
**维护者**: HOMDS Development Team
