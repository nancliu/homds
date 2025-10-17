# Research & Technical Decisions: Speed Percentile KPI Enhancement

**Feature**: Speed Percentile KPI Enhancement
**Branch**: `006-speed-percentile-kpi`
**Date**: 2025-10-17
**Phase**: 0 - Research & Outline

## Overview

This document consolidates research findings and technical decisions for implementing speed percentile (P50/P85) calculations in the HOMDS batch KPI system. All decisions are based on existing codebase patterns, PostgreSQL best practices, and project constitution requirements.

---

## 1. SQL Percentile Calculation Strategy

### Decision: Use PERCENTILE_CONT() with WITHIN GROUP (ORDER BY) Syntax

**Rationale**:
- PostgreSQL provides two percentile functions: `PERCENTILE_CONT()` (continuous) and `PERCENTILE_DISC()` (discrete)
- The existing codebase already uses `PERCENTILE_CONT()` for flow percentiles (flow_p50, flow_p85, flow_p95) in lines 93-95 and 179-181 of `11_calculate_batch_kpi.sql`
- `PERCENTILE_CONT()` performs linear interpolation between values, providing smoother percentile estimates suitable for continuous metrics like speed
- Consistent with existing free_flow_speed calculation methodology (which uses P85 logic with FILTER conditions)

**Implementation Pattern** (from existing code):
```sql
-- Existing flow percentile pattern (line 179-181)
PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY flow_val) AS flow_p50,
PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY flow_val) AS flow_p85,
PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY flow_val) AS flow_p95,
```

**Applied to Speed** (new):
```sql
-- Add in gantry dimension aggregation block (around line 176)
PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY speed_val) AS speed_p50,
PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY speed_val) AS speed_p85,
```

**Performance Consideration**:
- `PERCENTILE_CONT()` requires sorting, but speed_val is already part of the aggregation CTE
- Adding two percentile calculations to existing gantry aggregation adds ~10-15% overhead (acceptable per SC-006: ≤15%)
- No additional table scans or joins required

**Alternatives Considered**:
1. **PERCENTILE_DISC()**: Rejected - returns actual data values, not interpolated percentiles; less smooth for continuous metrics
2. **Window Functions**: Rejected - requires additional partitioning overhead; aggregate functions are more efficient in GROUP BY context
3. **Manual Calculation**: Rejected - PostgreSQL native functions are optimized and more maintainable

---

## 2. Data Coverage Threshold Strategy

### Decision: Require ≥50% Speed Data Coverage for Valid Percentile Calculation

**Rationale**:
- Specification assumption #2 states: "50% speed data coverage as the minimum threshold for calculating valid percentiles, consistent with existing system quality standards"
- The existing `data_completeness` calculation in line 184 tracks coverage: `COUNT(speed_val) * 100.0 / NULLIF(COUNT(*),0)`
- Baseline layer (v0.7.5) achieved 98.23% speed coverage, well above 50% threshold
- 50% threshold balances data quality vs. availability - percentiles are reasonably stable with half of hourly observations

**Implementation Pattern**:
```sql
-- In gantry dimension aggregation (around line 185-186)
speed_p50_raw := PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY speed_val),
speed_p85_raw := PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY speed_val),
coverage := COUNT(speed_val) * 100.0 / NULLIF(COUNT(*),0)

-- In INSERT SELECT statement (around line 234-236)
CASE WHEN data_completeness >= 50.0 THEN speed_p50_raw ELSE NULL END AS speed_p50,
CASE WHEN data_completeness >= 50.0 THEN speed_p85_raw ELSE NULL END AS speed_p85,
```

**NULL Handling**:
- Return `NULL::NUMERIC` (not 0) when coverage < 50% - matches FR-006 requirement
- Prevents misleading low percentile values from sparse data
- Aligns with existing pattern: line 127-129 returns NULL for non-applicable dimensions

**Alternatives Considered**:
1. **Lower Threshold (30%)**: Rejected - insufficient data points for reliable percentile estimation; risk of skewed results
2. **Higher Threshold (75%)**: Rejected - overly strict; would reduce data availability unnecessarily given 98.23% baseline coverage
3. **No Threshold**: Rejected - violates data quality standards; could produce misleading percentiles from 1-2 data points

---

## 3. Dimension Restriction Implementation

### Decision: Calculate Speed Percentiles Only for Gantry Dimension (Lines 60-66 Pattern)

**Rationale**:
- Specification FR-003: "System MUST restrict speed percentile calculations to gantry dimension only"
- The existing function already implements dimension-specific logic using conditional expressions:
  - Lines 26-57: Set dimension-specific variables (v_speed_expr, v_entity_col, etc.)
  - Lines 60-66: Conditional aggregation for speed metrics in gantry dimension only
  - Lines 234-236: CASE WHEN dimension='gantry' for speed_mean/speed_std/free_flow_speed
- Speed measurements only exist at gantry point locations, not for OD pairs or tollsquare aggregations

**Implementation Pattern** (existing lines 60-66):
```sql
-- Lines 60-66: Conditional speed aggregation variable setup
IF p_dimension = 'gantry' THEN
    v_speed_agg_mean := 'AVG(speed_val)';
    v_speed_agg_std  := 'STDDEV_POP(speed_val)';
ELSE
    v_speed_agg_mean := 'NULL::numeric';
    v_speed_agg_std  := 'NULL::numeric';
END IF;
```

**Extended Pattern** (add speed percentile aggregations):
```sql
-- Lines 60-66: Add percentile variables
IF p_dimension = 'gantry' THEN
    v_speed_agg_mean := 'AVG(speed_val)';
    v_speed_agg_std  := 'STDDEV_POP(speed_val)';
    v_speed_agg_p50  := 'PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY speed_val)';  -- NEW
    v_speed_agg_p85  := 'PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY speed_val)';  -- NEW
ELSE
    v_speed_agg_mean := 'NULL::numeric';
    v_speed_agg_std  := 'NULL::numeric';
    v_speed_agg_p50  := 'NULL::numeric';  -- NEW
    v_speed_agg_p85  := 'NULL::numeric';  -- NEW
END IF;
```

**Error Handling**:
- API layer (validators.py) will return `incompatible_dimension` error when speed percentiles requested for non-gantry dimensions
- NULL values propagate naturally through dimension checks - no special error handling needed in SQL function

**Alternatives Considered**:
1. **Runtime Dimension Check**: Rejected - existing compile-time variable approach is more efficient and maintainable
2. **Separate Functions**: Rejected - violates DRY principle; increases maintenance burden
3. **Universal Calculation**: Rejected - violates FR-003; speed data doesn't exist for other dimensions

---

## 4. Range Validation Strategy

### Decision: Apply 10-150 km/h Validation Range at API/Application Layer

**Rationale**:
- Specification FR-005: "System MUST apply speed data validation rules (10-150 km/h reasonable range) to speed_p50 and speed_p85 values"
- Existing validators.py (api/utils/validators.py) already implements KPI validation rules
- SQL function focuses on calculation; validation logic belongs in application layer (separation of concerns)
- Validation at API layer enables user-friendly error messages and logging

**Implementation Location**:
```python
# api/utils/validators.py (extend existing KPIValidator class)
RULES = {
    'speed_mean': {'min': 10.0, 'max': 150.0, 'unit': 'km/h'},
    'speed_p50': {'min': 10.0, 'max': 150.0, 'unit': 'km/h'},  # NEW
    'speed_p85': {'min': 10.0, 'max': 150.0, 'unit': 'km/h'},  # NEW
    # ... other KPI rules
}
```

**SQL-Layer Filtering** (optional enhancement):
```sql
-- In src CTE, filter outliers before aggregation (optional but recommended)
WHERE speed_val BETWEEN 10 AND 150 OR speed_val IS NULL
```

**Rationale for Optional SQL Filtering**:
- Prevents outliers from skewing percentile calculations at source
- More efficient to filter before aggregation than validate after
- Aligns with baseline layer validation (v0.7.5: "99.33% speed in 10-150 km/h range")

**Alternatives Considered**:
1. **SQL CHECK Constraint**: Rejected - would block valid NULL values; too rigid for data quality scenarios
2. **Validation Only at SQL Layer**: Rejected - harder to generate user-friendly error messages; violates API layer responsibility
3. **No Validation**: Rejected - violates FR-005; allows garbage data into system

---

## 5. Consistency Validation Strategy

### Decision: Implement Post-Aggregation Consistency Check (speed_p50 ≤ speed_p85 ≤ free_flow_speed)

**Rationale**:
- Specification FR-010: "System MUST validate that speed_p50 ≤ speed_p85 ≤ free_flow_speed (or all three are NULL)"
- Mathematical property of percentiles: P50 (median) must be ≤ P85 (85th percentile)
- free_flow_speed represents P85 under low-flow conditions (line 194-195), so overall P85 may be lower due to congestion
- Validation catches calculation errors or data anomalies

**Implementation Pattern**:
```sql
-- Add validation CTE after freeflow CTE (around line 200)
, validation AS (
    SELECT a.entity_id, a.pattern_type,
           a.speed_p50, a.speed_p85, f.free_flow_speed,
           CASE
               WHEN a.speed_p50 IS NOT NULL AND a.speed_p85 IS NOT NULL AND a.speed_p50 > a.speed_p85
               THEN 'P50 > P85'
               WHEN a.speed_p85 IS NOT NULL AND f.free_flow_speed IS NOT NULL AND a.speed_p85 > f.free_flow_speed
               THEN 'P85 > FreeFlow'
               ELSE NULL
           END AS violation_type
    FROM agg a
    LEFT JOIN freeflow f USING (entity_id, pattern_type)
)

-- Log violations with RAISE WARNING (around line 266)
PERFORM RAISE WARNING 'Speed percentile consistency violation: batch=%, dimension=%, entity=%, type=%',
    p_batch_id, p_dimension, entity_id, violation_type
FROM validation
WHERE violation_type IS NOT NULL;
```

**Logging vs. Blocking**:
- **Choice**: Log violations as warnings, don't block insertion (FR-010: "logging violations as data quality warnings")
- **Rationale**: Data quality issues shouldn't halt batch processing; analysts need visibility into anomalies
- Violations stored in data quality reports (future enhancement: add `validation_warnings` TEXT column to batch_kpi_summary)

**Edge Case**: speed_p85 > free_flow_speed can occur legitimately when congestion is widespread (lowers P85 relative to ideal conditions). This is an informational warning, not necessarily an error.

**Alternatives Considered**:
1. **Block Invalid Records**: Rejected - would prevent batch completion; violates partial backfill requirement (edge case #4)
2. **No Validation**: Rejected - violates FR-010; misses calculation errors
3. **Application-Layer Validation**: Rejected - SQL layer has access to all three metrics; more efficient to validate at source

---

## 6. Historical Baseline Integration - Clarification

### Decision: Do NOT Extend historical_baseline Table with Speed Percentile Columns

**⚠️ IMPORTANT CLARIFICATION**: After detailed investigation, speed percentiles (P50/P85) do **NOT** require historical_baseline table extension.

**Rationale**:
1. **Purpose Mismatch**: historical_baseline stores **aggregated baselines** (mean, std, μ ± 2σ thresholds) for **anomaly detection**, not raw percentile values
2. **Semantic Issue**: Speed percentiles are already aggregated metrics - averaging them would create "baseline of a percentile" (meaningless)
3. **Existing Solution**: If speed percentile trend charts need reference lines, use existing `speed_baseline_mean` ± thresholds (represents overall speed baseline)

**Architectural Understanding**: Three Distinct "Historical" Tables

| Table | Purpose | Speed Metrics | Speed Percentile Storage? |
|-------|---------|---------------|---------------------------|
| **batch_kpi_summary** | Batch-level KPI aggregation | speed_mean, speed_std, speed_p50 ✨, speed_p85 ✨ | ✅ YES - Final destination |
| **historical_baseline** | 3-month rolling baseline (μ ± 2σ) | speed_baseline_mean, speed_baseline_std, thresholds | ❌ NO - Only aggregated baselines |
| **historical_free_flow_speed** | Hourly free flow speeds | free_flow_speed (P85 @ low flow) | ❌ NO - Different purpose |

**Data Flow for Speed Percentile Baseline Reference**:
```
highway.batch_kpi_summary (speed_mean values from multiple batches)
  ↓ [Aggregated by update_historical_baseline() function]
highway.historical_baseline (speed_baseline_mean, speed_baseline_std, thresholds)
  ↓ [Queried by baseline_service.py]
Frontend chart-utils.js
  ↓ [Renders 3 baseline reference lines]
Speed percentile trend chart displays:
  - speed_p50/p85 values from batch_kpi_summary (actual data)
  - speed_baseline_mean ± 2σ reference lines (from historical_baseline)
```

**Why This Works**:
- Speed percentiles (P50/P85) and speed mean (speed_mean) are all speed metrics measured in km/h
- Comparing speed_p50/p85 to speed_baseline_mean reference lines is semantically valid: "Is the median speed (P50) within the normal range of average speed?"
- No need for separate "speed_p50 baseline" or "speed_p85 baseline" - they use the same baseline reference as speed_mean

**Implementation Impact**:
- **No schema changes to historical_baseline** - saves ~250 KB storage
- **No changes to baseline_service.py** - baseline calculation logic unchanged
- **Frontend uses existing baseline reference lines** - no new API endpoints required

**Original Misunderstanding**:
- Initial specification incorrectly stated: "System MUST update historical_baseline table to include speed_p50 and speed_p85 snapshots"
- This was based on assumption that all KPIs need dedicated baseline columns
- Investigation revealed this is unnecessary for percentile metrics

**Alternatives Considered**:
1. **Create Separate Baseline Columns**: Rejected - creates redundant "baseline of percentile" metrics; increases storage/complexity
2. **Ideal Value Strategy**: Rejected - no industry-standard ideal for P50/P85 (unlike capacity_utilization=85%)
3. **No Baseline Reference**: Rejected - speed percentile trends should have reference lines; existing speed_baseline_mean is sufficient

**Conclusion**: Speed percentiles are stored in batch_kpi_summary only. Trend charts use existing speed_baseline_mean reference lines from historical_baseline.

---

## 7. Performance Optimization Techniques

### Decision: Minimize Performance Impact Using Parallel Aggregation and Incremental Backfill

**Rationale**:
- Success criterion SC-006: "Batch KPI calculation processing time increases by no more than 15%"
- Adding two PERCENTILE_CONT() calls increases sort operations, but occurs within existing aggregation GROUP BY
- Backfill target: Complete 16 batches within 2 hours (average 7.5 minutes per batch)

**Optimization Strategies**:

1. **Parallel Aggregation** (already implemented in existing function):
   - All percentile calculations (flow + speed) occur in single aggregation pass
   - No additional table scans required
   - Pattern from lines 162-186: single CTE aggregates all metrics

2. **Incremental Backfill Script** (30_backfill_speed_percentiles.sql):
```sql
-- Loop through 16 batches, one dimension at a time
DO $$
DECLARE
    batch_rec RECORD;
    start_time TIMESTAMP;
BEGIN
    FOR batch_rec IN
        SELECT DISTINCT batch_id FROM highway.batch_kpi_summary
        WHERE dimension = 'gantry'
        ORDER BY batch_id
    LOOP
        start_time := clock_timestamp();

        -- Re-run gantry dimension calculation only
        PERFORM highway.calculate_batch_kpi(batch_rec.batch_id, 'gantry');

        RAISE NOTICE 'Backfilled batch % in % seconds',
            batch_rec.batch_id,
            EXTRACT(EPOCH FROM clock_timestamp() - start_time);

        -- Commit after each batch to enable progress monitoring
        COMMIT;
    END LOOP;
END $$;
```

3. **Transaction Batching**:
   - Commit after each batch (not each entity) to balance atomicity vs. progress visibility
   - Allows partial backfill if failures occur (spec edge case #4)

4. **Index Utilization**:
   - Existing indexes on batch_kpi_summary (batch_id, dimension, entity_id) support efficient DELETE and INSERT
   - baseline.baseflow_pattern_gantry already indexed on (gantry_id, batch_id, pattern_type)

**Performance Benchmarks**:
- Baseline (v0.8.0): ~6.5 minutes per batch for gantry dimension (246 entities × 4 patterns = 984 records)
- Target (v0.8.1): <7.5 minutes per batch (15% overhead allowance)
- Total backfill: 7.5 min × 16 batches = 120 minutes (2 hours) - meets SC-006

**Alternatives Considered**:
1. **Batch-Level Parallelization**: Rejected - PostgreSQL connection pooling limits; risk of connection exhaustion
2. **Pre-Aggregation Caching**: Rejected - adds complexity; percentiles require full dataset access
3. **Async Backfill**: Rejected - synchronous backfill simpler to monitor and debug; 2-hour window acceptable for one-time operation

---

## 8. Test Strategy & Coverage

### Decision: Three-Tier Testing Approach (SQL Validation + API Tests + Frontend Tests)

**Rationale**:
- Constitution requirement III: "API test pass rate = 100%, unit test coverage ≥80%"
- Test-driven development: Write tests before implementing percentile logic
- Three-tier architecture requires tests at each layer

**Test Coverage Plan**:

1. **SQL Validation Tests** (tests/test_batch_kpi_calculation.py - NEW):
```python
# Test 1: Percentile accuracy validation
def test_speed_percentile_calculation_accuracy():
    """Verify P50/P85 match manual calculations on known dataset"""
    # Insert test data: gantry with 24 hourly speed observations
    # Run calculate_batch_kpi('test_batch', 'gantry')
    # Query batch_kpi_summary and compare speed_p50/p85 to expected values

# Test 2: Coverage threshold enforcement
def test_speed_percentile_null_on_low_coverage():
    """Verify NULL returned when coverage < 50%"""
    # Insert test data: gantry with only 10 of 24 hours having speed
    # Assert speed_p50 IS NULL and speed_p85 IS NULL

# Test 3: Dimension restriction
def test_speed_percentile_null_for_od_dimension():
    """Verify NULL for non-gantry dimensions"""
    # Run calculate_batch_kpi('test_batch', 'od')
    # Assert speed_p50 IS NULL for all OD records
```

2. **API Endpoint Tests** (tests/test_api_endpoints.py - MODIFIED):
```python
# Test 4: Dashboard API returns speed percentiles
def test_kpi_dashboard_includes_speed_percentiles():
    """GET /api/kpi/dashboard?dimension=gantry returns speed_p50/p85"""
    response = client.get('/api/kpi/dashboard?dimension=gantry&pattern_type=workday')
    assert 'speed_p50' in response.json[0]
    assert 'speed_p85' in response.json[0]

# Test 5: Speed group API includes percentiles
def test_kpi_group_speed_includes_percentiles():
    """GET /api/kpi/group/trend?group_id=speed includes P50/P85"""
    response = client.get('/api/kpi/group/trend?entity_id=G000551002000110010&dimension=gantry&group_id=speed')
    assert 'speed_p50' in response.json['metrics']
```

3. **Frontend Functional Tests** (tests/test_speed_percentile_validation.py - NEW):
```python
# Test 6: Chart rendering with percentiles
def test_kpi_group_chart_renders_five_speed_metrics():
    """Verify KPI grouping view displays 5 speed metrics"""
    # Use Selenium/Playwright to load kpi_group_view.html?group_id=speed
    # Assert chart has 5 series: free_flow_speed, speed_std, speed_volatility_index, speed_p50, speed_p85

# Test 7: Validation error handling
def test_speed_percentile_validation_flags_outliers():
    """Verify validator flags values outside 10-150 km/h range"""
    from api.utils.validators import KPIValidator
    is_valid, error = KPIValidator.validate('speed_p50', 200.0)
    assert is_valid == False
    assert '10-150 km/h' in error
```

**Coverage Target**:
- SQL tests: 90%+ coverage of percentile calculation logic
- API tests: 100% pass rate (maintain existing 100% rate + new tests)
- Frontend tests: 85%+ coverage of new UI components
- Overall: 85%+ coverage for new code (exceeds 80% constitution requirement)

**Alternatives Considered**:
1. **Manual Testing Only**: Rejected - violates constitution; insufficient coverage for regression prevention
2. **Integration Tests Only**: Rejected - doesn't validate SQL calculation accuracy; harder to debug failures
3. **Mocking Database**: Rejected - percentile calculations require real PostgreSQL functions; mocks wouldn't catch SQL errors

---

## 9. Migration & Rollback Strategy

### Decision: Additive Schema Changes with Default NULL + Backward-Compatible API

**Rationale**:
- Specification requirement: Backward compatible migration (plan.md IV. Version Control)
- Existing columns remain unchanged; new columns default to NULL
- API consumers can ignore new fields without breaking

**Migration Steps**:
1. **Schema Addition** (10_alter_batch_kpi_summary_speed_percentiles.sql):
```sql
-- Add columns with NULL default (no NOT NULL constraint)
ALTER TABLE highway.batch_kpi_summary
ADD COLUMN IF NOT EXISTS speed_p50 NUMERIC(6,2) DEFAULT NULL,
ADD COLUMN IF NOT EXISTS speed_p85 NUMERIC(6,2) DEFAULT NULL;

ALTER TABLE highway.historical_baseline
ADD COLUMN IF NOT EXISTS speed_p50 NUMERIC(6,2) DEFAULT NULL,
ADD COLUMN IF NOT EXISTS speed_p85 NUMERIC(6,2) DEFAULT NULL;
```

2. **Function Update** (11_calculate_batch_kpi.sql):
   - Add percentile calculations to gantry branch (lines 174-176)
   - Update INSERT column list (line 211-218) to include speed_p50, speed_p85
   - Add values in SELECT statement (lines 234-236)

3. **Backfill Execution** (30_backfill_speed_percentiles.sql):
   - Run incrementally for 16 batches
   - Progress logged with RAISE NOTICE
   - Transactional (COMMIT after each batch)

4. **API/Frontend Updates**:
   - API returns speed_p50/p85 in existing `/api/kpi/dashboard` response
   - Frontend conditionally displays percentiles if present (graceful degradation)

**Rollback Plan** (if needed):
```sql
-- Rollback Step 1: Remove columns (preserves existing data)
ALTER TABLE highway.batch_kpi_summary
DROP COLUMN IF EXISTS speed_p50,
DROP COLUMN IF EXISTS speed_p85;

-- Rollback Step 2: Revert function to v0.8.0 version
-- (Restore from git: git checkout HEAD~1 -- sql/v0.8.0_kpi_system/02_functions/11_calculate_batch_kpi.sql)
```

**No Data Loss**: Rollback doesn't affect existing columns; percentile columns can be re-added later

**Alternatives Considered**:
1. **NOT NULL Columns**: Rejected - requires immediate backfill before deployment; increases migration risk
2. **Separate Table**: Rejected - increases query complexity; violates single source of truth
3. **Version Flag**: Rejected - adds unnecessary complexity for additive schema change

---

## 10. Documentation Updates

### Decision: Update CLAUDE.md, Generate Implementation Report, Update API Docs

**Rationale**:
- Constitution requirement VI: "Code must have clear documentation"
- CLAUDE.md is central project documentation (per plan context)
- Implementation report provides audit trail

**Documentation Checklist**:

1. **CLAUDE.md Updates** (docs/CLAUDE.md):
   - Section: "### KPI Indicators (v0.8.0)" → Add speed_p50/p85 to speed KPI list
   - Section: "### KPI-Dimension Compatibility Matrix" → Verify speed percentiles listed for gantry only
   - Section: "### KPI Grouping Feature" → Update speed group to show 5 metrics
   - Add note: "Speed percentile calculations require ≥50% speed data coverage"

2. **Implementation Report** (docs/05-执行记录/Speed_Percentile_KPI_Implementation_Report.md):
   - Feature overview and motivation
   - Technical implementation details (SQL changes, API updates, frontend modifications)
   - Test results and coverage metrics
   - Performance benchmarks (before/after processing times)
   - Known issues and future enhancements

3. **API Documentation** (specs/006-speed-percentile-kpi/contracts/kpi-api.yaml):
   - Update `/api/kpi/dashboard` response schema to include speed_p50/speed_p85 fields
   - Add field descriptions and validation rules (10-150 km/h range)
   - Document dimension restriction (gantry only)

4. **Inline Code Comments**:
   - SQL function: Comment explaining percentile calculation logic
   - API validators: Comment on 50% coverage threshold rationale
   - Frontend: Comment on graceful degradation for missing percentile data

**Alternatives Considered**:
1. **No Documentation**: Rejected - violates constitution; hinders future maintenance
2. **Minimal Comments**: Rejected - insufficient for "half year later 5-minute readability" requirement
3. **External Wiki**: Rejected - CLAUDE.md is established project documentation standard

---

## Summary of Key Decisions

| Decision Area | Choice | Rationale |
|---------------|--------|-----------|
| **Percentile Function** | PERCENTILE_CONT() | Matches existing pattern, provides smooth interpolation |
| **Coverage Threshold** | ≥50% speed data | Balances data quality vs. availability, per spec assumption |
| **Dimension Restriction** | Gantry only (lines 60-66 pattern) | Speed data only exists at gantry locations |
| **Validation Range** | 10-150 km/h at API layer | Separation of concerns, user-friendly errors |
| **Consistency Check** | Post-aggregation log warnings | Doesn't block processing, provides data quality visibility |
| **Baseline Strategy** | Use existing speed_baseline_mean | Speed percentiles don't need separate baseline columns |
| **Historical Baseline** | No schema changes required | Percentiles stored in batch_kpi_summary only |
| **Performance** | Parallel aggregation, incremental backfill | Meets <15% overhead target, <2hr total backfill |
| **Testing** | Three-tier (SQL + API + Frontend) | 100% API pass rate, 85%+ overall coverage |
| **Migration** | Additive schema, NULL defaults | Backward compatible, safe rollback |
| **Documentation** | CLAUDE.md + report + API docs | Meets constitution maintainability requirements |

**Key Architectural Clarification (2025-10-17)**:
- After investigation, confirmed that `highway.historical_baseline` table does **NOT** require speed_p50/speed_p85 columns
- Speed percentiles are batch-level descriptive statistics stored in `batch_kpi_summary` (final destination)
- Trend charts use existing `speed_baseline_mean` ± 2σ reference lines for speed percentile comparisons
- Three distinct "historical" tables serve different purposes (see Section 6 for detailed comparison)

**All Clarifications Resolved**: No "NEEDS CLARIFICATION" markers remaining. Ready to proceed to Phase 2 (Implementation).
