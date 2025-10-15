# FilterManager Integration Guide

**Feature**: 004-kpi
**Tasks**: T014-T016
**Date**: 2025-10-15

## Overview

`FilterManager` is a centralized client-side state management module for multi-dimensional entity filtering with URL synchronization. This guide provides patterns for integrating FilterManager into dashboard pages.

## Table of Contents

1. [Quick Start](#quick-start)
2. [Core Features](#core-features)
3. [Integration Patterns](#integration-patterns)
4. [API Reference](#api-reference)
5. [Real-World Examples](#real-world-examples)
6. [Best Practices](#best-practices)

---

## Quick Start

### Basic Setup

```html
<!-- Include dependencies -->
<script src="../js/filter-manager.js"></script>
<script src="../js/shared/kpi-applicability.js"></script>
<script src="../js/shared/url-validation-warning.js"></script>

<script>
// Initialize FilterManager
const filterManager = new FilterManager({
    defaultDimension: 'gantry',
    defaultPattern: 'workday',
    onChange: handleFilterChange
});

// Handle filter changes
function handleFilterChange(event) {
    console.log('Filter changed:', event.key, event.newValue);

    if (event.cascaded) {
        console.log('Cascading update triggered');
    }

    // Reload data with new filters
    loadDashboardData(event.state);
}

// Initialize URL validation warnings
const urlWarning = new URLValidationWarning();
</script>
```

### URL State Restoration (FR-007.2)

FilterManager automatically restores state from URL on initialization:

```
# Direct link to specific view
http://localhost:8080/monitoring/kpi_dashboard.html?dimension=od&pattern_type=weekend&kpi_name=mtt_mean

# FilterManager will automatically:
1. Parse URL parameters
2. Validate dimension/pattern/kpi values
3. Restore filter state
4. Trigger onChange callback
```

---

## Core Features

### 1. Centralized State Management (FR-003)

```javascript
// Get current state
const state = filterManager.getState();
console.log(state);
// {
//   dimension: 'gantry',
//   pattern_type: 'workday',
//   kpi_name: 'speed_mean',
//   route_code: null,
//   direction: null,
//   demonstration_id: null,
//   od_type: null,
//   entity_id: null
// }

// Update single filter
filterManager.updateFilter('dimension', 'od');

// Update multiple filters
filterManager.updateFilter('kpi_name', 'mtt_mean');
filterManager.updateFilter('route_code', 'G4202');
```

### 2. Cascading Updates (FR-004.1)

When dimension changes, FilterManager automatically:
- Clears incompatible KPIs
- Resets dimension-specific filters (route, direction, od_type)
- Clears entity selection

```javascript
// Change dimension from 'gantry' to 'od'
filterManager.updateFilter('dimension', 'od');

// Automatic cascading:
// - kpi_name: 'speed_mean' → null (not applicable to 'od')
// - route_code: 'G4202' → null
// - direction: 'entry' → null
// - entity_id: 'G000551001000110010' → null
```

### 3. URL Synchronization (FR-007.4)

```javascript
// All filter updates automatically sync to URL
filterManager.updateFilter('pattern_type', 'weekend');

// URL updates to:
// ?dimension=gantry&pattern_type=weekend

// No history pollution - uses replaceState
window.history.replaceState({}, '', newURL);
```

### 4. KPI Validation (FR-002.2)

```javascript
// Check if KPI is applicable
const isApplicable = filterManager.isKPIApplicable('speed_mean', 'gantry');
console.log(isApplicable); // true

const isNotApplicable = filterManager.isKPIApplicable('mtt_mean', 'gantry');
console.log(isNotApplicable); // false

// Get applicable KPIs for current dimension
const applicableKPIs = filterManager.getApplicableKPIs();
// [
//   { value: 'speed_mean', label: '平均速度' },
//   { value: 'flow_mean', label: '平均流量' },
//   ...
// ]
```

---

## Integration Patterns

### Pattern 1: Single-Dimension Dashboard (e.g., kpi_trend.html)

**Use Case**: Page displays data for one dimension at a time, user switches between dimensions.

```javascript
// Initialize
const filterManager = new FilterManager({
    defaultDimension: 'gantry',
    defaultPattern: 'workday',
    onChange: function(event) {
        // Reload data when any filter changes
        loadTrendData(event.state);
    }
});

// UI Binding - Dimension Dropdown
document.getElementById('dimension-select').addEventListener('change', function() {
    filterManager.updateFilter('dimension', this.value);
    // FilterManager handles:
    // 1. KPI validation (clear invalid KPIs)
    // 2. URL update
    // 3. Trigger onChange → loadTrendData()
});

// UI Binding - KPI Filter
document.getElementById('kpi-select').addEventListener('change', function() {
    filterManager.updateFilter('kpi_name', this.value || null);
});

// Data Loading Function
async function loadTrendData(filters) {
    const { dimension, pattern_type, kpi_name } = filters;

    // Validate KPI before API call
    if (kpi_name && !filterManager.isKPIApplicable(kpi_name, dimension)) {
        console.warn('Invalid KPI for dimension, skipping');
        return;
    }

    const response = await apiClient.getKPITrend({
        dimension,
        pattern_type,
        kpi_name,
        entity_id: '__AGG__' // Aggregated trend
    });

    renderTrendChart(response.data);
}
```

### Pattern 2: Multi-Dimension Dashboard (e.g., kpi_dashboard.html)

**Use Case**: Page displays all 4 dimensions simultaneously, no dimension filtering needed.

**DO NOT USE FilterManager for dimension selection** - it would hide the other 3 dimensions.

```javascript
// ✅ CORRECT: Use page-level controls
let currentPattern = 'workday';
let comparisonBatch = null;

// Pattern Toggle
document.querySelectorAll('.pattern-btn').forEach(btn => {
    btn.addEventListener('click', function() {
        currentPattern = this.dataset.pattern;
        loadAllDimensions(currentPattern, comparisonBatch);
    });
});

// Batch Comparison Selector
document.getElementById('comparison-batch').addEventListener('change', function() {
    comparisonBatch = this.value || null;
    loadAllDimensions(currentPattern, comparisonBatch);
});

// Load all 4 dimensions
async function loadAllDimensions(pattern, batchId) {
    const dimensions = ['gantry', 'tollsquare_on', 'tollsquare_off', 'od'];

    const promises = dimensions.map(dim =>
        apiClient.getKPIOverview({
            dimension: dim,
            pattern_type: pattern,
            batch_id: batchId
        })
    );

    const results = await Promise.all(promises);
    renderAllDimensionCards(results);
}
```

**❌ INCORRECT: Using FilterManager for multi-dimension pages**

```javascript
// DON'T DO THIS - FilterManager will hide other dimensions
const filterManager = new FilterManager({
    defaultDimension: 'gantry',
    onChange: (event) => {
        // Only shows gantry dimension now!
        loadSingleDimension(event.state.dimension);
    }
});
```

### Pattern 3: Entity Filtering with Data Availability (User Story 1)

**Use Case**: Filter entities by KPI availability, then fetch batch statistics.

```javascript
const filterManager = new FilterManager({
    defaultDimension: 'gantry',
    defaultPattern: 'workday',
    onChange: loadEntitiesWithKPI
});

// Step 1: Load entities with optional KPI filter
async function loadEntitiesWithKPI(filters) {
    const { dimension, pattern_type, kpi_name } = filters;

    const params = { dimension, pattern_type };

    // FR-001.2: KPI-based filtering
    if (kpi_name) {
        params.kpi_name = kpi_name;
    }

    const response = await apiClient.getEntities(params);

    if (response.code === 0) {
        renderEntityList(response.data.entities);
        updateEntityCount(response.data.count, kpi_name);
    }
}

// Step 2: Fetch batch statistics for selected entities
async function fetchBatchStatistics(selectedEntityIds) {
    const filters = filterManager.getState();

    const response = await apiClient.postEntityStatistics({
        entity_ids: selectedEntityIds,
        dimension: filters.dimension,
        pattern_type: filters.pattern_type,
        kpi_names: filters.kpi_name ? [filters.kpi_name] : undefined
    });

    if (response.code === 0) {
        renderStatistics(response.data.statistics);
        showMissingEntities(response.data.missing_entity_ids);
    }
}

// UI: Entity count badge with KPI indicator
function updateEntityCount(count, kpiFilter) {
    const badge = document.getElementById('entity-count');
    badge.textContent = kpiFilter
        ? `${count} entities (with ${kpiFilter} data)`
        : `${count} entities`;
}
```

### Pattern 4: Race Condition Prevention (SC-007)

**Use Case**: Prevent stale data when user rapidly changes filters.

```javascript
const filterManager = new FilterManager({
    defaultDimension: 'gantry',
    onChange: handleFilterChange
});

async function handleFilterChange(event) {
    // Cancel pending requests before starting new one
    filterManager.cancelPendingRequests();

    try {
        const response = await fetch('/api/kpi/entities', {
            signal: filterManager.getAbortSignal(),
            ...requestOptions
        });

        // Process response only if not aborted
        const data = await response.json();
        renderData(data);
    } catch (error) {
        if (error.name === 'AbortError') {
            console.log('Request cancelled by user');
        } else {
            console.error('Request failed:', error);
        }
    }
}
```

---

## API Reference

### Constructor Options

```javascript
new FilterManager(options)
```

**Parameters:**
- `options.defaultDimension` (string): Default dimension ('gantry', 'tollsquare_on', 'tollsquare_off', 'od')
- `options.defaultPattern` (string): Default pattern ('workday', 'weekend', 'holiday_free', 'holiday_nofree')
- `options.defaultKPI` (string|null): Default KPI name
- `options.onChange` (function): Callback when filters change

**Example:**
```javascript
const fm = new FilterManager({
    defaultDimension: 'gantry',
    defaultPattern: 'workday',
    onChange: (event) => console.log(event)
});
```

### Methods

#### `updateFilter(key, value, syncURL)`
Update a single filter value.

**Parameters:**
- `key` (string): Filter key ('dimension', 'pattern_type', 'kpi_name', etc.)
- `value` (any): New value
- `syncURL` (boolean): Whether to sync to URL (default: true)

**Example:**
```javascript
filterManager.updateFilter('dimension', 'od');
filterManager.updateFilter('kpi_name', 'mtt_mean');
```

#### `handleDimensionChange(newDimension)`
Internal method called when dimension changes (triggers cascading updates).

#### `isKPIApplicable(kpiName, dimension)`
Check if KPI is valid for dimension (FR-002.2).

**Returns:** boolean

**Example:**
```javascript
const isValid = filterManager.isKPIApplicable('speed_mean', 'gantry'); // true
const isInvalid = filterManager.isKPIApplicable('mtt_mean', 'gantry'); // false
```

#### `getApplicableKPIs()`
Get list of KPIs applicable to current dimension.

**Returns:** Array of `{value, label}` objects

**Example:**
```javascript
const kpis = filterManager.getApplicableKPIs();
// [
//   { value: 'speed_mean', label: '平均速度' },
//   { value: 'flow_mean', label: '平均流量' },
//   ...
// ]
```

#### `getState()`
Get current filter state (immutable copy).

**Returns:** Object with all filter values

**Example:**
```javascript
const state = filterManager.getState();
console.log(state.dimension); // 'gantry'
```

#### `reset(options)`
Reset filters to defaults (FR-004.4).

**Parameters:**
- `options` (object): Optional new defaults

**Example:**
```javascript
filterManager.reset();
filterManager.reset({ defaultDimension: 'od' });
```

#### `loadFromURL()`
Restore filters from URL query parameters (FR-007.1).

#### `syncToURL()`
Update URL with current filter state (FR-007.4).

#### `cancelPendingRequests()`
Cancel ongoing API requests (SC-007).

#### `getAbortSignal()`
Get AbortSignal for fetch requests.

#### `getAPIParams(includeNulls)`
Get filter parameters formatted for API calls (FR-008).

**Returns:** Object with non-null filter values

**Example:**
```javascript
const params = filterManager.getAPIParams();
// { dimension: 'gantry', pattern_type: 'workday', kpi_name: 'speed_mean' }

await apiClient.getEntities(params);
```

### Utility Methods

#### `getCurrentDimensionLabel()`
Get Chinese display name for current dimension.

**Returns:** string

**Example:**
```javascript
const label = filterManager.getCurrentDimensionLabel(); // '门架'
```

#### `getCurrentPatternLabel()`
Get Chinese display name for current pattern.

**Returns:** string

**Example:**
```javascript
const label = filterManager.getCurrentPatternLabel(); // '工作日'
```

---

## Real-World Examples

### Example 1: KPI Trend Dashboard (Single Dimension)

```html
<select id="dimension-select">
    <option value="gantry">门架</option>
    <option value="od">OD对</option>
</select>

<select id="kpi-select">
    <!-- Dynamically populated -->
</select>

<div id="trend-chart"></div>

<script>
const filterManager = new FilterManager({
    defaultDimension: 'gantry',
    onChange: handleFilterChange
});

// Update KPI dropdown when dimension changes
function handleFilterChange(event) {
    if (event.key === 'dimension' || event.cascaded) {
        populateKPISelect();
    }

    loadTrendData(event.state);
}

function populateKPISelect() {
    const kpis = filterManager.getApplicableKPIs();
    const select = document.getElementById('kpi-select');

    select.innerHTML = kpis.map(kpi =>
        `<option value="${kpi.value}">${kpi.label}</option>`
    ).join('');
}

async function loadTrendData(filters) {
    const response = await apiClient.getKPITrend({
        dimension: filters.dimension,
        pattern_type: filters.pattern_type,
        kpi_name: filters.kpi_name,
        entity_id: '__AGG__'
    });

    renderChart(response.data);
}

// Initialize
populateKPISelect();
loadTrendData(filterManager.getState());
</script>
```

### Example 2: Entity List with KPI Filtering

```html
<div id="entity-list"></div>
<div id="entity-count"></div>

<script>
const filterManager = new FilterManager({
    defaultDimension: 'gantry',
    onChange: loadFilteredEntities
});

async function loadFilteredEntities(filters) {
    const { dimension, pattern_type, kpi_name } = filters;

    const params = { dimension, pattern_type, limit: 100 };

    // FR-001.2: Only load entities with this KPI data
    if (kpi_name) {
        params.kpi_name = kpi_name;
    }

    const response = await apiClient.getEntities(params);

    if (response.code === 0) {
        renderEntityList(response.data.entities);

        // Update count badge
        const badge = document.getElementById('entity-count');
        badge.textContent = kpi_name
            ? `${response.data.count} entities (with ${kpi_name} data)`
            : `${response.data.count} entities`;
    }
}

function renderEntityList(entities) {
    const html = entities.map(entity => `
        <div class="entity-item">
            <input type="checkbox" value="${entity.entity_id}">
            <span>${entity.name}</span>
            <span class="badge">${entity.batch_count} batches</span>
        </div>
    `).join('');

    document.getElementById('entity-list').innerHTML = html;
}
</script>
```

---

## Best Practices

### 1. Always Use onChange Callback

```javascript
// ✅ GOOD
const filterManager = new FilterManager({
    onChange: reloadData
});

// ❌ BAD - No onChange, data never updates
const filterManager = new FilterManager({});
```

### 2. Handle Cascading Updates

```javascript
function onChange(event) {
    if (event.cascaded) {
        // Dimension changed, multiple filters cleared
        console.log('Cascading update:', event.state);

        // Update UI to reflect cleared filters
        document.getElementById('kpi-select').value = '';
        document.getElementById('route-select').value = '';
    }
}
```

### 3. Validate Before API Calls

```javascript
async function loadData(filters) {
    const { dimension, kpi_name } = filters;

    // FR-002.3: Validate KPI compatibility
    if (kpi_name && !filterManager.isKPIApplicable(kpi_name, dimension)) {
        console.error('Invalid KPI for dimension');
        return; // Don't make API call
    }

    // Safe to proceed
    const response = await apiClient.getKPITrend(filters);
}
```

### 4. Use AbortController for Long Requests

```javascript
async function loadData(filters) {
    filterManager.cancelPendingRequests();

    try {
        const response = await fetch(url, {
            signal: filterManager.getAbortSignal()
        });
        // Process data
    } catch (error) {
        if (error.name !== 'AbortError') {
            console.error(error);
        }
    }
}
```

### 5. Initialize URL Warnings

```javascript
// Setup URL validation warnings (T008b)
const urlWarning = new URLValidationWarning({
    position: 'top',
    autoHideDuration: 8000
});

// FilterManager will automatically trigger warnings for invalid URL params
```

### 6. Choose the Right Pattern

| Page Type | Use FilterManager? | Pattern |
|-----------|-------------------|---------|
| Single dimension view | ✅ Yes | Pattern 1 |
| Multi-dimension overview | ❌ No | Pattern 2 |
| Entity filtering | ✅ Yes | Pattern 3 |
| Drill-down analysis | ✅ Yes | Pattern 1 |

---

## Troubleshooting

### Issue: KPI dropdown shows wrong options

**Cause**: KPI dropdown not updated after dimension change.

**Solution**: Update KPI dropdown in onChange callback:
```javascript
function onChange(event) {
    if (event.key === 'dimension') {
        const kpis = filterManager.getApplicableKPIs();
        populateKPISelect(kpis);
    }
}
```

### Issue: Data doesn't update when URL changes

**Cause**: FilterManager not calling onChange on URL load.

**Solution**: FilterManager automatically calls onChange after `loadFromURL()`. Ensure onChange callback is set in constructor.

### Issue: Multiple dimensions hidden after adding FilterManager

**Cause**: Using FilterManager on multi-dimension overview page.

**Solution**: Don't use FilterManager for dimension filtering on multi-dimension pages. Use page-level controls instead (Pattern 2).

---

## Related Files

- **FilterManager**: `web/js/filter-manager.js`
- **KPI Matrix**: `web/js/shared/kpi-applicability.js`
- **URL Warnings**: `web/js/shared/url-validation-warning.js`
- **API Client**: `web/js/api-client.js`
- **Demo Page**: `web/monitoring/entity_statistics_demo.html`

## References

- **Specification**: `specs/004-kpi/spec.md`
- **Tasks**: `specs/004-kpi/tasks.md` (T014-T016)
- **Constitution**: `.specify/memory/constitution.md` (Principle IV: Dependency Minimization)
