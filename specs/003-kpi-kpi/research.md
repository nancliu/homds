# Research & Technical Decisions: KPI Dashboard Improvements

**Feature**: KPI Dashboard Improvements
**Branch**: `003-kpi-kpi`
**Date**: 2025-10-14

## Overview

This document records technical research findings and decisions for implementing KPI dashboard improvements, including removal of KPI filter, enhanced batch comparison, and KPI card drill-down navigation.

## Technology Stack Analysis

### Existing Stack (No Changes Required)

**Frontend**:
- HTML5 + Vanilla JavaScript (no framework)
- Bootstrap 5.3.0 (UI components)
- ECharts 5.4.3 (charting library)
- Custom modules: `api-client.js`, `chart-utils.js`

**Backend**:
- Python 3.11+ with Flask
- PostgreSQL/PostGIS database
- psycopg2-binary (database driver)

**Decision**: ✅ **Use existing stack**
- **Rationale**: Feature is UI enhancement only, no new technology needed
- **Alternatives Considered**: React/Vue.js frameworks (rejected - adds complexity, violates Constitution principle V: Dependency Minimization)

## Key Technical Decisions

### 1. KPI Filter Removal Strategy

**Decision**: Remove KPI filter UI element and display logic, keep all KPI metrics visible

**Implementation Approach**:
- Remove `<select id="kpi-filter">` element from HTML
- Remove `updateKPIFilter()` and related event handlers
- Modify `createMetricCards()` to ignore `currentKpiFilter` variable
- Update `renderKPICards()` to always display all applicable KPIs per dimension

**Rationale**:
- Simplifies UI by eliminating unnecessary filtering step
- Improves data visibility (all KPIs at a glance)
- Aligns with dashboard overview purpose (comprehensive view)

**Alternatives Considered**:
- Keep filter but default to "all" (rejected - still adds UI clutter)
- Collapsible KPI sections (rejected - adds complexity without value)

### 2. Batch Comparison Data Fetching

**Decision**: Use existing `/api/kpi/overview` endpoint with `batch_id` parameter

**API Contract**:
```
GET /api/kpi/overview?pattern_type={pattern}&batch_id={batch_id}
```

**Current Behavior** (verified from `api/routes/kpi.py:336-357`):
- Endpoint accepts optional `batch_id` parameter
- If `batch_id` provided: queries `highway.v_kpi_overview_aggregate` view
- If no `batch_id`: queries `highway.v_kpi_overview_latest` view
- Returns 4-dimension array with KPI values

**Enhancement Required**:
- Add batch labeling logic in `/api/kpi/batches` endpoint
- Mark current batch with `(当前批次)` label
- Mark previous batch (immediate predecessor) with `(上一批次)` label

**Rationale**:
- Reuses existing API infrastructure (no new endpoints)
- Leverages existing database views (performance optimized)
- Constitution principle I: SQL-First Development (aggregation in database)

**Alternatives Considered**:
- Create new `/api/kpi/comparison` endpoint (rejected - duplicates existing logic)
- Fetch all batches and compare client-side (rejected - violates SQL-First principle)

### 3. Percentage Change Calculation & Display

**Decision**: Calculate percentage change using formula `((Current - Comparison) / Comparison) × 100`

**Display Strategy - Semantic Color Coding** (from clarifications):

| KPI Type | Examples | Increase Direction | Decrease Direction |
|----------|----------|-------------------|-------------------|
| **Speed Metrics** | speed_mean, free_flow_speed, speed_p50, speed_p85 | Green ↑ (positive) | Red ↓ (negative) |
| **Travel Time Metrics** | MTT, avg_duration, PTI, TTI | Red ↑ (negative) | Green ↓ (positive) |
| **Flow Metrics** | flow_mean, flow_p50, flow_p85, flow_p95 | Gray (neutral) | Gray (neutral) |
| **Capacity Metrics** | capacity_utilization, vc_ratio | Gray (neutral) | Gray (neutral) |

**Implementation**:
```javascript
function getSemanticColorClass(kpiName, percentageChange) {
    const speedMetrics = ['speed_mean', 'free_flow_speed', 'speed_p50', 'speed_p85', 'speed_std'];
    const timeMetrics = ['mtt_mean', 'avg_duration', 'tt50', 'tt85', 'tt95', 'pti', 'tti'];
    const flowMetrics = ['flow_mean', 'flow_p50', 'flow_p85', 'flow_p95'];

    if (speedMetrics.includes(kpiName)) {
        return percentageChange > 0 ? 'positive' : 'negative'; // Higher speed = good
    } else if (timeMetrics.includes(kpiName)) {
        return percentageChange > 0 ? 'negative' : 'positive'; // Lower time = good
    } else {
        return 'neutral'; // Flow/capacity = neutral observation
    }
}
```

**Edge Case Handling**:
- Division by zero: Display "N/A" or "∞" (comparison value is zero)
- Missing comparison data: Display "-" (no comparison value available)
- Null values: Skip percentage calculation, display only current value

**Rationale**:
- Standard percentage change formula (industry standard)
- Semantic coloring reflects highway operations domain knowledge
- Dual encoding (color + arrow) improves accessibility

**Alternatives Considered**:
- Absolute difference only (rejected - less intuitive for trend analysis)
- Color-blind safe palette only (rejected - dual encoding handles accessibility)

### 4. KPI Card Click-through Navigation

**Decision**: Use URL parameters to pass context to trend analysis page

**URL Structure**:
```
kpi_trend.html?dimension={dimension}&pattern_type={pattern}&kpi_name={kpi_name}
```

**Navigation Behavior**:
- Open in new tab (`window.open(url, '_blank')`)
- Pass dimension, pattern_type, kpi_name as URL parameters
- Entity selector shows "平均值" or remains empty
- Trend page displays aggregate trend (average across all entities)

**Trend Page Enhancement Required**:
- Modify `kpi_trend.html` to handle missing `entity_id` parameter
- When `entity_id` is absent, show aggregate trend by default
- Call API: `GET /api/kpi/trend?dimension={dim}&pattern_type={pat}&kpi_name={kpi}&entity_id=__AVG__` (or similar convention)

**Backend API Enhancement**:
- Modify `/api/kpi/trend` endpoint to accept `entity_id="__AVG__"` or empty
- When entity_id is aggregate marker, calculate average across all entities:
  ```sql
  SELECT batch_id, AVG(kpi_value) AS kpi_value
  FROM highway.batch_kpi_summary
  WHERE dimension = %s AND pattern_type = %s
  GROUP BY batch_id
  ORDER BY batch_id DESC
  ```

**Rationale**:
- URL parameters preserve user context (dimension, pattern, KPI)
- New tab avoids losing dashboard state
- Aggregate trend provides quick overview before drilling into specific entities

**Alternatives Considered**:
- Modal popup with trend chart (rejected - limits screen space for detailed analysis)
- Same tab navigation (rejected - loses dashboard context)
- Always require entity selection (rejected - adds friction, user must manually aggregate)

### 5. Batch List Data Source

**Decision**: Use `/api/kpi/batches` endpoint with pattern_type filtering

**API Enhancement** (required):
```
GET /api/kpi/batches?pattern_type={pattern}&dimension={dimension}
```

**Response Structure**:
```json
{
  "code": 0,
  "data": {
    "batches": [
      {
        "batch_id": "20250922_20250928",
        "pattern_type": "workday",
        "is_current": true,
        "is_previous": false,
        "label": "20250922_20250928 (当前批次)",
        "data_quality_score": 85.3,
        "total_records": 246
      },
      {
        "batch_id": "20250915_20250921",
        "pattern_type": "workday",
        "is_current": false,
        "is_previous": true,
        "label": "20250915_20250921 (上一批次)",
        "data_quality_score": 83.7,
        "total_records": 246
      },
      // ... 14 more historical batches
    ],
    "count": 16
  }
}
```

**Backend Logic**:
- Query: `SELECT DISTINCT batch_id FROM highway.batch_kpi_summary WHERE pattern_type = %s AND dimension = %s ORDER BY batch_id DESC`
- Determine current batch: Most recent by date (first in descending order)
- Determine previous batch: Second in descending order
- Add labels: `(当前批次)`, `(上一批次)` to appropriate batches

**Rationale**:
- Server-side labeling ensures consistency across frontend
- Explicit flags simplify frontend logic
- Includes quality metrics for future enhancements

**Alternatives Considered**:
- Client-side batch labeling (rejected - duplicates logic, potential inconsistency)
- Separate endpoints for current/previous (rejected - unnecessary API proliferation)

## Performance Considerations

### Query Optimization

**Existing Optimizations** (verified):
- Database views pre-aggregate data: `v_kpi_overview_aggregate`, `v_kpi_overview_latest`
- API caching: 5-minute TTL in-memory cache (300 seconds)
- Constitution principle VIII: Spatial Index Enforcement (not applicable - no spatial queries)

**New Query Impact**:
- Batch list query: Simple DISTINCT query, indexed on batch_id (fast)
- Comparison data fetch: Reuses existing view (no performance degradation)
- Percentage calculations: Client-side (zero backend impact)

**Expected Performance**:
- Batch dropdown load: < 200ms (16 batches × 4 dimensions)
- Comparison data fetch: < 2 seconds (per Constitution SC-004)
- KPI card rendering: < 500ms (4 dimension cards × ~9 KPIs)

## Testing Strategy

### Unit Tests (Backend)

**Target Coverage**: ≥ 80% (Constitution principle III)

**Test Cases**:
1. `/api/kpi/batches` endpoint:
   - Returns correct batch list for pattern_type
   - Labels current and previous batches correctly
   - Handles pattern with no data (empty list)
   - Handles pattern with only 1 batch (no previous)

2. `/api/kpi/overview` with batch_id:
   - Returns correct historical data
   - Handles non-existent batch_id (404 or empty)
   - Handles batch with partial dimension data

3. Percentage change calculation:
   - Correct formula application
   - Division by zero handling (returns null/NaN)
   - Null value handling

### Integration Tests (Frontend + Backend)

**Test Cases**:
1. Dashboard loads without KPI filter dropdown
2. All KPI metrics displayed for each dimension
3. Batch dropdown populates with all available batches
4. Current and previous batches labeled correctly
5. Selecting comparison batch displays percentage changes
6. Semantic color coding correct for each KPI type
7. Clicking KPI card opens trend page with correct parameters
8. Trend page displays aggregate trend when entity_id missing

### End-to-End Tests (Playwright/Selenium)

**Workflows** (from spec User Stories):
1. **US1 - Remove KPI Filter**:
   - Load dashboard → No KPI filter visible → All KPIs displayed
2. **US2 - Enhanced Batch Comparison**:
   - Load dashboard → Open batch dropdown → Select batch → Percentage changes displayed
3. **US3 - KPI Card Click-through**:
   - Load dashboard → Click KPI metric card → Trend page opens in new tab → Aggregate trend shown

## Database Schema Impact

**No Schema Changes Required** ✅

**Existing Tables/Views Used**:
- `highway.batch_kpi_summary` (existing)
- `highway.v_kpi_overview_aggregate` (existing)
- `highway.v_kpi_overview_latest` (existing)

**Rationale**: All required data already exists in database, no new columns or tables needed.

## Security & Data Protection

**No Security Changes** ✅

**Existing Security Measures** (inherited):
- Flask CORS enabled (configured in `api/app.py`)
- Read-only queries (no INSERT/UPDATE/DELETE)
- No user input directly in SQL (parameterized queries)
- Constitution principle: Database Safety Protocol (dim/baseline/zngs schemas read-only)

**New Risk Assessment**:
- Batch ID injection: Mitigated by parameterized queries
- XSS via batch labels: Mitigated by standard HTML escaping
- CSRF: Not applicable (GET requests only)

## Deployment Considerations

### Backward Compatibility

**Breaking Changes**: None ✅

**Deprecations**: KPI filter UI element (removal, not deprecation - feature was unused)

**Migration Path**:
- No database migrations
- No API breaking changes (only enhancements)
- No configuration changes

### Rollout Strategy

**Phase 1**: Backend API enhancements
- Update `/api/kpi/batches` endpoint with labeling logic
- Update `/api/kpi/trend` endpoint to handle aggregate entity_id
- Deploy backend, test APIs

**Phase 2**: Frontend updates
- Remove KPI filter UI elements
- Update batch dropdown rendering
- Add semantic color coding logic
- Add KPI card click handlers
- Deploy frontend, test UI

**Rollback**: Simple file revert (no data migrations)

## Open Questions & Risks

### Resolved
1. ✅ Percentage change formula → `((Current - Comparison) / Comparison) × 100`
2. ✅ Visual treatment → Semantic color coding by KPI type
3. ✅ Batch labeling → Server-side in `/api/kpi/batches` response

### Remaining

**Low Risk**:
- User feedback on semantic color coding effectiveness (can iterate if needed)
- Performance with 50+ batches in dropdown (current max: 16 batches)

**Mitigation**:
- Monitor user session logs for batch selection patterns
- Add pagination or search if batch count exceeds 20

## References

- Feature Specification: [spec.md](spec.md)
- Constitution: [.specify/memory/constitution.md](../../.specify/memory/constitution.md)
- Existing API Code: [api/routes/kpi.py](../../api/routes/kpi.py)
- Existing Dashboard HTML: [web/monitoring/kpi_dashboard.html](../../web/monitoring/kpi_dashboard.html)
- Existing Trend Page: [web/monitoring/kpi_trend.html](../../web/monitoring/kpi_trend.html)
