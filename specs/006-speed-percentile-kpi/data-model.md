# Data Model: Speed Percentile KPI Enhancement

**Feature**: Speed Percentile KPI Enhancement
**Branch**: `006-speed-percentile-kpi`
**Date**: 2025-10-17
**Phase**: 1 - Design & Contracts

## Overview

This document defines the data schema changes, entity relationships, and data flow for the speed percentile KPI feature. All changes extend the existing v0.8.0 batch KPI system without modifying existing columns.

---

## 1. Schema Changes

### 1.1 highway.batch_kpi_summary Table Extension

**Change Type**: ALTER TABLE - Add columns

**New Columns**:
```sql
ALTER TABLE highway.batch_kpi_summary
ADD COLUMN IF NOT EXISTS speed_p50 NUMERIC(6,2) DEFAULT NULL COMMENT 'Median speed (P50) in km/h - gantry dimension only',
ADD COLUMN IF NOT EXISTS speed_p85 NUMERIC(6,2) DEFAULT NULL COMMENT '85th percentile speed (P85) in km/h - gantry dimension only';
```

**Column Specifications**:
- **speed_p50**: 50th percentile (median) of speed values across 24 hourly observations
  - Type: NUMERIC(6,2) - supports speeds up to 9999.99 km/h (2 decimal precision)
  - Nullable: YES (NULL when coverage < 50% or dimension != 'gantry')
  - Validation: 10.0 ≤ speed_p50 ≤ 150.0 (km/h) OR NULL
  - Units: km/h (kilometers per hour)

- **speed_p85**: 85th percentile of speed values across 24 hourly observations
  - Type: NUMERIC(6,2) - same precision as speed_p50
  - Nullable: YES (NULL when coverage < 50% or dimension != 'gantry')
  - Validation: 10.0 ≤ speed_p85 ≤ 150.0 (km/h) AND speed_p50 ≤ speed_p85 OR NULL
  - Units: km/h (kilometers per hour)

**Existing Columns** (for context):
```sql
-- Primary Key
batch_id VARCHAR(20)          -- e.g., '20250915_20250921'
dimension VARCHAR(20)          -- 'gantry', 'od', 'tollsquare_on', 'tollsquare_off'
entity_id VARCHAR(100)         -- Gantry ID (e.g., 'G000551002000110010')
pattern_type VARCHAR(20)       -- 'workday', 'weekend', 'holiday_free', 'holiday_nofree'

-- Existing Speed Columns (gantry dimension only)
speed_mean NUMERIC(6,2)       -- Average speed (km/h)
speed_std NUMERIC(6,2)        -- Speed standard deviation (km/h)
free_flow_speed NUMERIC(6,2)  -- P85 speed under low-flow conditions (<30% capacity)

-- Data Quality
data_completeness NUMERIC(5,2) -- Percentage (0-100) of hours with speed data
```

**Constraints**:
- No additional constraints added (maintains backward compatibility)
- Application-layer validation enforces speed_p50 ≤ speed_p85 ≤ free_flow_speed rule

**Index Impact**:
- Existing indexes unaffected (no new columns in primary key or indexes)
- Existing index: `idx_batch_kpi_summary_lookup (batch_id, dimension, entity_id)`
- Query performance: New columns add negligible overhead to SELECT statements

---

### 1.2 highway.historical_baseline Table - No Changes Required

**⚠️ CLARIFICATION**: The `highway.historical_baseline` table does **NOT** require speed_p50/speed_p85 columns.

**Rationale**:
- Speed percentiles (P50/P85) are **descriptive statistics** calculated per batch, not requiring "baseline" calculation
- The historical_baseline table stores **3-month rolling window aggregated baselines** (mean, std, μ ± 2σ thresholds) used for **anomaly detection** and **trend reference lines**
- Speed percentiles don't need historical averaging - they are already aggregated metrics stored in `batch_kpi_summary`

**Existing highway.historical_baseline Structure** (unchanged):
```sql
-- Primary Key: (dimension, entity_id, pattern_type)
-- Purpose: 3-month rolling baseline for trend monitoring with μ ± 2σ control limits

-- Existing Speed Baselines (sufficient for speed percentile analysis)
speed_baseline_mean NUMERIC(6,2)      -- AVG(speed_mean) across batches
speed_baseline_std NUMERIC(6,2)       -- STDDEV(speed_mean) across batches
speed_upper_threshold NUMERIC(6,2)    -- μ + 2σ (upper control limit)
speed_lower_threshold NUMERIC(6,2)    -- μ - 2σ (lower control limit)
```

**Why No speed_p50/speed_p85 Baseline Needed**:
1. **Purpose Mismatch**: historical_baseline tracks aggregated metrics (mean/std) for anomaly detection, not individual percentile values
2. **Redundancy**: Speed percentiles are already stored in batch_kpi_summary; averaging them would create "baseline of a percentile" (meaningless)
3. **Reference Line Usage**: If speed percentile reference lines are needed in charts, use existing `speed_baseline_mean` ± thresholds (represents overall speed baseline)

**Baseline Strategy for Speed Percentiles**:
- Frontend trend charts comparing speed_p50/speed_p85 across batches use **existing speed_baseline_mean** as reference line
- No separate "speed_p50 baseline" or "speed_p85 baseline" is calculated
- Data flow: batch_kpi_summary (speed_p50/p85) → Frontend charts → Reference line from speed_baseline_mean (if needed)

**See Section 1.3 for architectural comparison of three distinct "historical" tables.**

---

### 1.3 Architectural Clarification: Three Distinct "Historical" Tables

**⚠️ IMPORTANT**: This project contains three tables with "historical" in their names, each serving different purposes. Understanding the distinction is critical to avoid confusion.

| Table | Granularity | Purpose | Speed Metrics | Update Frequency |
|-------|-------------|---------|---------------|------------------|
| **batch_kpi_summary** | Batch × Entity × Pattern<br/>(1 record per combination) | Weekly KPI aggregation<br/>(24 hourly observations → batch-level metrics) | speed_mean, speed_std, speed_p50 ✨, speed_p85 ✨, free_flow_speed | Per batch calculation |
| **historical_baseline** | Entity × Pattern<br/>(1 record per combination) | 3-month rolling baseline<br/>(μ ± 2σ control limits for anomaly detection) | speed_baseline_mean, speed_baseline_std, speed_upper_threshold, speed_lower_threshold | After each batch (updates rolling window) |
| **historical_free_flow_speed** | Batch × Entity × Pattern × Hour<br/>(24 records per batch-entity-pattern) | Hourly free flow speeds<br/>(P85 speed under low-flow conditions) | free_flow_speed (P85 at <30% capacity), speed_stddev | Per batch calculation (hourly resolution) |

#### Table 1: batch_kpi_summary - Batch-Level KPI Storage

**Primary Purpose**: Store aggregated KPI metrics for each batch-entity-pattern combination

**Speed Metrics**:
- `speed_mean`: Average speed across 24 hourly observations
- `speed_std`: Speed standard deviation
- `speed_p50`: **NEW** - Median speed (50th percentile)
- `speed_p85`: **NEW** - 85th percentile speed
- `free_flow_speed`: P85 speed under low-flow conditions (<30% capacity threshold)

**Why Speed Percentiles Belong Here**:
- Speed percentiles are **batch-level aggregated metrics** (like speed_mean, speed_std)
- Calculated using PERCENTILE_CONT() on 24 hourly avg_speed values
- Stored alongside other batch KPIs for consistent querying
- Used in KPI dashboard, trend analysis, and batch comparison

#### Table 2: historical_baseline - Rolling Baseline for Anomaly Detection

**Primary Purpose**: Store 3-month rolling window baselines (μ ± 2σ) for trend reference lines and anomaly detection

**Speed Metrics**:
- `speed_baseline_mean`: AVG(speed_mean) across last 3 months of batches
- `speed_baseline_std`: STDDEV(speed_mean) across last 3 months of batches
- `speed_upper_threshold`: μ + 2σ (upper control limit)
- `speed_lower_threshold`: μ - 2σ (lower control limit)

**Data Flow**:
```
highway.batch_kpi_summary (speed_mean values)
  ↓ [Aggregated by update_historical_baseline() function]
highway.historical_baseline (rolling 3-month baseline)
  ↓ [Queried by baseline_service.py]
Frontend chart-utils.js (renders 3 baseline reference lines: mean, upper, lower)
```

**Usage in Frontend** (chart-utils.js lines 203-254):
- Creates 3 horizontal reference lines in trend charts:
  1. **Baseline Mean** (green dashed line): `speed_baseline_mean`
  2. **Upper Threshold** (red dashed line): `speed_baseline_mean + 2σ`
  3. **Lower Threshold** (gray dashed line): `speed_baseline_mean - 2σ`
- KPI trend values plotted against these baselines show anomalies (values outside μ ± 2σ)

**Why Speed Percentiles DON'T Belong Here**:
- historical_baseline stores **aggregated baselines** (mean/std of batch-level metrics), not raw percentile values
- Speed percentiles (P50/P85) are already aggregated metrics themselves - averaging them creates "baseline of a percentile" (meaningless)
- If speed percentile trend charts need reference lines, use existing `speed_baseline_mean` (represents overall speed baseline)

#### Table 3: historical_free_flow_speed - Hourly Free Flow Speeds

**Primary Purpose**: Store hourly-resolution free flow speeds for detailed temporal analysis

**Speed Metrics**:
- `free_flow_speed`: P85 speed calculated only during low-flow hours (flow < 30% of P85_flow threshold)
- `speed_stddev`: Speed standard deviation during low-flow hours
- `sample_count`: Number of observations used in calculation
- `low_flow_threshold`: P85(flow) × 0.3 (30% capacity threshold)

**Key Differences from batch_kpi_summary.free_flow_speed**:
- **Granularity**: 24 hourly records vs. 1 batch-level aggregated record
- **Use Case**: Temporal pattern analysis (e.g., "free flow speed at 2 AM vs 8 AM") vs. batch-level KPI comparison
- **Calculation**: Hourly P85 with FILTER (low flow only) vs. batch-aggregated P85

**Why Speed Percentiles DON'T Belong Here**:
- This table stores **hourly free flow speeds** (specialized metric), not general speed percentiles
- Speed percentiles (P50/P85) are calculated across **all 24 hours** (including congested periods), not just low-flow hours
- Different semantic meaning: free_flow_speed = "P85 during uncongested conditions" vs. speed_p85 = "P85 across all conditions"

---

## 2. Entity Relationships

### 2.1 Entity Diagram

```
baseline.baseflow_pattern_gantry (source data)
│   ├── gantry_id (FK to dim.all_gantry_228)
│   ├── batch_id
│   ├── pattern_type
│   ├── hour_of_day
│   └── avg_speed (raw speed values)
│
└──> highway.calculate_batch_kpi(batch_id, 'gantry') [Function]
     │
     ├── Aggregates avg_speed values using PERCENTILE_CONT(0.50/0.85)
     ├── Applies 50% coverage threshold
     ├── Validates 10-150 km/h range
     │
     └──> highway.batch_kpi_summary (output)
          │   ├── speed_p50 (NEW) ← Final destination for speed percentiles
          │   ├── speed_p85 (NEW) ← Final destination for speed percentiles
          │   ├── speed_mean (existing)
          │   ├── speed_std (existing)
          │   ├── free_flow_speed (existing)
          │   └── data_completeness (determines NULL/value)
          │
          └──> API/Frontend (consumption)
               └── Displays speed_p50/p85 in KPI dashboard and trend charts
                   └── Uses speed_baseline_mean from historical_baseline for reference lines (if needed)

Note: highway.historical_baseline is NOT updated with speed percentiles.
      It only stores aggregated baselines (mean/std) for anomaly detection.
```

### 2.2 Data Flow

**Step 1**: Raw Speed Data (baseline.baseflow_pattern_gantry)
- Source: 7.2M+ records, 246 gantries, 16 batches, 4 patterns, 24 hours
- Fields: avg_speed (km/h), batch_id, gantry_id, pattern_type, hour_of_day

**Step 2**: Batch KPI Calculation (highway.calculate_batch_kpi function)
- Input: batch_id='20250915_20250921', dimension='gantry'
- Process:
  1. Filter baseline data for batch + dimension
  2. Group by entity_id + pattern_type
  3. Calculate PERCENTILE_CONT(0.50) and PERCENTILE_CONT(0.85) on avg_speed
  4. Calculate data_completeness = COUNT(avg_speed) / COUNT(*) * 100
  5. Apply coverage threshold: IF completeness >= 50 THEN percentile ELSE NULL
- Output: 984 records (246 gantries × 4 patterns)

**Step 3**: Batch KPI Storage (highway.batch_kpi_summary)
- Stores aggregated percentiles with existing KPI metrics
- Keys: (batch_id, dimension, entity_id, pattern_type)
- **Final destination for speed_p50/speed_p85 values**

**Step 4**: API Consumption (api/routes/kpi.py)
- Endpoint: GET /api/kpi/dashboard?dimension=gantry&pattern_type=workday
- Returns: batch_kpi_summary records with speed_p50/p85 fields
- Baseline reference lines (if needed): Uses existing `speed_baseline_mean` from highway.historical_baseline

**Step 5**: Frontend Visualization (web/monitoring/kpi_dashboard.html)
- Displays speed_p50/p85 in gantry dimension cards
- Chart.js renders trend lines with baseline reference

---

## 3. Data Constraints & Validation Rules

### 3.1 Database-Level Constraints

**Column Constraints**:
- Type Constraint: NUMERIC(6,2) - prevents non-numeric values
- NULL Constraint: None (NULL allowed for data quality scenarios)
- Default: NULL (backward compatible with existing records)

**No CHECK Constraints Added** (by design):
- Rationale: Allows flexibility for data quality scenarios
- Validation performed at application layer for better error messages

### 3.2 Application-Level Validation Rules

**Range Validation** (api/utils/validators.py):
```python
RULES = {
    'speed_p50': {
        'min': 10.0,        # km/h - minimum reasonable highway speed
        'max': 150.0,       # km/h - maximum reasonable highway speed (China speed limit ~120 km/h)
        'unit': 'km/h',
        'applicable_dimensions': ['gantry']
    },
    'speed_p85': {
        'min': 10.0,
        'max': 150.0,
        'unit': 'km/h',
        'applicable_dimensions': ['gantry']
    }
}
```

**Consistency Validation** (SQL function):
```sql
-- Post-aggregation consistency check
-- Validates: speed_p50 ≤ speed_p85 ≤ free_flow_speed (or all NULL)
CASE
    WHEN speed_p50 IS NOT NULL AND speed_p85 IS NOT NULL AND speed_p50 > speed_p85
    THEN RAISE WARNING 'Speed percentile violation: P50 > P85 for entity %', entity_id
    WHEN speed_p85 IS NOT NULL AND free_flow_speed IS NOT NULL AND speed_p85 > free_flow_speed
    THEN RAISE WARNING 'Speed percentile violation: P85 > FreeFlow for entity %', entity_id
    ELSE NULL
END
```

**Coverage Threshold** (SQL function):
```sql
-- NULL enforcement when coverage < 50%
CASE
    WHEN data_completeness >= 50.0 THEN computed_speed_p50
    ELSE NULL
END AS speed_p50
```

### 3.3 Data Quality Rules

**NULL Handling Matrix**:

| Condition | speed_p50 | speed_p85 | Rationale |
|-----------|-----------|-----------|-----------|
| dimension = 'gantry' AND coverage ≥ 50% | Value (10-150) | Value (10-150) | Valid calculation |
| dimension = 'gantry' AND coverage < 50% | NULL | NULL | Insufficient data |
| dimension = 'od' | NULL | NULL | Speed not applicable to OD dimension |
| dimension = 'tollsquare_*' | NULL | NULL | Speed not applicable to tollsquare |
| speed_val all outside 10-150 km/h range | NULL | NULL | Outlier filtering |

**Backfill Data Quality**:
- Expected NULL rate: <5% (based on 98.23% speed coverage in baseline layer)
- Actual records: ~15,744 expected (246 gantries × 16 batches × 4 patterns)
- Success criterion: ≥95% non-NULL values for gantry dimension (FR-002)

---

## 4. Sample Data

### 4.1 Sample batch_kpi_summary Record (Gantry Dimension)

```sql
batch_id: '20250915_20250921'
dimension: 'gantry'
entity_id: 'G000551002000110010'
pattern_type: 'workday'

-- Existing Speed Metrics
speed_mean: 92.5              -- Average speed (km/h)
speed_std: 12.3               -- Standard deviation
free_flow_speed: 115.2        -- P85 speed under low-flow conditions

-- NEW Speed Percentiles
speed_p50: 91.8               -- Median speed (P50)
speed_p85: 105.3              -- 85th percentile speed (P85)

-- Data Quality
data_completeness: 98.5       -- 98.5% of 24 hours have speed data (23.6 hours valid)
```

**Interpretation**:
- Median speed (P50=91.8 km/h) slightly below mean (92.5 km/h) → slight negative skew
- P85 (105.3 km/h) < free_flow_speed (115.2 km/h) → congestion reduces overall P85 vs. uncongested P85
- Consistency valid: 91.8 ≤ 105.3 ≤ 115.2 ✓

### 4.2 Sample batch_kpi_summary Record (OD Dimension - NULL Speed Percentiles)

```sql
batch_id: '20250915_20250921'
dimension: 'od'
entity_id: 'G000551002000110010->G000551005001520010'
pattern_type: 'workday'

-- Speed Metrics (not applicable to OD)
speed_mean: NULL
speed_std: NULL
free_flow_speed: NULL
speed_p50: NULL               -- NEW - NULL for OD dimension
speed_p85: NULL               -- NEW - NULL for OD dimension

-- Time Metrics (applicable to OD)
mtt_mean: 15.3                -- Mean travel time (minutes)
mtt_std: 3.2                  -- Travel time standard deviation
```

### 4.3 Sample historical_baseline Record (No Speed Percentiles)

```sql
dimension: 'gantry'                      -- Primary key (no batch_id - rolling baseline)
entity_id: 'G000551002000110010'
pattern_type: 'workday'

-- Historical Baselines (averaged across 16 batches)
speed_baseline_mean: 90.2               -- AVG(speed_mean) across last 3 months
speed_baseline_std: 11.8                -- STDDEV(speed_mean) across last 3 months
speed_upper_threshold: 113.8            -- μ + 2σ (upper control limit)
speed_lower_threshold: 66.6             -- μ - 2σ (lower control limit)

-- Note: speed_p50 and speed_p85 are NOT stored here
--       They remain in batch_kpi_summary as batch-level metrics
```

**Usage in Frontend** (via baseline_service.py → chart-utils.js):
- Creates 3 horizontal reference lines in speed trend charts:
  1. Baseline mean (green dashed): 90.2 km/h
  2. Upper threshold (red dashed): 113.8 km/h (mean + 2σ)
  3. Lower threshold (gray dashed): 66.6 km/h (mean - 2σ)
- Speed percentile trend values (speed_p50/p85 from batch_kpi_summary) plotted against these baselines
- Example: "Current batch speed_p50=91.8 is within baseline range [66.6, 113.8] ✓"

---

## 5. Migration Impact Analysis

### 5.1 Storage Impact

**New Columns Storage**:
- NUMERIC(6,2): 8 bytes per value (PostgreSQL internal storage)
- 2 columns × 8 bytes = 16 bytes per record
- Current records: ~15,744 gantry records (246 gantries × 16 batches × 4 patterns)
- Additional storage: 16 bytes × 15,744 = 251,904 bytes ≈ 246 KB
- Plus ~246 KB for historical_baseline table (same scale)
- **Total**: ~500 KB additional storage (negligible)

**NULL Storage Optimization**:
- PostgreSQL stores NULL values efficiently (bitmap overhead only)
- OD + tollsquare records (~31,488 records) will have NULL speed_p50/p85
- NULL storage: ~1-2 bytes per record (bitmap), not full 8 bytes
- Estimated NULL overhead: ~60 KB

**Total Impact**: <600 KB storage increase (<0.01% of typical database size)

### 5.2 Performance Impact

**INSERT Performance**:
- Adding 2 columns to INSERT statement: negligible overhead
- No new indexes created: no index maintenance overhead
- Estimated impact: <1% increase in INSERT time

**SELECT Performance**:
- Retrieving 2 additional columns: negligible overhead (sequential read)
- Existing indexes cover primary lookups (batch_id, dimension, entity_id)
- Estimated impact: <0.5% increase in SELECT time

**Aggregation Performance**:
- PERCENTILE_CONT() requires sorting: main overhead source
- Existing function already calculates 3 flow percentiles (P50, P85, P95)
- Adding 2 speed percentiles in same aggregation pass: ~10-15% overhead
- Mitigated by single-pass aggregation (no additional table scans)
- **Meets SC-006**: ≤15% batch calculation time increase

### 5.3 Backward Compatibility

**Schema Compatibility**:
- ✅ Existing columns unchanged
- ✅ New columns default to NULL
- ✅ No NOT NULL constraints added
- ✅ No foreign key constraints added

**Application Compatibility**:
- ✅ API responses include new fields (consumers can ignore)
- ✅ Frontend gracefully degrades if fields missing
- ✅ Existing queries unaffected (new columns not in WHERE clauses)

**Rollback Compatibility**:
- ✅ DROP COLUMN IF EXISTS speed_p50, speed_p85 removes cleanly
- ✅ No data loss in existing columns
- ✅ Function can be reverted to v0.8.0 version via git

---

## 6. Data Quality Monitoring

### 6.1 Quality Metrics

**Coverage Metrics**:
- Monitor: `SELECT dimension, AVG(data_completeness) FROM highway.batch_kpi_summary WHERE dimension='gantry' GROUP BY dimension`
- Target: ≥95% average coverage (per v0.7.5 baseline)
- Alert: If coverage drops below 90% for any batch

**NULL Rate Metrics**:
- Monitor: `SELECT COUNT(*) FILTER (WHERE speed_p50 IS NULL) * 100.0 / COUNT(*) AS null_rate FROM highway.batch_kpi_summary WHERE dimension='gantry'`
- Target: <5% NULL rate for gantry dimension
- Alert: If NULL rate exceeds 10%

**Consistency Violations**:
- Monitor: Check for speed_p50 > speed_p85 or speed_p85 > free_flow_speed cases
- Target: 0 violations (mathematical impossibility unless data error)
- Alert: Any consistency violations detected

### 6.2 Validation Queries

**Percentile Accuracy Validation**:
```sql
-- Compare speed_p50/p85 to manually calculated percentiles
WITH manual_calc AS (
    SELECT gantry_id, pattern_type,
           PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY avg_speed) AS manual_p50,
           PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY avg_speed) AS manual_p85
    FROM baseline.baseflow_pattern_gantry
    WHERE batch_id = '20250915_20250921'
    GROUP BY gantry_id, pattern_type
)
SELECT k.entity_id, k.pattern_type,
       k.speed_p50, m.manual_p50, ABS(k.speed_p50 - m.manual_p50) AS p50_diff,
       k.speed_p85, m.manual_p85, ABS(k.speed_p85 - m.manual_p85) AS p85_diff
FROM highway.batch_kpi_summary k
JOIN manual_calc m ON k.entity_id = m.gantry_id AND k.pattern_type = m.pattern_type
WHERE k.batch_id = '20250915_20250921' AND k.dimension = 'gantry'
  AND (ABS(k.speed_p50 - m.manual_p50) > 0.1 OR ABS(k.speed_p85 - m.manual_p85) > 0.1);
-- Expect: 0 rows (perfect accuracy)
```

**Range Validation**:
```sql
-- Check for out-of-range values
SELECT batch_id, entity_id, pattern_type, speed_p50, speed_p85
FROM highway.batch_kpi_summary
WHERE dimension = 'gantry'
  AND (speed_p50 NOT BETWEEN 10 AND 150 OR speed_p85 NOT BETWEEN 10 AND 150);
-- Expect: 0 rows (all values within range)
```

---

## Summary

**Schema Changes**: 1 table extended (batch_kpi_summary only) with 2 new columns (speed_p50, speed_p85)
**Storage Impact**: ~250 KB additional storage (<0.01% increase)
**Performance Impact**: ≤15% batch calculation time increase (meets SC-006)
**Backward Compatibility**: 100% - existing columns unchanged, new columns default NULL
**Data Quality**: 95%+ non-NULL rate expected for gantry dimension
**Validation**: 3-tier validation (SQL consistency + API range + application logic)

**Architectural Clarification**: historical_baseline table does NOT require speed percentile columns. Speed percentiles are batch-level descriptive statistics stored in batch_kpi_summary. For trend reference lines, existing speed_baseline_mean is used.

**Next Phase**: Generate API contracts (contracts/kpi-api.yaml) and implementation quickstart guide.
