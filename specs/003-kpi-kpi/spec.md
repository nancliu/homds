# Feature Specification: KPI Dashboard Improvements

**Feature Branch**: `003-kpi-kpi`
**Created**: 2025-10-14
**Status**: Draft
**Input**: User description: "kpi 总览页面删除kpi筛选；对比批次应能正确加载所有有数据的批次,标明当前批次和上一批次；点击某一指标卡片，能正确将参数带到趋势分析页面，分析该指标平均值的趋势(实体选择列表显示平均值或留空）"

## Clarifications

### Session 2025-10-14

- Q: How should the percentage change be calculated and displayed when comparing KPI metrics between batches? → A: Percentage Change = ((Current - Comparison) / Comparison) × 100
- Q: How should positive and negative percentage changes be visually distinguished in the UI? → A: Use semantic color coding based on KPI type: Speed metrics (speed_mean, free_flow_speed) - increase is positive (green ↑), decrease is negative (red ↓); Travel time metrics (MTT, avg_duration) - decrease is positive (green ↓), increase is negative (red ↑); Flow metrics (flow_mean, flow_p85, flow_p95) - changes are neutral (gray, no directional color coding)

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Remove KPI Filter from Dashboard (Priority: P1)

As a system user, I want the KPI dashboard to always show all available KPI metrics for each dimension, without having to manually select which KPI to display. This ensures I get a comprehensive overview of all system performance indicators at a glance.

**Why this priority**: This is the foundation improvement. The current KPI filter on the dashboard reduces visibility by hiding metrics, which defeats the purpose of an overview dashboard. Removing this filter immediately improves user experience.

**Independent Test**: Can be fully tested by loading the KPI dashboard page (kpi_dashboard.html) and verifying that:
- No KPI filter dropdown appears in the UI
- All applicable KPI metrics for each dimension (gantry, tollsquare_on, tollsquare_off, od) are displayed simultaneously
- Delivers full KPI visibility without requiring user interaction

**Acceptance Scenarios**:

1. **Given** the KPI dashboard page is loaded, **When** the user views the page header and filter area, **Then** no KPI filter dropdown should be visible
2. **Given** the dashboard displays a dimension card (e.g., "门架" gantry), **When** the user views the metrics in the card, **Then** all 9 applicable KPI metrics should be displayed simultaneously (speed_mean, free_flow_speed, speed_std, flow_mean, flow_p85, flow_p95, capacity_utilization, congestion_hours, speed_volatility_index)
3. **Given** the dashboard displays multiple dimension cards, **When** the user switches pattern type (workday/weekend/holiday), **Then** all cards continue to show all their applicable KPIs without filtering

---

### User Story 2 - Enhanced Batch Comparison with Full Batch List (Priority: P1)

As a system user, I want to compare the current KPI values against any historical batch, not just the previous one. I need to clearly see which batch is current and which is the immediate predecessor, so I can quickly select meaningful comparisons.

**Why this priority**: This enables temporal analysis, which is critical for identifying trends and anomalies. Without full batch access, users cannot perform comprehensive historical comparisons. This is a core analytical capability.

**Independent Test**: Can be fully tested by:
- Loading the KPI dashboard with a valid pattern_type (e.g., workday)
- Verifying the comparison batch dropdown shows all available batches for that pattern
- Selecting different batches and confirming comparison values update correctly
- Delivers historical comparison capability independently of other features

**Acceptance Scenarios**:

1. **Given** the KPI dashboard page is loaded with pattern_type "workday", **When** the user opens the "对比批次" (comparison batch) dropdown, **Then** all batches with data for the "workday" pattern should be listed in descending order (newest to oldest)
2. **Given** the batch dropdown is populated, **When** the user views the batch list, **Then** the current batch should be labeled clearly (e.g., "20250922_20250928 (当前批次)") and the previous batch should be labeled (e.g., "20250915_20250921 (上一批次)")
3. **Given** the user selects a comparison batch from the dropdown, **When** the selection is made, **Then** all dimension cards should display comparison values and percentage changes for each KPI metric
4. **Given** a comparison batch is selected, **When** the user switches pattern type (e.g., from "workday" to "weekend"), **Then** the batch dropdown should reload with batches available for the new pattern type
5. **Given** no comparison batch is selected (dropdown shows "选择对比批次"), **When** viewing the KPI cards, **Then** no comparison values or change percentages should be displayed
6. **Given** a comparison batch is selected and percentage changes are displayed, **When** the user views a speed metric (e.g., speed_mean) with a +12% change, **Then** the percentage should be displayed in green with an upward arrow (↑); **When** viewing a travel time metric (e.g., MTT) with a -8% change, **Then** it should be displayed in green with a downward arrow (↓); **When** viewing a flow metric (e.g., flow_p85) with any percentage change, **Then** it should be displayed in neutral gray without directional color coding

---

### User Story 3 - KPI Card Click-through to Trend Analysis (Priority: P2)

As a system user, I want to click on any individual KPI metric card within a dimension card to drill down into the detailed trend analysis for that specific KPI. The trend page should automatically load showing the average trend for all entities in that dimension, without requiring me to manually select an entity first.

**Why this priority**: This provides seamless navigation from overview to detailed analysis, enabling users to investigate specific KPIs without losing context. While less critical than data visibility (P1), it significantly improves analytical workflow.

**Independent Test**: Can be fully tested by:
- Clicking on a specific KPI metric card (e.g., "平均速度" in the gantry dimension card)
- Verifying the trend analysis page opens with correct URL parameters (dimension, pattern_type, kpi_name)
- Confirming the entity selector shows "平均值" or is left empty (showing aggregate trend)
- Delivers drill-down navigation independently of other dashboard features

**Acceptance Scenarios**:

1. **Given** a dimension card displays multiple KPI metrics, **When** the user clicks on an individual KPI metric (e.g., "平均速度 speed_mean"), **Then** the trend analysis page (kpi_trend.html) should open in a new browser tab
2. **Given** the user clicked on a specific KPI metric, **When** the trend analysis page loads, **Then** the URL should include parameters: `dimension=[dimension]&pattern_type=[current_pattern]&kpi_name=[clicked_kpi]`
3. **Given** the trend analysis page loads from a KPI card click, **When** the page initializes, **Then** the entity selector should display "平均值" (average value) or be left empty, and the trend chart should show the aggregated trend across all entities in that dimension
4. **Given** the trend analysis page is showing aggregate trend, **When** the user manually selects a specific entity from the entity selector dropdown, **Then** the chart should update to show that entity's individual trend

---

### Edge Cases

- What happens when a user selects a comparison batch that has no data for a specific dimension (e.g., only 3 dimensions have data instead of 4)? **Expected**: The dimension card should display "N/A" or "-" for missing comparison values, and no change percentage should be shown.
- What happens when a user clicks on a KPI card for an OD dimension, but there are over 3000 OD pairs to aggregate? **Expected**: The system should aggregate trends across all OD pairs and display a representative average trend, with the entity selector showing "平均值 (3000+ entities)" or similar indication.
- What happens when the API returns an empty batch list for a specific pattern_type (e.g., holiday_nofree has no historical data)? **Expected**: The comparison batch dropdown should show "暂无可用批次" (no batches available) and be disabled.
- What happens when the current batch API call fails? **Expected**: The dashboard should display an error message "加载批次信息失败" but still show the current KPI data without comparison features.
- What happens when a user clicks on a KPI metric card before the dashboard data has fully loaded? **Expected**: The click should be ignored or show a loading indicator, preventing navigation with incomplete parameters.
- What happens when calculating percentage change if the comparison batch value is zero (e.g., a new route with no historical data)? **Expected**: The system should display "N/A" or "∞" for the percentage change instead of attempting division by zero.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The KPI dashboard page MUST NOT display a KPI filter dropdown in the user interface
- **FR-002**: The KPI dashboard page MUST display all applicable KPI metrics simultaneously for each dimension card, without requiring user selection to show/hide specific KPIs
- **FR-003**: The comparison batch dropdown MUST load and display all available batches for the current pattern_type by calling the `/api/kpi/batches?pattern_type={pattern}` endpoint
- **FR-004**: The comparison batch dropdown MUST label the current batch with "(当前批次)" and the previous batch (immediate predecessor) with "(上一批次)"
- **FR-005**: When a user selects a comparison batch, the system MUST fetch comparison data by calling `/api/kpi/dashboard?pattern_type={pattern}&batch_id={comparison_batch_id}` and display comparison values and percentage changes (calculated as: ((Current - Comparison) / Comparison) × 100) for each KPI metric
- **FR-006**: When a user switches pattern_type (workday/weekend/holiday_free/holiday_nofree), the system MUST reload the comparison batch dropdown with batches applicable to the new pattern
- **FR-007**: Each individual KPI metric within a dimension card MUST be clickable and navigate to the trend analysis page (kpi_trend.html) in a new browser tab
- **FR-008**: When a KPI metric is clicked, the system MUST construct a URL with parameters: `dimension={dimension}&pattern_type={pattern}&kpi_name={kpi_name}`
- **FR-009**: When the trend analysis page loads from a KPI card click (with dimension, pattern_type, kpi_name but no entity_id), the entity selector MUST display "平均值" (average) or remain empty, and the system MUST load aggregated trend data across all entities in that dimension
- **FR-010**: The trend analysis page MUST support displaying aggregate trends by accepting requests with dimension, pattern_type, and kpi_name parameters but without entity_id parameter
- **FR-011**: When no comparison batch is selected, the system MUST display KPI values without comparison data (no percentage changes or comparison values shown)
- **FR-012**: When comparison data is unavailable for a specific dimension, the system MUST display "N/A" or "-" for missing comparison values
- **FR-013**: The system MUST apply semantic color coding to percentage changes based on KPI type: (a) Speed metrics (speed_mean, free_flow_speed, speed_p50, speed_p85) - increases displayed in green with ↑ icon, decreases in red with ↓ icon; (b) Travel time metrics (MTT, avg_duration, PTI, TTI) - decreases displayed in green with ↓ icon, increases in red with ↑ icon; (c) Flow metrics (flow_mean, flow_p50, flow_p85, flow_p95) and capacity metrics - changes displayed in neutral gray without directional color coding

### Key Entities *(include if feature involves data)*

- **Batch**: Represents a time period batch with data (e.g., "20250922_20250928"), includes batch_id, date range, pattern_type availability, and temporal ordering (current, previous, historical)
- **Dimension Card**: Represents a dimension grouping (gantry, tollsquare_on, tollsquare_off, od) with its associated KPI metrics, entity count, and comparison data
- **KPI Metric**: Represents an individual performance indicator (e.g., speed_mean, flow_p85) with current value, unit, optional comparison value, percentage change, and semantic directionality (speed metrics: higher is better; travel time metrics: lower is better; flow metrics: neutral)
- **Aggregate Trend**: Represents the average KPI trend across all entities within a dimension, calculated by averaging values across entity_ids for each batch

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Users can view all applicable KPI metrics for each dimension simultaneously, without needing to interact with any filter controls (testable by loading dashboard and counting visible metrics per dimension)
- **SC-002**: Users can select from a complete list of all available historical batches for comparison (at least 16 batches for the workday pattern as per project context), with clear labels identifying current and previous batches
- **SC-003**: Users can drill down from any KPI metric to its detailed trend analysis in under 3 clicks (1 click on metric card, page loads with correct context)
- **SC-004**: When comparison batch is selected, all dimension cards display comparison values and percentage changes within 2 seconds of selection
- **SC-005**: The trend analysis page correctly displays aggregate trends when accessed from KPI card clicks, with entity selector showing "平均值" or empty state
- **SC-006**: Users successfully complete the workflow: "view dashboard → select comparison batch → identify anomaly → click specific KPI → analyze trend" without encountering errors or missing context

## Assumptions

- The backend API endpoint `/api/kpi/batches?pattern_type={pattern}` exists and returns a complete list of batch IDs with data availability information
- The backend API endpoint `/api/kpi/dashboard?pattern_type={pattern}` can accept an optional `batch_id` parameter to fetch historical batch data for comparison
- The backend API can handle trend requests with dimension, pattern_type, and kpi_name parameters but without entity_id, returning aggregated trend data
- The current batch ID is identifiable from the API response (either explicitly marked or determinable as the most recent batch by date)
- The previous batch is defined as the immediate predecessor in chronological order for the same pattern_type
- All batches returned by the API have at least partial data for one or more dimensions (no completely empty batches)
- Click events on individual KPI metric elements can be distinguished from clicks on the parent dimension card
- The trend analysis page (kpi_trend.html) already supports URL parameter initialization for dimension, pattern_type, and kpi_name
- When entity_id is not provided to the trend API, the backend calculates aggregate trends by averaging KPI values across all entity_ids for each batch
