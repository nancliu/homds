# Research & Technical Decisions

**Feature**: Enhanced Multi-Dimensional Entity Filter for KPI Trend Page
**Branch**: `004-kpi`
**Date**: 2025-10-15

## Overview

This document captures research findings and technical decisions for implementing data-aware, multi-dimensional entity filtering with full observability stack integration. All NEEDS CLARIFICATION items from Technical Context have been resolved through analysis of existing codebase patterns and best practices research.

---

## 1. Filter State Management Architecture

### Decision
**Client-side filter state management** using vanilla JavaScript with URL synchronization via `history.replaceState()`.

### Rationale
- **Existing pattern**: Current KPI trend page ([web/monitoring/kpi_trend.html](../../web/monitoring/kpi_trend.html)) already uses URL parameters for state (`dimension`, `pattern_type`, `kpi_name`, `entity_id`)
- **Constitution compliance**: No new framework dependencies (Principle V: Dependency Minimization)
- **Bookmarkability**: URL persistence enables sharing filtered views per FR-007
- **Performance**: Client-side state avoids server round-trips for filter UI updates (<100ms KPI dropdown update per SC-006)

### Alternatives Considered
1. **Server-side session storage** - Rejected: Adds server state complexity, prevents URL bookmarking
2. **React/Vue state management** - Rejected: Violates Constitution Principle V (no new frameworks), project uses vanilla JS
3. **LocalStorage persistence** - Rejected: Doesn't support sharing, URL params are sufficient

### Implementation Approach
```javascript
// Centralized filter state object
const filterState = {
    dimension: 'gantry',
    pattern_type: 'workday',
    kpi_name: 'speed_mean',
    route_code: null,
    direction: null,
    entity_id: null
};

// Update URL on filter changes
function updateFilterState(key, value) {
    filterState[key] = value;
    const url = new URL(window.location);
    Object.keys(filterState).forEach(k => {
        if (filterState[k]) {
            url.searchParams.set(k, filterState[k]);
        } else {
            url.searchParams.delete(k);
        }
    });
    history.replaceState({}, '', url); // FR-007.4: Avoid history pollution
}
```

---

## 2. Entity List Query Optimization

### Decision
**Single SQL query with LEFT JOIN** on `highway.batch_kpi_summary` + `dim.*` tables, filtered by (dimension, pattern_type, kpi_name).

### Rationale
- **SQL-First** (Constitution Principle I): All filtering logic in database, not application layer
- **Performance**: Indexed columns (dimension, pattern_type, entity_id) ensure <1s query time per SC-002
- **Data consistency**: JOIN ensures only entities with actual KPI data are returned (no orphaned references)

### SQL Query Pattern
```sql
-- /api/kpi/entities endpoint query
SELECT DISTINCT
    bks.entity_id,
    COALESCE(g.gantry_name, ts.tollsquare_name,
             o.origin_gantry_id || '-' || o.destination_gantry_id) AS name,
    g.route_code,
    g.gantry_pos_desc AS direction,
    bks.dimension
FROM highway.batch_kpi_summary bks
LEFT JOIN dim.point_gantry g ON bks.entity_id = g.gantry_id AND bks.dimension = 'gantry'
LEFT JOIN dim.point_toll_square ts ON bks.entity_id = ts.tollsquare_code
    AND bks.dimension IN ('tollsquare_on', 'tollsquare_off')
LEFT JOIN (
    SELECT DISTINCT origin_gantry_id, destination_gantry_id,
           origin_gantry_id || '-' || destination_gantry_id AS entity_id
    FROM baseline.baseflow_pattern_od
) o ON bks.entity_id = o.entity_id AND bks.dimension = 'od'
WHERE bks.dimension = %s
  AND bks.pattern_type = %s
  AND bks.{kpi_name} IS NOT NULL  -- Data availability check
  AND (%s IS NULL OR g.route_code = %s)  -- Optional route filter
  AND (%s IS NULL OR g.gantry_pos_desc = %s)  -- Optional direction filter
ORDER BY name;
```

### Performance Validation
- **Indexes required** (already exist per CLAUDE.md):
  - `highway.batch_kpi_summary`: (dimension, pattern_type, entity_id)
  - `dim.point_gantry`: (gantry_id, route_code)
  - `dim.point_toll_square`: (tollsquare_code)
- **Expected query time**: <500ms for 246 gantries per Constitution (Database Performance <2s API response)

### Alternatives Considered
1. **Separate queries per dimension** - Rejected: N+1 query pattern, slower
2. **Client-side JOIN** - Rejected: Violates SQL-First principle, inefficient for 3000 OD pairs
3. **Materialized view** - Rejected: Adds schema complexity, refresh overhead

---

## 3. KPI Applicability Matrix Implementation

### Decision
**Static JavaScript object** with KPI-dimension mapping, synced with backend validation.

### Rationale
- **Existing pattern**: [web/monitoring/kpi_trend.html](../../web/monitoring/kpi_trend.html#L685-L730) already defines `KPI_APPLICABILITY` object
- **Performance**: Client-side matrix enables <100ms KPI dropdown update (SC-006) without server round-trip
- **Maintainability**: Single source of truth in CLAUDE.md, replicated to frontend/backend for validation

### Frontend Implementation
```javascript
// Extend existing KPI_APPLICABILITY from kpi_trend.html
const KPI_APPLICABILITY = {
    'gantry': [
        { value: 'speed_mean', label: '平均速度' },
        { value: 'speed_std', label: '速度标准差' },
        { value: 'free_flow_speed', label: '自由流速度' },
        { value: 'speed_volatility_index', label: '速度波动指数' },
        { value: 'flow_mean', label: '平均流量' },
        { value: 'flow_p85', label: '流量P85' },
        { value: 'flow_p95', label: '流量P95' },
        { value: 'capacity_utilization', label: '容量利用率' },
        { value: 'congestion_hours', label: '拥堵时长' }
    ],
    'tollsquare_on': [
        { value: 'flow_mean', label: '平均流量' },
        { value: 'flow_p85', label: '流量P85' },
        { value: 'flow_p95', label: '流量P95' },
        { value: 'capacity_utilization', label: '容量利用率' }
    ],
    'tollsquare_off': [
        { value: 'flow_mean', label: '平均流量' },
        { value: 'flow_p85', label: '流量P85' },
        { value: 'flow_p95', label: '流量P95' },
        { value: 'capacity_utilization', label: '容量利用率' }
    ],
    'od': [
        { value: 'mtt_mean', label: '平均行程时间' },
        { value: 'mtt_std', label: '行程时间标准差' },
        { value: 'tt50', label: 'TT50' },
        { value: 'tt85', label: 'TT85' },
        { value: 'tt95', label: 'TT95' },
        { value: 'flow_mean', label: '平均流量' },
        { value: 'flow_p85', label: '流量P85' },
        { value: 'flow_p95', label: '流量P95' },
        { value: 'capacity_utilization', label: '容量利用率' }
    ]
};

// Cascade KPI dropdown on dimension change
function updateKPIDropdown(dimension) {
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
    }
}
```

### Backend Validation
```python
# api/routes/kpi.py - Extend existing valid_kpi_fields validation
def validate_kpi_dimension(kpi_name, dimension):
    """Validate KPI is applicable to dimension per FR-002.3"""
    KPI_DIMENSION_MATRIX = {
        'gantry': ['speed_mean', 'speed_std', 'free_flow_speed',
                   'speed_volatility_index', 'flow_mean', 'flow_p85',
                   'flow_p95', 'capacity_utilization', 'congestion_hours'],
        'tollsquare_on': ['flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'],
        'tollsquare_off': ['flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'],
        'od': ['mtt_mean', 'mtt_std', 'tt50', 'tt85', 'tt95',
               'flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization']
    }

    if kpi_name not in KPI_DIMENSION_MATRIX.get(dimension, []):
        raise ValueError(f"KPI '{kpi_name}' not applicable to dimension '{dimension}'")
```

---

## 4. Cache Strategy with Manual Refresh

### Decision
**Server-side in-memory cache (5-minute TTL)** with client-side refresh button and cache-busting parameters.

### Rationale
- **Existing pattern**: [api/routes/kpi.py](../../api/routes/kpi.py#L13-L118) already implements `_in_memory_cache` with TTL
- **Performance**: Reduces database load for repeated filter changes (SC-002: <1s load time)
- **Data freshness**: Manual refresh button per FR-010 allows users to bypass cache when new batches arrive

### Backend Cache Implementation
```python
# api/middleware/cache.py (NEW)
import time
from functools import wraps

_entity_list_cache = {}  # Key: (dimension, pattern_type, kpi_name, route, direction) -> (expire_ts, data)

def cache_entity_list(ttl_seconds=300):
    """Cache entity list responses for 5 minutes per FR-010.3"""
    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            # Check for cache-busting parameter (manual refresh)
            force_refresh = request.args.get('_refresh')
            if force_refresh:
                # FR-010.4: Cache-busting via timestamp parameter
                return func(*args, **kwargs)

            # Build cache key from filter parameters
            cache_key = (
                request.args.get('dimension'),
                request.args.get('pattern_type'),
                request.args.get('kpi_name'),
                request.args.get('route_code'),
                request.args.get('direction')
            )

            # Check cache
            cached_entry = _entity_list_cache.get(cache_key)
            if cached_entry:
                expire_ts, data = cached_entry
                if time.time() < expire_ts:
                    return jsonify(data)

            # Cache miss - execute query
            result = func(*args, **kwargs)
            _entity_list_cache[cache_key] = (time.time() + ttl_seconds, result.json)
            return result

        return wrapper
    return decorator
```

### Frontend Refresh Button
```javascript
// FR-010.1: Manual refresh button
function handleManualRefresh() {
    const refreshBtn = document.getElementById('refresh-btn');
    refreshBtn.disabled = true;
    refreshBtn.innerHTML = '<span class="spinner-border spinner-border-sm"></span> 刷新中...';

    // FR-010.4: Add cache-busting timestamp
    const params = new URLSearchParams(filterState);
    params.set('_refresh', Date.now());

    apiClient.getEntities(params)
        .then(response => {
            updateEntityList(response.data.entities);
            showToast('数据已刷新', 'success');
        })
        .catch(error => {
            showToast('刷新失败: ' + error.message, 'error');
        })
        .finally(() => {
            refreshBtn.disabled = false;
            refreshBtn.innerHTML = '<i class="fa fa-refresh"></i> 刷新';
        });
}
```

### Alternatives Considered
1. **Redis cache** - Rejected: Adds external dependency, overkill for <100 concurrent users
2. **Client-side cache only** - Rejected: Doesn't reduce database load
3. **No cache** - Rejected: Repeated filter changes hammer database

---

## 5. Observability Stack Integration

### Decision
**Sentry (error tracking) + Prometheus (metrics) + Grafana (dashboards)** with optional MVP deployment.

### Rationale
- **Success criteria dependency**: SC-001 (<2% error rate), SC-002 (95th percentile <1s), SC-008 (90% retry success) require structured metrics per FR-009
- **Industry standard**: Sentry + Prometheus + Grafana is proven observability stack for web applications
- **Incremental adoption**: Core filtering (FR-001 through FR-008) works without observability - can add post-MVP

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      Grafana Dashboard                       │
│  ┌─────────────────────────────────────────────────────────┐│
│  │ KPI Filter Performance (Real-Time)                      ││
│  │ - Entity List Load Time (p50/p95/p99)                   ││
│  │ - Filter Change Latency                                 ││
│  │ - Error Rate by Dimension                               ││
│  │ - Cache Hit/Miss Ratio                                  ││
│  └─────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────┘
                              ↑
                              │ Queries
                              │
┌─────────────────────────────────────────────────────────────┐
│                    Prometheus Server                         │
│  - Scrapes /metrics endpoint every 15s                      │
│  - Stores time-series data                                  │
│  - Alert rules for SC violations                            │
└─────────────────────────────────────────────────────────────┘
                              ↑
                              │ Metrics Push
                              │
┌──────────────────────────────────────────────────────────────┐
│                Flask Backend (api/middleware/observability.py)│
│  ┌──────────────────────────────────────────────────────────┐│
│  │ Prometheus Python Client                                 ││
│  │ - entity_list_load_time_seconds (Histogram)             ││
│  │ - filter_change_count (Counter)                         ││
│  │ - api_error_rate (Gauge)                                ││
│  │ - cache_hit_ratio (Gauge)                               ││
│  └──────────────────────────────────────────────────────────┘│
│  ┌──────────────────────────────────────────────────────────┐│
│  │ Sentry Python SDK                                        ││
│  │ - Capture exceptions in /api/kpi/entities               ││
│  │ - Add filter context to error reports                   ││
│  └──────────────────────────────────────────────────────────┘│
└──────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────┐
│       Frontend (web/js/observability-client.js)              │
│  ┌──────────────────────────────────────────────────────────┐│
│  │ Sentry JavaScript SDK                                    ││
│  │ - Capture JS exceptions                                  ││
│  │ - Track filter interaction errors                        ││
│  │ - Add filter state to error context                      ││
│  └──────────────────────────────────────────────────────────┘│
│  ┌──────────────────────────────────────────────────────────┐│
│  │ Performance API                                           ││
│  │ - Measure entity list load time (performance.now())      ││
│  │ - Send to backend /metrics endpoint                      ││
│  └──────────────────────────────────────────────────────────┘│
└──────────────────────────────────────────────────────────────┘
```

### Dependencies
- **Sentry SDK**: `sentry-sdk[flask]` (Python), `@sentry/browser` (JavaScript)
- **Prometheus**: `prometheus-client` (Python), Prometheus server (Docker image)
- **Grafana**: Grafana server (Docker image), pre-built dashboard JSON

### Configuration (.env additions)
```bash
# Frontend Sentry
SENTRY_DSN_FRONTEND=https://examplePublicKey@o0.ingest.sentry.io/0

# Backend Sentry
SENTRY_DSN_BACKEND=https://examplePublicKey@o0.ingest.sentry.io/0

# Prometheus
PROMETHEUS_ENDPOINT=http://localhost:9090
PROMETHEUS_SCRAPE_PORT=5001  # Flask /metrics endpoint

# Grafana
GRAFANA_URL=http://localhost:3000
```

### Alternatives Considered
1. **Basic console logging** - Rejected: Cannot measure SC-001, SC-002, SC-008
2. **ELK stack** - Rejected: Heavier infrastructure, Prometheus better for metrics
3. **Custom metrics dashboard** - Rejected: Reinventing wheel, Grafana is industry standard

### Mitigation for Constitution Principle V
**Observability is optional for MVP**:
- Phase 1: Deploy core filtering (FR-001 through FR-008) without Sentry/Prometheus
- Phase 2: Add observability incrementally after validating core functionality
- This preserves Constitution Principle V while enabling future SC validation

---

## 6. Race Condition Handling

### Decision
**AbortController API** to cancel stale fetch requests when new filter changes occur.

### Rationale
- **Browser native**: No new dependencies (Constitution Principle V)
- **SC-007 compliance**: Handles rapid filter changes (5+ in 2 seconds) without stale data
- **Existing pattern**: Fetch API supports AbortController per [MDN documentation](https://developer.mozilla.org/en-US/docs/Web/API/AbortController)

### Implementation
```javascript
// FR-006.3: Handle race conditions via AbortController
let currentFetchController = null;

async function loadEntityList(filterParams) {
    // Cancel previous request if still pending
    if (currentFetchController) {
        currentFetchController.abort();
    }

    // Create new AbortController for this request
    currentFetchController = new AbortController();
    const signal = currentFetchController.signal;

    try {
        const response = await fetch('/api/kpi/entities?' + new URLSearchParams(filterParams), {
            signal: signal
        });

        if (!response.ok) throw new Error(`HTTP ${response.status}`);

        const data = await response.json();
        updateEntityDropdown(data.entities);
        currentFetchController = null;  // Clear on success
    } catch (error) {
        if (error.name === 'AbortError') {
            console.log('Request cancelled (newer request in flight)');
            return;  // Don't show error for cancelled requests
        }
        showErrorState(error.message);
    }
}
```

### Alternatives Considered
1. **Request timestamp comparison** - Rejected: More complex, prone to timing issues
2. **Debouncing** - Rejected: Adds latency, users expect instant feedback per SC-006
3. **Request queue** - Rejected: Overkill for simple cancellation use case

---

## 7. URL State Restoration Validation

### Decision
**Two-phase validation**: (1) Parse URL params on page load, (2) Validate against available options from API.

### Rationale
- **FR-007.3**: Bookmarked URLs may reference stale filter values (e.g., route_code no longer exists)
- **User experience**: Show validation warnings instead of silent failures
- **Data integrity**: Prevent invalid filter combinations from querying database

### Implementation
```javascript
// FR-007.2: Restore filter state from URL
async function restoreFilterStateFromURL() {
    const urlParams = new URLSearchParams(window.location.search);

    // Phase 1: Parse URL parameters
    const urlState = {
        dimension: urlParams.get('dimension') || 'gantry',
        pattern_type: urlParams.get('pattern_type') || 'workday',
        kpi_name: urlParams.get('kpi_name') || 'speed_mean',
        route_code: urlParams.get('route_code'),
        direction: urlParams.get('direction'),
        entity_id: urlParams.get('entity_id')
    };

    // Phase 2: Validate against available options
    const filterOptions = await apiClient.getFilterOptions({ dimension: urlState.dimension });
    const availableRoutes = filterOptions.data.filter_options.routes.map(r => r.route_code);

    // FR-007.3: Show validation warnings for mismatches
    if (urlState.route_code && !availableRoutes.includes(urlState.route_code)) {
        showToast(`警告: 路线 "${urlState.route_code}" 在当前维度下不可用，已重置为"全部路线"`, 'warning');
        urlState.route_code = null;
    }

    // Apply validated state
    applyFilterState(urlState);
}
```

---

## 8. Performance Monitoring Strategy

### Decision
**Performance.now() timing** for client-side metrics + backend request duration logging.

### Rationale
- **SC-002 validation**: Measure entity list load time (<1s for 95th percentile)
- **No dependencies**: `performance.now()` is browser native API
- **Backend correlation**: Match client-side timing with backend query duration

### Implementation
```javascript
// Measure entity list load time (SC-002 validation)
async function loadEntityListWithTiming(filterParams) {
    const startTime = performance.now();

    try {
        const response = await apiClient.getEntities(filterParams);
        const loadTime = performance.now() - startTime;

        // Send timing to observability backend (if enabled)
        if (window.observabilityClient) {
            observabilityClient.recordMetric('entity_list_load_time_ms', loadTime, {
                dimension: filterParams.dimension,
                entity_count: response.data.entities.length
            });
        }

        // Log to console for development
        console.log(`Entity list loaded in ${loadTime.toFixed(0)}ms (${response.data.entities.length} entities)`);

        return response;
    } catch (error) {
        const loadTime = performance.now() - startTime;
        console.error(`Entity list load failed after ${loadTime.toFixed(0)}ms:`, error);
        throw error;
    }
}
```

---

## Summary of Research Outcomes

| Research Area | Decision | Key Rationale |
|---------------|----------|---------------|
| **Filter State Management** | Client-side with URL sync | Existing pattern, no new dependencies, bookmarkable |
| **Entity List Query** | Single SQL with LEFT JOIN | SQL-First principle, indexed columns, <1s performance |
| **KPI Applicability Matrix** | Static JS object + backend validation | Extends existing pattern, <100ms dropdown update |
| **Cache Strategy** | 5-minute in-memory cache + manual refresh | Extends existing pattern, reduces DB load, user control |
| **Observability Stack** | Sentry + Prometheus + Grafana (optional MVP) | Required for SC validation, incremental adoption |
| **Race Condition Handling** | AbortController API | Browser native, no dependencies, SC-007 compliance |
| **URL Validation** | Two-phase validation | Prevents stale bookmarks, user-friendly warnings |
| **Performance Monitoring** | performance.now() + backend logs | Browser native, correlates with backend metrics |

**All NEEDS CLARIFICATION items from Technical Context have been resolved.** Proceeding to Phase 1: Design & Contracts.
