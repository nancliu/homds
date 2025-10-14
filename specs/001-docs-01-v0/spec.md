# Feature Specification: KPI趋势分析与驱动因素归因系统

**Feature Branch**: `001-docs-01-v0`
**Created**: 2025-10-13
**Last Updated**: 2025-10-13
**Status**: ✅ **Implemented** (Core functionality complete)
**Input**: User description: "需要根据docs\01-项目方案\v0.8.0升级方案-历史批次KPI分析与趋势监测系统.md、docs\01-项目方案\趋势分析开发计划.md和docs\01-项目方案\趋势分析页面设计方案.md完成趋势分析功能的开发和测试"

## Implementation Status

✅ **Frontend**: [web/monitoring/kpi_trend.html](../../web/monitoring/kpi_trend.html) - Implemented
✅ **Backend API**: `/api/kpi/trend` in [api/routes/kpi.py](../../api/routes/kpi.py) - Implemented (lines 1078-1263)
⚠️ **Partial**: Driver analysis API (`/api/trend/driver`) - Not yet implemented
✅ **Validation**: Specification validated against implementation

**Implemented Features**:
- ✅ 16批次历史趋势折线图 (User Story 1 - P1)
- ✅ URL参数解析 (entity_id, dimension, pattern_type, kpi_name)
- ✅ 基线统计查询 (historical_baseline表)
- ✅ KPI值格式化与单位显示
- ✅ 异常点标注逻辑 (前端实现)
- ✅ **多维度筛选器** (User Story 4 - P2) - **完整实现**
  - ✅ 维度筛选器 (4种维度: 门架/收费广场入口/收费广场出口/OD)
  - ✅ 模式筛选器 (4种模式: 工作日/周末/节假日免费/节假日收费)
  - ✅ KPI筛选器 (根据维度动态更新适用KPI)
  - ✅ 路线筛选器 (支持"全部路线"和具体路线筛选)
  - ✅ 方向筛选器 (支持"全部方向"/上行/下行)
  - ✅ 实体选择器 (显示实体数量统计,支持路线/方向联动筛选)
- ✅ 筛选器联动逻辑 (维度切换自动更新KPI选项,路线/方向切换更新实体列表)
- ✅ 响应式布局

**Pending Features**:
- ⚠️ 驱动因素分析API (User Story 2 - P1) - 需要实现 `/api/trend/driver`
- ⚠️ 批次列表底部表格 (User Story 3 - P2) - 前端部分实现,需完善排序/筛选
- ⚠️ 异常批次列表API (`/api/kpi/alerts`) - 未实现

## Clarifications

### Session 2025-10-13

- Q: 当多个驱动因素同时存在时,应该如何排序并返回给用户? → A: 按贡献度百分比降序,Top 2驱动因素

### Session 2025-10-14

- Q: Should the system emit structured logs and metrics for operational monitoring? → A: Basic observability - log API errors (4xx/5xx), page load times, and failed data loads to browser console with structured format
- Q: How should the system calculate each driver factor's contribution percentage when multiple factors influence a KPI anomaly? → A: Correlation-based - Calculate Pearson correlation between each factor and KPI deviation, normalize to percentages

## User Scenarios & Testing *(mandatory)*

### User Story 1 - 单指标历史趋势查看与异常识别 (Priority: P1)

作为高速公路运营管理人员,我需要查看单个KPI指标的历史趋势(最近16批次),以便识别异常批次并判断运行状态是否正常。

**Why this priority**: 这是趋势分析系统的核心功能,提供最基本的时序监测能力。无此功能,用户无法进行趋势分析。

**Independent Test**: 可通过访问趋势分析页面(携带kpi_name/dimension/pattern_type/entity_id参数),验证是否显示包含16批次数据的趋势图、基线参考线和异常点标注。

**Acceptance Scenarios**:

1. **Given** 用户在KPI总览页面点击某个KPI卡片, **When** 页面跳转到趋势分析页, **Then** 系统应显示该KPI的16批次历史趋势折线图,包含基线均值虚线和±2σ阈值带
2. **Given** 趋势图已加载, **When** 某个批次的KPI值超出±2σ阈值, **Then** 该数据点应标注为红色实心圆(critical等级)或橙色实心圆(warning等级)
3. **Given** 用户悬浮在任意数据点上, **When** 鼠标停留, **Then** 应显示该批次的详细信息(批次ID、KPI值、偏离度、预警等级)
4. **Given** 历史数据不足6批次, **When** 页面加载, **Then** 应显示警告提示"基线数据不足,建议等待更多批次"

---

### User Story 2 - 异常批次驱动因素分析 (Priority: P1)

作为高速公路运营管理人员,我需要点击异常批次后查看驱动因素分析(货车比例、流量变化等),以便快速定位问题根源。

**Why this priority**: 驱动因素归因是趋势分析的核心价值,帮助用户理解"为什么异常"而不仅仅是"发生了异常"。

**Independent Test**: 可通过点击趋势图上的任意异常点,验证右侧面板是否加载并显示驱动因素分析结果(主要驱动因素、贡献度百分比、证据文本)。

**Acceptance Scenarios**:

1. **Given** 用户在趋势图上看到一个critical等级的异常点, **When** 点击该点, **Then** 右侧驱动因素分析区域应显示加载动画,随后展示主要驱动因素(如"货车比例上升至28.5%,贡献度45.2%")
2. **Given** 驱动因素分析已加载, **When** 用户查看结果, **Then** 应至少显示1-2个主要驱动因素,每个因素包含贡献度百分比和证据文本
3. **Given** 用户点击普通批次(非异常), **When** 驱动因素加载, **Then** 应显示"该批次运行正常,无显著驱动因素"
4. **Given** 驱动因素API加载失败, **When** 超时(5秒), **Then** 应显示友好错误提示"驱动因素分析暂不可用",但不影响趋势图显示

---

### User Story 3 - 批次列表交互与快速定位 (Priority: P2)

作为高速公路运营管理人员,我需要在底部批次列表中查看所有异常批次并支持排序/筛选,以便快速定位最严重的问题批次。

**Why this priority**: 提升用户操作效率,支持"自下而上"的数据探索模式(从列表到图表)。

**Independent Test**: 可通过点击底部批次列表的任意行,验证趋势图是否自动定位并高亮对应批次的数据点。

**Acceptance Scenarios**:

1. **Given** 底部批次列表已加载, **When** 用户点击"偏离度"列标题, **Then** 列表应按偏离度绝对值降序排序,最异常的批次排在最前
2. **Given** 用户点击列表中某一行, **When** 点击事件触发, **Then** 趋势图应自动缩放/平移使对应数据点可见,并高亮该点(放大尺寸)
3. **Given** 列表显示TOP 20批次, **When** 用户点击"加载更多"按钮, **Then** 应加载并显示剩余的异常批次
4. **Given** 用户选择筛选条件"仅显示Critical", **When** 筛选应用, **Then** 列表应仅显示预警等级为critical的批次

---

### User Story 4 - 多维度筛选器与灵活分析 (Priority: P2)

作为高速公路运营管理人员,我需要通过顶部筛选器快速切换维度、模式、KPI、路线、方向和实体,以便灵活进行多维度趋势对比分析。

**Why this priority**: 统一筛选器是趋势分析的核心交互入口,支持用户无需返回总览页即可进行跨维度、跨实体、跨模式的灵活探索。

**Independent Test**: 可通过依次切换顶部5个筛选器(维度/模式/KPI/路线/实体),验证每次切换后页面是否正确重新加载对应的趋势数据,且URL参数同步更新。

**Acceptance Scenarios**:

1. **Given** 用户在查看门架维度的速度趋势, **When** 切换维度筛选器从"门架"到"OD", **Then** KPI筛选器应自动更新为OD维度适用的指标(如MTT/TT85),路线筛选器应重新加载并仅显示OD维度下有数据的路线(无重复),实体列表应切换为OD对列表,并清空当前实体选择
2. **Given** 用户选择了某个门架实体, **When** 切换模式筛选器从"工作日"到"周末", **Then** 趋势图应重新加载该实体在周末模式下的历史数据,基线和阈值带应更新为周末模式的统计值
3. **Given** 用户在门架维度下, **When** 切换KPI筛选器从"平均速度"到"流量P85", **Then** 趋势图Y轴单位应从"km/h"变为"veh/h",图表应显示流量P85的历史趋势
4. **Given** 用户在门架维度下, **When** 选择路线筛选器为"G4202", **Then** 实体列表应仅显示G4202路线上的门架,实体选择器提示文本应更新为"选择实体... (共N个)"
5. **Given** 用户选择了路线和方向筛选, **When** 方向筛选器选择"上行", **Then** 实体列表应仅显示G4202上行方向的门架
6. **Given** 用户在实体列表中选择新实体, **When** 选择事件触发, **Then** URL参数entity_id应更新,页面应重新加载该实体的趋势数据,保持其他筛选条件不变
7. **Given** 新选择的实体无历史数据, **When** 页面加载, **Then** 应显示"该实体暂无历史数据"提示,并提供切换其他实体或返回总览页的按钮

---

### Edge Cases

- **URL参数缺失或非法**: 如果kpi_name、dimension、pattern_type参数缺失或值非法,系统应显示参数错误提示并提供返回总览页按钮;entity_id缺失时,应显示实体选择器
- **历史批次不足**: 如果某实体的历史数据少于6批次,基线统计不可靠,应显示警告"基线数据不足",并仅显示趋势线而不显示阈值带
- **API超时或失败**: 如果趋势数据API超时(>5秒)或返回错误,应显示错误占位符和重试按钮;驱动因素API失败不应影响其他区域显示
- **无异常批次**: 如果所有批次均在正常范围内(|z-score| ≤ 1.5),底部列表应显示"该实体近期运行稳定,无异常批次"
- **基线数据缺失**: 如果historical_baseline表中无该实体的基线数据,应仅显示趋势折线,隐藏基线虚线和阈值带,并提示"基线计算中"
- **大数据量渲染**: 如果趋势数据点超过50个(未来扩展批次数量时),ECharts应启用数据采样避免卡顿
- **移动端适配**: 在屏幕宽度<768px时,左右布局应自动切换为垂直堆叠(主图表→右侧面板→底部列表)
- **维度切换后路线列表为空**: 如果切换到某个维度后该维度下无任何路线有数据,路线筛选器应显示"暂无可用路线"并禁用实体选择器
- **路线列表重复数据**: 如果后端API返回重复的路线代码,前端MUST去重后再显示,确保路线列表中每个路线仅出现一次

## Requirements *(mandatory)*

### Functional Requirements

**数据查询与展示**:

- **FR-001**: 系统MUST支持通过URL参数(kpi_name, dimension, pattern_type, entity_id)查询单个KPI指标的历史趋势数据
- **FR-002**: 系统MUST显示最近16批次的历史趋势折线图,X轴为批次ID(时间顺序),Y轴为KPI数值
- **FR-003**: 系统MUST在趋势图上叠加显示基线均值虚线(灰色)和±2σ阈值带(半透明红色)
- **FR-004**: 系统MUST根据z-score自动标注异常点:|z|>2.0为critical(红色实心圆12px),1.5<|z|≤2.0为warning(橙色实心圆10px),|z|≤1.5为normal(蓝色空心圆6px)

**基线统计与阈值计算**:

- **FR-005**: 系统MUST从historical_baseline表查询基线统计信息(baseline_mean, baseline_std, upper_threshold, lower_threshold)
- **FR-006**: 系统MUST计算每个批次的偏离度(deviation_pct = (kpi_value - baseline_mean) / baseline_mean * 100)和z-score((kpi_value - baseline_mean) / baseline_std)
- **FR-007**: 如果基线数据缺失或历史批次少于6个,系统MUST显示警告提示并降级为纯趋势展示(不显示阈值带)

**驱动因素分析**:

- **FR-008**: 用户点击趋势图上的任意数据点后,系统MUST异步加载该批次的驱动因素分析(调用POST /api/trend/driver)
- **FR-009**: 驱动因素分析MUST按贡献度百分比降序显示Top 2驱动因素,每个因素包含:因素名称、贡献度百分比、证据文本。贡献度计算方法:对每个候选驱动因素计算其与KPI偏离值的Pearson相关系数(使用scipy.stats.pearsonr),仅保留统计显著性p<0.05的因素,取相关系数绝对值后归一化为百分比(例如:truck_ratio相关系数r=0.6且p<0.05,flow_change相关系数r=0.4且p<0.05,则贡献度分别为60%和40%)。候选驱动因素数据源:truck_ratio(来自highway.truck_impact_analysis表)、flow_p85_change、avg_speed_change(来自highway.batch_kpi_summary表)。贡献度≤10%的因素不显示;如果所有因素贡献度均<10%,显示"该批次运行正常,无显著驱动因素"
- **FR-010**: 驱动因素加载失败或超时(5秒)时,系统MUST显示友好错误提示,但不影响其他区域显示

**批次列表与交互**:

- **FR-011**: 系统MUST在底部显示异常批次列表(默认TOP 20),包含列:批次ID、KPI值、基线值、偏离度、z-score、预警等级
- **FR-012**: 批次列表MUST支持按任意列排序,默认按偏离度绝对值降序
- **FR-013**: 用户点击批次列表某一行时,系统MUST高亮趋势图对应数据点并自动缩放/平移使其可见
- **FR-014**: 批次列表MUST支持按预警等级筛选(All/Critical/Warning/Normal)

**多维度筛选器**:

- **FR-015**: 系统MUST在顶部提供6个筛选器:维度(dimension)、模式(pattern_type)、KPI指标(kpi_name)、路线(route_code)、方向(direction)、实体(entity_id)
- **FR-016**: 维度筛选器MUST支持4种维度:门架(gantry)、收费广场入口(tollsquare_on)、收费广场出口(tollsquare_off)、OD(od)
- **FR-017**: 模式筛选器MUST支持4种模式:工作日(workday)、周末(weekend)、节假日免费(holiday_free)、节假日收费(holiday_nofree)
- **FR-018**: KPI筛选器MUST根据当前维度动态显示适用的KPI指标(如门架支持速度类,OD支持时间类)
- **FR-019**: 路线筛选器MUST调用GET /api/kpi/filter-options获取可用路线列表,支持"全部路线"选项。路线列表MUST根据当前选择的维度(dimension)动态过滤,仅显示该维度下存在数据的路线。每个路线在列表中MUST恰好出现一次(无重复),后端查询MUST使用SELECT DISTINCT确保唯一性
- **FR-020**: 方向筛选器MUST支持上行/下行方向筛选,支持"全部方向"选项
- **FR-021**: 实体选择器MUST调用GET /api/kpi/entities获取当前筛选条件(维度/路线/方向)下的实体列表,显示实体数量统计"选择实体... (共N个)"
- **FR-022**: 用户切换维度筛选器时,系统MUST自动更新KPI筛选器选项,重新加载路线列表(仅显示该维度下有数据的路线),清空当前实体选择,重新加载实体列表
- **FR-023**: 用户切换模式/KPI/实体筛选器时,系统MUST更新URL参数并重新加载趋势数据
- **FR-024**: 用户切换路线/方向筛选器时,系统MUST重新加载实体列表并清空当前实体选择

**响应式布局与兼容性**:

- **FR-025**: 页面MUST支持响应式布局:屏幕宽度≥768px时左右布局(主图表65%,右侧面板35%),<768px时垂直堆叠
- **FR-026**: 系统MUST在Chrome 90+、Firefox 88+、Safari 14+、Edge 90+浏览器上正常工作
- **FR-027**: 页面MUST在1920×1080及1366×768分辨率下布局不错乱

**错误处理与边界条件**:

- **FR-028**: 如果必填参数(kpi_name/dimension/pattern_type)缺失,系统MUST显示参数错误提示和返回总览页按钮
- **FR-029**: 如果entity_id对应的实体无历史数据,系统MUST显示"该实体暂无历史数据"并提供切换实体或返回按钮
- **FR-030**: 如果趋势数据API加载失败,系统MUST显示错误占位符和重试按钮
- **FR-031**: 系统MUST对所有数值按指标类型格式化:速度(km/h,2位小数)、流量(veh/h,2位小数)、时间(分钟,2位小数)、百分比(%,1位小数)

### Key Entities *(include if feature involves data)*

**核心术语区分**（避免混淆）:

| 术语 | 英文 | 含义 | 格式示例 |
|------|------|------|---------|
| **实体ID** | entity_id | 分析对象的唯一标识符 | 门架:`G000551001000110010`, OD对:`G000551001000110010_G000551005001520010`, 收费广场:`G4202-YLKS` |
| **批次ID** | batch_id | 时间窗口标识符（周批次） | `20250922_20250928`, `20250915_20250921` |

**数据实体**:

- **Batch (批次)**: 代表一周时间窗口的数据聚合单元,包含batch_id(格式:YYYYMMDD_YYYYMMDD)、KPI值、数据完整性、样本数量
- **Entity (实体)**: 分析对象,根据维度不同包括:门架ID(gantry)、收费广场代码(tollsquare_on/off)、OD对ID(od)
- **KPI Indicator (KPI指标)**: 包含kpi_name(如speed_mean, flow_p85, mtt_mean)、kpi_value(数值)、kpi_unit(单位)、指标类型(时间/速度/流量/拥堵)
- **Baseline (基线)**: 历史批次的统计基准,包含baseline_mean(均值)、baseline_std(标准差)、upper_threshold(上阈值μ+2σ)、lower_threshold(下阈值μ-2σ)、batch_count(参与计算的批次数)
- **Alert (预警)**: 异常批次标识,包含alert_level(critical/warning/normal)、deviation_value(偏离值)、deviation_sigma(z-score)、alert_message(预警消息)
- **Driver Factor (驱动因素)**: 异常批次的归因分析,包含driver_factor(因素名称,如truck_ratio_increase)、contribution_pct(贡献度百分比,通过Pearson相关系数归一化计算)、evidence(证据文本)

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 用户能在2秒内从KPI总览页跳转到趋势分析页并看到完整加载的趋势图(包含16批次数据、基线和阈值带)
- **SC-002**: 系统能准确识别并标注异常批次,预警等级判断准确率100%(基于z-score阈值:|z|>2.0为critical,1.5<|z|≤2.0为warning)
- **SC-003**: 用户点击异常点后,驱动因素分析在1秒内完成加载并显示(API响应时间<1秒)
- **SC-004**: 批次列表交互响应时间<500ms(点击行到图表高亮完成)
- **SC-005**: 实体切换功能完成时间<1秒(从选择新实体到页面重新加载完成)
- **SC-006**: 系统能在Chrome/Firefox/Safari/Edge浏览器上稳定运行,兼容性测试通过率100%
- **SC-007**: 趋势图渲染性能达标:16批次数据渲染时间<500ms,图表交互(缩放/平移)帧率≥30fps
- **SC-008**: 错误降级策略生效:驱动因素加载失败不影响趋势图显示,趋势数据失败时提供重试入口
- **SC-009**: 移动端适配良好:在屏幕宽度<768px时自动切换垂直布局,用户能正常浏览所有功能
- **SC-010**: 数据格式化准确率100%:所有KPI指标按正确单位和精度显示(速度km/h 2位小数,流量veh/h 2位小数,时间分钟2位小数)

## Assumptions *(optional)*

- **A-001**: highway.batch_kpi_summary表已包含至少16批次的历史数据(2025-W24至2025-W39),且数据质量符合要求
- **A-002**: highway.historical_baseline表已计算并存储所有实体的基线统计信息(baseline_mean, baseline_std, thresholds)
- **A-003**: 驱动因素分析API(POST /api/trend/driver)已实现并返回符合规范的JSON结构(端点标准化为POST /api/trend/driver,统一命名规范)
- **A-004**: 前端可使用ECharts 5.x库进行图表渲染,无需额外安装其他可视化库
- **A-005**: 用户从KPI总览页跳转时携带的URL参数格式正确且值有效(kpi_name/dimension/pattern_type在枚举范围内)
- **A-006**: 数据库查询性能满足要求:单次趋势数据查询(16批次)响应时间<500ms
- **A-007**: 浏览器支持ES6语法和Fetch API,无需polyfill(目标浏览器版本:Chrome 90+, Firefox 88+, Safari 14+, Edge 90+)
- **A-008**: 实体数量在合理范围内(门架228个,收费广场14个,OD对Top-3000),实体选择器性能不成为瓶颈
- **A-009**: 基线计算使用标准统计方法(均值、标准差、±2σ阈值),无需复杂的时序模型
- **A-010**: 趋势分析页面仅支持单个KPI深度分析,不支持多KPI同屏对比(多KPI对比功能列为后续迭代Phase 1.5)
- **A-011**: 基线计算至少需要6个历史批次,因为需要最少5个自由度(n-1)来可靠计算标准差,符合统计学基本要求
- **A-012**: Pearson相关性显著性阈值设为p<0.05,符合统计学标准实践,用于过滤不显著的驱动因素

## Dependencies *(optional)*

- **D-001**: 依赖v0.8.0批次分析系统已完成,highway.batch_kpi_summary和highway.historical_baseline表已创建并填充数据
- **D-002**: 依赖Flask后端API框架已搭建,api/routes/kpi.py已存在且支持扩展新端点
- **D-003**: 依赖前端KPI总览页(kpi_dashboard.html)已实现,可提供正确的跳转参数
- **D-004**: 依赖数据库已安装PostgreSQL 15+ with PostGIS 3.x,且highway schema已初始化
- **D-005**: 依赖ECharts 5.x CDN或本地库可访问(用于折线图渲染)
- **D-006**: 依赖Bootstrap 5.3和Font Awesome 6.4已加载(用于页面布局和图标)

## Out of Scope *(optional)*

- **OS-001**: 多KPI对比功能(在同一趋势图上叠加显示2-3个KPI) - 列为Phase 1.5迭代
- **OS-002**: 趋势预测功能(基于历史数据预测未来2批次趋势) - 列为Phase 1.5迭代
- **OS-003**: 导出功能(导出趋势图为PNG/PDF,导出数据为CSV/Excel) - 列为Phase 1.5迭代
- **OS-004**: 相关性分析(分析当前KPI与其他KPI的相关系数) - 列为Phase 2高级分析
- **OS-005**: 周模式叠加(在趋势图上叠加周模式热力图) - 列为Phase 2高级分析
- **OS-006**: 异常模式自动识别(识别周期性异常、突发异常等模式) - 列为Phase 2高级分析
- **OS-007**: 天气影响分析(雨天/雪天对KPI的影响量化) - 待天气数据源接入后考虑
- **OS-008**: 实时数据流分析(当前版本仅支持周批次粒度,不支持实时5分钟粒度监测)

## Constraints *(optional)*

- **C-001**: 性能约束:趋势图渲染时间必须<500ms,页面首屏加载时间必须<2秒,API响应时间必须<1秒
- **C-002**: 数据量约束:趋势图最多显示16批次数据点,批次列表默认显示TOP 20异常批次(可扩展加载)
- **C-003**: 浏览器兼容性约束:必须支持Chrome 90+, Firefox 88+, Safari 14+, Edge 90+,不支持IE11
- **C-004**: 分辨率约束:最佳显示分辨率1920×1080,最低支持1366×768,移动端<768px自动切换垂直布局
- **C-005**: 数据库查询约束:单次查询必须在500ms内完成,避免使用全表扫描(必须使用索引)
- **C-006**: 安全约束:所有API端点必须验证参数合法性(kpi_name/dimension/pattern_type在白名单内),防止SQL注入
- **C-007**: 缓存策略约束:前端缓存趋势数据2分钟,后端API缓存热点查询5分钟,避免重复查询
- **C-008**: 错误超时约束:驱动因素分析API超时设置为5秒,超时后自动降级显示"分析暂不可用"
- **C-009**: 基线可靠性约束:基线计算至少需要6个历史批次,少于6批次时显示警告提示
- **C-010**: 开发时间约束:后端开发1.5天,前端开发2天,集成测试0.5天,总计4天完成

## Non-Functional Requirements *(optional)*

- **NFR-001 性能**: 页面首屏加载时间<2秒,趋势图渲染<500ms,API响应<1秒,批次列表交互<500ms
- **NFR-002 可用性**: 系统正常运行时间≥99%,API可用性≥99.5%
- **NFR-003 可维护性**: 前端代码模块化,API端点遵循RESTful规范,数据库查询使用预编译语句
- **NFR-004 可测试性**: 所有API端点提供自动化测试用例,前端交互提供端到端测试
- **NFR-005 错误处理**: 所有错误场景提供友好提示和重试/降级方案,用户不应看到原始错误堆栈
- **NFR-006 数据一致性**: 趋势数据与数据库实时同步,缓存过期后自动刷新
- **NFR-007 用户体验**: 视觉风格与KPI总览页保持一致,颜色编码符合用户认知习惯(红橙绿),交互响应及时无卡顿
- **NFR-008 安全性**: URL参数必须验证和过滤,防止XSS/SQL注入攻击
- **NFR-009 可扩展性**: 设计支持未来扩展至32批次数据,支持新增KPI指标类型
- **NFR-010 兼容性**: 支持主流浏览器最新3个版本,响应式设计支持桌面端和移动端
- **NFR-011 可观测性**: 系统MUST在浏览器控制台输出结构化日志,包含API错误(4xx/5xx状态码及错误消息)、页面加载时间(从URL跳转到完整渲染完成的耗时)、数据加载失败事件(趋势数据/驱动因素/批次列表加载失败时的错误详情)。日志格式应包含时间戳、日志级别(ERROR/WARN/INFO)、组件名称、事件描述

## Risks *(optional)*

### 技术风险

- **R-001 (高)**: highway.kpi_trend_alert表数据不完整导致异常批次列表为空 - **应对**: 降级到纯趋势展示,异常点基于阈值实时计算
- **R-002 (中)**: 驱动因素分析API性能慢导致用户等待时间长 - **应对**: 增加加载动画,设置5秒超时自动降级
- **R-003 (低)**: ECharts图表在大数据量时性能问题 - **应对**: 限制最大数据点数量为50,启用数据采样

### 数据风险

- **R-004 (中)**: 历史批次数据不足(<6批次)导致基线不可靠 - **应对**: 显示警告提示,建议等待更多数据
- **R-005 (中)**: 某些维度缺少基线数据 - **应对**: 仅显示趋势线,提示"基线计算中"
- **R-006 (高)**: 实体ID不存在或拼写错误 - **应对**: 参数验证,提示选择有效实体

### 用户体验风险

- **R-007 (高)**: 从总览页跳转参数丢失导致无法定位到正确实体 - **应对**: URL参数验证,缺失时提供选择器
- **R-008 (中)**: 移动端显示不佳 - **应对**: 响应式布局,小屏幕自动堆叠
- **R-009 (低)**: 颜色编码不直观 - **应对**: 遵循行业标准(红橙绿),添加图例

## Related Documents *(optional)*

- [v0.8.0升级方案-历史批次KPI分析与趋势监测系统.md](../../docs/01-项目方案/v0.8.0升级方案-历史批次KPI分析与趋势监测系统.md) - 系统整体架构和KPI指标体系设计
- [趋势分析开发计划.md](../../docs/01-项目方案/趋势分析开发计划.md) - 开发任务分解和时间估算
- [趋势分析页面设计方案.md](../../docs/01-项目方案/趋势分析页面设计方案.md) - 页面布局、交互逻辑和API接口详细设计
- [highway_schema数据说明.md](../../docs/02-数据说明/highway_schema数据说明.md) - 数据库表结构和字段说明
- [CLAUDE.md](../../CLAUDE.md) - 项目整体架构和开发规范
- [.specify/memory/constitution.md](../../.specify/memory/constitution.md) - 项目宪法和代码审查标准(v1.4.0)
