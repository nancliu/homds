# Phase 3B - v0.7.0 架构重构任务清单

## 📋 项目概述

**版本**：v0.7.0
**开始时间**：2025-10-04
**目标**：从仿真网络拓扑转向真实门架数据驱动，解决v0.6.0的8.1%覆盖率问题
**核心变更**：废弃Edge/Node/Facility层 → 新增Gantry/Section/Route/Demonstration层

---

## 🎯 总体进度

**总任务数**：30项 (新增8项Phase 5优化任务)
**已完成**：22项 (73%)
**进行中**：0项
**待开始**：8项 (27%)

---

## Phase 1: 文档归档与版本更新 (5/5) ✅

### 1.1 归档v0.6.0旧文档 ✅
- [x] 创建 `docs/01-项目方案/deprecated_v0.6.0/` 目录
- [x] 移动以下文件到归档目录：
  - [x] `高速公路运营管理决策支持系统项目方案-G4202专项.md`
  - [x] `基准分析模块实施方案-桩号匹配优化.md`
  - [x] `多尺度评估MVP开发方案.md`
- [x] 在归档目录创建 `README.md` 说明归档原因

---

### 1.2 更新docs/README.md ✅
- [x] 添加v0.7.0文档导航链接
- [x] 更新文档结构说明
- [x] 添加版本对比表（v0.6.0 vs v0.7.0）

---

### 1.3 更新CLAUDE.md ✅
- [x] 移除Edge/Node/Facility层说明
- [x] 添加Gantry/Section/Route/Demonstration层架构
- [x] 更新关键分析函数示例
- [x] 更新数据库架构说明
- [x] 更新目录结构

---

### 1.4 更新VERSION文件 ✅
- [x] 将版本号从当前版本更新为 `v0.7.0`

---

### 1.5 更新CHANGELOG.md ✅
- [x] 添加v0.7.0版本条目
- [x] 记录重大架构变更（Breaking Changes）
- [x] 记录新增功能
- [x] 记录废弃内容

---

## Phase 2: 数据库架构重构 (6/6) ✅

### 2.1 删除Facility层 ✅
- [x] 创建 `sql/01_schema/03b_drop_facility_deprecated.sql`
- [x] 删除 baseline_facility_hourly 表
- [x] 删除相关函数和视图
- [x] 更新 baseline_metadata 表添加迁移记录
- [x] 执行SQL脚本

---

### 2.2 创建Section层基准表 ✅
- [x] 创建 `sql/01_schema/04_create_section_baseline_table.sql`
- [x] 定义表结构（section_code, pattern_type, hour, baseline_batch_id等）
- [x] 创建索引（PRIMARY KEY + performance indexes）
- [x] 添加表注释
- [x] 执行SQL脚本

---

### 2.3 创建Route层基准表 ✅
- [x] 创建 `sql/01_schema/04_create_route_baseline_table.sql`
- [x] 定义表结构（route_code, pattern_type, hour等）
- [x] 创建索引
- [x] 执行SQL脚本

---

### 2.4 创建Demonstration层基准表 ✅
- [x] 创建 `sql/01_schema/04_create_demonstration_baseline_table.sql`
- [x] 定义表结构（demonstration_id, pattern_type, hour等）
- [x] 创建索引
- [x] 执行SQL脚本

---

### 2.5 创建4个聚合函数 ✅
- [x] 创建 `sql/01_schema/05_create_multidim_aggregation_functions.sql`
- [x] 实现 aggregate_section_baseline(batch_id VARCHAR) 函数
- [x] 实现 aggregate_route_baseline(batch_id VARCHAR) 函数
- [x] 实现 aggregate_demonstration_baseline(batch_id VARCHAR) 函数
- [x] 实现 aggregate_network_baseline(batch_id VARCHAR) 函数
- [x] 执行SQL脚本

---

### 2.6 执行数据迁移与验证 ✅
- [x] 对14个批次执行4个聚合函数
- [x] 验证228门架×14批次数据完整性
- [x] 运行数据一致性测试SQL
- [x] 生成数据质量报告 (133,736条记录)

---

## Phase 3: 前端开发 (8/8) ✅

### 3.1 创建监测主页 ✅
- [x] 创建 `web/monitoring/index.html`
- [x] 实现4维度卡片导航（Gantry/Section/Route/Demonstration）
- [x] 添加独立分析维度卡片（批次历程/批次分析）
- [x] 实现响应式布局

---

### 3.2 创建门架层监测页面 ✅
- [x] 创建 `web/monitoring/gantry_overview.html`
- [x] 实现228门架列表表格
- [x] 实现筛选控制（批次/模式/路线/时段）
- [x] 实现点击展开24小时趋势图

---

### 3.3 创建路段层分析页面 ✅
- [x] 创建 `web/monitoring/section_analysis.html`
- [x] 实现13个路段卡片总览
- [x] 实现路段详情表格
- [x] 实现数据加载和显示

---

### 3.4 创建路线层分析页面 ✅
- [x] 创建 `web/monitoring/route_analysis.html`
- [x] 实现5条路线对比
- [x] 实现路线详情展示
- [x] 实现数据加载和显示

---

### 3.5 创建示范段分析页面 ✅
- [x] 创建 `web/monitoring/demonstration_analysis.html`
- [x] 实现8个示范段总览
- [x] 实现示范段详情表格
- [x] 实现数据加载和显示

---

### 3.6 创建批次分析系统 ✅
- [x] 创建 `web/monitoring/batch_analysis.html`
- [x] 实现批次选择器（chip UI）
- [x] 实现3种分析模式（对比/趋势/聚合）
- [x] 实现ECharts图表可视化

---

### 3.7 创建批次历程页面 ✅
- [x] 创建 `web/baseline/batch_history.html`
- [x] 实现14批次时间轴
- [x] 实现批次详情展示
- [x] 实现数据加载

---

### 3.8 创建数据导出脚本 ✅
- [x] 创建 `sql/04_exports/export_baseline_multidim.sql`
- [x] 导出Gantry/Section/Route/Demonstration/Network层数据为JSON
- [x] 导出14批次完整数据
- [x] 流量单位转换（5分钟×12=小时）

---

## Phase 4: 测试与文档 (3/3) ✅

### 4.1 编写E2E测试用例 ✅
- [x] 创建 `tests/e2e/monitoring.spec.ts` (8个测试)
- [x] 创建 `tests/e2e/batch_analysis.spec.ts` (14个测试)
- [x] 配置Playwright测试环境
- [x] 运行测试并修复失败用例 (22/22通过, 100%)

---

### 4.2 创建用户手册和开发者文档 ✅
- [x] 创建多份执行记录文档
  - [x] Phase3B任务清单
  - [x] 各阶段完成报告
  - [x] 流量单位修复报告

---

### 4.3 更新主README.md ✅
- [x] 更新项目概述（反映v0.7.0架构）
- [x] 更新核心架构说明
- [x] 更新数据库架构图
- [x] 更新关键分析函数示例
- [x] 更新目录结构
- [x] 添加v0.7.0新功能说明

---

## Phase 5: 数据质量优化 (1/8) 🚧

### 5.1 修复流量单位换算 ✅
- [x] 识别5分钟流量需转换为小时流量
- [x] 更新导出脚本乘以12倍
- [x] 重新导出所有4个维度JSON数据
- [x] 验证数据正确性

**完成日期**: 2025-10-05

---

### 5.2 为Section页面添加统一筛选器 ⏳
- [ ] 添加批次筛选器（14个批次）
- [ ] 添加时间模式筛选器（workday/weekend/holiday_free/holiday_nofree）
- [ ] 添加时段筛选器（全天/高峰/单小时）
- [ ] 参考gantry_overview.html实现

**文件**: `web/monitoring/section_analysis.html`
**预计工作量**: 40分钟

---

### 5.3 为Route页面添加统一筛选器 ⏳
- [ ] 添加批次筛选器（14个批次）
- [ ] 添加时间模式筛选器（workday/weekend/holiday_free/holiday_nofree）
- [ ] 添加时段筛选器（全天/高峰/单小时）
- [ ] 参考gantry_overview.html实现

**文件**: `web/monitoring/route_analysis.html`
**预计工作量**: 40分钟

---

### 5.4 为Demonstration页面添加统一筛选器 ⏳
- [ ] 添加批次筛选器（14个批次）
- [ ] 添加时间模式筛选器（workday/weekend/holiday_free/holiday_nofree）
- [ ] 添加时段筛选器（全天/高峰/单小时）
- [ ] 参考gantry_overview.html实现

**文件**: `web/monitoring/demonstration_analysis.html`
**预计工作量**: 40分钟

---

### 5.5 修复批次历程显示N/A问题 ⏳
- [ ] 实现方案1：从batch_id解析日期（前端）
- [ ] 或实现方案2：更新数据库元数据（后端）
- [ ] 更新页面显示逻辑

**文件**: `web/baseline/batch_history.html`
**预计工作量**: 30分钟

**方案1参考**:
```javascript
function parseBatchDate(batchId) {
    const parts = batchId.split('_');
    const start = parts[0].substring(0, 8);
    const end = parts[1].substring(0, 8);
    return {
        start: `${start.substring(0,4)}-${start.substring(4,6)}-${start.substring(6,8)}`,
        end: `${end.substring(0,4)}-${end.substring(4,6)}-${end.substring(6,8)}`
    };
}
```

---

### 5.6 批次分析添加单元选择器 ⏳
- [ ] 添加单元多选下拉框（门架/路段/路线/示范段）
- [ ] 根据当前维度动态填充选项
- [ ] 实现单元筛选逻辑
- [ ] 更新图表显示

**文件**: `web/monitoring/batch_analysis.html`
**预计工作量**: 1.5小时

**实现方案**:
```html
<div class="control-group">
    <label>选择单元 (可多选)</label>
    <select id="unit-select" multiple size="8">
        <!-- 根据维度动态生成 -->
    </select>
</div>
```

---

### 5.7 更新E2E测试适配新筛选器 ⏳
- [ ] 为Section页面添加筛选器测试
- [ ] 为Route页面添加筛选器测试
- [ ] 为Demonstration页面添加筛选器测试
- [ ] 为批次分析添加单元选择测试
- [ ] 运行完整测试验证

**文件**: `tests/e2e/monitoring.spec.ts`, `tests/e2e/batch_analysis.spec.ts`
**预计工作量**: 1小时

---

### 5.8 修复速度数据覆盖率 ⏳
- [ ] 调查weekend/holiday数据为何缺少速度字段
- [ ] 协调数据源或前端标注说明
- [ ] 更新数据导入流程

**预计工作量**: 需要调查

---

## 📊 依赖关系图

```
Phase 1 (文档归档)
    ↓
Phase 2.1-2.5 (数据库表和函数创建)
    ↓
Phase 2.6 (数据迁移验证)
    ↓
Phase 3.8 (数据导出) → Phase 3.1-3.7 (前端页面)
    ↓
Phase 4.1 (E2E测试)
    ↓
Phase 4.2-4.3 (文档完善)
    ↓
Phase 5 (数据质量优化 - 进行中)
    ├─ 5.1 流量单位修复 ✅
    ├─ 5.2-5.4 筛选器功能
    ├─ 5.5 批次历程修复
    ├─ 5.6 单元选择器
    └─ 5.7 E2E测试更新
```

---

## ✅ 验收标准

### Phase 1完成标准
- [ ] 所有v0.6.0文档已归档到deprecated目录
- [ ] CLAUDE.md、README.md已更新反映v0.7.0架构
- [ ] VERSION文件为v0.7.0
- [ ] CHANGELOG.md包含完整变更记录

### Phase 2完成标准
- [ ] 4张聚合表创建成功（Section/Route/Demonstration/Network）
- [ ] 4个聚合函数执行无错误
- [ ] 228门架×14批次×4层级数据完整
- [ ] 数据一致性测试通过（聚合值=门架层之和）

### Phase 3完成标准
- [ ] 7个前端页面全部创建并可访问
- [ ] 数据导出脚本执行成功生成JSON文件
- [ ] 前端页面能正确加载和显示数据
- [ ] 响应式布局在桌面/平板/移动端正常显示

### Phase 4完成标准
- [x] E2E测试覆盖核心交互流程，通过率100% (22/22通过)
- [x] 用户手册和开发者文档完整
- [x] 主README.md准确反映v0.7.0架构

### Phase 5完成标准
- [x] 流量单位正确转换为小时流量 (5分钟×12)
- [ ] Section/Route/Demonstration页面具备完整筛选器
- [ ] 批次历程显示正确的日期范围
- [ ] 批次分析支持单元级筛选
- [ ] E2E测试覆盖所有新增筛选功能
- [ ] 速度数据覆盖率问题明确解决方案

---

## 📝 执行记录

| 日期 | 完成任务 | 备注 |
|------|----------|------|
| 2025-10-05 | **Phase 5.1完成** | 流量单位换算修复 (×12) |
| 2025-10-05 | **Phase 4全部完成** | E2E测试100%通过 + 文档完整 |
| 2025-10-05 | **Phase 3全部完成** | 6个前端页面 + 批次分析系统 |
| 2025-10-05 | **Phase 2.6完成** | 数据迁移: 133,736条记录 |
| 2025-10-05 | **Phase 2 (2.1-2.5)完成** | 创建5个SQL脚本 |
| 2025-10-05 | **Phase 1全部完成** | 文档归档、版本更新 |
| 2025-10-04 | 创建v0.7.0技术文档4份 | 主方案、实施计划、技术设计、前端设计 |

---

## 🔗 相关文档

- [主方案文档](../01-项目方案/HOMDS-多维度评估架构方案-v0.7.0.md)
- [实施计划](../01-项目方案/重构实施计划-v0.7.0.md)
- [技术设计](../01-项目方案/多维度聚合架构设计.md)
- [前端设计](../01-项目方案/前端展示层设计方案-v0.7.0.md)
- [文档导航](../01-项目方案/README-v0.7.0.md)

---

## 🎯 下一步工作

根据Phase 5任务清单，建议按以下顺序实施：

1. **5.6 批次分析添加单元选择器** (最重要) - 1.5小时
2. **5.2-5.4 为3个维度页面添加筛选器** - 2小时
3. **5.5 修复批次历程N/A** - 30分钟
4. **5.7 更新E2E测试** - 1小时

**总预计工作量**: 约5小时

---

**任务清单版本**：v2.0 (新增Phase 5)
**创建时间**：2025-10-04
**最后更新**：2025-10-05
**维护者**：HOMDS项目组
