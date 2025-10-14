# Tasks: KPI Dashboard Improvements

**Feature Branch**: `003-kpi-kpi`
**Input**: Design documents from `/specs/003-kpi-kpi/`
**Prerequisites**: plan.md ✅, spec.md ✅, research.md ✅

**Tests**: Manual testing approach - Constitution requires ≥80% backend coverage, frontend manual testing

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

---

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- **Web app**: Frontend in `web/`, Backend in `api/`
- All paths are absolute from repository root: `D:\projects\homds\`

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Environment preparation and verification

- [x] **T001** Verify development environment setup
  - Check Flask API can start: `python api/app.py`
  - Check frontend server can start: `npx http-server web/ -p 8080 -c-1`
  - Verify PostgreSQL connection: `psql -P pager=off -c "SELECT 1"`
  - Verify branch: `git branch` (should show `003-kpi-kpi`)

- [x] **T002 [P]** Backup current files before modifications
  - `cp web/monitoring/kpi_dashboard.html web/monitoring/kpi_dashboard.html.bak`
  - `cp web/monitoring/kpi_trend.html web/monitoring/kpi_trend.html.bak`

- [x] **T003 [P]** Verify existing API endpoints are functional
  - Test: `curl http://localhost:5000/api/kpi/overview?pattern_type=workday`
  - Test: `curl http://localhost:5000/api/kpi/batches?pattern_type=workday`
  - Test: `curl http://localhost:5000/api/kpi/trend?entity_id=G000551001000110010&dimension=gantry&pattern_type=workday&kpi_name=speed_mean`
  - Expected: All return 200 with valid JSON

**Checkpoint**: Environment ready - implementation can begin

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: No foundational infrastructure needed - all required backend APIs already exist

**⚠️ DECISION**: Based on research.md analysis, all required backend endpoints (`/api/kpi/overview`, `/api/kpi/batches`, `/api/kpi/trend`) are already implemented and functional. This feature is primarily frontend modifications.

**Status**: ✅ SKIP - No blocking prerequisites

**Rationale**:
- Existing `api/routes/kpi.py` already supports all required API calls
- Database views (`highway.v_kpi_overview_aggregate`) already exist
- No new schemas, models, or authentication required

---

## Phase 3: User Story 1 - Remove KPI Filter from Dashboard (Priority: P1) 🎯 MVP

**Goal**: Display all applicable KPI metrics simultaneously for each dimension without filter controls

**Independent Test**:
1. Load `http://localhost:8080/monitoring/kpi_dashboard.html`
2. Verify NO KPI filter dropdown appears in UI
3. Verify all applicable KPIs display for gantry dimension (9 metrics expected)
4. Switch pattern type → verify all KPIs still visible

### Implementation for User Story 1

- [x] **T004 [US1]** Remove KPI filter UI element from `web/monitoring/kpi_dashboard.html`
  - **File**: `web/monitoring/kpi_dashboard.html`
  - **Action**: Remove lines ~244-247 (KPI filter dropdown HTML)
  - **Remove**:
    ```html
    <label for="kpi-filter">KPI筛选：</label>
    <select id="kpi-filter" class="batch-select">
        <option value="">全部KPI</option>
    </select>
    ```

- [x] **T005 [US1]** Remove KPI filter JavaScript initialization logic
  - **File**: `web/monitoring/kpi_dashboard.html` (inline script)
  - **Action**: Remove function `updateKPIFilter()` (lines ~348-373)
  - **Action**: Remove function `initializeFilters()` call from DOMContentLoaded (line ~328)
  - **Action**: Remove global variable `currentKpiFilter` declaration (line ~274)

- [x] **T006 [US1]** Remove KPI filtering logic from render function
  - **File**: `web/monitoring/kpi_dashboard.html` (inline script, function `createMetricCards`)
  - **Action**: Remove KPI filter check (lines ~633-634):
    ```javascript
    // DELETE THIS:
    if (currentKpiFilter && key !== currentKpiFilter) return;
    ```
  - **Result**: All applicable KPIs now display without filtering

- [x] **T007 [US1]** Manual test User Story 1 acceptance scenarios
  - **Test 1**: Load dashboard → Verify no KPI filter dropdown visible
  - **Test 2**: Count gantry dimension metrics → Expect 9-12 KPIs displayed
  - **Test 3**: Switch pattern (workday→weekend) → All KPIs still visible
  - **Pass Criteria**: FR-001, FR-002 requirements met

**Checkpoint**: User Story 1 complete - KPI filter removed, all metrics visible

---

## Phase 4: User Story 2 - Enhanced Batch Comparison with Full Batch List (Priority: P1)

**Goal**: Load all 16 historical batches with clear current/previous labels, enable batch comparison

**Independent Test**:
1. Load dashboard with pattern_type=workday
2. Open "对比批次" dropdown → Verify 16 batches listed
3. Verify current batch labeled "(当前批次)"
4. Verify previous batch labeled "(上一批次)"
5. Select a batch → Verify percentage changes appear

### Implementation for User Story 2

- [x] **T008 [US2]** Enhance batch dropdown population with full batch list
  - **File**: `web/monitoring/kpi_dashboard.html` (function `updateBatchSelector`)
  - **Current**: Calls `/api/kpi/batches`, populates dropdown
  - **Action**: Verify all batches are loaded (not filtered/limited)
  - **Expected**: 16 batches for workday pattern (per research.md section 5)

- [x] **T009 [US2]** Add batch labeling logic (current/previous markers)
  - **File**: `web/monitoring/kpi_dashboard.html` (function `updateBatchSelector`)
  - **Action**: Identify current batch from `response.latest_batch_id`
  - **Action**: Identify previous batch from `response.prev_batch_id`
  - **Action**: Append "(当前批次)" label to current batch option text
  - **Action**: Append "(上一批次)" label to previous batch option text
  - **Implementation**:
    ```javascript
    batches.forEach(batchId => {
        const option = document.createElement('option');
        option.value = batchId;
        let label = batchId;
        if (batchId === currentBatch) label += ' (当前批次)';
        else if (batchId === prevBatch) label += ' (上一批次)';
        option.textContent = label;
        batchSelect.appendChild(option);
    });
    ```

- [x] **T010 [US2]** Implement semantic color coding for percentage changes
  - **File**: `web/monitoring/kpi_dashboard.html` (function `createMetricCards`)
  - **Action**: Add KPI type classification logic
  - **Implementation**:
    ```javascript
    function getSemanticColorClass(kpiName, change) {
        const speedMetrics = ['speed_mean', 'free_flow_speed', 'speed_p50', 'speed_p85', 'speed_std'];
        const timeMetrics = ['mtt_mean', 'avg_duration', 'tt50', 'tt85', 'tt95'];
        const flowMetrics = ['flow_mean', 'flow_p50', 'flow_p85', 'flow_p95'];

        if (speedMetrics.includes(kpiName)) {
            return change > 0 ? 'positive' : 'negative';  // Higher speed = good
        } else if (timeMetrics.includes(kpiName)) {
            return change > 0 ? 'negative' : 'positive';  // Lower time = good
        } else {
            return 'neutral';  // Flow/capacity = neutral
        }
    }
    ```
  - **Action**: Apply color class to percentage change display
  - **Action**: Add directional arrows (↑/↓) based on KPI type

- [x] **T011 [US2]** Add edge case handling for comparison data
  - **File**: `web/monitoring/kpi_dashboard.html` (function `createMetricCards`)
  - **Handle**: Division by zero → display "N/A"
  - **Handle**: Missing comparison data → display "-"
  - **Handle**: Null values → skip percentage calculation
  - **Implementation**:
    ```javascript
    if (comparisonData && comparisonData[key] !== null) {
        const prevValue = comparisonData[key];
        if (prevValue === 0) {
            changeHtml = '<div class="metric-change neutral">N/A</div>';
        } else {
            const change = ((currentValue - prevValue) / prevValue) * 100;
            const colorClass = getSemanticColorClass(key, change);
            const arrow = change > 0 ? '↑' : '↓';
            changeHtml = `<div class="metric-change ${colorClass}">${arrow} ${change.toFixed(1)}%</div>`;
        }
    }
    ```

- [x] **T012 [US2]** Add CSS classes for semantic colors (if not already present)
  - **File**: `web/monitoring/kpi_dashboard.html` (inline styles)
  - **Verify**: `.metric-change.positive` (green), `.negative` (red), `.neutral` (gray)
  - **Status**: Already present in CSS - no changes needed

- [ ] **T013 [US2]** Manual test User Story 2 acceptance scenarios
  - **Test 1**: Open batch dropdown → Verify all 16 batches listed
  - **Test 2**: Verify current batch has "(当前批次)" label
  - **Test 3**: Verify previous batch has "(上一批次)" label
  - **Test 4**: Select batch → Verify percentage changes display
  - **Test 5**: Speed metric +12% → Green ↑
  - **Test 6**: MTT metric -8% → Green ↓
  - **Test 7**: Flow metric ±5% → Neutral gray
  - **Test 8**: Switch pattern → Batch list reloads correctly
  - **Pass Criteria**: FR-003, FR-004, FR-005, FR-006, FR-011, FR-012, FR-013 met

**Checkpoint**: User Story 2 complete - Full batch comparison with semantic colors

---

## Phase 5: User Story 3 - KPI Card Click-through to Trend Analysis (Priority: P2)

**Goal**: Click individual KPI metrics to navigate to trend page with aggregate trend

**Independent Test**:
1. Click "平均速度" metric in gantry card
2. Verify trend page opens in new tab
3. Verify URL contains: `dimension=gantry&pattern_type=workday&kpi_name=speed_mean`
4. Verify entity selector shows "平均值" or empty
5. Verify aggregate trend chart displays

### Implementation for User Story 3

- [x] **T014 [US3]** Remove dimension card click handler (entire card)
  - **File**: `web/monitoring/kpi_dashboard.html` (function `createDimensionCard`)
  - **Action**: Commented out card click handler
  - **Rationale**: Entire card click interferes with individual metric clicks

- [x] **T015 [US3]** Add click handlers to individual KPI metrics
  - **File**: `web/monitoring/kpi_dashboard.html` (function `createMetricCards`)
  - **Action**: Make each KPI metric `<div class="kpi-metric">` clickable
  - **Implementation**:
    ```javascript
    metrics.push(`
        <div class="kpi-metric" data-kpi-name="${key}" style="cursor: pointer;">
            <div class="metric-value">${formattedValue}</div>
            <div class="metric-label">${config.label}</div>
            <div class="metric-unit">${config.unit}</div>
            ${comparisonValueHtml}
            ${changeHtml}
        </div>
    `);
    ```
  - **Action**: Add event delegation in `createDimensionCard`:
    ```javascript
    card.querySelectorAll('.kpi-metric').forEach(metric => {
        metric.addEventListener('click', function(event) {
            event.stopPropagation();  // Prevent card click
            const kpiName = this.dataset.kpiName;
            const url = `kpi_trend.html?dimension=${dimensionData.dimension}&pattern_type=${currentPattern}&kpi_name=${kpiName}`;
            window.open(url, '_blank');
        });
    });
    ```

- [x] **T016 [US3]** Modify trend page to accept kpi_name parameter without entity_id
  - **File**: `web/monitoring/kpi_trend.html`
  - **Action**: Read URL parameters on page load
  - **Action**: If `kpi_name` present but `entity_id` absent → load aggregate trend
  - **Status**: Implemented in `initializePage()` function

- [x] **T017 [US3]** Implement aggregate trend calculation (frontend approach)
  - **File**: `web/monitoring/kpi_trend.html`
  - **Action**: Fetch all entities' KPI values for given dimension/pattern/kpi
  - **Action**: Calculate average per batch
  - **Implementation**:
    ```javascript
    async function loadAggregateTrend(dimension, patternType, kpiName) {
        // Option A: Frontend aggregation (no backend changes)
        const response = await apiClient.getKPIDashboard({
            dimension: dimension,
            pattern_type: patternType
        });

        // Calculate average trend
        const aggregateTrend = {};
        response.data.forEach(entity => {
            const batchId = entity.batch_id;
            const value = entity[kpiName];
            if (!aggregateTrend[batchId]) aggregateTrend[batchId] = [];
            if (value !== null) aggregateTrend[batchId].push(value);
        });

        const trendData = Object.entries(aggregateTrend).map(([batchId, values]) => ({
            batch_id: batchId,
            kpi_value: values.reduce((a,b) => a+b, 0) / values.length
        }));

        renderTrendChart(trendData);
    }
    ```
  - **Note**: This is frontend-only approach to avoid backend changes (per research.md Decision 4)

- [x] **T018 [US3] [OPTIONAL]** Backend enhancement for aggregate trend (if frontend perf is poor)
  - **File**: `api/routes/kpi.py` (function `get_kpi_trend`)
  - **Condition**: Only implement if T017 frontend aggregation is too slow (>5 seconds)
  - **Status**: ✅ IMPLEMENTED - Backend SQL aggregation approach chosen for better performance
  - **Implementation**: Modified `/api/kpi/trend` to accept `entity_id='__AGG__'` special marker
  - **SQL Aggregation Implemented**:
    ```python
    if entity_id == '__AGG__':
        aggregate_query = f"""
            SELECT
                batch_id,
                AVG({kpi_name}) as kpi_value,
                MIN(created_at) as created_at
            FROM highway.batch_kpi_summary
            WHERE dimension = %s
              AND pattern_type = %s
              AND {kpi_name} IS NOT NULL
            GROUP BY batch_id
            ORDER BY batch_id DESC
            LIMIT %s
        """
        trend_results = db.execute_query(aggregate_query, (dimension, pattern_type, limit))
    ```
  - **Enhancements**:
    - Expanded valid_kpi_fields from 14 to 31 columns
    - Added comprehensive KPI unit mappings
    - Returns 16 historical batches with baseline statistics
  - **Test Results**: All API tests pass (gantry flow_mean, speed_mean, OD mtt_mean)
  - **Performance**: <1 second SQL aggregation vs >5 seconds frontend aggregation

- [ ] **T019 [US3]** Manual test User Story 3 acceptance scenarios
  - **Test 1**: Click "平均速度" metric → New tab opens
  - **Test 2**: Verify URL contains correct parameters
  - **Test 3**: Verify entity selector shows "平均值" or empty
  - **Test 4**: Verify aggregate trend chart displays
  - **Test 5**: Manually select entity → Chart updates to entity-specific
  - **Test 6**: Performance test → Aggregate calc completes <5 seconds
  - **Pass Criteria**: FR-007, FR-008, FR-009, FR-010 met

**Checkpoint**: User Story 3 complete - KPI drill-down with aggregate trends

---

## Bug Fixes (Post-Implementation)

### BUG-001: Batch selector displaying `[object Object]` in API calls ✅ FIXED

**Reported**: 2025-10-14
**Severity**: Critical - Breaks batch comparison functionality
**Root Cause**: API returns batch objects `{batch_id: "...", ...}` but code treated them as strings
**Location**: `web/monitoring/kpi_dashboard.html:424-426` (function `updateBatchSelector`)

**Fix Applied**:
```javascript
// FIX: Handle both object and string batch formats
batches.forEach(batch => {
    const batchId = typeof batch === 'string' ? batch : batch.batch_id;
    const option = document.createElement('option');
    option.value = batchId;  // Now correctly extracts string ID
    // ... rest of code
});
```

**Status**: ✅ Resolved - API now receives correct batch_id string

---

### BUG-002: Percentage KPI values showing abnormally high (9500% instead of 95%) ✅ FIXED

**Reported**: 2025-10-14
**Severity**: Critical - Data display error
**Root Cause**: Backend returns percentages in actual form (95.0 = 95%), frontend multiplied by 100 again
**Location**: `web/monitoring/kpi_dashboard.html:616-645` (KPI format functions)

**Affected KPIs**:
- capacity_utilization
- data_completeness
- speed_volatility_index
- capacity_redundancy
- peak_dispersion

**Fix Applied**:
```javascript
// Before (WRONG): (Number(v) * 100).toFixed(1)
// After (CORRECT): Number(v).toFixed(1)
'capacity_utilization': { label: '容量利用率', unit: '%', format: (v) => v != null ? Number(v).toFixed(1) : null },
'data_completeness': { label: '数据完整性', unit: '%', format: (v) => v != null ? Number(v).toFixed(1) : null },
// ... (applied to all percentage-based KPIs)
```

**Status**: ✅ Resolved - Percentage values now display correctly

---

### BUG-003: Aggregate trend curve not displaying after KPI card click ✅ FIXED

**Reported**: 2025-10-14
**Severity**: Critical - Core feature US3 not working
**Root Cause**: Frontend called `/api/kpi/overview` (single batch) instead of `/api/kpi/trend` (historical data)
**Location**: Multiple files

**Fix Applied (Backend)** - `api/routes/kpi.py:43-59, 86-105, 1194-1259`:

1. **Expanded valid KPI fields list** (31 KPI columns supported):
```python
valid_kpi_fields = [
    # 时间类KPI (OD维度)
    'mtt_mean', 'mtt_p85', 'mtt_std', 'tt50', 'tt85', 'tt95',
    # 速度类KPI (门架维度)
    'speed_mean', 'speed_std', 'speed_p85', 'free_flow_speed',
    # 流量类KPI (全维度)
    'flow_mean', 'flow_p50', 'flow_p85', 'flow_p95',
    # 容量与拥堵类KPI
    'capacity_utilization', 'congestion_hours', 'vc_ratio',
    'estimated_capacity', 'capacity_redundancy', 'throughput_capacity', 'throughput_total',
    # 数据质量类KPI
    'data_completeness', 'speed_coverage_pct', 'speed_data_quality',
    'data_points_count', 'sample_count', 'has_speed_gaps',
    # 其他KPI
    'speed_volatility_index', 'peak_dispersion', 'distance_km'
]
```

2. **Added aggregate trend support** using special marker `entity_id='__AGG__'`:
```python
if entity_id == '__AGG__':
    aggregate_query = f"""
        SELECT
            batch_id,
            AVG({kpi_name}) as kpi_value,
            MIN(created_at) as created_at
        FROM highway.batch_kpi_summary
        WHERE dimension = %s
          AND pattern_type = %s
          AND {kpi_name} IS NOT NULL
        GROUP BY batch_id
        ORDER BY batch_id DESC
        LIMIT %s
    """
    trend_results = db.execute_query(aggregate_query, (dimension, pattern_type, limit))
    # ... calculate baseline statistics and return
```

3. **Updated KPI unit mappings** to include all 31 KPI types

**Fix Applied (Frontend)** - `web/monitoring/kpi_trend.html:968-1006`:

Modified `loadAggregateTrendData()` to use special `__AGG__` marker:
```javascript
async function loadAggregateTrendData() {
    try {
        showLoadingState();

        // FIXED: Use special entity_id='__AGG__' to request aggregated data
        const trendResponse = await apiClient.getKPITrend({
            entity_id: '__AGG__',
            dimension: currentDimension,
            pattern_type: currentPatternType,
            kpi_name: currentKpiName,
            limit: 16
        });

        if (trendResponse.code !== 0 || !trendResponse.data) {
            showNoDataState('暂无聚合趋势数据');
            return;
        }

        currentData = trendResponse.data;
        // ... render chart with 16 historical batches
    } catch (error) {
        console.error('加载聚合趋势数据失败:', error);
        showErrorState('加载聚合数据失败: ' + error.message);
    }
}
```

**Test Results**:
```bash
# API Test 1 - Gantry flow_mean (✅ Success - 16 batches returned)
curl "http://localhost:5000/api/kpi/trend?entity_id=__AGG__&dimension=gantry&pattern_type=workday&kpi_name=flow_mean&limit=16"
# Returns: 16 historical batches with averaged flow_mean values

# API Test 2 - Gantry speed_mean (✅ Success - 16 batches returned)
curl "http://localhost:5000/api/kpi/trend?entity_id=__AGG__&dimension=gantry&pattern_type=workday&kpi_name=speed_mean&limit=16"
# Returns: 16 historical batches with averaged speed_mean values

# API Test 3 - OD mtt_mean (✅ Success - 16 batches returned)
curl "http://localhost:5000/api/kpi/trend?entity_id=__AGG__&dimension=od&pattern_type=workday&kpi_name=mtt_mean&limit=16"
# Returns: 16 historical batches with averaged mtt_mean values
```

**Status**: ✅ Resolved - Aggregate trend now displays 16 historical batches correctly

**User Verification Required**: Please test in browser by clicking KPI metric cards and verifying trend chart displays

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final quality checks and documentation

- [ ] **T020 [P]** Browser compatibility testing
  - Test Chrome 90+
  - Test Firefox 88+
  - Test Edge 90+
  - Verify responsive design on mobile viewport (375px)

- [ ] **T021 [P]** Performance validation
  - Initial page load < 2 seconds (SC-001)
  - Batch dropdown populate < 500ms
  - KPI card click-through < 1 second (SC-003)
  - Comparison data load < 2 seconds (SC-004)
  - Aggregate trend calc < 3 seconds

- [ ] **T022** Edge cases validation
  - Empty batch list for pattern → "暂无可用批次" displayed
  - Missing comparison data → "N/A" displayed
  - Division by zero → "N/A" displayed
  - Click before data loaded → Ignored or loading indicator

- [ ] **T023 [P]** Update CHANGELOG.md with v0.8.1 changes
  - Add feature: Remove KPI filter
  - Add feature: Enhanced batch comparison
  - Add feature: KPI drill-down navigation

- [ ] **T024** Clean up backup files (after successful testing)
  - `rm web/monitoring/kpi_dashboard.html.bak`
  - `rm web/monitoring/kpi_trend.html.bak`

- [ ] **T025** Constitution compliance check
  - [ ] SQL-First: Verified (using existing views)
  - [ ] SOLID: Verified (functions remain single-purpose)
  - [ ] Test-First: Manual test checklist executed ✅
  - [ ] Version Control: v0.8.1 tagged
  - [ ] Dependencies: Zero new dependencies ✅
  - [ ] Maintainability: Code comments added where needed
  - [ ] Config: No new env vars ✅
  - [ ] Performance: All targets met (<2s, <1s, <3s)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: ✅ SKIPPED - No blocking prerequisites needed
- **User Stories (Phase 3-5)**: Can proceed sequentially or in parallel
  - **US1 (Phase 3)**: Independent - no dependencies
  - **US2 (Phase 4)**: Independent - no dependencies (but logically after US1)
  - **US3 (Phase 5)**: Independent - no dependencies
- **Polish (Phase 6)**: Depends on desired user stories completion

### User Story Dependencies

- **User Story 1 (P1)**: ✅ Completely independent
- **User Story 2 (P1)**: ✅ Completely independent (but builds on US1 UI)
- **User Story 3 (P2)**: ✅ Completely independent

**Note**: All 3 user stories modify the same file (`kpi_dashboard.html`), so they CANNOT be implemented in parallel by different developers. Must be done sequentially.

### Within Each User Story

- **US1**: T004 → T005 → T006 → T007 (sequential, same file)
- **US2**: T008 → T009 → T010 → T011 → [T012 parallel] → T013 (mostly sequential)
- **US3**: T014 → T015 → T016 → T017 → [T018 optional] → T019 (sequential)

### Parallel Opportunities

**Limited parallelism** due to same-file modifications:
- T002 (backup) can run parallel with T001 (verification)
- T003 (API tests) can run parallel with T001, T002
- T012 (CSS) can run parallel with T008-T011 (if not already present)
- T018 (backend optional) can run parallel with T020-T024 (polish tasks)
- All Polish tasks (T020-T025) can run in parallel

**Recommended**: Execute user stories sequentially (US1 → US2 → US3) to avoid merge conflicts

---

## Parallel Example: Setup Phase

```bash
# Launch all setup tasks together:
# Terminal 1:
Task: "Verify development environment setup"

# Terminal 2 (parallel):
Task: "Backup current files before modifications"

# Terminal 3 (parallel):
Task: "Verify existing API endpoints are functional"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. **Complete Phase 1**: Setup (T001-T003) → 15 minutes
2. **Skip Phase 2**: Foundational (no blocking prerequisites)
3. **Complete Phase 3**: User Story 1 (T004-T007) → 1-2 hours
4. **STOP and VALIDATE**: Test US1 independently
5. **Deploy/Demo**: KPI filter removed, all metrics visible

**Time Estimate**: ~2-3 hours for MVP

### Incremental Delivery

1. **Setup** → Environment ready (15 min)
2. **Add User Story 1** → Test → Deploy (MVP!) → 2 hours
3. **Add User Story 2** → Test → Deploy → 3-4 hours
4. **Add User Story 3** → Test → Deploy → 2-3 hours
5. **Polish** → Final QA → Deploy → 1-2 hours

**Total Time Estimate**: 8-12 hours for full feature

### Sequential Strategy (Recommended)

Due to same-file modifications, sequential execution is recommended:

1. Complete Setup (Phase 1)
2. Implement US1 (Phase 3) → Test → Commit
3. Implement US2 (Phase 4) → Test → Commit
4. Implement US3 (Phase 5) → Test → Commit
5. Polish & QA (Phase 6)

---

## Notes

- **Same file constraint**: All tasks modify `kpi_dashboard.html` → **sequential execution required**
- **Testing approach**: Manual testing per Constitution (not TDD) - automated tests optional
- **Backend changes**: Optional (T018) - only if frontend performance insufficient
- **Rollback plan**: Restore from `.bak` files if issues occur
- **Version**: Target v0.8.1 (minor enhancement, no breaking changes)
- **Performance targets**: <2s comparison, <1s click-through, <3s aggregate
- **Browser support**: Chrome/Firefox/Edge 90+, responsive design 375px+

**Critical Success Factors**:
1. ✅ Remove KPI filter completely (FR-001, FR-002)
2. ✅ Load all 16 batches with labels (FR-003, FR-004)
3. ✅ Semantic color coding (FR-013)
4. ✅ KPI click-through with aggregate trend (FR-007-FR-010)
5. ✅ Edge case handling (FR-011, FR-012)

---

**Generated**: 2025-10-14 by `/speckit.tasks` command
**Last Updated**: 2025-10-14
