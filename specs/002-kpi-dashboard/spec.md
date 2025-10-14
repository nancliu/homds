# Feature Specification: Remove Unnecessary Filter Panel from KPI Dashboard

**Feature Branch**: `002-kpi-dashboard`
**Created**: 2025-10-14
**Status**: Draft
**Input**: User description: "kpi dashboard 不需要用筛选器吧,请检查"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - View All-Dimensions KPI Overview Without Filter Clutter (Priority: P1)

As a highway operations manager, I want to see KPI metrics for all four dimensions (gantry, tollsquare_on, tollsquare_off, OD) simultaneously on a single dashboard page, without needing to switch between dimensions using a filter panel.

**Why this priority**: This is P1 because the KPI dashboard's core value is providing a comprehensive overview of all dimensions at once. The FilterPanel component adds unnecessary UI clutter and misleads users into thinking they need to switch dimensions, when the page is specifically designed for multi-dimension comparison.

**Independent Test**: Can be fully tested by loading the KPI dashboard page and verifying that:
1. All four dimension cards are visible simultaneously
2. The FilterPanel component is not rendered
3. The existing pattern toggle buttons work correctly
4. The batch comparison selector works correctly

**Acceptance Scenarios**:

1. **Given** the user navigates to kpi_dashboard.html, **When** the page loads, **Then** all four dimension cards (门架, 收费广场入口, 收费广场出口, OD对) are displayed simultaneously in a grid layout
2. **Given** the dashboard is loaded, **When** the user looks at the top of the page, **Then** only the pattern toggle buttons (workday/weekend/holiday_free/holiday_nofree) are visible, and no dimension filter dropdown is shown
3. **Given** the user selects a different pattern (e.g., weekend), **When** the pattern changes, **Then** all four dimension cards refresh with the new pattern data simultaneously
4. **Given** the user selects a comparison batch, **When** the batch selector changes, **Then** all dimension cards show comparison data (previous vs. current) without requiring dimension filtering

---

### User Story 2 - Use Correct Filter Panel Only on Single-Dimension Pages (Priority: P2)

As a system user, I want the unified FilterPanel to appear only on pages where I need to switch between dimensions (like KPI trend analysis or data quality pages), not on overview dashboards that show all dimensions simultaneously.

**Why this priority**: This is P2 because it ensures the FilterPanel is used appropriately across the application. While less critical than P1, it prevents future confusion about when to use the filter panel component.

**Independent Test**: Can be tested by reviewing all monitoring pages and verifying:
1. kpi_dashboard.html does NOT import or use FilterPanel
2. kpi_trend.html, data_quality.html, and other single-dimension pages DO use FilterPanel
3. Documentation clearly states when to use FilterPanel vs. page-specific controls

**Acceptance Scenarios**:

1. **Given** a developer reviews kpi_dashboard.html, **When** they search for "filter-panel", **Then** no references to FilterPanel component are found (no import, no div with id="filter-panel")
2. **Given** a developer reviews kpi_trend.html, **When** they check the imports, **Then** the FilterPanel component is imported and used because that page shows one dimension at a time
3. **Given** the documentation is updated, **When** a developer reads the guidelines, **Then** clear criteria exist for when to use FilterPanel (single-dimension pages) vs. page-specific controls (multi-dimension overview pages)

---

### Edge Cases

- What happens when the user has the KPI dashboard open and the batch comparison data fails to load? (Expected: The dashboard should show only current batch data without comparison metrics, and display an error message in the info bar)
- What happens if no KPI data exists for a specific pattern type (e.g., holiday_nofree)? (Expected: The dashboard should display "暂无数据" for all dimension cards but still show the pattern toggle buttons)
- What happens when the API returns data for only some dimensions (e.g., gantry and OD, but not tollsquare)? (Expected: The dashboard should display cards only for dimensions with data, not empty placeholder cards)

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: KPI dashboard page MUST display all four dimensions (gantry, tollsquare_on, tollsquare_off, od) simultaneously in a card grid layout
- **FR-002**: KPI dashboard page MUST NOT import or render the FilterPanel component (filter-panel.js)
- **FR-003**: KPI dashboard page MUST retain its existing pattern toggle buttons for switching between workday/weekend/holiday patterns
- **FR-004**: KPI dashboard page MUST retain its existing batch comparison selector for comparing current batch against historical batches
- **FR-005**: KPI dashboard page MUST retain its existing KPI filter dropdown for filtering specific KPI metrics
- **FR-006**: System MUST document clear guidelines for when to use FilterPanel component (single-dimension pages) vs. page-specific controls (multi-dimension pages)
- **FR-007**: Other monitoring pages (kpi_trend.html, data_quality.html, etc.) that display one dimension at a time MUST continue using the FilterPanel component

### Key Entities *(include if feature involves data)*

- **KPI Dashboard Page**: Overview page displaying all four dimensions simultaneously with pattern/batch/KPI filtering
- **FilterPanel Component**: Reusable component for dimension/pattern/batch/route filtering, appropriate for single-dimension pages
- **Pattern Toggle**: Page-specific UI control for switching between workday/weekend/holiday patterns
- **Batch Comparison Selector**: Page-specific UI control for comparing current batch against historical batches

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: KPI dashboard page loads successfully without FilterPanel component and displays all four dimension cards simultaneously
- **SC-002**: KPI dashboard HTML file size is reduced by eliminating unnecessary FilterPanel import (reduce by ~2-3 KB)
- **SC-003**: No console errors related to FilterPanel or missing API calls to `/api/kpi/filter-options` when loading KPI dashboard
- **SC-004**: Pattern toggle and batch comparison functionality continue to work correctly without FilterPanel dependency
- **SC-005**: Documentation clearly states FilterPanel should only be used on single-dimension pages, with KPI dashboard cited as a counter-example

## Assumptions *(optional)*

- The FilterPanel component is already correctly implemented and functioning on other pages (kpi_trend.html, data_quality.html)
- The KPI dashboard's existing pattern toggle buttons and batch comparison selector provide all necessary filtering functionality
- The backend API endpoints (/api/kpi/dashboard, /api/kpi/batches) return data for all dimensions in a single response
- Users expect the KPI dashboard to show all dimensions at once for comparison, not requiring dimension switching
- The info bar's filter summary display can be updated to reflect only pattern and batch selections, not dimension

## Out of Scope *(optional)*

- Redesigning the pattern toggle buttons UI
- Adding new filtering capabilities to the KPI dashboard (e.g., time range filtering)
- Modifying the FilterPanel component itself or its usage on other pages
- Adding dimension filtering to the KPI dashboard (explicitly out of scope as the dashboard is designed for multi-dimension overview)
- Changing the API contract for /api/kpi/dashboard endpoint

## Dependencies *(optional)*

- None. This is a pure frontend change that removes an unused component from a single page.

## Constraints *(optional)*

- Must not break existing pattern toggle functionality
- Must not break existing batch comparison functionality
- Must not break existing KPI filter dropdown functionality
- Must ensure the info bar's filter summary still displays meaningful information (pattern + batch) without dimension filter
