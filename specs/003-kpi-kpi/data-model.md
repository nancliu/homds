# Data Model: KPI Dashboard Improvements

**Feature**: KPI Dashboard Improvements
**Branch**: `003-kpi-kpi`
**Date**: 2025-10-14

## Overview

This document defines the data entities, attributes, and relationships for the KPI Dashboard Improvements feature. All entities are derived from existing database schemas and API responses - **no new database tables are created**.

## Entity Catalog

### 1. Batch

**Purpose**: Represents a time-period batch of KPI data (weekly aggregation).

**Attributes**:
```typescript
{
  batch_id: string;           // Format: "YYYYMMDD_YYYYMMDD" (e.g., "20250922_20250928")
  pattern_type: PatternType;  // "workday" | "weekend" | "holiday_free" | "holiday_nofree"
  is_current: boolean;        // True if this is the most recent batch for this pattern
  is_previous: boolean;       // True if this is the immediate predecessor for this pattern
  label: string;              // Display label with Chinese markers (e.g., "20250922_20250928 (当前批次)")
  data_quality_score: number; // 0-100, from highway.batch_quality_summary
  total_records: number;      // Count of entity_ids in this batch
  valid_records: number;      // Count of entities with data_completeness >= 0.8
  created_at: string;         // ISO 8601 timestamp
}
```

**Validation Rules**:
- `batch_id` must match regex: `^\d{8}_\d{8}$`
- `pattern_type` must be one of 4 allowed values
- `data_quality_score` must be between 0 and 100
- `total_records` >= `valid_records`
- Only one batch per (pattern_type, dimension) combination can have `is_current=true`
- Only one batch per (pattern_type, dimension) combination can have `is_previous=true`

**State Transitions**:
```
New Batch Created → current: false, previous: false
   ↓
Becomes Current → current: true, previous: false
   ↓ (when newer batch arrives)
Becomes Previous → current: false, previous: true
   ↓ (when 2nd newer batch arrives)
Becomes Historical → current: false, previous: false
```

**Data Source**: Aggregated from `highway.batch_kpi_summary` + `highway.batch_quality_summary`

**Relationships**:
- Has many: `DimensionCard` (1 batch → 4 dimension cards: gantry, tollsquare_on, tollsquare_off, od)

---

### 2. DimensionCard

**Purpose**: Represents a KPI data grouping for one of the four analysis dimensions.

**Attributes**:
```typescript
{
  dimension: DimensionType;    // "gantry" | "tollsquare_on" | "tollsquare_off" | "od"
  entity_count: number;        // Number of entities (e.g., 246 gantries)
  batch_id: string;            // Associated batch ID
  pattern_type: PatternType;   // Associated pattern type
  kpi_metrics: KPIMetric[];    // Array of KPI metrics for this dimension
  applicability: {             // Which KPI types are applicable
    time: boolean;             // Travel time KPIs (MTT, TT50, etc.)
    speed: boolean;            // Speed KPIs (speed_mean, free_flow_speed, etc.)
    flow: boolean;             // Flow KPIs (flow_p85, flow_p95, etc.)
    congestion: boolean;       // Congestion KPIs (congestion_hours, vc_ratio)
    data_quality_speed: boolean; // Speed data quality metrics
  }
}
```

**Applicability Matrix** (from existing code):
| Dimension | time | speed | flow | congestion | data_quality_speed |
|-----------|------|-------|------|------------|--------------------|
| gantry | false | true | true | true | true |
| tollsquare_on | false | false | true | false | false |
| tollsquare_off | false | false | true | false | false |
| od | true | false | true | false | false |

**Validation Rules**:
- `dimension` must be one of 4 allowed values
- `entity_count` must be > 0
- `kpi_metrics` array must contain only KPIs where `applicability[kpi_type] == true`
- `kpi_metrics` length must be >= 3 (minimum viable KPIs per dimension)

**Data Source**: Aggregated from `highway.v_kpi_overview_aggregate` or `highway.v_kpi_overview_latest`

**Relationships**:
- Belongs to: `Batch` (many-to-one)
- Has many: `KPIMetric` (1 dimension → 3-12 KPI metrics depending on applicability)

---

### 3. KPIMetric

**Purpose**: Represents an individual KPI indicator with current value, optional comparison, and metadata.

**Attributes**:
```typescript
{
  kpi_name: string;              // e.g., "speed_mean", "flow_p85", "mtt_mean"
  kpi_label: string;             // Chinese display name (e.g., "平均速度", "流量P85")
  kpi_type: KPIType;             // "speed" | "time" | "flow" | "capacity" | "congestion"
  current_value: number | null;  // Current batch value
  unit: string;                  // "km/h" | "分钟" | "veh/h" | "%" | "小时"
  formatted_value: string;       // Display-ready value (e.g., "85.3", "12.5%")
  comparison_value: number | null; // Comparison batch value (null if no comparison)
  percentage_change: number | null; // ((current - comparison) / comparison) × 100
  semantic_direction: string;    // "positive" | "negative" | "neutral"
  display_class: string;         // CSS class: "positive" | "negative" | "neutral"
  display_arrow: string;         // "↑" | "↓" | ""
  dimension: DimensionType;      // Parent dimension
  pattern_type: PatternType;     // Associated pattern
}
```

**KPI Type Taxonomy**:
```typescript
type KPIType = "speed" | "time" | "flow" | "capacity" | "congestion";

const KPI_TYPE_MAP: Record<string, KPIType> = {
  // Speed KPIs
  "speed_mean": "speed",
  "free_flow_speed": "speed",
  "speed_p50": "speed",
  "speed_p85": "speed",
  "speed_std": "speed",
  "speed_volatility_index": "speed",

  // Time KPIs
  "mtt_mean": "time",
  "avg_duration": "time",
  "tt50": "time",
  "tt85": "time",
  "tt95": "time",
  "pti": "time",
  "tti": "time",

  // Flow KPIs
  "flow_mean": "flow",
  "flow_p50": "flow",
  "flow_p85": "flow",
  "flow_p95": "flow",

  // Capacity/Congestion KPIs
  "capacity_utilization": "capacity",
  "vc_ratio": "capacity",
  "congestion_hours": "congestion",
  "peak_dispersion": "capacity"
};
```

**Semantic Direction Rules** (from clarifications):
```javascript
function getSemanticDirection(kpi_type: KPIType, percentage_change: number): {
  direction: string;
  display_class: string;
  display_arrow: string;
} {
  if (percentage_change === 0 || percentage_change === null) {
    return { direction: "neutral", display_class: "neutral", display_arrow: "" };
  }

  switch (kpi_type) {
    case "speed":
      // Higher speed = better
      return {
        direction: percentage_change > 0 ? "positive" : "negative",
        display_class: percentage_change > 0 ? "positive" : "negative",
        display_arrow: percentage_change > 0 ? "↑" : "↓"
      };

    case "time":
      // Lower travel time = better
      return {
        direction: percentage_change > 0 ? "negative" : "positive",
        display_class: percentage_change > 0 ? "negative" : "positive",
        display_arrow: percentage_change > 0 ? "↑" : "↓"
      };

    case "flow":
    case "capacity":
    case "congestion":
      // Flow/capacity = neutral observation
      return {
        direction: "neutral",
        display_class: "neutral",
        display_arrow: percentage_change > 0 ? "↑" : "↓"
      };
  }
}
```

**Validation Rules**:
- `kpi_name` must be in `KPI_TYPE_MAP`
- `current_value` must be numeric or null
- If `current_value` is null, `formatted_value` = "N/A"
- If `comparison_value` is 0, `percentage_change` = null (division by zero)
- If `comparison_value` is null, `percentage_change` = null
- `percentage_change` must be between -100 and +10000 (reasonable range)
- `unit` must match KPI type (speed → "km/h", time → "分钟", flow → "veh/h", etc.)

**Data Source**: From `highway.batch_kpi_summary` (current) + comparison batch query

**Relationships**:
- Belongs to: `DimensionCard` (many-to-one)
- No children

---

### 4. AggregateTrend

**Purpose**: Represents the average KPI trend across all entities within a dimension (for drill-down navigation).

**Attributes**:
```typescript
{
  dimension: DimensionType;       // Which dimension this aggregate represents
  pattern_type: PatternType;      // Associated pattern
  kpi_name: string;               // Which KPI this trend tracks
  kpi_unit: string;               // Unit of measurement
  trend_data: TrendDataPoint[];   // Time series of average values
  entity_count: number;           // How many entities averaged (e.g., 246 gantries)
  baseline_mean: number | null;   // Historical average
  baseline_std: number | null;    // Historical standard deviation
}

type TrendDataPoint = {
  batch_id: string;               // Batch identifier
  avg_value: number;              // Average across all entities
  batch_date: string;             // Display-friendly date range
  is_anomaly: boolean;            // True if deviation > 2σ from baseline
  anomaly_level: string | null;   // "warning" | "critical" | null
};
```

**Calculation Logic**:
```sql
-- Backend SQL query for aggregate trend
SELECT
  batch_id,
  AVG(CASE WHEN kpi_name = %s THEN kpi_value END) AS avg_value,
  COUNT(DISTINCT entity_id) AS entity_count
FROM highway.batch_kpi_summary
WHERE dimension = %s
  AND pattern_type = %s
  AND kpi_name IS NOT NULL
GROUP BY batch_id
ORDER BY batch_id DESC
LIMIT 16;
```

**Validation Rules**:
- `trend_data` must have at least 1 data point
- `entity_count` must match count of distinct entity_ids in batch
- All `TrendDataPoint.avg_value` must be non-negative (KPIs are positive metrics)
- `baseline_mean` and `baseline_std` can be null if < 5 historical batches

**Data Source**: Aggregated from `highway.batch_kpi_summary` across entity_ids

**Relationships**:
- Generated from: `DimensionCard` (when user clicks KPI metric)
- No persistence (computed on demand)

---

## Data Flow Diagrams

### Flow 1: Dashboard Load → Display Current KPIs

```
User loads kpi_dashboard.html
   ↓
GET /api/kpi/overview?pattern_type=workday
   ↓
[Backend] Query highway.v_kpi_overview_latest
   ↓
Returns 4 DimensionCard objects (gantry, tollsquare_on, tollsquare_off, od)
   ↓
[Frontend] Render 4 dimension cards
   ↓
Each card displays applicable KPIMetric objects (3-12 KPIs per card)
   ↓
No KPI filter applied (all KPIs visible)
```

### Flow 2: User Selects Comparison Batch → Display Percentage Changes

```
User selects batch "20250915_20250921" from dropdown
   ↓
GET /api/kpi/overview?pattern_type=workday&batch_id=20250915_20250921
   ↓
[Backend] Query highway.v_kpi_overview_aggregate WHERE batch_id = '20250915_20250921'
   ↓
Returns 4 DimensionCard objects with historical KPI values
   ↓
[Frontend] Calculate percentage_change for each KPIMetric
   ↓
Apply semantic color coding based on KPI type
   ↓
Display updated cards with comparison values and color-coded changes
```

### Flow 3: User Clicks KPI Card → Navigate to Trend Analysis

```
User clicks "平均速度" metric in gantry dimension card
   ↓
[Frontend] Extract parameters: dimension=gantry, pattern_type=workday, kpi_name=speed_mean
   ↓
Construct URL: kpi_trend.html?dimension=gantry&pattern_type=workday&kpi_name=speed_mean
   ↓
Open URL in new tab (window.open(url, '_blank'))
   ↓
[kpi_trend.html] Parse URL parameters
   ↓
Detect missing entity_id → set entity_selector to "平均值"
   ↓
GET /api/kpi/trend?dimension=gantry&pattern_type=workday&kpi_name=speed_mean&entity_id=__AVG__
   ↓
[Backend] Calculate AggregateTrend across all gantries
   ↓
Returns TrendDataPoint[] with avg_value per batch
   ↓
[Frontend] Render ECharts line chart showing aggregate trend
```

### Flow 4: Batch Dropdown Population

```
User loads dashboard → loadOverviewData()
   ↓
After receiving current KPI data, call updateBatchSelector()
   ↓
GET /api/kpi/batches?pattern_type=workday&dimension=gantry
   ↓
[Backend] Query DISTINCT batch_id FROM highway.batch_kpi_summary
   ↓
Order by batch_id DESC
   ↓
Mark first batch as is_current=true, second as is_previous=true
   ↓
Add labels: "(当前批次)" and "(上一批次)"
   ↓
Returns Batch[] array with 16 batches
   ↓
[Frontend] Populate <select id="comparison-batch"> with options
   ↓
Exclude current batch from dropdown (cannot compare to itself)
```

## Data Constraints Summary

### Referential Integrity

| Entity | Constraint | Enforcement |
|--------|-----------|-------------|
| Batch | batch_id must exist in highway.batch_kpi_summary | Database FK |
| DimensionCard | dimension + batch_id must exist in batch table | Database FK |
| KPIMetric | kpi_name must be in KPI_TYPE_MAP | Application validation |
| AggregateTrend | Computed on demand, no persistence | N/A |

### Business Rules

1. **Uniqueness**: Only one current batch per (pattern_type, dimension) combination
2. **Ordering**: Previous batch is always the immediate predecessor chronologically
3. **Applicability**: KPI metrics must respect dimension applicability matrix
4. **Percentage Change**: Only calculated when comparison_value is non-zero and non-null
5. **Semantic Direction**: Must follow domain rules (speed ↑ = good, time ↓ = good, flow = neutral)
6. **Aggregate Trend**: Must average across ≥ 1 entity (cannot have empty dimension)

### Data Quality Gates

From Constitution:
- Data quality score ≥ 80 (batch_quality_summary.data_quality_score)
- Speed data coverage ≥ 95% (for gantry dimension)
- Batch valid record rate ≥ 90% (valid_records / total_records)

**Impact on UI**:
- Display quality badge/icon for batches with score < 80
- Show warning tooltip for batches with low coverage
- Dim/gray out batches with < 90% valid records (optional)

## Database Views Reference

### Existing Views (No Changes)

1. **highway.v_kpi_overview_aggregate**:
   - Aggregates KPI data by (batch_id, dimension, pattern_type)
   - Returns average values across entities
   - Used when fetching historical batch data

2. **highway.v_kpi_overview_latest**:
   - Aggregates KPI data for most recent batch per pattern_type
   - Returns average values across entities
   - Used when fetching current KPIs (no batch_id specified)

3. **highway.batch_kpi_summary** (base table):
   - Source of truth for all KPI data
   - Columns: batch_id, dimension, entity_id, pattern_type, kpi_name, kpi_value, ...
   - Indexed on (batch_id, dimension, pattern_type) for fast queries

## Type Definitions (TypeScript-style)

```typescript
// Enums
type DimensionType = "gantry" | "tollsquare_on" | "tollsquare_off" | "od";
type PatternType = "workday" | "weekend" | "holiday_free" | "holiday_nofree";
type KPIType = "speed" | "time" | "flow" | "capacity" | "congestion";
type SemanticDirection = "positive" | "negative" | "neutral";
type DisplayClass = "positive" | "negative" | "neutral";

// Constants
const DIMENSION_LABELS: Record<DimensionType, string> = {
  "gantry": "门架",
  "tollsquare_on": "收费广场入口",
  "tollsquare_off": "收费广场出口",
  "od": "OD对"
};

const PATTERN_LABELS: Record<PatternType, string> = {
  "workday": "工作日",
  "weekend": "周末",
  "holiday_free": "节假日（免费）",
  "holiday_nofree": "节假日（收费）"
};

// Validation Regex
const BATCH_ID_REGEX = /^\d{8}_\d{8}$/;
const PERCENTAGE_RANGE = { min: -100, max: 10000 }; // Reasonable % change bounds
```

## Notes & Assumptions

1. **No Schema Migrations**: All entities map to existing database structures
2. **Client-Side Calculations**: Percentage changes calculated in JavaScript (not stored)
3. **Aggregate Entity ID Convention**: Use `"__AVG__"` or empty string to denote aggregate trend
4. **Batch Chronological Order**: Assumes batch_id format `YYYYMMDD_YYYYMMDD` allows lexicographic sorting
5. **Pattern Consistency**: All 4 dimensions have same pattern_type options (workday/weekend/holidays)
6. **Entity Count Stability**: Entity count per dimension is assumed stable across batches (e.g., always 246 gantries)

## References

- Feature Specification: [spec.md](spec.md)
- Research Decisions: [research.md](research.md)
- Existing API Code: `api/routes/kpi.py`
- Frontend Code: `web/monitoring/kpi_dashboard.html`
