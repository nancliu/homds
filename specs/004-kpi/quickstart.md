# Quick Start Guide: Enhanced Multi-Dimensional Entity Filter

**Feature**: Enhanced Multi-Dimensional Entity Filter for KPI Trend Page
**Branch**: `004-kpi`
**Date**: 2025-10-15

## Overview

This guide helps developers quickly understand and start working on the multi-dimensional entity filter feature for the KPI trend page. The feature enhances the existing `web/monitoring/kpi_trend.html` page with data-aware filtering, real-time feedback, and optional observability stack integration.

---

## Prerequisites

### Required

- Python 3.11+ with Flask 2.x
- PostgreSQL 14+ with PostGIS extension
- Modern web browser (Chrome 90+, Firefox 88+, Safari 14+, Edge 90+)
- Existing HOMDS v0.8.0 environment (database, API server, frontend)

### Optional (for observability)

- Sentry account (frontend + backend projects)
- Prometheus server (Docker: `prom/prometheus:latest`)
- Grafana server (Docker: `grafana/grafana:latest`)

---

## Quick Start (5 Minutes)

### 1. Database Verification

Verify existing tables and indexes:

```bash
psql -P pager=off -c "
SELECT schemaname, tablename, indexname
FROM pg_indexes
WHERE tablename IN ('batch_kpi_summary', 'point_gantry', 'point_toll_square')
  AND schemaname IN ('highway', 'dim')
ORDER BY tablename, indexname;
"
```

**Expected output**: Indexes on (dimension, pattern_type, entity_id) for `batch_kpi_summary`.

### 2. Backend API Extension

Add new endpoints to `api/routes/kpi.py`:

```python
@kpi_bp.route('/entities', methods=['GET'])
def get_entities():
    """FR-001: Get filtered entity list with KPI data availability"""
    dimension = request.args.get('dimension', 'gantry')
    pattern_type = request.args.get('pattern_type', 'workday')
    kpi_name = request.args.get('kpi_name')
    route_code = request.args.get('route_code')
    direction = request.args.get('direction')

    # Validate KPI-dimension combination (FR-002.3)
    validate_kpi_dimension(kpi_name, dimension)

    # Build SQL query (see research.md Section 2 for full query)
    query = """
        SELECT DISTINCT
            bks.entity_id,
            COALESCE(g.gantry_name, ts.tollsquare_name, ...) AS name,
            ...
        FROM highway.batch_kpi_summary bks
        LEFT JOIN dim.point_gantry g ON ...
        WHERE bks.dimension = %s
          AND bks.pattern_type = %s
          AND bks.{kpi_name} IS NOT NULL
        ORDER BY name
    """

    entities = db.execute_query(query, (dimension, pattern_type, ...))

    return jsonify({
        'code': 0,
        'message': 'success',
        'data': {
            'entities': entities,
            'count': len(entities),
            'dimension': dimension,
            'pattern_type': pattern_type
        }
    })


@kpi_bp.route('/filter-options', methods=['GET'])
def get_filter_options():
    """FR-008: Get available filter options for dimension"""
    dimension = request.args.get('dimension', 'gantry')

    # Query routes, directions, demonstrations
    # (see research.md Section 7 for full implementation)

    return jsonify({
        'code': 0,
        'message': 'success',
        'data': {
            'filter_options': {
                'routes': [...],
                'directions': [...],
                'demonstrations': [...]
            }
        }
    })
```

### 3. Frontend Integration

Extend `web/js/api-client.js`:

```javascript
// Add new API methods
async getEntities(params = {}) {
    return this.get('/kpi/entities', params);
}

async getFilterOptions(params = {}) {
    return this.get('/kpi/filter-options', params);
}
```

Enhance `web/monitoring/kpi_trend.html`:

```javascript
// Load entity list on filter change
async function loadEntityList() {
    const params = {
        dimension: currentDimension,
        pattern_type: currentPatternType,
        kpi_name: currentKpiName,
        route_code: currentRouteCode,
        direction: currentDirection
    };

    const response = await apiClient.getEntities(params);

    if (response.code === 0) {
        updateEntityDropdown(response.data.entities);
        updateEntityCountBadge(response.data.count);
    }
}

// Update KPI dropdown on dimension change (FR-002.2)
function updateKPIDropdown(dimension) {
    const applicableKPIs = KPI_APPLICABILITY[dimension] || [];
    const kpiSelect = document.getElementById('kpi-filter');

    kpiSelect.innerHTML = '';
    applicableKPIs.forEach(kpi => {
        const option = document.createElement('option');
        option.value = kpi.value;
        option.textContent = kpi.label;
        kpiSelect.appendChild(option);
    });

    if (applicableKPIs.length > 0) {
        kpiSelect.value = applicableKPIs[0].value;
    }
}
```

### 4. Test the Feature

```bash
# Start Flask API server
python api/app.py

# Start frontend server
npx http-server web/ -p 8080 -c-1

# Open browser
# http://localhost:8080/monitoring/kpi_trend.html

# Test:
# 1. Change dimension → KPI dropdown updates
# 2. Select route → Entity list filters
# 3. Select entity → Trend chart loads
# 4. Check entity count badge updates
```

---

## Development Workflow

### File Structure

```
api/
├── routes/
│   └── kpi.py                    # ADD: /entities, /filter-options endpoints
├── middleware/
│   ├── observability.py          # NEW: Sentry + Prometheus (optional)
│   └── cache.py                  # NEW: 5-minute cache with manual refresh

web/
├── monitoring/
│   └── kpi_trend.html            # MODIFY: Add filter controls
├── js/
│   ├── api-client.js             # MODIFY: Add getEntities(), getFilterOptions()
│   ├── filter-manager.js         # NEW: Centralized filter state
│   ├── cache-manager.js          # NEW: Client-side cache + refresh button
│   └── observability-client.js   # NEW: Sentry integration (optional)

tests/
├── test_api_endpoints.py         # ADD: Tests for new endpoints
├── test_filter_logic.py          # NEW: Unit tests for filter cascading
└── test_cache_behavior.py        # NEW: Cache TTL and refresh tests
```

### Testing Checklist

- [ ] `/api/kpi/entities` returns entities with data for dimension/pattern/KPI
- [ ] `/api/kpi/filter-options` returns routes/directions for dimension
- [ ] KPI dropdown updates within 100ms on dimension change (SC-006)
- [ ] Entity list loads within 1 second (SC-002)
- [ ] Entity count badge shows correct count
- [ ] Route filter reduces entity list
- [ ] Manual refresh button bypasses cache
- [ ] URL params restore filter state correctly
- [ ] Race conditions handled (rapid filter changes)
- [ ] Error states display helpful messages

---

## Common Development Tasks

### Add New KPI to Applicability Matrix

1. **Update frontend** (`web/monitoring/kpi_trend.html` or shared module):

```javascript
const KPI_APPLICABILITY = {
    'gantry': [
        ...existing KPIs...,
        { value: 'new_kpi', label: 'New KPI Label', unit: 'km/h' }
    ]
};
```

2. **Update backend validation** (`api/routes/kpi.py`):

```python
KPI_DIMENSION_MATRIX = {
    'gantry': [...existing..., 'new_kpi']
}
```

3. **Test**: Verify new KPI appears in dropdown for gantry dimension.

### Add New Filter Attribute

1. **Extend filter state** (frontend):

```javascript
const filterState = {
    ...existing fields...,
    new_filter_attr: null
};
```

2. **Update entity list query** (`api/routes/kpi.py`):

```python
@kpi_bp.route('/entities', methods=['GET'])
def get_entities():
    new_filter_attr = request.args.get('new_filter_attr')
    # Add WHERE clause for new filter
    query += " AND (%s IS NULL OR table.new_attr = %s)"
    params.append(new_filter_attr)
    params.append(new_filter_attr)
```

3. **Add filter UI control** (`web/monitoring/kpi_trend.html`):

```html
<select id="new-filter-select" class="filter-select">
    <option value="">All Values</option>
    <!-- Populate from API -->
</select>
```

### Debug "No Data" Errors

If users see "no data" after entity selection:

1. **Check database**:

```sql
SELECT batch_id, entity_id, speed_mean, flow_mean
FROM highway.batch_kpi_summary
WHERE entity_id = 'G000551001000110010'
  AND dimension = 'gantry'
  AND pattern_type = 'workday';
```

2. **Verify KPI column**:

```sql
SELECT column_name
FROM information_schema.columns
WHERE table_schema = 'highway'
  AND table_name = 'batch_kpi_summary'
  AND column_name = 'speed_mean';
```

3. **Check frontend console**:

- Open DevTools → Console tab
- Look for API request errors
- Verify `entity_id` is correctly passed to `/api/kpi/trend`

---

## Optional: Observability Stack Setup

### Sentry (Error Tracking)

1. **Sign up**: https://sentry.io (free tier available)

2. **Create projects**:
   - Frontend project (JavaScript)
   - Backend project (Python/Flask)

3. **Add to `.env`**:

```bash
SENTRY_DSN_FRONTEND=https://xxx@xxx.ingest.sentry.io/xxx
SENTRY_DSN_BACKEND=https://yyy@yyy.ingest.sentry.io/yyy
```

4. **Install SDKs**:

```bash
# Backend
pip install sentry-sdk[flask]

# Frontend (add to HTML)
<script src="https://browser.sentry-cdn.com/7.x/bundle.min.js"></script>
```

5. **Initialize** (see `research.md` Section 5 for code).

### Prometheus + Grafana (Metrics)

1. **Start Prometheus**:

```bash
docker run -d \
  -p 9090:9090 \
  -v $(pwd)/config/prometheus.yml:/etc/prometheus/prometheus.yml \
  prom/prometheus
```

2. **Start Grafana**:

```bash
docker run -d -p 3000:3000 grafana/grafana
```

3. **Install Python client**:

```bash
pip install prometheus-client
```

4. **Add metrics endpoint** (`api/routes/metrics.py`):

```python
from prometheus_client import Histogram, Counter, generate_latest

entity_list_load_time = Histogram('entity_list_load_time_seconds',
                                   'Entity list load time')
filter_change_count = Counter('filter_change_total', 'Filter changes')

@metrics_bp.route('/metrics', methods=['GET'])
def metrics():
    return generate_latest(), 200, {'Content-Type': 'text/plain'}
```

5. **Configure Grafana**:
   - Add Prometheus data source: http://localhost:9090
   - Import dashboard (JSON template in repo)

---

## Performance Benchmarking

### Entity List Load Time (SC-002)

```javascript
// Measure in browser DevTools Performance tab
async function benchmarkEntityList() {
    const params = { dimension: 'gantry', pattern_type: 'workday', kpi_name: 'speed_mean' };

    console.time('Entity List Load');
    const response = await apiClient.getEntities(params);
    console.timeEnd('Entity List Load');

    console.log(`Loaded ${response.data.count} entities`);
    // Target: <1000ms for 95th percentile
}

benchmarkEntityList();
```

### Backend Query Time

```python
# Add to /api/kpi/entities endpoint
import time
start = time.time()
entities = db.execute_query(query, params)
duration = (time.time() - start) * 1000
logger.info(f"Entity list query took {duration:.0f}ms (count={len(entities)})")
```

---

## Troubleshooting

### Issue: Entity dropdown shows "0 entities"

**Cause**: No entities match filter combination or KPI data missing.

**Fix**:
1. Check if `batch_kpi_summary` has data for dimension/pattern:

```sql
SELECT dimension, pattern_type, COUNT(DISTINCT entity_id)
FROM highway.batch_kpi_summary
WHERE dimension = 'gantry'
GROUP BY dimension, pattern_type;
```

2. Verify KPI column exists and has non-null values:

```sql
SELECT COUNT(*) FROM highway.batch_kpi_summary
WHERE dimension = 'gantry'
  AND pattern_type = 'workday'
  AND speed_mean IS NOT NULL;
```

### Issue: KPI dropdown doesn't update on dimension change

**Cause**: `updateKPIDropdown()` not called or `KPI_APPLICABILITY` object missing.

**Fix**:
1. Verify dimension change event listener:

```javascript
document.getElementById('dimension-filter').addEventListener('change', function() {
    const newDimension = this.value;
    updateKPIDropdown(newDimension);  // Must call this
});
```

2. Check browser console for errors.

### Issue: Cache not bypassed by refresh button

**Cause**: `_refresh` parameter not added to request.

**Fix**:

```javascript
function handleManualRefresh() {
    const params = { ...filterState, _refresh: Date.now() };  // Add timestamp
    apiClient.getEntities(params).then(...);
}
```

---

## Next Steps

1. **Phase 2 (Tasks)**: Run `/speckit.tasks` to generate implementation task breakdown
2. **Implementation**: Follow tasks.md for step-by-step development
3. **Testing**: Run `pytest tests/test_filter_logic.py` after each task
4. **Review**: Check Constitution compliance before PR
5. **Deploy**: Follow deployment checklist in `plan.md` (Quality Gates section)

---

## Resources

- **Spec**: [spec.md](spec.md) - Full feature requirements
- **Research**: [research.md](research.md) - Technical decisions and architecture
- **Data Model**: [data-model.md](data-model.md) - Entity relationships
- **API Contracts**: [contracts/](contracts/) - OpenAPI specifications
- **Implementation Plan**: [plan.md](plan.md) - Architecture and Constitution check

---

## Contact

For questions or issues, refer to the [HOMDS Constitution](../../.specify/memory/constitution.md) and project documentation in [CLAUDE.md](../../CLAUDE.md).
