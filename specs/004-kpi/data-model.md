# Data Model

**Feature**: Enhanced Multi-Dimensional Entity Filter for KPI Trend Page
**Branch**: `004-kpi`
**Date**: 2025-10-15

## Overview

This feature uses **existing database tables** without schema modifications. All data entities are read-only queries against `highway.batch_kpi_summary`, `dim.*`, and `baseline.*` schemas. No new tables or columns are created.

---

## 1. Entity Filter State

**Type**: Client-side JavaScript object (transient, URL-persisted)

**Purpose**: Represents current filter configuration for entity list queries.

### Attributes

| Field | Type | Required | Default | Validation | Description |
|-------|------|----------|---------|------------|-------------|
| `dimension` | String | Yes | `'gantry'` | Enum: `['gantry', 'tollsquare_on', 'tollsquare_off', 'od']` | Active dimension type |
| `pattern_type` | String | Yes | `'workday'` | Enum: `['workday', 'weekend', 'holiday_free', 'holiday_nofree']` | Time pattern for KPI data |
| `kpi_name` | String | Yes | `'speed_mean'` | Must be in `KPI_APPLICABILITY[dimension]` | Selected KPI metric |
| `route_code` | String | No | `null` | Must exist in `dim.point_gantry.route_code` | Optional route filter |
| `direction` | String | No | `null` | Enum: `['上行', '下行']` for gantry; varies by dimension | Optional direction filter |
| `demonstration_id` | Integer | No | `null` | Must exist in `dim.dim_demonstration.demonstration_id` | Optional demonstration segment filter |
| `od_type` | String | No | `null` | Enum: `['gantry', 'tollsquare']` (OD dimension only) | Optional OD pair type filter |
| `entity_id` | String | No | `null` | Must exist in filtered entity list | Selected entity for trend analysis |

### State Transitions

```
Initial Load
    ↓
URL Params Parsed → Filter State Restored
    ↓
[User changes dimension]
    ↓
KPI dropdown updated (FR-002.2) → First KPI auto-selected
Dimension-specific filters cleared (FR-003.3)
Entity list cleared (entity_id = null)
    ↓
[User changes pattern/route/direction]
    ↓
Entity list refreshed → Count updated
    ↓
[User selects entity]
    ↓
Trend chart loaded → entity_id persisted to URL
```

### Relationships

- **Drives**: `/api/kpi/entities` query parameters
- **Persisted in**: URL query string via `history.replaceState()`
- **Validated against**: `/api/kpi/filter-options` response

---

## 2. Filtered Entity

**Type**: Server-side query result (derived from `highway.batch_kpi_summary` + `dim.*` tables)

**Purpose**: Represents entities that pass all active filter criteria and have KPI data availability.

### Attributes

| Field | Type | Nullable | Source | Description |
|-------|------|----------|--------|-------------|
| `entity_id` | String | No | `highway.batch_kpi_summary.entity_id` | Unique identifier (gantry_id, tollsquare_code, or OD pair) |
| `name` | String | No | `dim.point_gantry.gantry_name` OR `dim.point_toll_square.tollsquare_name` OR constructed OD label | Human-readable entity name |
| `dimension` | String | No | `highway.batch_kpi_summary.dimension` | Entity dimension type |
| `route_code` | String | Yes | `dim.point_gantry.route_code` OR `dim.point_toll_square.route_code` | Route association (null for OD pairs) |
| `route_name` | String | Yes | `dim.dim_route.route_name` | Route display name (null for OD pairs) |
| `section_code` | String | Yes | `dim.point_gantry.section_code` | Section association (gantry only) |
| `direction` | String | Yes | `dim.point_gantry.gantry_pos_desc` OR `dim.point_toll_square.direction` | Direction label (dimension-specific) |
| `od_type` | String | Yes | Derived from `baseline.baseflow_pattern_od` | OD pair type (OD dimension only) |
| `has_data` | Boolean | No | Derived: `batch_kpi_summary.{kpi_name} IS NOT NULL` | Data availability flag |
| `batch_count` | Integer | Yes | Derived: `COUNT(DISTINCT batch_id)` | Number of batches with data (optional metadata) |

### Data Sources

```sql
-- Primary table: highway.batch_kpi_summary
-- Columns: batch_id, entity_id, dimension, pattern_type, [all KPI columns]
-- Indexes: (dimension, pattern_type, entity_id)

-- Dimension-specific joins:
-- Gantry: dim.point_gantry (gantry_id, gantry_name, route_code, section_code, gantry_pos_desc)
-- TollSquare: dim.point_toll_square (tollsquare_code, tollsquare_name, route_code, direction)
-- OD: baseline.baseflow_pattern_od (origin_gantry_id, destination_gantry_id)
```

### Validation Rules

1. **Uniqueness**: `entity_id` must be unique within a dimension
2. **Data Availability**: Entity must have at least 1 batch with non-null KPI value for current `pattern_type`
3. **KPI Applicability**: `kpi_name` must be valid for `dimension` per KPI applicability matrix
4. **Filter Matching**: Entity must match all active filters (route_code, direction, demonstration_id, od_type)

### Relationships

- **Filtered by**: `Entity Filter State` (1:N relationship - one filter state produces N entities)
- **Used in**: Entity dropdown population, entity count badge
- **Linked to**: Trend chart data via `entity_id`

---

## 3. KPI Applicability Rule

**Type**: Static configuration object (frontend JavaScript + backend Python)

**Purpose**: Defines which KPI metrics are valid for which dimension types.

### Structure

```javascript
// Frontend: web/js/shared/kpi-applicability.js (NEW)
const KPI_APPLICABILITY = {
    'gantry': [
        { value: 'speed_mean', label: '平均速度', unit: 'km/h' },
        { value: 'speed_std', label: '速度标准差', unit: 'km/h' },
        { value: 'free_flow_speed', label: '自由流速度', unit: 'km/h' },
        { value: 'speed_volatility_index', label: '速度波动指数', unit: '%' },
        { value: 'flow_mean', label: '平均流量', unit: 'veh/h' },
        { value: 'flow_p85', label: '流量P85', unit: 'veh/h' },
        { value: 'flow_p95', label: '流量P95', unit: 'veh/h' },
        { value: 'capacity_utilization', label: '容量利用率', unit: '%' },
        { value: 'congestion_hours', label: '拥堵时长', unit: '小时' }
    ],
    'tollsquare_on': [
        { value: 'flow_mean', label: '平均流量', unit: 'veh/h' },
        { value: 'flow_p85', label: '流量P85', unit: 'veh/h' },
        { value: 'flow_p95', label: '流量P95', unit: 'veh/h' },
        { value: 'capacity_utilization', label: '容量利用率', unit: '%' }
    ],
    'tollsquare_off': [
        { value: 'flow_mean', label: '平均流量', unit: 'veh/h' },
        { value: 'flow_p85', label: '流量P85', unit: 'veh/h' },
        { value: 'flow_p95', label: '流量P95', unit: 'veh/h' },
        { value: 'capacity_utilization', label: '容量利用率', unit: '%' }
    ],
    'od': [
        { value: 'mtt_mean', label: '平均行程时间', unit: '分钟' },
        { value: 'mtt_std', label: '行程时间标准差', unit: '分钟' },
        { value: 'tt50', label: 'TT50', unit: '分钟' },
        { value: 'tt85', label: 'TT85', unit: '分钟' },
        { value: 'tt95', label: 'TT95', unit: '分钟' },
        { value: 'flow_mean', label: '平均流量', unit: 'veh/h' },
        { value: 'flow_p85', label: '流量P85', unit: 'veh/h' },
        { value: 'flow_p95', label: '流量P95', unit: 'veh/h' },
        { value: 'capacity_utilization', label: '容量利用率', unit: '%' }
    ]
};
```

### Validation Functions

```python
# Backend: api/routes/kpi.py (extend existing validation)
KPI_DIMENSION_MATRIX = {
    'gantry': ['speed_mean', 'speed_std', 'free_flow_speed',
               'speed_volatility_index', 'flow_mean', 'flow_p85',
               'flow_p95', 'capacity_utilization', 'congestion_hours'],
    'tollsquare_on': ['flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'],
    'tollsquare_off': ['flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'],
    'od': ['mtt_mean', 'mtt_std', 'tt50', 'tt85', 'tt95',
           'flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization']
}

def validate_kpi_dimension(kpi_name, dimension):
    """FR-002.3: Validate KPI-dimension combination"""
    if kpi_name not in KPI_DIMENSION_MATRIX.get(dimension, []):
        raise ValueError(f"KPI '{kpi_name}' not applicable to dimension '{dimension}'")
```

### Relationships

- **Drives**: KPI dropdown population on dimension change (FR-002.2)
- **Enforced by**: Backend API validation (FR-002.3)
- **Source of truth**: CLAUDE.md documentation (KPI Applicability Matrix section)

---

## 4. Filter Option Set

**Type**: Server-side query result (derived from `dim.*` tables filtered by dimension)

**Purpose**: Available values for route, direction, demonstration filters per current dimension.

### Attributes

| Field | Type | Description |
|-------|------|-------------|
| `routes` | Array<Route> | Available route options for dimension |
| `directions` | Array<Direction> | Available direction options for dimension |
| `demonstrations` | Array<Demonstration> | Available demonstration segment options |

### Sub-Types

**Route**:
```javascript
{
    route_code: "G4202",
    route_name: "成都绕城高速",
    demonstration_id: 1,  // Nullable
    entity_count: 58      // Number of entities on this route
}
```

**Direction**:
```javascript
{
    value: "上行",          // Dimension-specific value
    label: "上行 (Northbound)",
    entity_count: 123
}
```

**Demonstration**:
```javascript
{
    demonstration_id: 1,
    demonstration_name: "示范路线1",
    route_code: "G4202"
}
```

### Data Sources

```sql
-- Routes: dim.point_gantry.route_code + dim.dim_route
-- Directions: Dimension-specific (gantry.gantry_pos_desc, tollsquare.direction)
-- Demonstrations: dim.dim_demonstration
```

### Query Logic

```python
# /api/kpi/filter-options endpoint
def get_filter_options(dimension):
    routes = db.execute_query("""
        SELECT DISTINCT
            g.route_code,
            r.route_name,
            r.demonstration_id,
            COUNT(DISTINCT bks.entity_id) AS entity_count
        FROM highway.batch_kpi_summary bks
        LEFT JOIN dim.point_gantry g ON bks.entity_id = g.gantry_id
        LEFT JOIN dim.dim_route r ON g.route_code = r.route_code
        WHERE bks.dimension = %s
        GROUP BY g.route_code, r.route_name, r.demonstration_id
        ORDER BY entity_count DESC
    """, (dimension,))

    directions = get_dimension_specific_directions(dimension)

    return {
        'routes': routes,
        'directions': directions,
        'demonstrations': get_demonstrations(dimension)
    }
```

### Relationships

- **Requested by**: Frontend on dimension change (FR-008.4)
- **Filters**: `Filtered Entity` results
- **Cached**: Server-side 5-minute TTL

---

## 5. Entity Data Availability

**Type**: Derived boolean indicator (calculated during entity list query)

**Purpose**: Determine if entity has KPI data for current filter combination.

### Calculation Logic

```sql
-- Entity has data if:
SELECT COUNT(*) > 0
FROM highway.batch_kpi_summary
WHERE entity_id = %s
  AND dimension = %s
  AND pattern_type = %s
  AND {kpi_name} IS NOT NULL;  -- Dynamic column check
```

### Usage

- **FR-001.1**: Only entities with `has_data = true` appear in entity dropdown
- **FR-006.1**: Validate entity has data before loading trend chart
- **FR-006.4**: Distinguish "no matching entities" vs "entities exist but no data"

### Performance

- **Indexed columns**: (dimension, pattern_type, entity_id) - query completes in <100ms
- **Cached**: Entity list results cached for 5 minutes per dimension/pattern/KPI combination

---

## 6. Cache Entry

**Type**: Server-side in-memory data structure (transient)

**Purpose**: Store entity list and filter options responses to reduce database load.

### Structure

```python
# api/middleware/cache.py
CacheEntry = {
    'key': tuple,         # (dimension, pattern_type, kpi_name, route_code, direction)
    'expire_ts': float,   # Unix timestamp (current_time + 300 seconds)
    'data': dict          # API response JSON
}

# Example:
{
    'key': ('gantry', 'workday', 'speed_mean', 'G4202', '上行'),
    'expire_ts': 1697400000.0,
    'data': {
        'entities': [...],
        'count': 58
    }
}
```

### Lifecycle

1. **Cache Miss**: Query database → Store result with 5-minute TTL
2. **Cache Hit**: Return cached data (skip database query)
3. **Cache Invalidation**: Manual refresh button adds `?_refresh=timestamp` to bypass cache
4. **Cache Expiry**: Entry deleted after 5 minutes

### Relationships

- **Applies to**: `/api/kpi/entities` and `/api/kpi/filter-options` responses
- **Bypassed by**: Manual refresh button (FR-010.1)
- **Monitored by**: Prometheus `cache_hit_ratio` metric (FR-009.2)

---

## Data Flow Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                    User Interaction                          │
│  [Dimension Dropdown] [Pattern Dropdown] [KPI Dropdown]      │
│  [Route Filter] [Direction Filter] [Entity Selector]         │
│  [Refresh Button]                                            │
└─────────────────────────────────────────────────────────────┘
                              ↓
                    Entity Filter State (JS Object)
                              ↓
                    ┌─────────────────────┐
                    │  URL Sync           │
                    │  (history.replace)  │
                    └─────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│                /api/kpi/entities Query                       │
│  Parameters: dimension, pattern_type, kpi_name, route, dir  │
└─────────────────────────────────────────────────────────────┘
                              ↓
                    ┌─────────────────────┐
                    │  Cache Check        │
                    │  (5-minute TTL)     │
                    └─────────────────────┘
                         ↓            ↓
                    Cache Hit    Cache Miss
                         ↓            ↓
                    Return           Query DB
                    Cached           ↓
                    Data      ┌─────────────────────────────────┐
                              │ highway.batch_kpi_summary       │
                              │ LEFT JOIN dim.point_gantry      │
                              │ LEFT JOIN dim.point_toll_square │
                              │ LEFT JOIN baseline.*_od         │
                              │ WHERE dimension = %s            │
                              │   AND pattern_type = %s         │
                              │   AND {kpi_name} IS NOT NULL    │
                              │   AND (route filter)            │
                              │   AND (direction filter)        │
                              └─────────────────────────────────┘
                                         ↓
                              ┌─────────────────────┐
                              │  Store in Cache     │
                              │  (expire in 5 min)  │
                              └─────────────────────┘
                                         ↓
┌─────────────────────────────────────────────────────────────┐
│                  Filtered Entity List                        │
│  [ { entity_id, name, route_code, direction, ... }, ... ]   │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│           Frontend: Update Entity Dropdown                   │
│  - Populate <select> options                                 │
│  - Update count badge ("共246个")                             │
│  - Enable/disable entity selector                            │
└─────────────────────────────────────────────────────────────┘
                              ↓
                    [User Selects Entity]
                              ↓
┌─────────────────────────────────────────────────────────────┐
│           /api/kpi/trend (existing endpoint)                 │
│  Load 16 batches of KPI data for selected entity            │
└─────────────────────────────────────────────────────────────┘
```

---

## Schema Verification

**No new tables or columns are required.** All queries use existing schema:

### Existing Tables (Read-Only)

| Table | Schema | Purpose | Indexed Columns |
|-------|--------|---------|-----------------|
| `batch_kpi_summary` | highway | KPI data source | (dimension, pattern_type, entity_id) |
| `point_gantry` | dim | Gantry metadata | (gantry_id, route_code) |
| `point_toll_square` | dim | TollSquare metadata | (tollsquare_code) |
| `baseflow_pattern_od` | baseline | OD pair reference | (origin_gantry_id, destination_gantry_id) |
| `dim_route` | dim | Route names | (route_code) |
| `dim_demonstration` | dim | Demonstration segments | (demonstration_id) |

### Verification Queries

```sql
-- Verify indexes exist
SELECT schemaname, tablename, indexname
FROM pg_indexes
WHERE tablename IN ('batch_kpi_summary', 'point_gantry', 'point_toll_square')
  AND schemaname IN ('highway', 'dim');

-- Verify data availability
SELECT dimension, pattern_type, COUNT(DISTINCT entity_id) AS entity_count
FROM highway.batch_kpi_summary
WHERE speed_mean IS NOT NULL
GROUP BY dimension, pattern_type;

-- Expected results:
-- gantry + workday: 246 entities
-- tollsquare_on + workday: 14 entities
-- tollsquare_off + workday: 14 entities
-- od + workday: ~3000 entities
```

---

## Summary

This data model extends the existing HOMDS v0.8.0 schema **without modifications**. All entities are derived through SQL queries with indexed lookups, ensuring <1 second response times per SC-002. The filter state management pattern follows existing `kpi_trend.html` conventions, and cache strategy extends the existing `_in_memory_cache` pattern from `api/routes/kpi.py`.

**Constitution Compliance**: ✅ SQL-First (Principle I), No new dependencies (Principle V), Read-only operations (Database Safety Protocol).
