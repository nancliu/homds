# Data Model: KPI Baseline Correction System

**Date**: 2025-10-15
**Phase**: Phase 1 - Design Artifacts
**Status**: Complete

## Overview

This document defines the data structures and entities for the KPI Baseline Correction System. All schemas follow the decisions made in [research.md](research.md).

---

## 1. Baseline Response Schema

### 1.1 Core Structure

**Entity**: `BaselineStatistics`
**Purpose**: Represents calculated or configured baseline metrics for a KPI-entity-pattern combination

```json
{
  "baseline_mean": number | null,
  "baseline_std": number | null,
  "upper_threshold": number | null,
  "lower_threshold": number | null,
  "batch_count": number,
  "data_available": boolean,
  "baseline_type": "historical_mean" | "ideal_value" | "no_baseline" | "invalid",
  "reason": string | null,
  "message": string | null,
  "is_temporary_baseline": boolean,
  "validation_warnings": string[] | null
}
```

### 1.2 Field Definitions

| Field | Type | Nullable | Description | Example |
|-------|------|----------|-------------|---------|
| `baseline_mean` | number | Yes | Average baseline value; null if unavailable | `350.5` (veh/h) |
| `baseline_std` | number | Yes | Standard deviation; null if unavailable or ideal value | `45.2` |
| `upper_threshold` | number | Yes | Anomaly upper bound (mean + 2×std); null if unavailable | `440.9` |
| `lower_threshold` | number | Yes | Anomaly lower bound (mean - 2×std); null if unavailable | `260.1` |
| `batch_count` | number | No | Number of historical batches used; 0 if no data, null for ideal values | `16` |
| `data_available` | boolean | No | Explicit flag: true if baseline is valid | `true` |
| `baseline_type` | enum | No | Strategy applied: `historical_mean`, `ideal_value`, `no_baseline`, `invalid` | `"historical_mean"` |
| `reason` | string | Yes | Machine-readable reason code when data_available=false | `"insufficient_data"` |
| `message` | string | Yes | Human-readable explanation (localized Chinese) | `"需要至少6个批次数据"` |
| `is_temporary_baseline` | boolean | No | True if using current batch as baseline (fallback mode) | `false` |
| `validation_warnings` | string[] | Yes | Array of validation errors (FR-010); null if valid | `null` |

### 1.3 State Transitions

```
Request → Validate KPI-Dimension Compatibility
    ├─ Invalid → {data_available: false, baseline_type: "invalid", reason: "incompatible_dimension"}
    └─ Valid → Select Strategy
        ├─ historical_mean → Query historical_baseline
        │   ├─ Data found → {data_available: true, baseline_mean: <value>, batch_count: N}
        │   ├─ No data → {data_available: false, reason: "no_historical_data"}
        │   └─ Insufficient batches (<3) → {data_available: true, is_temporary_baseline: true}
        ├─ ideal_value → Return constant
        │   └─ {data_available: true, baseline_mean: 85.0, baseline_type: "ideal_value"}
        └─ no_baseline → Return null
            └─ {data_available: false, baseline_type: "no_baseline", reason: "not_applicable"}
```

### 1.4 Example Responses

**Case 1: Valid Historical Baseline**
```json
{
  "baseline_mean": 350.5,
  "baseline_std": 45.2,
  "upper_threshold": 440.9,
  "lower_threshold": 260.1,
  "batch_count": 16,
  "data_available": true,
  "baseline_type": "historical_mean",
  "reason": null,
  "message": null,
  "is_temporary_baseline": false,
  "validation_warnings": null
}
```

**Case 2: No Historical Data**
```json
{
  "baseline_mean": null,
  "baseline_std": null,
  "upper_threshold": null,
  "lower_threshold": null,
  "batch_count": 0,
  "data_available": false,
  "baseline_type": "historical_mean",
  "reason": "no_historical_data",
  "message": "该实体缺少历史基准数据(至少需要3个批次)",
  "is_temporary_baseline": false,
  "validation_warnings": null
}
```

**Case 3: Ideal Value Baseline**
```json
{
  "baseline_mean": 85.0,
  "baseline_std": 0,
  "upper_threshold": 93.5,
  "lower_threshold": 76.5,
  "batch_count": null,
  "data_available": true,
  "baseline_type": "ideal_value",
  "reason": null,
  "message": "HCM理论阈值 (Level of Service C)",
  "is_temporary_baseline": false,
  "validation_warnings": null
}
```

**Case 4: Invalid KPI-Dimension Combination**
```json
{
  "baseline_mean": null,
  "baseline_std": null,
  "upper_threshold": null,
  "lower_threshold": null,
  "batch_count": 0,
  "data_available": false,
  "baseline_type": "invalid",
  "reason": "incompatible_dimension",
  "message": "行程时间KPI仅适用于OD维度",
  "is_temporary_baseline": false,
  "validation_warnings": null
}
```

**Case 5: Temporary Baseline (Fallback)**
```json
{
  "baseline_mean": 355.0,
  "baseline_std": 35.5,
  "upper_threshold": 426.0,
  "lower_threshold": 284.0,
  "batch_count": 1,
  "data_available": true,
  "baseline_type": "historical_mean",
  "reason": "limited_data",
  "message": "基于当前批次的临时基准(批次数不足)",
  "is_temporary_baseline": true,
  "validation_warnings": null
}
```

**Case 6: Validation Warning**
```json
{
  "baseline_mean": 185.5,
  "baseline_std": 20.0,
  "upper_threshold": 225.5,
  "lower_threshold": 145.5,
  "batch_count": 10,
  "data_available": true,
  "baseline_type": "historical_mean",
  "reason": null,
  "message": null,
  "is_temporary_baseline": false,
  "validation_warnings": ["speed_mean value 185.50 km/h is outside reasonable range [10-150 km/h]"]
}
```

---

## 2. KPI-Dimension Compatibility Matrix

### 2.1 Matrix Definition

**Entity**: `KPIDimensionCompatibility`
**Purpose**: Defines which KPIs are valid for which dimensions (implements FR-002)

```python
# Stored in: api/utils/kpi_matrix.py
KPI_DIMENSION_COMPATIBILITY = {
    'gantry': [
        # Flow KPIs
        'flow_mean', 'flow_p50', 'flow_p85', 'flow_p95',
        # Speed KPIs
        'speed_mean', 'speed_std', 'free_flow_speed', 'speed_volatility_index',
        # Capacity/Congestion KPIs
        'capacity_utilization', 'vc_ratio', 'congestion_hours'
    ],
    'od': [
        # Flow KPIs
        'flow_mean', 'flow_p50', 'flow_p85', 'flow_p95',
        # Time KPIs
        'mtt_mean', 'mtt_std', 'tt50', 'tt85', 'tt95',
        # Distance/Capacity KPIs
        'distance_km', 'capacity_utilization'
    ],
    'tollsquare_on': [
        # Flow KPIs
        'flow_mean', 'flow_p50', 'flow_p85', 'flow_p95',
        # Capacity KPIs
        'capacity_utilization'
    ],
    'tollsquare_off': [
        # Flow KPIs
        'flow_mean', 'flow_p50', 'flow_p85', 'flow_p95',
        # Capacity KPIs
        'capacity_utilization'
    ]
}
```

### 2.2 Validation Rules

| Rule | Description | Example |
|------|-------------|---------|
| **Rule 1**: Speed KPIs only for gantry | Speed data only collected at gantry sensors | `speed_mean` + `od` → Invalid |
| **Rule 2**: Time KPIs only for OD | Travel time requires origin-destination pairing | `mtt_mean` + `gantry` → Invalid |
| **Rule 3**: Distance only for OD | Distance meaningful only for OD paths | `distance_km` + `tollsquare_on` → Invalid |
| **Rule 4**: Flow KPIs for all dimensions | All entities measure traffic volume | `flow_mean` + any dimension → Valid |
| **Rule 5**: Capacity utilization for all | All entities have capacity constraints | `capacity_utilization` + any → Valid |

---

## 3. Baseline Strategy Configuration

### 3.1 Strategy Types

**Entity**: `BaselineStrategy`
**Purpose**: Maps KPI types to baseline calculation methods (implements FR-003)

```python
# Stored in: api/services/baseline_service.py
BASELINE_STRATEGIES = {
    # Historical Average Strategy (query historical_baseline or calculate from batch_kpi_summary)
    'flow_mean': 'historical_mean',
    'flow_p50': 'historical_mean',
    'flow_p85': 'historical_mean',
    'flow_p95': 'historical_mean',
    'speed_mean': 'historical_mean',
    'speed_std': 'historical_mean',
    'speed_volatility_index': 'historical_mean',
    'mtt_mean': 'historical_mean',
    'mtt_std': 'historical_mean',
    'tt50': 'historical_mean',
    'tt85': 'historical_mean',
    'tt95': 'historical_mean',

    # Ideal Value Strategy (return fixed constants)
    'capacity_utilization': 'ideal_value',
    'vc_ratio': 'ideal_value',
    'congestion_hours': 'ideal_value',
    'free_flow_speed': 'ideal_value',

    # No Baseline Strategy (not applicable)
    'distance_km': 'no_baseline',
    'estimated_capacity': 'no_baseline'
}
```

### 3.2 Ideal Value Constants

```python
# Stored in: api/services/baseline_service.py
IDEAL_BASELINE_VALUES = {
    'capacity_utilization': {
        'value': 85.0,  # HCM Level of Service C threshold (percent)
        'tolerance': 10.0,  # ±10% for thresholds
        'unit': '%',
        'rationale': 'HCM 6th Edition: V/C = 0.85 is LOS C boundary'
    },
    'vc_ratio': {
        'value': 1.0,  # Volume/Capacity = 1.0 (saturation point)
        'tolerance': 0.2,  # ±0.2 for thresholds
        'unit': 'ratio',
        'rationale': 'V/C > 1.0 indicates demand exceeds capacity'
    },
    'congestion_hours': {
        'value': 0.0,  # Ideal state: no congestion
        'tolerance': 0.0,  # Any congestion above 0 is degradation
        'unit': 'hours',
        'rationale': 'Zero congestion is operational goal'
    },
    'free_flow_speed': {
        'value': 120.0,  # Design speed for Chinese highways (km/h)
        'tolerance': 10.0,  # ±10 km/h for thresholds
        'unit': 'km/h',
        'rationale': 'GB 50220-95: Design speed for Class 1 highways'
    }
}
```

---

## 4. Validation Rules

### 4.1 Reasonable Range Constraints

**Entity**: `KPIValidationRule`
**Purpose**: Define acceptable value ranges for each KPI type (implements FR-010)

```python
# Stored in: api/utils/validators.py
KPI_VALIDATION_RULES = {
    'speed_mean': {
        'min': 10.0,
        'max': 150.0,
        'unit': 'km/h',
        'rationale': 'Highway speeds: crawling (10) to max design speed (150)'
    },
    'speed_std': {
        'min': 0.0,
        'max': 50.0,
        'unit': 'km/h',
        'rationale': 'Speed deviation: 0 (uniform) to extreme variability (50)'
    },
    'free_flow_speed': {
        'min': 60.0,
        'max': 150.0,
        'unit': 'km/h',
        'rationale': 'Free-flow: minimum safe highway speed to design max'
    },
    'flow_mean': {
        'min': 0.0,
        'max': 10000.0,
        'unit': 'veh/h',
        'rationale': 'Flow: 0 (no traffic) to theoretical max capacity per lane × lanes'
    },
    'flow_p85': {
        'min': 0.0,
        'max': 10000.0,
        'unit': 'veh/h',
        'rationale': 'Same as flow_mean (85th percentile should not exceed max)'
    },
    'flow_p95': {
        'min': 0.0,
        'max': 10000.0,
        'unit': 'veh/h',
        'rationale': 'Same as flow_mean (95th percentile upper bound)'
    },
    'mtt_mean': {
        'min': 0.1,
        'max': 1440.0,
        'unit': 'minutes',
        'rationale': 'Travel time: 6 seconds (minimum OD distance) to 24 hours (extreme congestion)'
    },
    'tt85': {
        'min': 0.1,
        'max': 1440.0,
        'unit': 'minutes',
        'rationale': 'Same as mtt_mean'
    },
    'tt95': {
        'min': 0.1,
        'max': 1440.0,
        'unit': 'minutes',
        'rationale': 'Same as mtt_mean'
    },
    'capacity_utilization': {
        'min': 0.0,
        'max': 200.0,
        'unit': '%',
        'rationale': 'Utilization: 0% (empty) to 200% (severe overload)'
    },
    'vc_ratio': {
        'min': 0.0,
        'max': 3.0,
        'unit': 'ratio',
        'rationale': 'V/C ratio: 0 (empty) to 3.0 (extreme overdemand)'
    },
    'congestion_hours': {
        'min': 0.0,
        'max': 168.0,
        'unit': 'hours',
        'rationale': 'Congestion hours: 0 to max 1 week (168 hours)'
    }
}
```

### 4.2 Database Constraints

**Applied to**: `highway.batch_kpi_summary`, `highway.historical_baseline`

```sql
-- Speed constraints
ALTER TABLE highway.batch_kpi_summary
    ADD CONSTRAINT chk_speed_mean_range
        CHECK (speed_mean IS NULL OR (speed_mean >= 10 AND speed_mean <= 150));

-- Flow constraints (non-negative)
ALTER TABLE highway.batch_kpi_summary
    ADD CONSTRAINT chk_flow_positive
        CHECK (flow_mean IS NULL OR flow_mean >= 0);

-- Travel time constraints
ALTER TABLE highway.batch_kpi_summary
    ADD CONSTRAINT chk_mtt_range
        CHECK (mtt_mean IS NULL OR (mtt_mean > 0 AND mtt_mean < 1440));

-- Capacity utilization constraints
ALTER TABLE highway.batch_kpi_summary
    ADD CONSTRAINT chk_capacity_utilization_range
        CHECK (capacity_utilization IS NULL OR (capacity_utilization >= 0 AND capacity_utilization <= 200));
```

---

## 5. API Endpoint Changes

### 5.1 Existing Endpoint: `/api/kpi/trend`

**Changes**: Additive only (backward compatible)

**Before** (v0.8.0):
```json
{
  "kpi_name": "flow_mean",
  "entity_id": "G000551001000110010",
  "dimension": "gantry",
  "pattern_type": "workday",
  "trend_data": [...],
  "baseline": {
    "baseline_mean": 0,          // ❌ Bug: always returns 0
    "baseline_std": 1,
    "upper_threshold": 2,
    "lower_threshold": -2,
    "batch_count": 0
  }
}
```

**After** (v0.8.1):
```json
{
  "kpi_name": "flow_mean",
  "entity_id": "G000551001000110010",
  "dimension": "gantry",
  "pattern_type": "workday",
  "trend_data": [...],
  "baseline": {
    "baseline_mean": 350.5,                // ✅ Fix: returns actual value or null
    "baseline_std": 45.2,
    "upper_threshold": 440.9,
    "lower_threshold": 260.1,
    "batch_count": 16,
    "data_available": true,                // ✅ New: explicit flag
    "baseline_type": "historical_mean",    // ✅ New: strategy indicator
    "reason": null,                        // ✅ New: machine-readable reason
    "message": null,                       // ✅ New: human-readable message
    "is_temporary_baseline": false,        // ✅ New: fallback indicator
    "validation_warnings": null            // ✅ New: data quality warnings
  }
}
```

---

## 6. Database Schema (No Changes Required)

**Note**: This feature works with existing tables without schema modifications.

### 6.1 Source Tables

**Primary**: `highway.historical_baseline`
```sql
CREATE TABLE highway.historical_baseline (
    entity_id TEXT NOT NULL,
    dimension TEXT NOT NULL,
    pattern_type TEXT NOT NULL,
    -- Speed baselines
    speed_baseline_mean DOUBLE PRECISION,
    speed_baseline_std DOUBLE PRECISION,
    -- Flow baselines
    flow_baseline_mean DOUBLE PRECISION,
    flow_baseline_std DOUBLE PRECISION,
    -- Travel time baselines
    mtt_baseline_mean DOUBLE PRECISION,
    mtt_baseline_std DOUBLE PRECISION,
    -- Metadata
    baseline_batch_count INTEGER,
    baseline_updated_at TIMESTAMP,
    PRIMARY KEY (entity_id, dimension, pattern_type)
);
```

**Fallback**: `highway.batch_kpi_summary`
```sql
CREATE TABLE highway.batch_kpi_summary (
    batch_id TEXT NOT NULL,
    entity_id TEXT NOT NULL,
    dimension TEXT NOT NULL,
    pattern_type TEXT NOT NULL,
    kpi_type TEXT NOT NULL,
    kpi_value DOUBLE PRECISION,
    -- All KPI columns (flow_mean, speed_mean, mtt_mean, etc.)
    -- Used for real-time baseline calculation when historical_baseline unavailable
);
```

---

## 7. Entity Relationships

```
User Request
    ↓
API Route (/api/kpi/trend)
    ↓
baseline_service.fetch_baseline_stats()
    ├─→ baseline_validator.validate_kpi_dimension_compatibility()
    │   └─→ kpi_matrix.KPI_DIMENSION_COMPATIBILITY (lookup)
    ├─→ BASELINE_STRATEGIES (select strategy)
    │   ├─→ calculate_historical_baseline()
    │   │   ├─→ highway.historical_baseline (query)
    │   │   └─→ highway.batch_kpi_summary (fallback query)
    │   ├─→ calculate_ideal_baseline()
    │   │   └─→ IDEAL_BASELINE_VALUES (constant lookup)
    │   └─→ no_baseline() (return null)
    └─→ KPIValidator.validate_baseline()
        └─→ KPI_VALIDATION_RULES (range check)
    ↓
BaselineStatistics (return to API)
    ↓
Frontend Chart Rendering
    └─→ Conditional series rendering based on data_available flag
```

---

## 8. Change Summary

| Component | Change Type | Description |
|-----------|-------------|-------------|
| `BaselineStatistics` schema | Enhancement | Add 7 new fields (backward compatible) |
| `KPI_DIMENSION_COMPATIBILITY` | No change | Already exists in `kpi_matrix.py` |
| `BASELINE_STRATEGIES` | New | Strategy configuration dictionary |
| `IDEAL_BASELINE_VALUES` | New | Constant definitions for ideal baselines |
| `KPI_VALIDATION_RULES` | New | Range validation rules |
| Database schema | No change | Works with existing tables |
| API endpoint | Enhancement | Add new response fields (backward compatible) |

---

## 9. Migration Notes

**Database**: No migrations required
**API**: Backward compatible (new fields are additive)
**Frontend**: Must handle new response fields (graceful degradation if older API used)

**Deployment Order**:
1. Deploy backend changes (baseline_service.py, validators, constants)
2. Deploy frontend changes (conditional rendering logic)
3. No database migration or downtime required

---

**Status**: Data model design complete. Ready for contract generation (OpenAPI schema).
