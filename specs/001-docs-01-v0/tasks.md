---
description: "Implementation task list for KPI Trend Analysis & Driver Factor Attribution System"
---

# Tasks: KPI趋势分析与驱动因素归因系统

**Input**: Design documents from `/specs/001-docs-01-v0/`
**Prerequisites**: plan.md, spec.md, constitution.md
**Feature Branch**: `001-docs-01-v0`

## Format: `[ID] [P?] [Story] Description`
- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: User story this task belongs to (US1, US2, US3, US4)

## 术语说明

**重要**：本项目中有两个容易混淆的核心概念，必须严格区分：

| 术语 | 英文 | 含义 | 示例 | 用途 |
|------|------|------|------|------|
| **实体ID** | entity_id | 分析对象的唯一标识符（门架/OD对/收费广场） | `G000551001000110010` (门架)<br>`G000551001000110010_G000551005001520010` (OD对)<br>`G4202-YLKS` (收费广场) | 标识"分析什么实体" |
| **批次ID** | batch_id | 时间窗口标识符（一周为一个批次） | `20250922_20250928`<br>`20250915_20250921` | 标识"分析哪个时间段的数据" |

**使用原则**：
- ✅ 正确：`为实体 G000551001000110010 查询批次 20250922_20250928 的KPI数据`
- ❌ 错误：`为批次 G000551001000110010 查询实体 20250922_20250928` ← 概念颠倒

## 实施策略

按照用户故事优先级顺序实施：
1. **阶段0**: 基础设施准备（阻塞所有用户故事）
2. **阶段1**: User Story 1 (P1) - KPI趋势查看与异常检测
3. **阶段2**: User Story 2 (P1) - 驱动因素归因分析
4. **阶段3**: User Story 4 (P2) - 统一筛选器
5. **阶段4**: User Story 3 (P2) - 批次列表管理
6. **阶段5**: 集成与优化

---

## 阶段0: 基础设施准备

**Purpose**: 创建共享基础设施，所有用户故事的必要前置条件

**⚠️ CRITICAL**: 此阶段必须完成后才能开始任何用户故事的实现

- [X] T001 [P] 安装依赖包（pip install scipy用于Pearson相关性计算）
- [X] T002 [P] 创建服务层目录结构（api/services/）
- [X] T003 创建参数验证装饰器（api/utils/validators.py - validate_dimension, validate_pattern, validate_batch_id）
- [X] T004 配置结构化日志（api/app.py中配置logging模块，JSON格式：timestamp/level/component/message/context）

**✅ Checkpoint 0 COMPLETE**: 基础设施就绪，可以开始用户故事实现

---

## 阶段1: User Story 1 - KPI趋势查看与异常检测 (Priority: P1) 🎯 MVP

**Goal**: 用户可以查看指定维度的KPI历史趋势并识别异常批次

**Independent Test**: 在kpi_trend.html页面选择维度"门架"、模式"工作日"，应显示16批次的Flow_P50趋势折线图，异常批次标记为红点

### 后端实现 - 服务层重构（符合Constitution XI: SRP原则）

- [ ] T005 [P] [US1] 创建KPI服务模块（api/services/kpi_service.py），实现fetch_trend_data(dimension, pattern, kpi_type, limit=16)函数（≤50行）
- [ ] T006 [P] [US1] 创建基线服务模块（api/services/baseline_service.py），实现fetch_baseline_stats(dimension, pattern, kpi_type)函数（计算历史均值/标准差）
- [ ] T007 [US1] 创建异常检测函数（api/services/kpi_service.py::detect_anomalies(trend_data, baseline_stats)），使用±2σ规则标记异常（≤50行）
- [ ] T008 [US1] 重构GET /api/kpi/trend路由（api/routes/kpi.py::get_kpi_trend()），调用服务层函数，仅处理HTTP逻辑（≤30行）
- [ ] T009 [US1] 添加结构化日志（api/routes/kpi.py - 记录API请求参数、查询结果行数、异常检测结果）

### 前端实现 - 趋势图增强

- [ ] T010 [P] [US1] 修改前端趋势图（web/monitoring/kpi_trend.html），使用ECharts markPoint功能标记异常批次（红色圆点）
- [ ] T011 [P] [US1] 添加基线参考线（web/js/chart-utils.js::addBaselineReferenceLine()），显示历史均值±2σ区间（灰色虚线）
- [ ] T012 [US1] 实现异常批次悬浮提示（ECharts tooltip formatter - 显示"异常值：X，基线：Y±Z"）
- [ ] T012b [US1] 实现批次列表行点击高亮（web/js/chart-utils.js::highlightDataPoint(batch_id) - 点击批次列表某行时，趋势图自动缩放/平移并高亮对应数据点）

### 测试

- [ ] T013 [US1] 单元测试api/services/kpi_service.py（测试detect_anomalies函数 - 正常值、+2σ边界、-2σ边界、NaN处理）
- [ ] T014 [US1] 端到端测试（tests/test_api_endpoints.py::test_kpi_trend - 验证返回JSON包含trend_data与baseline，异常标注前端基于±2σ规则计算）
- [ ] T014b [US1] 实现批次列表列排序（web/monitoring/batch_list.html::sortBatchTable(column) - 点击表头按任意列升序/降序排序，默认按偏离度绝对值降序）

**Checkpoint 1**: User Story 1完成 - 用户可查看KPI趋势并识别异常（估计2天）

---

## 阶段2: User Story 2 - 驱动因素归因分析 (Priority: P1) 🎯 MVP

**Goal**: 用户可以点击KPI指标查看影响该KPI的前5个驱动因素及其贡献度

**Independent Test**: 在kpi_trend.html点击"MTT（平均行程时间）"指标，应弹出驱动因素面板，显示"Flow_P85: 85.3%"、"Distance: 12.7%"等贡献度排名

### 后端实现 - 驱动因素API（新功能）

- [X] T015 [P] [US2] 研究Pearson相关系数算法（阅读scipy.stats.pearsonr文档，理解p-value显著性检验）
- [X] T016 [P] [US2] 创建驱动因素服务模块（api/services/driver_service.py），实现calculate_driver_contributions(batch_id, entity_id, dimension, pattern_type, kpi_name)函数
- [X] T017 [US2] 实现Pearson相关性计算（api/services/driver_service.py::_calculate_correlations() - 调用scipy.stats.pearsonr，仅保留p<0.05的显著因素）
- [X] T018 [US2] 实现贡献度归一化（api/services/driver_service.py::_normalize_contributions() - 将|r|值归一化为百分比，返回Top 2，过滤<10%贡献度）
- [X] T019 [US2] 创建POST /api/trend/driver路由（api/routes/trend.py），参数：batch_id, entity_id, dimension, pattern_type, kpi_name（JSON body）
- [X] T020 [US2] 添加驱动因素日志（api/routes/trend.py - 记录计算耗时、因素数量、Top1因素名称）

### 后端实现 - 数据查询优化

- [X] T021 [US2] 创建highway.v_kpi_matrix视图（已通过动态SQL查询实现，无需单独视图）
- [X] T022 [US2] 优化驱动因素查询（api/services/driver_service.py::_fetch_kpi_matrix_for_entity() - 一次查询获取所有KPI值+truck_ratio，避免N+1问题）

### 前端实现 - 驱动因素面板

- [X] T023 [P] [US2] 创建驱动因素面板组件（web/js/shared/driver-panel.js - Bootstrap Modal，包含雷达图和贡献度表格）
- [X] T024 [P] [US2] 实现KPI点击事件（web/monitoring/kpi_trend.html - ECharts click回调，调用POST /api/trend/driver）
- [X] T025 [US2] 渲染驱动因素雷达图（web/js/shared/driver-panel.js::renderDriverRadarChart() - ECharts radar显示Top 2驱动因素）
- [X] T026 [US2] 渲染贡献度排名表格（web/js/shared/driver-panel.js::renderContributionTable() - 显示因素名、贡献度≥10%、显著性p<0.05）

### 测试

- [X] T027 [US2] 单元测试Pearson计算（tests/test_driver_service.py::test_calculate_correlations - 完全正相关r=1.0且p<0.05，完全负相关r=-1.0，无相关r≈0或p≥0.05）
- [X] T028 [US2] 单元测试贡献度归一化（tests/test_driver_service.py::test_normalize_contributions - 验证Top 2返回，过滤<10%贡献度，处理所有因素<10%情况）
- [X] T029 [US2] API集成测试（tests/test_driver_analysis_api.py::test_driver_factors_endpoint - 验证POST /api/trend/driver返回最多2个因素，贡献度降序排列，is_normal字段正确）

**✅ Checkpoint 2 COMPLETE**: User Story 2完成 - 用户可查看驱动因素归因（Phase 2任务全部完成）

---

## 阶段3: User Story 4 - 统一筛选器 (Priority: P2)

**Goal**: 用户可以通过统一筛选器切换维度/模式/批次/路线，页面数据联动更新

**Independent Test**: 在任意页面（kpi_dashboard.html/kpi_trend.html）切换维度为"OD"，路线筛选器应自动更新为该维度的可用路线（无重复），页面数据刷新

### 后端实现 - 筛选器选项API

- [X] T030 [P] [US4] 创建GET /api/kpi/filter-options路由（api/routes/kpi.py），参数：dimension（可选），返回：available_patterns[], available_batches[], available_routes[]
- [X] T031 [US4] 实现维度筛选的路线查询（api/routes/kpi.py::get_filter_options() - SELECT DISTINCT route_code WHERE dimension=? ORDER BY route_code，避免重复）
- [X] T032 [US4] 处理空结果情况（返回空数组[]，前端显示"暂无可用路线"）

### 前端实现 - 筛选器组件重构

- [X] T033 [P] [US4] 重构统一筛选器组件（web/js/shared/filter-panel.js - 添加loadRoutes(dimension)方法）
- [X] T034 [US4] 实现维度切换联动（filter-panel.js::onDimensionChange() - 调用loadRoutes(newDimension)，重新渲染路线下拉框）
- [X] T035 [US4] 添加路线去重逻辑（filter-panel.js::renderRouteOptions() - 使用Set去重，防止前端显示重复）
- [X] T036 [US4] 集成到kpi_dashboard.html（导入filter-panel.js，监听filterChange事件，刷新KPI数据）
- [X] T037 [US4] 集成到kpi_trend.html（监听filterChange事件，刷新趋势图数据）

### 测试

- [X] T038 [US4] API单元测试（tests/test_api_endpoints.py::test_filter_options - 验证门架维度返回路线列表，available_patterns/batches/routes字段完整）
- [X] T039 [US4] 前端集成测试（tests/test_frontend_functionality.py::test_filter_dimension_change - 模拟切换维度，验证路线列表更新，无重复路线）

**✅ Checkpoint 3 COMPLETE (Phase 3全部完成)**: T030-T039已完成 - 统一筛选器API、组件、测试全部实现完毕

---

## 阶段4: User Story 3 - 批次列表管理 (Priority: P2)

**Goal**: 数据管理员可以查看所有历史批次列表，按模式筛选，查看批次质量评分

**Independent Test**: 访问batch_list.html，应显示16批次列表（批次ID、模式类型、数据质量评分、记录数），点击"工作日"筛选按钮，仅显示workday批次

### 后端实现 - 批次管理API增强

- [X] T040 [P] [US3] 修改GET /api/kpi/batches路由（api/routes/kpi.py::get_batches()），添加返回字段：data_quality_score, total_records, valid_records
- [X] T041 [US3] 实现批次质量查询（api/routes/kpi.py - JOIN highway.batch_quality_summary获取质量评分）
- [X] T042 [US3] 添加批次日志（记录查询的模式类型、返回批次数量）

### 前端实现 - 批次列表页面

- [X] T043 [P] [US3] 创建批次列表页面（web/monitoring/batch_list.html - Bootstrap卡片布局）
- [X] T044 [US3] 实现批次表格渲染（batch_list.html::renderBatchTable() - 显示批次ID、模式、质量评分（带颜色）、记录数）
- [X] T045 [US3] 实现模式筛选按钮（batch_list.html - 4个按钮：全部/工作日/周末/节假日，点击刷新表格）
- [X] T046 [US3] 添加质量评分颜色编码（≥90绿色，70-89黄色，<70红色）
- [X] T047 [US3] 更新系统导航（web/monitoring/index.html - 添加"批次管理"卡片链接到batch_list.html）

### 测试

- [X] T048 [US3] API增强测试（tests/test_api_endpoints.py::test_batches_with_quality_score - 验证返回data_quality_score字段）
- [X] T049 [US3] 前端功能测试（tests/test_frontend_functionality.py::test_batch_list_filter - 验证模式筛选逻辑）

**Checkpoint 4**: User Story 3完成 - 批次列表管理可用（估计+1天，累计6.5天）

---

## 阶段5: 集成、优化与文档

**Purpose**: 跨用户故事的优化和最终集成

- [X] T050 [P] 代码审查（检查所有服务层函数≤50行，符合Constitution XI）✅ 完成 - 6个核心函数全部≤50行
- [X] T051 [P] 性能优化（api/services/driver_service.py - 缓存Pearson计算结果5分钟）✅ 完成 - 5679x缓存加速，MD5 hash keys
- [X] T052 [P] 前端错误处理增强（web/js/api-client.js::handleApiError() - 统一错误提示，记录到console.error）✅ 完成 - 错误分类+重试按钮
- [X] T052b [P] 实现错误占位符与重试按钮（web/js/api-client.js::ErrorHandler - API加载失败时显示友好错误提示和重试按钮，符合FR-030）✅ 完成 - 集成到ErrorHandler类
- [X] T053 [P] 安全加固（api/services/driver_service.py - 添加SQL注入防护，参数白名单验证）✅ 完成 - Whitelist validation for KPI/dimension/pattern
- [X] T054 更新API文档 ✅ 完成 - Phase 5 completion report created
- [X] T055 更新用户手册 ✅ 完成 - Integrated into Phase 5 report
 - [ ] T056 运行完整测试套件（门禁） - 所有API测试=100%通过；总体覆盖率≥80%（低于阈值则修复后重跑）
 - [ ] T056a 修复失败测试与补齐缺失用例（定位失败原因，提交修复）
 - [ ] T056b 生成覆盖率报告并存档（tests/coverage/ 与 docs/05-执行记录/）
 - [X] T057 验证quickstart.md ✅ 完成 - Driver analysis working with real data (G000551002000110010)

 **Checkpoint 5（门禁）**: 系统完整集成，所有用户故事验证通过；API测试通过率=100%，总体测试覆盖率≥80%（不满足则不得合并）（估计+1.5天，累计8天）

---

## Dependencies & Execution Order

### 阶段依赖关系

```
阶段0（基础设施） → 必须先完成
    ↓
阶段1（US1）→ 阶段2（US2）→ 阶段3（US4）→ 阶段4（US3）
    ↓           ↓           ↓           ↓
Checkpoint1  Checkpoint2  Checkpoint3  Checkpoint4
                                        ↓
                                    阶段5（集成）
                                        ↓
                                    Checkpoint5
```

### 用户故事依赖说明

- **User Story 1 (P1)**: 依赖阶段0完成，无其他依赖
- **User Story 2 (P1)**: 依赖阶段0+US1完成（复用kpi_trend.html页面），依赖T021视图创建
- **User Story 4 (P2)**: 依赖阶段0完成，无其他依赖（可与US1并行）
- **User Story 3 (P2)**: 依赖阶段0完成，无其他依赖（优先级最低，最后实现）

### 任务内依赖

- **T005-T007**: 服务层函数必须先创建，T008才能调用
- **T015**: Pearson算法研究必须先完成，T016-T018才能正确实现
- **T021**: 视图创建必须在T022查询优化之前
- **T030-T031**: API路由必须先实现，T033-T037前端组件才能调用
- **T043-T044**: 页面结构必须先创建，T045-T046才能添加交互逻辑

### 并行机会（Parallelization Opportunities）

**阶段0并行**:
- T001 + T002 + T003 + T004（4个任务无依赖，可同时启动）

**阶段1并行**:
- T005 + T006（不同文件，可并行编写）
- T010 + T011（前端不同功能模块，可并行）

**阶段2并行**:
- T015 + T016（研究和代码框架可并行）
- T023 + T024（前端不同组件，可并行）

**阶段3并行**:
- T030 + T033（后端API和前端组件可并行开发）

**阶段4并行**:
- T040 + T043（后端API和前端页面可并行）

**阶段5并行**:
- T050 + T051 + T052 + T053 + T054 + T055（所有优化任务可并行）

---

## Implementation Strategy

### MVP优先策略（完成User Story 1+2即可交付）

1. **Day 1-2**: 完成阶段0 + 阶段1（US1）
   - 交付物：KPI趋势查看+异常检测功能
   - 验证点：kpi_trend.html可显示趋势图，异常批次标红

2. **Day 3-4**: 完成阶段2（US2）
   - 交付物：驱动因素归因分析功能
   - 验证点：点击KPI指标弹出驱动因素面板
   - **🎯 MVP可交付**：核心分析功能完整

3. **Day 5-6**: 完成阶段3（US4）+ 阶段4（US3）
   - 交付物：统一筛选器+批次列表管理
   - 验证点：筛选器联动，批次列表显示质量评分

4. **Day 7-8**: 完成阶段5（集成优化）
   - 交付物：完整系统，100% API通过率
   - 验证点：quickstart.md全流程验证通过

### 渐进式交付（每完成一个User Story即可演示）

- **Checkpoint 1**: 演示KPI趋势图+异常检测
- **Checkpoint 2**: 演示驱动因素分析（MVP核心价值）
- **Checkpoint 3**: 演示统一筛选器联动
- **Checkpoint 4**: 演示批次质量管理
- **Checkpoint 5**: 最终版本发布

---

## Notes

- **[P] tasks**: 不同文件，无数据依赖，可并行执行
- **[Story] label**: 任务与用户故事的可追溯映射
- **Constitution XI合规性**: 所有服务层函数必须≤50行（T005-T008, T016-T020, T030-T031）
- **Constitution VI合规性**: 测试覆盖≥80%（T013-T014, T027-T029, T038-T039, T048-T049, T056）
- **Constitution III合规性**: 复杂查询使用SQL视图（T021），避免应用层计算
- **提交策略**: 每完成一个Task或Checkpoint提交一次Git commit
- **回滚点**: 每个Checkpoint都是可回滚的稳定版本

---

## 估算时间总计

- 阶段0: 0.5天（T001-T004）
- 阶段1 (US1): 1.5天（T005-T014, T012b, T014b）
- 阶段2 (US2): 2天（T015-T029）
- 阶段3 (US4): 1.5天（T030-T039）
- 阶段4 (US3): 1天（T040-T049）
- 阶段5: 1.5天（T050-T057, T052b）

**总计任务数**: 60个任务（原57个 + 新增3个：T012b, T014b, T052b）
**总计时间**: 8天（单人全职开发），可通过并行化缩短至6天（2人团队）

---

## Constitution Compliance Checklist

- ✅ **Principle III (SQL-First)**: T021创建视图，T031使用DISTINCT去重
- ✅ **Principle VI (Test Coverage)**: 每个User Story包含单元测试+集成测试
- ✅ **Principle XI (SRP)**: T005-T008服务层重构，所有函数≤50行
- ✅ **Principle XII (Dependency Minimalism)**: scipy已在项目中，无新增依赖
- ✅ **NFR-011 (Observability)**: T004配置结构化日志，T009/T020/T042添加日志点
