# Feature Specification: Enhanced Multi-Dimensional Entity Filter for KPI Trend Page

**Feature Branch**: `004-kpi`
**Created**: 2025-10-15
**Status**: Draft
**Input**: User description: "优化kpi趋势页顶层筛选器,为不同类别的实体进行多维筛选,保证所筛选的实体能有数据展示趋势分析等功能"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Data-Aware Entity Filtering (Priority: P1)

**Scenario**: As a highway operations analyst, I need to select entities for trend analysis that actually have KPI data available, so that I don't encounter empty charts or "no data" messages after making my selections.

**Why this priority**: This is the core value proposition - preventing users from selecting entities with no data. Without this, users waste time making selections that lead to empty results, creating frustration and reducing system trust.

**Independent Test**: Can be fully tested by loading the KPI trend page, selecting dimension/pattern/KPI filters, and verifying that the entity dropdown only shows entities with available data. Success is measured by: (1) entity list populates correctly, (2) selecting any entity loads a trend chart, (3) no "no data" errors occur.

**Acceptance Scenarios**:

1. **Given** user selects dimension="gantry", pattern="workday", kpi="speed_mean", **When** entity dropdown loads, **Then** only entities with speed_mean data for workday pattern are shown, and entity count displays (e.g., "选择实体... (共246个)")

2. **Given** user changes dimension from "gantry" to "od", **When** KPI dropdown updates, **Then** only OD-applicable KPIs are shown (mtt_mean, flow_mean, etc.), speed-related KPIs are hidden, and entity list refreshes to show only OD pairs

3. **Given** user applies route filter (e.g., route_code="G4202"), **When** entity list refreshes, **Then** only entities belonging to G4202 route are shown, and count updates to reflect filtered results (e.g., "共58个")

4. **Given** user selects an entity from the filtered list, **When** trend chart loads, **Then** chart displays 16 batches of historical data without showing "no data" error

5. **Given** no entities match the current filter combination, **When** entity dropdown loads, **Then** placeholder shows "暂无符合条件的实体 (0个)" and chart area displays helpful message suggesting filter adjustments

---

### User Story 2 - Cascading Filter Intelligence (Priority: P2)

**Scenario**: As a user navigating complex filtering options, I need filters to cascade intelligently (dimension → KPI applicability → entity availability → data validation), so that I only see valid options at each step and understand why certain options are unavailable.

**Why this priority**: Intelligent cascading prevents user confusion and reduces trial-and-error. Users should never be able to select invalid combinations, and should understand the relationships between filter dimensions.

**Independent Test**: Can be tested by systematically changing each filter and verifying dependent filters update correctly. Success criteria: (1) KPI dropdown updates based on dimension, (2) entity list updates based on all upstream filters, (3) disabled/hidden options have clear visual indicators, (4) filter counts update in real-time.

**Acceptance Scenarios**:

1. **Given** user is on dimension="gantry", **When** user switches to dimension="od", **Then** KPI dropdown removes speed-related options (speed_mean, free_flow_speed, congestion_hours) and adds time-related options (mtt_mean, tt50, tt85, tt95)

2. **Given** user has route filter active (route_code="G4202"), **When** user switches dimension, **Then** route filter persists, entity list refreshes to show only G4202 entities in the new dimension, and count updates accordingly

3. **Given** user applies multiple filters (dimension + pattern + route + direction), **When** any upstream filter changes, **Then** entity list rebuilds using intersection of all active filters, and count shows cumulative filtering effect

4. **Given** filters result in zero entities, **When** entity dropdown displays empty state, **Then** user sees clear message: "当前筛选条件下无可用实体。建议：(1) 移除路线筛选，(2) 更换时间模式"

---

### User Story 3 - Real-Time Filter Feedback (Priority: P2)

**Scenario**: As a user exploring data with multiple filter combinations, I need immediate visual feedback on filter impacts (entity counts, data availability indicators), so that I can quickly assess whether my filter selections will yield meaningful analysis results.

**Why this priority**: Real-time feedback reduces time-to-insight by showing users the impact of their filter choices before they commit. This prevents dead-end exploration paths and builds confidence in the filtering system.

**Independent Test**: Can be tested by changing filters and measuring response time for count updates and entity list refreshes. Success metrics: (1) counts update within 500ms, (2) entity list loads within 1 second, (3) loading indicators show during async operations, (4) error states display helpful recovery suggestions.

**Acceptance Scenarios**:

1. **Given** user is changing filter selections, **When** entity list is loading, **Then** dropdown shows loading indicator ("加载中...") and disables selection until data arrives

2. **Given** user hovers over entity count badge, **When** tooltip displays, **Then** tooltip shows breakdown: "总实体: 246个, 有数据: 228个, 覆盖率: 92.7%"

3. **Given** user applies route filter, **When** entity count updates, **Then** count animates from old value to new value (visual transition) and displays change indicator: "246 → 58 (-188)"

4. **Given** API request fails, **When** entity list cannot load, **Then** dropdown shows error state with retry button: "加载失败 (网络错误) [重试按钮]"

5. **Given** user selects "全部路线" (clear route filter), **When** entity list refreshes, **Then** count returns to full dimension count, and chart updates to show aggregate trend

6. **Given** user knows new batch data is available, **When** user clicks refresh button, **Then** system bypasses cache, reloads entity list with fresh data, displays loading indicator during reload, and updates entity count upon completion

---

### User Story 4 - Advanced Multi-Attribute Filtering (Priority: P3)

**Scenario**: As a power user analyzing specific highway segments, I need to combine multiple attribute filters (route + direction + demonstration segment) simultaneously, so that I can narrow down to precise entity subsets for targeted analysis.

**Why this priority**: Advanced filtering enables expert users to perform granular analysis on specific highway configurations. This is a power feature that doesn't block basic usage but significantly enhances analytical capabilities for experienced analysts.

**Independent Test**: Can be tested by applying 3+ filter combinations and verifying entity list correctly applies all filters using logical AND. Success criteria: (1) all filters apply simultaneously, (2) entity list shows intersection of all filters, (3) filters can be individually removed, (4) "reset all filters" button clears all selections at once.

**Acceptance Scenarios**:

1. **Given** user applies route="G4202", direction="上行", demonstration_id=1, **When** entity list loads, **Then** only entities matching ALL three criteria are shown (e.g., "共12个")

2. **Given** user has multiple filters active, **When** user clicks "重置筛选" button, **Then** all filter dropdowns return to default values ("全部路线", "全部方向"), entity list shows full dimension count

3. **Given** user applies filters that result in 1-3 entities, **When** chart loads, **Then** system shows "小样本提醒": "当前仅3个实体, 趋势分析可能不具代表性"

4. **Given** user applies OD-specific filters (od_type="gantry"), **When** dimension changes to non-OD, **Then** OD-specific filters are hidden/cleared, and user sees notification: "已清除OD类型筛选（不适用于当前维度）"

---

### Edge Cases

- **What happens when user rapidly changes filters before previous API request completes?** System should cancel pending requests (AbortController), show latest filter state, and prevent race conditions where stale data overwrites fresh results.

- **What happens when backend data changes mid-session (new batch arrives)?** System shows refresh indicator in header ("新数据可用 [刷新]"), preserves current filter state, and reloads entity list after user confirms refresh.

- **What happens when entity has partial data (only some batches)?** Entity still appears in filtered list, but chart shows partial data with visual indicator: "该实体仅有12个批次数据（缺失4个批次）"

- **What happens when user bookmarks URL with filters?** System should encode all filter states in URL query parameters, restore full filter state on page load, and validate filter values against available options.

- **What happens when database query times out for entity list?** System shows timeout error with fallback option: "加载超时 (>10s). [查看全部实体] [重试]", and logs error details for debugging.

- **What happens when user applies filters that are valid but have no data overlap?** System differentiates between "no entities match filters" (user error) vs "entities exist but have no KPI data" (data quality issue), showing appropriate guidance for each case.

## Requirements *(mandatory)*

### Functional Requirements

#### FR-001: Dynamic Entity List Based on Data Availability
- **FR-001.1**: System MUST query `/api/kpi/entities` endpoint with current filter parameters (dimension, pattern_type, route_code, direction, od_type) to retrieve only entities that have KPI data in `highway.batch_kpi_summary` table (all authenticated users have equal access to all entities)
- **FR-001.2**: Entity dropdown MUST display real-time count in placeholder text (e.g., "选择实体... (共246个)")
- **FR-001.3**: System MUST join static dimension tables (dim.point_gantry, dim.point_toll_square, taz_demonstration_mapping) with KPI summary table to ensure only data-backed entities are shown
- **FR-001.4**: Empty entity list MUST display user-friendly message with actionable suggestions based on filter combination

#### FR-002: KPI Applicability Matrix Enforcement
- **FR-002.1**: System MUST enforce KPI applicability rules based on dimension type:
  - Gantry: speed_mean, speed_std, free_flow_speed, speed_volatility_index, flow_mean, flow_p85, flow_p95, capacity_utilization, congestion_hours
  - TollSquare (on/off): flow_mean, flow_p85, flow_p95, capacity_utilization
  - OD: mtt_mean, mtt_std, tt50, tt85, tt95, flow_mean, flow_p85, flow_p95, capacity_utilization
- **FR-002.2**: KPI dropdown MUST update immediately when dimension changes, hiding inapplicable KPIs and selecting first valid KPI as default
- **FR-002.3**: System MUST validate KPI-dimension combination before allowing entity list query

#### FR-003: Cascading Filter Dependencies
- **FR-003.1**: Route filter changes MUST trigger entity list refresh while preserving other filter selections
- **FR-003.2**: Direction filter MUST be visible only for applicable dimensions (gantry: 上行/下行, tollsquare: entrance/exit/bidir, od: hidden)
- **FR-003.3**: Dimension changes MUST clear dimension-specific filters (e.g., od_type filter cleared when switching from OD to gantry)
- **FR-003.4**: Pattern changes MUST refresh entity list to reflect pattern-specific data availability

#### FR-004: Multi-Attribute Filter Combination
- **FR-004.1**: System MUST support simultaneous application of: dimension, pattern, KPI, route, direction, demonstration_id, od_type filters
- **FR-004.2**: Entity list query MUST apply all active filters using logical AND operation
- **FR-004.3**: Each filter removal MUST independently refresh entity list without affecting other filters
- **FR-004.4**: System MUST provide "重置全部筛选" button to clear all filters and return to default state (dimension=gantry, pattern=workday, 全部路线, 全部方向)

#### FR-005: Real-Time Filter Feedback
- **FR-005.1**: Entity count MUST update within 500ms (p95) of filter change completion
- **FR-005.2**: Entity dropdown MUST show loading state during API requests
- **FR-005.3**: System MUST display error states with specific error messages and retry options when API requests fail
- **FR-005.4**: Filter changes MUST show visual transition effects (e.g., count animation, list fade-in) to indicate data refresh

#### FR-006: Data Validation and Error Handling
- **FR-006.1**: System MUST validate that selected entity has data before loading trend chart
- **FR-006.2**: If entity has partial data (missing batches), system MUST display data coverage indicator in chart header
- **FR-006.3**: System MUST handle race conditions by cancelling stale API requests when new filter changes occur
- **FR-006.4**: System MUST distinguish between "no matching entities" (filter issue) vs "entities exist but no data" (data quality issue) error states

#### FR-007: URL State Persistence
- **FR-007.1**: System MUST encode all filter states in URL query parameters: dimension, pattern_type, kpi_name, entity_id, route_code, direction, demonstration_id, od_type
- **FR-007.2**: System MUST restore full filter state from URL on page load
- **FR-007.3**: System MUST validate restored filter values against current available options and show validation warnings if mismatches occur
- **FR-007.4**: URL updates MUST use `history.replaceState()` to avoid polluting browser history with every filter change

#### FR-008: Filter Option Availability
- **FR-008.1**: System MUST query `/api/kpi/filter-options` endpoint to retrieve available routes, directions, demonstrations for current dimension
- **FR-008.2**: Route dropdown MUST display: route_code, route_name, demonstration info (e.g., "G4202 - 成都绕城 (示范路线1)")
- **FR-008.3**: Empty filter options MUST show placeholder: "暂无可用路线" instead of empty dropdown
- **FR-008.4**: Filter options MUST refresh when dimension changes to show dimension-specific options

#### FR-009: Cache Management and Data Freshness
- **FR-009.1**: System MUST provide manual refresh button (icon) in filter panel to bypass cache and force-reload entity list and filter options
- **FR-009.2**: Refresh button MUST display loading indicator during reload and update entity count upon completion
- **FR-009.3**: System MUST cache entity lists and filter options for up to 5 minutes for automatic requests (normal filter changes)
- **FR-009.4**: Manual refresh requests MUST include cache-busting parameter (e.g., timestamp) to ensure fresh data retrieval from backend

### Key Entities *(include if feature involves data)*

- **Entity Filter State**: Represents the current filtering configuration including dimension, pattern_type, kpi_name, route_code, direction, demonstration_id, od_type. Persisted in URL query parameters and used to query backend APIs.

- **Filtered Entity**: Entity (gantry/tollsquare/od) that passes all active filter criteria and has verified KPI data availability. Contains entity_id, name, route_code, route_name, section_code, dimension-specific attributes (gantry_pos_desc, direction, od_type).

- **KPI Applicability Rule**: Defines which KPI metrics are valid for which dimension types. Drives dynamic KPI dropdown population and validation logic. Based on static matrix defined in CLAUDE.md documentation.

- **Filter Option Set**: Available values for route, direction, demonstration filters for current dimension. Retrieved from `/api/kpi/filter-options` endpoint and updated when dimension changes.

- **Entity Data Availability**: Boolean indicator of whether an entity has KPI data for current filter combination (dimension + pattern_type + kpi_name). Determined by existence of records in `highway.batch_kpi_summary` table.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users encounter "no data" errors less than 2% of the time after selecting an entity from the filtered list (measured via structured logging and metrics dashboard)

- **SC-002**: Entity list loads and displays within 1 second for 95% of filter changes (measured via performance.now() timing)

- **SC-003**: Entity count displayed in dropdown matches actual number of entities with available data 100% of the time (zero false positives)

- **SC-004**: Users can apply 3+ simultaneous filters and receive correct entity list intersection without errors

- **SC-005**: Filter state persists correctly in URL, allowing users to bookmark and share filtered views with 100% state restoration accuracy

- **SC-006**: KPI dropdown automatically updates within 100ms of dimension change, showing only applicable KPIs for new dimension

- **SC-007**: System handles rapid filter changes (5+ changes within 2 seconds) without race conditions or displaying stale data

- **SC-008**: Error recovery success rate of 90%+ when users click retry after API failures (measured via retry → success conversion rate)

- **SC-009**: Users complete typical filtering workflow (dimension → KPI → route → entity selection) in under 15 seconds on average

- **SC-010**: Filter reset button returns all filters to default state and reloads full entity list within 1 second

## Clarifications

### Session 2025-10-15

- Q: Should entity filtering respect user permissions, or is data access universally available to all authenticated users? → A: Uniform access - All authenticated users can filter and view all entities equally
- Q: What observability capabilities are needed for production monitoring of filter performance and error tracking? → A: Full observability stack - Structured logging (JSON), metrics dashboard (Grafana/Prometheus), distributed tracing, error tracking service (Sentry)
- Q: Should users have a manual refresh capability to bypass cache and fetch fresh entity lists? → A: Manual refresh button - Users can click refresh icon to bypass cache and force-reload entity list

## Assumptions *(optional)*

1. **Backend API Availability**: `/api/kpi/entities` and `/api/kpi/filter-options` endpoints are available and return data within 2 seconds under normal load

2. **Data Consistency**: Entities returned by `/api/kpi/entities` endpoint have corresponding KPI data in `highway.batch_kpi_summary` table (no orphaned entity references)

3. **Browser Capabilities**: Users access the system via modern browsers supporting ES6+ JavaScript, fetch API, and URLSearchParams

4. **Network Reliability**: Users have stable network connections with <200ms latency to backend API server

5. **Dimension Stability**: The four dimension types (gantry, tollsquare_on, tollsquare_off, od) remain stable and do not require dynamic discovery

6. **KPI Applicability Matrix**: The mapping between dimensions and applicable KPIs (documented in CLAUDE.md) remains consistent across releases

7. **Data Freshness**: Entity lists and filter options can be cached for up to 5 minutes without significantly impacting user experience (batch data updates occur less frequently)

8. **User Expertise**: Users understand basic highway topology concepts (routes, directions, sections) and do not require extensive tooltips for domain terminology

9. **Single User Session**: Filter state is session-specific and does not need to persist across browser sessions (beyond URL bookmarking)

10. **Maximum Entity Count**: Total entity count per dimension does not exceed 5000, allowing client-side filtering without performance degradation

## Dependencies *(optional)*

1. **Backend API Endpoints**:
   - `/api/kpi/entities` - must support filter parameters: dimension, pattern_type, route_code, direction, demonstration_id, od_type
   - `/api/kpi/filter-options` - must return available routes, directions, demonstrations for given dimension
   - `/api/kpi/trend` - must accept entity_id from filtered list and return trend data

2. **Database Schema**:
   - `highway.batch_kpi_summary` - must have indexed columns: dimension, pattern_type, entity_id for performant filtering queries
   - `dim.point_gantry`, `dim.point_toll_square`, `taz_demonstration_mapping` - must maintain foreign key consistency with entity_id values

3. **Frontend Components**:
   - Existing KPI trend page structure ([web/monitoring/kpi_trend.html](web/monitoring/kpi_trend.html))
   - API client library ([web/js/api-client.js](web/js/api-client.js)) with `getEntities()` and `getFilterOptions()` methods
   - Chart.js/ECharts library for trend visualization

4. **Documentation**:
   - KPI Applicability Matrix documented in [CLAUDE.md](CLAUDE.md) - used as source of truth for dimension-KPI relationships
   - API endpoint specifications (referenced in implementation)

## Out of Scope *(optional)*

1. **Advanced Analytics**: Predictive filtering suggestions ("users who filtered by G4202 also viewed..."), AI-powered filter recommendations

2. **Saved Filter Presets**: User-defined filter templates, named filter combinations saved to backend

3. **Collaborative Filtering**: Sharing filter states across multiple users in real-time, team-based filter workspaces

4. **Offline Mode**: Caching entity lists for offline analysis, service worker implementation for offline filtering

5. **Mobile-Optimized Filters**: Responsive mobile UI for filter controls (current scope is desktop-first)

6. **Filter Performance Optimization**: Backend pagination for entity lists exceeding 5000 entities, server-side filtering for massive datasets

7. **Custom Filter Logic**: User-defined filter expressions (e.g., "route_code IN ['G4202', 'G4201'] AND data_completeness > 0.9")

8. **Filter Analytics**: Tracking which filter combinations are most commonly used, heat maps of filter usage patterns

9. **Multi-Entity Comparison**: Selecting multiple entities simultaneously from filtered list for side-by-side trend comparison

10. **Export Filtered Results**: Downloading filtered entity lists as CSV/Excel, exporting filter configurations as JSON

11. **Full Observability Stack** (Planned for v0.8.2 or v0.9.0):
    - Structured JSON logging with centralized log aggregation (e.g., ELK stack, CloudWatch Logs)
    - Real-time performance metrics collection (Prometheus/compatible metrics endpoint)
    - Error tracking and alerting service integration (Sentry frontend + backend SDKs)
    - Metrics dashboard with real-time visualization (Grafana or similar)
    - Distributed tracing for multi-service request correlation
    - **MVP Approach (v0.8.1)**: Uses basic browser console logging (`console.log`, `console.error`, `performance.now()`) for development and manual performance validation during testing. Success criteria SC-001 (<2% error rate), SC-002 (p95 <1s load time), and SC-008 (90% retry success rate) are measured manually during QA phase through test case execution and result aggregation.
