# Chart.js 加载方案说明

## 📊 Chart.js 简介

**Chart.js** 是一个轻量级JavaScript图表库，用于创建交互式HTML5图表。

### 核心特性
- 📈 8种图表类型（折线、柱状、饼图、雷达等）
- 🎨 丰富的配置选项和主题
- 📱 响应式设计，支持移动端
- ⚡ 高性能Canvas渲染
- 📦 体积：约196KB（压缩后）

---

## 🌐 CDN 可用性测试结果

### 测试时间：2025-10-05

| CDN提供商 | URL | 状态 | 备注 |
|----------|-----|------|------|
| **jsdelivr** | https://cdn.jsdelivr.net/npm/chart.js@4.4.0/dist/chart.umd.min.js | ❌ 失败 | Connection Reset |
| **unpkg** | https://unpkg.com/chart.js@4.4.0/dist/chart.umd.min.js | ❌ 失败 | Connection Reset |
| **cdnjs** | https://cdnjs.cloudflare.com/ajax/libs/Chart.js/4.4.0/chart.umd.min.js | ❌ 失败 | Connection Reset |
| **bootcdn** (国内) | https://cdn.bootcdn.net/ajax/libs/Chart.js/4.4.0/chart.umd.min.js | ✅ **成功** | 200 OK, 196KB |

### 问题原因
- 网络环境限制（防火墙/代理）
- 国外CDN连接不稳定
- SSL证书验证问题

---

## ✅ 最终解决方案

### 方案1: 本地Chart.js（推荐）

**已实现**：从bootcdn下载到本地 `web/js/chart.min.js` (196KB)

**优点**：
- ✅ 完全离线可用
- ✅ 加载速度快（无网络延迟）
- ✅ 不受CDN故障影响
- ✅ 版本可控

**页面配置**：
```html
<!-- 优先使用本地，失败则fallback到bootcdn -->
<script src="../js/chart.min.js"
        onerror="this.onerror=null; this.src='https://cdn.bootcdn.net/ajax/libs/Chart.js/4.4.0/chart.umd.min.js'">
</script>
```

**访问地址**：
- http://127.0.0.1:8080/baseline/batch_history.html

---

### 方案2: 纯CSS简化版（无依赖）

**已实现**：`web/baseline/batch_history_simple.html`

**优点**：
- ✅ 零外部依赖
- ✅ 页面体积小（~25KB）
- ✅ 加载速度极快
- ✅ 功能完整（条形图替代）

**实现技术**：
- CSS渐变色条形图
- 原生JavaScript数据处理
- Flexbox布局

**访问地址**：
- http://127.0.0.1:8080/baseline/batch_history_simple.html

---

## 📋 两种版本对比

| 特性 | 完整版 (Chart.js) | 简化版 (纯CSS) |
|------|------------------|---------------|
| **图表库** | Chart.js (196KB) | 无 |
| **页面大小** | ~220KB | ~25KB |
| **加载时间** | 1-2秒 | <0.5秒 |
| **网络要求** | 本地文件/CDN备份 | 无 |
| **图表类型** | 折线图、柱状图 | CSS条形图 |
| **交互性** | 悬停提示、动画 | 基础动画 |
| **数据展示** | 完整 | 完整 |
| **维护成本** | 需要更新库 | 零维护 |

---

## 🔧 下载本地Chart.js步骤

如需重新下载或更新Chart.js：

```bash
# 方法1: 使用curl（跳过SSL验证）
curl -L -k https://cdn.bootcdn.net/ajax/libs/Chart.js/4.4.0/chart.umd.min.js -o web/js/chart.min.js

# 方法2: 手动下载
# 1. 访问 https://www.bootcdn.cn/chart.js/
# 2. 选择版本 4.4.0
# 3. 下载 chart.umd.min.js
# 4. 保存到 web/js/chart.min.js
```

---

## 🌐 其他可用Chart.js CDN

### 国内CDN（推荐）

```html
<!-- bootcdn -->
<script src="https://cdn.bootcdn.net/ajax/libs/Chart.js/4.4.0/chart.umd.min.js"></script>

<!-- staticfile -->
<script src="https://cdn.staticfile.org/Chart.js/4.4.0/chart.umd.min.js"></script>

<!-- 360 CDN -->
<script src="https://lib.baomitu.com/Chart.js/4.4.0/chart.umd.min.js"></script>
```

### 国际CDN

```html
<!-- jsdelivr (可能被墙) -->
<script src="https://cdn.jsdelivr.net/npm/chart.js@4.4.0/dist/chart.umd.min.js"></script>

<!-- unpkg (可能被墙) -->
<script src="https://unpkg.com/chart.js@4.4.0/dist/chart.umd.min.js"></script>

<!-- cdnjs (可能被墙) -->
<script src="https://cdnjs.cloudflare.com/ajax/libs/Chart.js/4.4.0/chart.umd.min.js"></script>
```

---

## 📝 多重备份策略

当前页面已实现**三重保障**：

1. **本地优先**：`web/js/chart.min.js`
2. **CDN备份**：bootcdn（国内可用）
3. **降级方案**：简化版页面（batch_history_simple.html）

**加载流程**：
```
尝试本地 → 失败 → 尝试bootcdn → 失败 → 提示用户使用简化版
```

---

## 🚀 快速使用

### 完整版（Chart.js图表）
```bash
# 访问完整版
start http://127.0.0.1:8080/baseline/batch_history.html
```

**适用场景**：
- 需要交互式图表
- 网络环境良好
- 追求视觉效果

### 简化版（CSS条形图）
```bash
# 访问简化版
start http://127.0.0.1:8080/baseline/batch_history_simple.html
```

**适用场景**：
- 网络受限环境
- 追求极速加载
- 离线演示

---

## 🔍 故障排查

### 问题1: Chart.js加载失败

**症状**：控制台显示 `ERR_CONNECTION_RESET` 或 `net::ERR_FAILED`

**解决步骤**：
1. 检查本地文件是否存在：`ls -lh web/js/chart.min.js`
2. 验证HTTP访问：`curl -I http://127.0.0.1:8080/js/chart.min.js`
3. 强制刷新浏览器：`Ctrl + F5`
4. 切换到简化版：访问 `batch_history_simple.html`

### 问题2: 图表不显示

**症状**：页面加载，但图表区域空白

**诊断**：
```javascript
// 浏览器控制台执行
console.log(typeof Chart); // 应返回 "function"
```

**解决**：
- 如果返回 `undefined`：Chart.js未加载，检查网络标签页
- 如果返回 `function`：数据问题，检查JSON文件
- 等待5-10秒：可能加载延迟

### 问题3: SSL证书错误

**症状**：`CRYPT_E_REVOCATION_OFFLINE`

**解决**：
```bash
# 下载时跳过SSL验证
curl -L -k <CDN_URL> -o web/js/chart.min.js
```

---

## 📦 文件清单

### Chart.js相关文件
```
web/
├── js/
│   └── chart.min.js              # 本地Chart.js库 (196KB)
├── baseline/
│   ├── batch_history.html        # 完整版页面 (使用Chart.js)
│   └── batch_history_simple.html # 简化版页面 (纯CSS)
└── data/
    └── batch_history.json        # 批次数据 (23KB)
```

### 大小对比
- **chart.min.js**: 196KB（一次性下载，永久缓存）
- **batch_history.html**: 21KB
- **batch_history_simple.html**: 25KB
- **batch_history.json**: 23KB

**总计**：
- 完整版首次加载：~240KB
- 简化版首次加载：~48KB

---

## 🔗 相关链接

- [Chart.js官方文档](https://www.chartjs.org/)
- [bootcdn Chart.js页面](https://www.bootcdn.cn/chart.js/)
- [批次历程分析使用说明](./批次历程分析系统使用说明.md)

---

**最后更新**: 2025-10-05
**维护团队**: HOMDS Team
