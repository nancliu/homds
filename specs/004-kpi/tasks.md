# Implementation Tasks: Enhanced Multi-Dimensional Entity Filter

**Feature Branch**: `004-kpi`
**Date**: 2025-10-15
**Spec**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md)

## Overview

This document provides dependency-ordered implementation tasks organized by user story priority. Each user story is independently testable and can be deployed as an MVP increment.

**Total Tasks**: 35
**Estimated Complexity**: Medium (existing codebase extension, no schema changes)
**Test-First Approach**: ✅ Required per Constitution Principle III (NON-NEGOTIABLE)

---

## Task Organization Strategy

### MVP Strategy

- **MVP = User Story 1** (Data-Aware Entity Filtering) - Delivers core value (prevents "no data" errors)
- **Incremental Delivery**: US1 → US2 → US3 → US4
- **Optional Post-MVP**: Observability stack (FR-009) can be added after US1-US4

### Parallelization Opportunities

- **Backend + Frontend** tasks for same story can run in parallel (marked [P])
- **Tests + Implementation** are sequential (TDD: tests first, then implementation)
- **Different files** within backend or frontend can be parallelized (marked [P])

### Dependency Flow

```
Setup (T001-T003)
    ↓
Foundational (T004-T008) [BLOCKING for all user stories]
    ↓
┌───────────────────────────────┬─────────────────────────────────┐
│                               │                                 │
US1: Data-Aware Filtering   US2: Cascading Intelligence      US3: Real-Time Feedback
(T009-T018) [P1]            (T019-T023) [P2]                 (T024-T029) [P2]
    │                           │                                 │
    └───────────────────────────┴─────────────────────────────────┘
                                    ↓
                    US4: Advanced Multi-Attribute Filtering
                            (T030-T033) [P3]
                                    ↓
                            Polish & Integration
                            (T034-T035)
```

---

## Phase 1: Setup & Configuration (T001-T003)

**Purpose**: Initialize project configuration and development environment.

### T001: [Setup] Update `.env.example` with new configuration keys

**Files**: `config/.env.example`

**Description**: Add configuration keys for optional observability stack (Sentry, Prometheus, Grafana) to enable future incremental adoption post-MVP.

**Actions**:

1. Add the following keys to `.env.example`:

```bash
# Frontend Error Tracking (Optional - Post-MVP)
SENTRY_DSN_FRONTEND=https://examplePublicKey@o0.ingest.sentry.io/0

# Backend Error Tracking (Optional - Post-MVP)
SENTRY_DSN_BACKEND=https://examplePublicKey@o0.ingest.sentry.io/0

# Prometheus Metrics (Optional - Post-MVP)
PROMETHEUS_ENDPOINT=http://localhost:9090
PROMETHEUS_SCRAPE_PORT=5001

# Grafana Dashboard (Optional - Post-MVP)
GRAFANA_URL=http://localhost:3000
```

2. Add inline comments marking these as "Optional - Post-MVP"
3. Verify `.env.example` aligns 100% with all required keys (Constitution Principle VII)

**Dependencies**: None
**Acceptance**: `.env.example` updated, all keys documented with comments
**Estimated Time**: 5 minutes

---

### T002: [Setup] Create filter-panel.css for enhanced filter UI

**Files**: `web/css/filter-panel.css` (NEW)

**Description**: Create CSS file for enhanced filter UI styling (loading states, count badges, refresh button).

**Actions**:

1. Create `web/css/filter-panel.css`
2. Add styles for:
   - Loading indicator (spinner animation)
   - Entity count badge (pill badge with transition effects)
   - Refresh button icon
   - Filter dropdown states (disabled, loading, error)
   - Count animation transitions (FR-005.4)
3. Follow Bootstrap 5.3 design patterns for consistency

**Dependencies**: None [P]
**Acceptance**: CSS file created with all required styles, follows Bootstrap theming
**Estimated Time**: 15 minutes

---

### T003: [Setup] Verify database indexes exist for filter queries

**Files**: None (database verification)

**Description**: Verify that required indexes exist on `highway.batch_kpi_summary` table to ensure <1s query performance per SC-002.

**Actions**:

1. Run verification query:

```sql
SELECT schemaname, tablename, indexname, indexdef
FROM pg_indexes
WHERE tablename = 'batch_kpi_summary'
  AND schemaname = 'highway'
ORDER BY indexname;
```

2. Confirm indexes exist on:
   - (dimension, pattern_type, entity_id)
   - Individual KPI columns if applicable
3. If missing, document in issue (should not occur - existing v0.8.0 system)

**Dependencies**: None
**Acceptance**: Indexes verified, documented in commit message
**Estimated Time**: 5 minutes

---

### T003b: [Foundation][Test] Write unit tests for KPI matrix validation

**Files**: `tests/test_kpi_matrix.py` (NEW)

**Description**: Write unit tests for KPI applicability matrix validation per Constitution Principle III (Test-First, NON-NEGOTIABLE).

**Actions**:

1. Create `tests/test_kpi_matrix.py`
2. Add test cases:

```python
def test_validate_kpi_dimension_valid_combinations():
    """Test all valid KPI-dimension pairs from KPI_DIMENSION_MATRIX"""
    from api.utils.kpi_matrix import validate_kpi_dimension

    # Test valid combinations
    assert validate_kpi_dimension('speed_mean', 'gantry') == True
    assert validate_kpi_dimension('mtt_mean', 'od') == True
    assert validate_kpi_dimension('flow_mean', 'tollsquare_on') == True

def test_validate_kpi_dimension_invalid_combinations():
    """Test rejection of invalid KPI-dimension pairs"""
    from api.utils.kpi_matrix import validate_kpi_dimension
    import pytest

    # Test invalid combinations (e.g., speed_mean for OD)
    with pytest.raises(ValueError, match="not applicable"):
        validate_kpi_dimension('speed_mean', 'od')

    with pytest.raises(ValueError, match="not applicable"):
        validate_kpi_dimension('mtt_mean', 'gantry')

def test_kpi_matrix_completeness():
    """Verify all dimensions have KPI definitions"""
    from api.utils.kpi_matrix import KPI_DIMENSION_MATRIX

    assert 'gantry' in KPI_DIMENSION_MATRIX
    assert 'tollsquare_on' in KPI_DIMENSION_MATRIX
    assert 'tollsquare_off' in KPI_DIMENSION_MATRIX
    assert 'od' in KPI_DIMENSION_MATRIX
    assert len(KPI_DIMENSION_MATRIX['gantry']) > 0
```

3. Run tests: `pytest tests/test_kpi_matrix.py` (should fail - function not implemented yet per TDD red phase)

**Dependencies**: None [BLOCKS T004]
**Acceptance**: Tests written, run and fail with "module not found" or "function not found" (TDD red phase)
**Estimated Time**: 15 minutes

---

### T003c: [Foundation][Test] Write unit tests for cache decorator

**Files**: `tests/test_cache_decorator.py` (NEW)

**Description**: Write unit tests for cache decorator with 5-minute TTL and cache-busting per Constitution Principle III (Test-First).

**Actions**:

1. Create `tests/test_cache_decorator.py`
2. Add test cases:

```python
import time
from api.middleware.cache import cache_entity_list

def test_cache_ttl_expiration():
    """Verify cache expires after 300 seconds"""
    # Test implementation will mock time.time() to simulate TTL expiration
    pass  # Placeholder for now

def test_cache_hit():
    """Verify cached data returned on second call within TTL"""
    # Test that second call returns cached data without DB query
    pass  # Placeholder for now

def test_cache_bust_with_refresh_param():
    """Verify _refresh parameter bypasses cache"""
    # Test that requests with _refresh=timestamp bypass cache
    pass  # Placeholder for now
```

3. Run tests: `pytest tests/test_cache_decorator.py` (should fail - decorator not implemented)

**Dependencies**: None [BLOCKS T005]
**Acceptance**: Tests written, fail with "decorator not found" (TDD red phase)
**Estimated Time**: 20 minutes

---

### T003d: [Foundation][Test] Write unit tests for FilterManager

**Files**: `tests/test_filter_manager.py` (NEW)

**Description**: Write unit tests for FilterManager state/URL synchronization per Constitution Principle III (Test-First).

**Actions**:

1. Create `tests/test_filter_manager.py`
2. Note: JavaScript unit testing requires test framework setup (Jest/Mocha or similar)
3. Add test cases (pseudocode - actual implementation depends on test framework):

```javascript
// test_filter_manager.py (or .js depending on framework)
describe('FilterManager', () => {
    test('updateState syncs state to URL', () => {
        // Verify filterManager.updateState('dimension', 'od') updates URL
    });

    test('restoreFromURL restores state from query params', () => {
        // Verify URL params restore filterManager.state correctly
    });

    test('resetFilters returns to defaults', () => {
        // Verify resetFilters() sets dimension=gantry, pattern=workday, etc.
    });
});
```

4. Run tests (should fail - FilterManager not implemented)

**Dependencies**: None [BLOCKS T008]
**Acceptance**: Tests written, fail appropriately (TDD red phase)
**Estimated Time**: 25 minutes

**Note**: Frontend JavaScript unit testing is optional for MVP if test infrastructure not yet established. Can defer to manual testing per current project practice. Backend tests (T003b, T003c) are mandatory per Constitution.

---

## Phase 2: Foundational Infrastructure (T004-T008) [BLOCKING]

**Purpose**: Build core infrastructure required by ALL user stories.

**Note**: These tasks MUST complete before any user story implementation can begin.

---

### T004: [Foundation] Create KPI applicability matrix module (backend)

**Files**: `api/utils/kpi_matrix.py` (NEW)

**Description**: Create backend KPI applicability matrix module for validating KPI-dimension combinations per FR-002.3.

**Actions**:

1. Create `api/utils/kpi_matrix.py`
2. Define `KPI_DIMENSION_MATRIX` dictionary:

```python
KPI_DIMENSION_MATRIX = {
    'gantry': ['speed_mean', 'speed_std', 'free_flow_speed',
               'speed_volatility_index', 'flow_mean', 'flow_p85',
               'flow_p95', 'capacity_utilization', 'congestion_hours'],
    'tollsquare_on': ['flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'],
    'tollsquare_off': ['flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'],
    'od': ['mtt_mean', 'mtt_std', 'tt50', 'tt85', 'tt95',
           'flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization']
}
```

3. Implement `validate_kpi_dimension(kpi_name, dimension)` function:
   - Raises `ValueError` if invalid combination
   - Returns `True` if valid

**Dependencies**: None [P]
**Acceptance**: Module created, validation function works correctly
**Estimated Time**: 10 minutes

---

### T005: [Foundation] Create cache manager module (backend)

**Files**: `api/middleware/cache.py` (NEW)

**Description**: Create cache manager with 5-minute TTL and cache-busting support per FR-010.

**Actions**:

1. Create `api/middleware/cache.py`
2. Implement `_entity_list_cache` dictionary (key: filter params tuple → value: (expire_ts, data))
3. Implement `cache_entity_list(ttl_seconds=300)` decorator:
   - Check for `_refresh` parameter → bypass cache
   - Build cache key from request parameters
   - Return cached data if not expired
   - Store new data with TTL on cache miss
4. Follow existing cache pattern from `api/routes/kpi.py` lines 13-118

**Dependencies**: None [P]
**Acceptance**: Cache module created, decorator works with 5-minute TTL, cache-busting via `_refresh` parameter
**Estimated Time**: 20 minutes

---

### T006: [Foundation] Extend api-client.js with new API methods (frontend)

**Files**: `web/js/api-client.js` (MODIFY)

**Description**: Add `getEntities()` and `getFilterOptions()` methods to existing APIClient class.

**Actions**:

1. Open `web/js/api-client.js`
2. Add new methods to APIClient class:

```javascript
async getEntities(params = {}) {
    return this.get('/kpi/entities', params);
}

async getFilterOptions(params = {}) {
    return this.get('/kpi/filter-options', params);
}
```

3. Verify existing `get()` method handles query params correctly

**Dependencies**: None [P]
**Acceptance**: Methods added to APIClient, work with existing `get()` method
**Estimated Time**: 5 minutes

---

### T007: [Foundation] Create KPI applicability matrix module (frontend)

**Files**: `web/js/shared/kpi-applicability.js` (NEW)

**Description**: Create frontend KPI applicability matrix for dynamic dropdown population per FR-002.2.

**Actions**:

1. Create `web/js/shared/kpi-applicability.js`
2. Define `KPI_APPLICABILITY` object (same structure as T004 backend, with labels and units):

```javascript
const KPI_APPLICABILITY = {
    'gantry': [
        { value: 'speed_mean', label: '平均速度', unit: 'km/h' },
        { value: 'speed_std', label: '速度标准差', unit: 'km/h' },
        // ... (see research.md Section 3)
    ],
    // ... other dimensions
};
export { KPI_APPLICABILITY };
```

3. Export for use in kpi_trend.html

**Dependencies**: None [P]
**Acceptance**: Module created, matrix matches backend version (T004), exported correctly
**Estimated Time**: 15 minutes

---

### T008: [Foundation] Create filter state manager module (frontend)

**Files**: `web/js/filter-manager.js` (NEW)

**Description**: Create centralized filter state management module with URL synchronization per FR-007.

**Actions**:

1. Create `web/js/filter-manager.js`
2. Implement `FilterManager` class:
   - `state` object: {dimension, pattern_type, kpi_name, route_code, direction, demonstration_id, od_type, entity_id}
   - `updateState(key, value)` → updates state + URL via `history.replaceState()` (FR-007.4)
   - `restoreFromURL()` → parse URLSearchParams, validate values (FR-007.2, FR-007.3)
   - `resetFilters()` → return to defaults (FR-004.4)
3. Follow pattern from research.md Section 1

**Dependencies**: None [P]
**Acceptance**: FilterManager class works, state syncs with URL, validation warns on invalid values
**Estimated Time**: 30 minutes

---

### T008b: [Foundation][Frontend] Display URL validation warnings

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Display warning banner when restored URL filter values are invalid per FR-007.3.

**Actions**:

1. Update `FilterManager.restoreFromURL()` to return validation errors array:

```javascript
restoreFromURL() {
    const params = new URLSearchParams(window.location.search);
    const errors = [];

    const dimension = params.get('dimension');
    if (dimension && !['gantry', 'tollsquare_on', 'tollsquare_off', 'od'].includes(dimension)) {
        errors.push(`Invalid dimension: ${dimension}`);
        this.state.dimension = 'gantry';  // Reset to default
    }

    // Validate other params similarly...

    return errors;
}
```

2. Add warning banner HTML to kpi_trend.html (Bootstrap alert dismissible):

```html
<div id="url-validation-warning" class="alert alert-warning alert-dismissible fade" role="alert" style="display: none;">
    <strong>部分筛选条件已失效:</strong> <span id="validation-errors"></span>
    <span>已恢复为默认值。</span>
    <button type="button" class="btn-close" data-bs-dismiss="alert"></button>
</div>
```

3. Show banner on validation failure:

```javascript
const errors = filterManager.restoreFromURL();
if (errors.length > 0) {
    const banner = document.getElementById('url-validation-warning');
    const errorsList = document.getElementById('validation-errors');
    errorsList.textContent = errors.join(', ');
    banner.classList.add('show');
    banner.style.display = 'block';

    // Auto-dismiss after 5 seconds
    setTimeout(() => {
        banner.classList.remove('show');
        setTimeout(() => banner.style.display = 'none', 150);
    }, 5000);
}
```

**Dependencies**: T008 [BLOCKS T009]
**Acceptance**: Invalid URL params show warning banner, auto-dismiss after 5 seconds, user can manually close
**Estimated Time**: 15 minutes

---

## Phase 3: User Story 1 - Data-Aware Entity Filtering [P1] (T009-T018)

**Story Goal**: Prevent users from selecting entities with no data by filtering entity dropdown to show only entities with available KPI data.

**Independent Test**: Load KPI trend page → select dimension/pattern/KPI → verify entity dropdown shows only entities with data → select entity → verify trend chart loads without "no data" error.

---

### T009: [US1][Test] Write API contract test for `/api/kpi/entities` endpoint

**Files**: `tests/test_api_endpoints.py` (MODIFY)

**Description**: Add pytest test for `/api/kpi/entities` endpoint per Constitution Principle III (Test-First).

**Actions**:

1. Add test function to `tests/test_api_endpoints.py`:

```python
def test_get_entities_gantry_workday_speed_mean():
    """Test /api/kpi/entities returns only gantries with speed_mean data"""
    response = client.get('/api/kpi/entities', query_string={
        'dimension': 'gantry',
        'pattern_type': 'workday',
        'kpi_name': 'speed_mean'
    })
    assert response.status_code == 200
    data = response.get_json()
    assert data['code'] == 0
    assert 'entities' in data['data']
    assert data['data']['count'] > 0
    # Verify each entity has required fields
    for entity in data['data']['entities']:
        assert 'entity_id' in entity
        assert 'name' in entity
        assert 'has_data' in entity
        assert entity['has_data'] is True
```

2. Add test for invalid KPI-dimension combination (FR-002.3):

```python
def test_get_entities_invalid_kpi_dimension():
    """Test /api/kpi/entities rejects speed_mean for OD dimension"""
    response = client.get('/api/kpi/entities', query_string={
        'dimension': 'od',
        'pattern_type': 'workday',
        'kpi_name': 'speed_mean'  # Invalid for OD
    })
    assert response.status_code == 400
    data = response.get_json()
    assert 'not applicable' in data['message'].lower()
```

3. Run tests (should fail - endpoint not implemented yet)

**Dependencies**: T004 (KPI matrix backend) [BLOCKS T010]
**Acceptance**: Tests written, run and fail with "endpoint not found" (TDD red phase)
**Estimated Time**: 20 minutes

---

### T010: [US1][Backend] Implement `/api/kpi/entities` endpoint

**Files**: `api/routes/kpi.py` (MODIFY)

**Description**: Implement GET `/api/kpi/entities` endpoint to return filtered entity list per FR-001.

**Actions**:

1. Add endpoint to `api/routes/kpi.py`:

```python
@kpi_bp.route('/entities', methods=['GET'])
@cache_entity_list(ttl_seconds=300)  # From T005
def get_entities():
    """FR-001: Get filtered entity list with KPI data availability"""
    dimension = request.args.get('dimension', 'gantry')
    pattern_type = request.args.get('pattern_type', 'workday')
    kpi_name = request.args.get('kpi_name')
    route_code = request.args.get('route_code')
    direction = request.args.get('direction')

    # FR-002.3: Validate KPI-dimension combination
    # SECURITY: This validation prevents SQL injection via column name
    # Only whitelisted KPI names from KPI_DIMENSION_MATRIX are allowed
    from api.utils.kpi_matrix import validate_kpi_dimension
    try:
        validate_kpi_dimension(kpi_name, dimension)
    except ValueError as e:
        return jsonify({
            'code': 400,
            'message': f'Invalid KPI-dimension combination: {str(e)}',
            'data': None
        }), 400

    # Build SQL query (see research.md Section 2 for full query)
    query = """
        SELECT DISTINCT
            bks.entity_id,
            COALESCE(g.gantry_name, ts.tollsquare_name,
                     o.origin_gantry_id || '-' || o.destination_gantry_id) AS name,
            bks.dimension,
            g.route_code,
            r.route_name,
            g.gantry_pos_desc AS direction,
            g.section_code
        FROM highway.batch_kpi_summary bks
        LEFT JOIN dim.point_gantry g ON bks.entity_id = g.gantry_id AND bks.dimension = 'gantry'
        LEFT JOIN dim.dim_route r ON g.route_code = r.route_code
        LEFT JOIN dim.point_toll_square ts ON bks.entity_id = ts.tollsquare_code
            AND bks.dimension IN ('tollsquare_on', 'tollsquare_off')
        LEFT JOIN (
            SELECT DISTINCT origin_gantry_id, destination_gantry_id,
                   origin_gantry_id || '-' || destination_gantry_id AS entity_id
            FROM baseline.baseflow_pattern_od
        ) o ON bks.entity_id = o.entity_id AND bks.dimension = 'od'
        WHERE bks.dimension = %s
          AND bks.pattern_type = %s
          AND bks.{kpi_name} IS NOT NULL
          AND (%s IS NULL OR g.route_code = %s)
          AND (%s IS NULL OR g.gantry_pos_desc = %s)
        ORDER BY name
    """
    # SECURITY: Safe to use kpi_name in query string substitution
    # because validate_kpi_dimension() already verified it's in whitelist
    # This prevents SQL injection via dynamic column names
    query = query.replace('{kpi_name}', kpi_name)

    entities = db.execute_query(query, (dimension, pattern_type, route_code, route_code, direction, direction))

    return jsonify({
        'code': 0,
        'message': 'success',
        'data': {
            'entities': entities,
            'count': len(entities),
            'dimension': dimension,
            'pattern_type': pattern_type,
            'kpi_name': kpi_name,
            'filters_applied': {
                'route_code': route_code,
                'direction': direction
            }
        }
    })
```

2. Add error handling (400 for invalid params, 500 for DB errors)
3. Run tests from T009 (should pass - TDD green phase)

**Dependencies**: T004, T005, T009 [BLOCKS T011]
**Acceptance**: Endpoint returns filtered entities, T009 tests pass, queries use indexed columns
**Estimated Time**: 45 minutes

---

### T011: [US1][Test] Write integration test for entity list query performance

**Files**: `tests/test_filter_logic.py` (NEW)

**Description**: Add performance test to verify entity list query completes in <1s per SC-002.

**Actions**:

1. Create `tests/test_filter_logic.py`
2. Add test function:

```python
import time

def test_entity_list_query_performance():
    """SC-002: Verify entity list loads within 1 second (95th percentile)"""
    start = time.time()
    response = client.get('/api/kpi/entities', query_string={
        'dimension': 'gantry',
        'pattern_type': 'workday',
        'kpi_name': 'speed_mean'
    })
    duration = time.time() - start

    assert response.status_code == 200
    assert duration < 1.0, f"Query took {duration:.2f}s (target <1s)"
```

3. Run test multiple times to verify consistency

**Dependencies**: T010 [P with T012]
**Acceptance**: Test passes, query consistently <1s
**Estimated Time**: 10 minutes

---

### T012: [US1][Frontend] Add entity dropdown population logic to kpi_trend.html

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Implement entity dropdown population using `/api/kpi/entities` endpoint per FR-001.2.

**Actions**:

1. Open `web/monitoring/kpi_trend.html`
2. Add `loadEntityList()` function:

```javascript
async function loadEntityList() {
    const params = {
        dimension: filterManager.state.dimension,
        pattern_type: filterManager.state.pattern_type,
        kpi_name: filterManager.state.kpi_name,
        route_code: filterManager.state.route_code,
        direction: filterManager.state.direction
    };

    try {
        const response = await apiClient.getEntities(params);

        if (response.code === 0) {
            updateEntityDropdown(response.data.entities);
            updateEntityCountBadge(response.data.count);
        }
    } catch (error) {
        showErrorState(error.message);
    }
}

function updateEntityDropdown(entities) {
    const entitySelect = document.getElementById('entity-selector');
    entitySelect.innerHTML = '<option value="">选择实体...</option>';

    entities.forEach(entity => {
        const option = document.createElement('option');
        option.value = entity.entity_id;
        option.textContent = `${entity.entity_id} - ${entity.name}`;
        entitySelect.appendChild(option);
    });
}

function updateEntityCountBadge(count) {
    const placeholderOption = document.querySelector('#entity-selector option[value=""]');
    placeholderOption.textContent = `选择实体... (共${count}个)`;
}
```

3. Call `loadEntityList()` on page load and filter changes

**Dependencies**: T006, T008, T010 [P with T011]
**Acceptance**: Entity dropdown populates with filtered entities, count badge shows correct number
**Estimated Time**: 30 minutes

---

### T013: [US1][Frontend] Implement KPI dropdown update on dimension change

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Implement KPI dropdown dynamic update when dimension changes per FR-002.2 (<100ms per SC-006).

**Actions**:

1. Add `updateKPIDropdown(dimension)` function:

```javascript
import { KPI_APPLICABILITY } from '../js/shared/kpi-applicability.js';

function updateKPIDropdown(dimension) {
    const startTime = performance.now();

    const kpiSelect = document.getElementById('kpi-filter');
    const applicableKPIs = KPI_APPLICABILITY[dimension] || [];

    kpiSelect.innerHTML = '';
    applicableKPIs.forEach(kpi => {
        const option = document.createElement('option');
        option.value = kpi.value;
        option.textContent = kpi.label;
        kpiSelect.appendChild(option);
    });

    // FR-002.2: Select first valid KPI as default
    if (applicableKPIs.length > 0) {
        kpiSelect.value = applicableKPIs[0].value;
        filterManager.updateState('kpi_name', applicableKPIs[0].value);
    }

    const duration = performance.now() - startTime;
    console.log(`KPI dropdown updated in ${duration.toFixed(0)}ms (target <100ms)`);
}
```

2. Bind to dimension change event:

```javascript
document.getElementById('dimension-filter').addEventListener('change', function() {
    const newDimension = this.value;
    filterManager.updateState('dimension', newDimension);
    updateKPIDropdown(newDimension);
    loadEntityList();
});
```

**Dependencies**: T007, T008, T012 [BLOCKS T014]
**Acceptance**: KPI dropdown updates <100ms on dimension change, first KPI auto-selected, entity list refreshes
**Estimated Time**: 20 minutes

---

### T014: [US1][Test] Add manual test case for "no data" error prevention

**Files**: `specs/004-kpi/test-cases.md` (NEW)

**Description**: Document manual test case for US1 acceptance scenario validation.

**Actions**:

1. Create `specs/004-kpi/test-cases.md`
2. Add test case:

```markdown
## US1-TC01: Data-Aware Entity Filtering

**Objective**: Verify entity dropdown only shows entities with KPI data (SC-001: <2% "no data" errors)

**Steps**:
1. Open http://localhost:8080/monitoring/kpi_trend.html
2. Select dimension="gantry", pattern="workday", kpi="speed_mean"
3. Observe entity dropdown loads within 1 second (SC-002)
4. Verify count badge shows "选择实体... (共246个)" (actual count may vary)
5. Select any entity from dropdown
6. Verify trend chart loads with 16 batches of data
7. Repeat for dimension="od", kpi="mtt_mean" (expect ~3000 OD pairs)

**Expected**: No "no data" errors occur for any selected entity

**Pass Criteria**: 0 "no data" errors out of 10 entity selections (100% success rate)
```

**Dependencies**: T013
**Acceptance**: Test case documented, ready for manual execution
**Estimated Time**: 10 minutes

---

### T015: [US1][Frontend] Add route filter dropdown and event handler

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Add route filter dropdown with entity list refresh per FR-003.1.

**Actions**:

1. Add route filter dropdown to HTML (already exists - verify):

```html
<div class="info-item">
    <span class="info-label">路线：</span>
    <select class="filter-select" id="route-filter">
        <option value="">全部路线</option>
        <!-- Populated by loadFilterOptions() -->
    </select>
</div>
```

2. Bind change event:

```javascript
document.getElementById('route-filter').addEventListener('change', function() {
    const newRouteCode = this.value || null;
    filterManager.updateState('route_code', newRouteCode);
    loadEntityList();  // Refresh entities with route filter
});
```

3. Verify route filter persists across dimension changes per US2 acceptance scenario 2

**Dependencies**: T012
**Acceptance**: Route filter triggers entity list refresh, count updates correctly
**Estimated Time**: 15 minutes

---

### T016: [US1][Frontend] Add direction filter dropdown and visibility logic

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Add direction filter with dimension-specific visibility per FR-003.2.

**Actions**:

1. Add direction filter dropdown:

```html
<div class="info-item" id="direction-filter-group">
    <span class="info-label">方向：</span>
    <select class="filter-select" id="direction-filter">
        <option value="">全部方向</option>
        <!-- Options vary by dimension -->
    </select>
</div>
```

2. Implement `updateDirectionFilterVisibility(dimension)`:

```javascript
function updateDirectionFilterVisibility(dimension) {
    const directionGroup = document.getElementById('direction-filter-group');
    const directionSelect = document.getElementById('direction-filter');

    if (dimension === 'od') {
        directionGroup.style.display = 'none';
        directionSelect.value = '';  // Clear OD direction (not applicable)
    } else {
        directionGroup.style.display = 'flex';
        // Load direction options from filter-options API (US2)
    }
}
```

3. Call on dimension change

**Dependencies**: T015 [BLOCKS T017]
**Acceptance**: Direction filter hidden for OD dimension, visible for gantry/tollsquare
**Estimated Time**: 15 minutes

---

### T017: [US1][Frontend] Add empty entity list message display

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Display user-friendly message when no entities match filter combination per FR-001.4.

**Actions**:

1. Update `updateEntityDropdown()` to handle empty list:

```javascript
function updateEntityDropdown(entities) {
    const entitySelect = document.getElementById('entity-selector');

    if (entities.length === 0) {
        entitySelect.innerHTML = '<option value="">暂无符合条件的实体 (0个)</option>';
        entitySelect.disabled = true;
        showNoDataState('当前筛选条件下无可用实体。建议：(1) 移除路线筛选，(2) 更换时间模式');
        return;
    }

    entitySelect.disabled = false;
    entitySelect.innerHTML = '<option value="">选择实体...</option>';

    entities.forEach(entity => {
        const option = document.createElement('option');
        option.value = entity.entity_id;
        option.textContent = `${entity.entity_id} - ${entity.name}`;
        entitySelect.appendChild(option);
    });
}

function showNoDataState(message) {
    const chartContainer = document.getElementById('trend-chart');
    chartContainer.innerHTML = `
        <div class="no-data-state">
            <div class="no-data-icon">📊</div>
            <div class="no-data-message">${message}</div>
            <div class="no-data-hint">尝试调整筛选条件以查看更多实体</div>
        </div>
    `;
}
```

**Dependencies**: T016
**Acceptance**: Empty list shows helpful message with suggestions, entity dropdown disabled
**Estimated Time**: 15 minutes

---

### T018: [US1][Checkpoint] Verify User Story 1 acceptance scenarios

**Files**: None (manual testing)

**Description**: Execute all US1 acceptance scenarios to verify independent story completion.

**Actions**:

1. Run automated tests: `pytest tests/test_api_endpoints.py tests/test_filter_logic.py`
2. Execute manual test case US1-TC01 (from T014)
3. Verify all 5 acceptance scenarios from spec.md:
   - AS1: Entity list shows only entities with data, count displays correctly
   - AS2: Dimension change updates KPI dropdown and entity list
   - AS3: Route filter reduces entity list, count updates
   - AS4: Selected entity loads trend chart without "no data" error
   - AS5: Empty filter combination shows helpful message
4. Document results in test-cases.md

**Dependencies**: T009-T017 (all US1 tasks)
**Acceptance**: All US1 acceptance scenarios pass, automated tests 100% pass rate
**Estimated Time**: 30 minutes

---

## Phase 4: User Story 2 - Cascading Filter Intelligence [P2] (T019-T023)

**Story Goal**: Implement intelligent filter cascading so users only see valid options at each step.

**Independent Test**: Systematically change each filter → verify dependent filters update correctly → disabled/hidden options have clear indicators.

---

### T019: [US2][Test] Write API contract test for `/api/kpi/filter-options` endpoint

**Files**: `tests/test_api_endpoints.py` (MODIFY)

**Description**: Add pytest test for `/api/kpi/filter-options` endpoint per FR-008.

**Actions**:

1. Add test to `tests/test_api_endpoints.py`:

```python
def test_get_filter_options_gantry():
    """Test /api/kpi/filter-options returns routes/directions for gantry"""
    response = client.get('/api/kpi/filter-options', query_string={
        'dimension': 'gantry'
    })
    assert response.status_code == 200
    data = response.get_json()
    assert 'filter_options' in data['data']
    options = data['data']['filter_options']
    assert 'routes' in options
    assert 'directions' in options
    assert len(options['routes']) > 0  # At least 1 route for gantry
    # Verify route structure
    route = options['routes'][0]
    assert 'route_code' in route
    assert 'route_name' in route
    assert 'entity_count' in route
```

2. Run tests (should fail - endpoint not implemented)

**Dependencies**: T005 (cache) [BLOCKS T020]
**Acceptance**: Tests written, fail with "endpoint not found"
**Estimated Time**: 15 minutes

---

### T020: [US2][Backend] Implement `/api/kpi/filter-options` endpoint

**Files**: `api/routes/kpi.py` (MODIFY)

**Description**: Implement GET `/api/kpi/filter-options` endpoint per FR-008.

**Actions**:

1. Add endpoint:

```python
@kpi_bp.route('/filter-options', methods=['GET'])
@cache_entity_list(ttl_seconds=300)  # Reuse cache decorator
def get_filter_options():
    """FR-008: Get available filter options for dimension"""
    dimension = request.args.get('dimension', 'gantry')

    # Query routes with entity counts
    routes_query = """
        SELECT DISTINCT
            g.route_code,
            r.route_name,
            r.demonstration_id,
            COUNT(DISTINCT bks.entity_id) AS entity_count
        FROM highway.batch_kpi_summary bks
        LEFT JOIN dim.point_gantry g ON bks.entity_id = g.gantry_id
        LEFT JOIN dim.dim_route r ON g.route_code = r.route_code
        WHERE bks.dimension = %s AND g.route_code IS NOT NULL
        GROUP BY g.route_code, r.route_name, r.demonstration_id
        ORDER BY entity_count DESC
    """
    routes = db.execute_query(routes_query, (dimension,))

    # Query directions (dimension-specific)
    directions = []
    if dimension == 'gantry':
        directions = [
            {'value': '上行', 'label': '上行 (Northbound)'},
            {'value': '下行', 'label': '下行 (Southbound)'}
        ]
    elif dimension in ['tollsquare_on', 'tollsquare_off']:
        directions = [
            {'value': 'entrance', 'label': '入口'},
            {'value': 'exit', 'label': '出口'}
        ]

    # Query demonstrations
    demo_query = """
        SELECT demonstration_id, demonstration_name, route_code
        FROM dim.dim_demonstration
        ORDER BY demonstration_id
    """
    demonstrations = db.execute_query(demo_query)

    return jsonify({
        'code': 0,
        'message': 'success',
        'data': {
            'filter_options': {
                'routes': routes,
                'directions': directions,
                'demonstrations': demonstrations
            }
        }
    })
```

2. Run T019 tests (should pass)

**Dependencies**: T005, T019 [BLOCKS T021]
**Acceptance**: Endpoint returns filter options, T019 tests pass
**Estimated Time**: 30 minutes

---

### T021: [US2][Frontend] Implement filter options loading and dropdown population

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Load filter options from API and populate route/direction dropdowns per FR-008.4.

**Actions**:

1. Add `loadFilterOptions(dimension)` function:

```javascript
async function loadFilterOptions(dimension) {
    try {
        const response = await apiClient.getFilterOptions({ dimension });

        if (response.code === 0) {
            const options = response.data.filter_options;
            populateRouteDropdown(options.routes);
            populateDirectionDropdown(options.directions);
        }
    } catch (error) {
        console.error('Failed to load filter options:', error);
    }
}

function populateRouteDropdown(routes) {
    const routeSelect = document.getElementById('route-filter');
    routeSelect.innerHTML = '<option value="">全部路线</option>';

    routes.forEach(route => {
        const option = document.createElement('option');
        option.value = route.route_code;
        option.textContent = `${route.route_code} - ${route.route_name} (${route.entity_count}个实体)`;
        routeSelect.appendChild(option);
    });
}

function populateDirectionDropdown(directions) {
    const directionSelect = document.getElementById('direction-filter');
    directionSelect.innerHTML = '<option value="">全部方向</option>';

    directions.forEach(dir => {
        const option = document.createElement('option');
        option.value = dir.value;
        option.textContent = dir.label;
        directionSelect.appendChild(option);
    });
}
```

2. Call `loadFilterOptions()` on page load and dimension change

**Dependencies**: T006, T020 [BLOCKS T022]
**Acceptance**: Route and direction dropdowns populate from API, show entity counts
**Estimated Time**: 25 minutes

---

### T022: [US2][Frontend] Implement dimension-specific filter clearing logic

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Clear dimension-specific filters when dimension changes per FR-003.3.

**Actions**:

1. Update dimension change handler:

```javascript
document.getElementById('dimension-filter').addEventListener('change', function() {
    const newDimension = this.value;
    const oldDimension = filterManager.state.dimension;

    // FR-003.3: Clear dimension-specific filters
    if (oldDimension === 'od' && newDimension !== 'od') {
        // Clear OD-specific filters (od_type)
        filterManager.updateState('od_type', null);
        showToast('已清除OD类型筛选（不适用于当前维度）', 'info');
    }

    filterManager.updateState('dimension', newDimension);
    updateKPIDropdown(newDimension);
    updateDirectionFilterVisibility(newDimension);
    loadFilterOptions(newDimension);
    loadEntityList();
});
```

2. Verify route filter persists per US2 AS2

**Dependencies**: T021 [BLOCKS T023]
**Acceptance**: Dimension-specific filters cleared on dimension change, notification shown
**Estimated Time**: 20 minutes

---

### T023: [US2][Checkpoint] Verify User Story 2 acceptance scenarios

**Files**: None (manual testing)

**Description**: Execute all US2 acceptance scenarios to verify cascading filter intelligence.

**Actions**:

1. Verify AS1: Dimension change removes incompatible KPIs, adds new ones
2. Verify AS2: Route filter persists across dimension changes
3. Verify AS3: Multiple filters apply as intersection (AND logic)
4. Verify AS4: Zero entities shows helpful message with suggestions
5. Document results in test-cases.md

**Dependencies**: T019-T022 (all US2 tasks)
**Acceptance**: All US2 acceptance scenarios pass
**Estimated Time**: 20 minutes

---

## Phase 5: User Story 3 - Real-Time Filter Feedback [P2] (T024-T029)

**Story Goal**: Provide immediate visual feedback on filter impacts (counts, loading states, error handling).

**Independent Test**: Change filters → measure response times → verify loading indicators → test error recovery.

---

### T024: [US3][Frontend] Add loading indicator to entity dropdown

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Display loading indicator during entity list fetch per FR-005.2 (<500ms per FR-005.1).

**Actions**:

1. Update `loadEntityList()` to show loading state:

```javascript
async function loadEntityList() {
    const entitySelect = document.getElementById('entity-selector');

    // Show loading state (FR-005.2)
    entitySelect.innerHTML = '<option value="">加载中...</option>';
    entitySelect.disabled = true;

    const startTime = performance.now();

    try {
        const response = await apiClient.getEntities(filterManager.state);
        const loadTime = performance.now() - startTime;

        console.log(`Entity list loaded in ${loadTime.toFixed(0)}ms (target <500ms)`);

        if (response.code === 0) {
            updateEntityDropdown(response.data.entities);
            updateEntityCountBadge(response.data.count);
        }
    } catch (error) {
        showErrorState(error.message);
    } finally {
        entitySelect.disabled = false;
    }
}
```

2. Add CSS loading spinner animation (from T002 filter-panel.css)

**Dependencies**: T002 (CSS), T012 (entity list) [BLOCKS T025]
**Acceptance**: Loading indicator shows during fetch, disabled until complete, <500ms load time logged
**Estimated Time**: 15 minutes

---

### T025: [US3][Frontend] Implement entity count badge with tooltip

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Add entity count badge with detailed tooltip per FR-001.2 and US3 AS2.

**Actions**:

1. Update `updateEntityCountBadge()` to add tooltip:

```javascript
function updateEntityCountBadge(count) {
    const placeholderOption = document.querySelector('#entity-selector option[value=""]');
    placeholderOption.textContent = `选择实体... (共${count}个)`;

    // Add count badge with tooltip (US3 AS2)
    const countBadge = document.getElementById('entity-count-badge');
    if (!countBadge) {
        // Create badge element
        const badge = document.createElement('span');
        badge.id = 'entity-count-badge';
        badge.className = 'badge bg-primary';
        badge.setAttribute('data-bs-toggle', 'tooltip');
        badge.setAttribute('data-bs-placement', 'top');
        badge.title = `总实体: ${count}个, 覆盖率: 100%`;  // Simplified for MVP
        badge.textContent = count;
        document.querySelector('.info-item').appendChild(badge);

        // Initialize Bootstrap tooltip
        new bootstrap.Tooltip(badge);
    } else {
        countBadge.textContent = count;
        countBadge.setAttribute('title', `总实体: ${count}个`);
    }
}
```

**Dependencies**: T024 [P with T026]
**Acceptance**: Count badge displays, tooltip shows on hover
**Estimated Time**: 20 minutes

---

### T026: [US3][Frontend] Add count animation transition effect

**Files**: `web/monitoring/kpi_trend.html` (MODIFY), `web/css/filter-panel.css` (MODIFY)

**Description**: Animate entity count changes with transition effect per FR-005.4 and US3 AS3.

**Actions**:

1. Add CSS transition to `filter-panel.css`:

```css
.entity-count-badge {
    transition: all 0.3s ease-in-out;
}

.entity-count-badge.updating {
    transform: scale(1.2);
    background-color: #f0ad4e !important;  /* Warning color during update */
}
```

2. Update `updateEntityCountBadge()` to animate:

```javascript
function updateEntityCountBadge(count, previousCount = null) {
    const badge = document.getElementById('entity-count-badge');

    if (previousCount && previousCount !== count) {
        // Show change indicator (US3 AS3)
        const change = count - previousCount;
        const changeText = change > 0 ? `+${change}` : `${change}`;

        badge.classList.add('updating');
        badge.textContent = `${previousCount} → ${count} (${changeText})`;

        setTimeout(() => {
            badge.classList.remove('updating');
            badge.textContent = count;
        }, 1500);
    } else {
        badge.textContent = count;
    }
}
```

**Dependencies**: T002 (CSS), T025 [P with T025]
**Acceptance**: Count animates on change, shows delta for 1.5 seconds
**Estimated Time**: 20 minutes

---

### T027: [US3][Frontend] Implement error state display with retry button

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Display error state with retry button when API requests fail per FR-005.3 and US3 AS4.

**Actions**:

1. Implement `showErrorState(message)`:

```javascript
function showErrorState(message) {
    const entitySelect = document.getElementById('entity-selector');
    entitySelect.innerHTML = `<option value="">加载失败 (${message})</option>`;
    entitySelect.disabled = true;

    // Show retry button in chart area
    const chartContainer = document.getElementById('trend-chart');
    chartContainer.innerHTML = `
        <div class="error-state">
            <div class="error-icon">⚠️</div>
            <div class="error-message">实体列表加载失败: ${message}</div>
            <button class="retry-btn" onclick="loadEntityList()">
                <i class="fa fa-refresh"></i> 重试
            </button>
        </div>
    `;
}
```

2. Add error handling to `loadEntityList()` catch block

**Dependencies**: T024 [BLOCKS T028]
**Acceptance**: Error state shows with retry button, retry reloads entity list
**Estimated Time**: 15 minutes

---

### T028: [US3][Frontend] Implement manual refresh button with cache bypass

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Add manual refresh button to bypass cache per FR-010.1 and US3 AS6.

**Actions**:

1. Add refresh button to HTML:

```html
<button id="manual-refresh-btn" class="btn btn-sm btn-outline-primary" title="刷新实体列表">
    <i class="fa fa-refresh"></i> 刷新
</button>
```

2. Implement `handleManualRefresh()`:

```javascript
async function handleManualRefresh() {
    const refreshBtn = document.getElementById('manual-refresh-btn');

    // FR-010.2: Show loading indicator
    refreshBtn.disabled = true;
    refreshBtn.innerHTML = '<span class="spinner-border spinner-border-sm"></span> 刷新中...';

    try {
        // FR-010.4: Add cache-busting timestamp
        const params = { ...filterManager.state, _refresh: Date.now() };
        const response = await apiClient.getEntities(params);

        if (response.code === 0) {
            updateEntityDropdown(response.data.entities);
            updateEntityCountBadge(response.data.count);
            showToast('数据已刷新', 'success');
        }
    } catch (error) {
        showToast('刷新失败: ' + error.message, 'error');
    } finally {
        refreshBtn.disabled = false;
        refreshBtn.innerHTML = '<i class="fa fa-refresh"></i> 刷新';
    }
}

// Bind click event
document.getElementById('manual-refresh-btn').addEventListener('click', handleManualRefresh);
```

**Dependencies**: T005 (cache), T027 [BLOCKS T029]
**Acceptance**: Refresh button bypasses cache (verified via backend logs), shows loading state
**Estimated Time**: 20 minutes

---

### T029: [US3][Checkpoint] Verify User Story 3 acceptance scenarios and performance

**Files**: None (manual testing)

**Description**: Execute all US3 acceptance scenarios and measure performance metrics.

**Actions**:

1. Verify AS1: Loading indicator shows during fetch
2. Verify AS2: Tooltip displays entity breakdown on hover
3. Verify AS3: Count animates with delta on filter change
4. Verify AS4: Error state shows retry button
5. Verify AS5: Clear route filter returns full count
6. Verify AS6: Manual refresh bypasses cache
7. Measure performance:
   - Entity count update time: <500ms (FR-005.1)
   - Entity list load time: <1s (SC-002)
8. Document results in test-cases.md

**Dependencies**: T024-T028 (all US3 tasks)
**Acceptance**: All US3 acceptance scenarios pass, performance targets met
**Estimated Time**: 30 minutes

---

## Phase 6: User Story 4 - Advanced Multi-Attribute Filtering [P3] (T030-T033)

**Story Goal**: Enable power users to combine multiple filters (route + direction + demonstration) simultaneously.

**Independent Test**: Apply 3+ filters → verify intersection (AND logic) → test individual filter removal → test reset button.

---

### T030: [US4][Frontend] Add demonstration filter dropdown

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Add demonstration segment filter dropdown per FR-004.1.

**Actions**:

1. Add demonstration filter HTML:

```html
<div class="info-item">
    <span class="info-label">示范段：</span>
    <select class="filter-select" id="demonstration-filter">
        <option value="">全部示范段</option>
        <!-- Populated by loadFilterOptions() -->
    </select>
</div>
```

2. Update `loadFilterOptions()` to populate demonstration dropdown:

```javascript
function populateDemonstrationDropdown(demonstrations) {
    const demoSelect = document.getElementById('demonstration-filter');
    demoSelect.innerHTML = '<option value="">全部示范段</option>';

    demonstrations.forEach(demo => {
        const option = document.createElement('option');
        option.value = demo.demonstration_id;
        option.textContent = `${demo.demonstration_name} (${demo.route_code})`;
        demoSelect.appendChild(option);
    });
}
```

3. Bind change event to refresh entity list

**Dependencies**: T021 (filter options) [BLOCKS T031]
**Acceptance**: Demonstration filter populates from API, triggers entity list refresh
**Estimated Time**: 20 minutes

---

### T031: [US4][Frontend] Implement "Reset All Filters" button

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Add button to reset all filters to defaults per FR-004.4 (<1s per SC-010).

**Actions**:

1. Add reset button:

```html
<button id="reset-filters-btn" class="btn btn-sm btn-outline-secondary">
    <i class="fa fa-undo"></i> 重置筛选
</button>
```

2. Implement `handleResetFilters()`:

```javascript
async function handleResetFilters() {
    const startTime = performance.now();

    // FR-004.4: Reset to default state
    filterManager.resetFilters();  // dimension=gantry, pattern=workday, clear all filters

    // Update UI to match default state
    document.getElementById('dimension-filter').value = 'gantry';
    document.getElementById('pattern-filter').value = 'workday';
    document.getElementById('route-filter').value = '';
    document.getElementById('direction-filter').value = '';
    document.getElementById('demonstration-filter').value = '';
    document.getElementById('entity-selector').value = '';

    // Reload entity list with defaults
    updateKPIDropdown('gantry');
    await loadEntityList();

    const duration = performance.now() - startTime;
    console.log(`Filters reset in ${duration.toFixed(0)}ms (target <1000ms - SC-010)`);

    showToast('筛选条件已重置', 'info');
}

// Bind click event
document.getElementById('reset-filters-btn').addEventListener('click', handleResetFilters);
```

**Dependencies**: T008 (filter manager), T030 [BLOCKS T032]
**Acceptance**: Reset button clears all filters, reloads entity list, completes <1s
**Estimated Time**: 20 minutes

---

### T032: [US4][Frontend] Add small sample size warning

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Show warning when filter combination results in 1-3 entities per US4 AS3.

**Actions**:

1. Update `updateEntityDropdown()` to detect small samples:

```javascript
function updateEntityDropdown(entities) {
    // ... existing code ...

    // US4 AS3: Small sample size warning
    if (entities.length > 0 && entities.length <= 3) {
        showToast(`小样本提醒: 当前仅${entities.length}个实体, 趋势分析可能不具代表性`, 'warning', 5000);
    }
}
```

2. Implement `showToast()` helper (Bootstrap toast):

```javascript
function showToast(message, type = 'info', duration = 3000) {
    const toastContainer = document.getElementById('toast-container');
    if (!toastContainer) {
        const container = document.createElement('div');
        container.id = 'toast-container';
        container.className = 'position-fixed bottom-0 end-0 p-3';
        document.body.appendChild(container);
    }

    const toast = document.createElement('div');
    toast.className = `toast show bg-${type === 'error' ? 'danger' : type}`;
    toast.innerHTML = `
        <div class="toast-body text-white">
            ${message}
        </div>
    `;
    toastContainer.appendChild(toast);

    setTimeout(() => toast.remove(), duration);
}
```

**Dependencies**: T031
**Acceptance**: Warning toast shows when entity count ≤3, disappears after 5 seconds
**Estimated Time**: 15 minutes

---

### T033: [US4][Checkpoint] Verify User Story 4 acceptance scenarios

**Files**: None (manual testing)

**Description**: Execute all US4 acceptance scenarios to verify advanced filtering works.

**Actions**:

1. Verify AS1: Apply route + direction + demonstration → verify intersection (AND logic)
2. Verify AS2: Reset button clears all filters, returns to defaults
3. Verify AS3: Small sample warning shows for 1-3 entities
4. Verify AS4: OD-specific filters hidden/cleared on dimension change
5. Test filter removal independence (remove route without affecting direction)
6. Document results in test-cases.md

**Dependencies**: T030-T032 (all US4 tasks)
**Acceptance**: All US4 acceptance scenarios pass, 3+ filters apply correctly
**Estimated Time**: 25 minutes

---

## Phase 7: Polish & Integration (T034-T035)

**Purpose**: Cross-cutting concerns and final validation.

---

### T034: [Polish] Implement race condition handling with AbortController

**Files**: `web/monitoring/kpi_trend.html` (MODIFY)

**Description**: Add AbortController to cancel stale requests per FR-006.3 and SC-007 (handle 5+ rapid changes).

**Actions**:

1. Update `loadEntityList()` with AbortController:

```javascript
let currentFetchController = null;

async function loadEntityList() {
    // Cancel previous request if still pending (FR-006.3)
    if (currentFetchController) {
        currentFetchController.abort();
    }

    currentFetchController = new AbortController();
    const signal = currentFetchController.signal;

    try {
        const response = await fetch('/api/kpi/entities?' + new URLSearchParams(filterManager.state), {
            signal: signal
        });

        if (!response.ok) throw new Error(`HTTP ${response.status}`);

        const data = await response.json();
        updateEntityDropdown(data.entities);
        currentFetchController = null;
    } catch (error) {
        if (error.name === 'AbortError') {
            console.log('Request cancelled (newer request in flight)');
            return;  // Don't show error for cancelled requests
        }
        showErrorState(error.message);
    }
}
```

2. Test with rapid filter changes (5+ in 2 seconds)

**Dependencies**: T027 (error handling)
**Acceptance**: Rapid filter changes don't cause race conditions, only latest request displays
**Estimated Time**: 20 minutes

---

### T035: [Polish] Update CLAUDE.md with filter architecture documentation

**Files**: `CLAUDE.md` (MODIFY)

**Description**: Document enhanced filter system in project documentation per Constitution Principle VI.

**Actions**:

1. Add section to CLAUDE.md:

```markdown
### Enhanced KPI Trend Filter System (v0.8.1)

**Feature**: Multi-dimensional entity filtering with data-aware entity selection

**Architecture**:
- **Backend**: `/api/kpi/entities`, `/api/kpi/filter-options` endpoints
- **Frontend**: `FilterManager` (state), `CacheManager` (5-min TTL), `KPI_APPLICABILITY` (matrix)
- **Caching**: 5-minute server-side cache, manual refresh via `_refresh` parameter
- **Performance**: <1s entity list loads, <500ms count updates, <100ms KPI dropdown updates

**KPI Applicability Matrix**:
- Gantry: speed_mean, speed_std, free_flow_speed, speed_volatility_index, flow_mean, flow_p85, flow_p95, capacity_utilization, congestion_hours
- TollSquare: flow_mean, flow_p85, flow_p95, capacity_utilization
- OD: mtt_mean, mtt_std, tt50, tt85, tt95, flow_mean, flow_p85, flow_p95, capacity_utilization

**Testing**: API contract tests in `tests/test_api_endpoints.py`, performance tests in `tests/test_filter_logic.py`
```

2. Add to "Notable Features" section
3. Update "Quick Start" if needed

**Dependencies**: T018, T023, T029, T033 (all checkpoints)
**Acceptance**: CLAUDE.md updated, filter architecture documented clearly
**Estimated Time**: 15 minutes

---

## Summary & Next Steps

### Task Completion Status

| Phase                | Tasks     | Status  | Critical Path                       |
| -------------------- | --------- | ------- | ----------------------------------- |
| **Setup**      | T001-T003 | Pending | Required for all                    |
| **Foundation** | T004-T008 | Pending | **BLOCKING** all user stories |
| **US1 (P1)**   | T009-T018 | Pending | MVP core feature                    |
| **US2 (P2)**   | T019-T023 | Pending | Depends on US1                      |
| **US3 (P2)**   | T024-T029 | Pending | Depends on US1                      |
| **US4 (P3)**   | T030-T033 | Pending | Depends on US1-US3                  |
| **Polish**     | T034-T035 | Pending | Final validation                    |

**Total**: 35 tasks

### MVP Scope (Recommended First Release)

**Include**: Setup (T001-T003) + Foundation (T004-T008) + US1 (T009-T018)

**Rationale**: US1 delivers core value (prevents "no data" errors), establishes data-aware filtering foundation, independently testable.

**Estimated MVP Time**: ~8 hours (Setup: 25min, Foundation: 2h, US1: 5h, Testing: 45min)

### Parallel Execution Examples

**Setup Phase** (all parallel):

```
T001 [Setup .env.example] [P]
T002 [Setup CSS] [P]
T003 [Setup DB verification] [P]
```

**Foundation Phase** (backend + frontend parallel):

```
Backend: T004 [KPI matrix backend] → T005 [Cache manager]
Frontend: T006 [API client] → T007 [KPI matrix frontend] → T008 [Filter manager]
```

**US1 Phase** (tests → backend → frontend):

```
T009 [API test] → T010 [Backend /entities] → T011 [Performance test]
                                           → T012 [Frontend entity list] → T013 [KPI dropdown] → T014 [Manual test] → T015-T017 [Filters] → T018 [Checkpoint]
```

**US2-US4** (similar parallel pattern per user story)

### Test Execution Command

```bash
# Run all automated tests
pytest tests/test_api_endpoints.py tests/test_filter_logic.py tests/test_cache_behavior.py -v

# Expected: 10+ tests, 100% pass rate per Constitution Principle III
```

Performance Validation

| Metric              | Target       | Test Method               |
| ------------------- | ------------ | ------------------------- |
| Entity list load    | <1s (95%ile) | T011 performance test     |
| Entity count update | <500ms       | T024 console.log timing   |
| KPI dropdown update | <100ms       | T013 performance.now()    |
| Filter reset        | <1s          | T031 duration measurement |

### Post-MVP Enhancements

**Observability Stack** (Optional - FR-009):

- Sentry integration (frontend + backend)
- Prometheus metrics collection
- Grafana dashboard setup

**Estimated**: +4 hours (can be done incrementally after US1-US4)

---

## Dependencies Graph

```mermaid
graph TD
    A[T001-T003 Setup] --> B[T004-T008 Foundation]
    B --> C[T009-T018 US1]
    C --> D[T019-T023 US2]
    C --> E[T024-T029 US3]
    C --> F[T030-T033 US4]
    D --> G[T034-T035 Polish]
    E --> G
    F --> G

    style A fill:#e1f5ff
    style B fill:#ffe1e1
    style C fill:#e1ffe1
    style D fill:#fff5e1
    style E fill:#fff5e1
    style F fill:#ffe1ff
    style G fill:#f0f0f0
```

---

**Ready for Implementation**: Begin with T001 (Setup) → T004 (Foundation) → T009 (US1 MVP).

**Constitution Compliance**: ✅ Test-First approach enforced, 100% API test coverage target, SQL-First backend queries, no new database tables.
