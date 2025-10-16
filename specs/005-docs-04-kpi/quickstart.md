# Quick Start Guide: KPI Baseline Correction System

**Date**: 2025-10-15
**Feature**: KPI Baseline Correction System
**Branch**: `005-docs-04-kpi`

## Overview

This guide provides step-by-step instructions for developers to set up, test, and verify the KPI Baseline Correction System changes.

**Estimated Setup Time**: 10-15 minutes

---

## Prerequisites

- Python 3.11+ with conda/mamba environment
- PostgreSQL 14+ with HOMDS database configured
- Node.js 16+ (for http-server)
- Git repository cloned and on `005-docs-04-kpi` branch

---

## Step 1: Environment Setup (2 minutes)

### 1.1 Activate Python Environment

```bash
# Using conda
conda activate homds

# Or using mamba
mamba activate homds

# Verify Python version
python --version  # Should be 3.11+
```

### 1.2 Verify Database Connection

```bash
# Test database connectivity
psql -P pager=off -c "SELECT current_database(), current_user, version();"

# Verify required tables exist
psql -P pager=off -c "
SELECT schemaname, tablename
FROM pg_tables
WHERE schemaname = 'highway'
  AND tablename IN ('historical_baseline', 'batch_kpi_summary')
ORDER BY tablename;
"
```

**Expected Output**:
```
 schemaname |      tablename
------------+---------------------
 highway    | batch_kpi_summary
 highway    | historical_baseline
(2 rows)
```

---

## Step 2: Run Baseline Service Tests (3 minutes)

### 2.1 Run Unit Tests

```bash
# Navigate to project root
cd /d/projects/homds

# Run baseline service tests only
pytest tests/test_baseline_service.py -v

# Run with coverage
pytest tests/test_baseline_service.py --cov=api/services/baseline_service --cov-report=term-missing
```

**Expected Output** (after implementation):
```
tests/test_baseline_service.py::test_null_handling PASSED
tests/test_baseline_service.py::test_kpi_dimension_validation PASSED
tests/test_baseline_service.py::test_ideal_baseline_strategy PASSED
tests/test_baseline_service.py::test_range_validation PASSED
tests/test_baseline_service.py::test_fallback_mechanism PASSED

================================ 5 passed in 1.25s ================================
```

### 2.2 Run API Endpoint Tests

```bash
# Test baseline API integration
pytest tests/test_api_endpoints.py::test_kpi_trend_baseline -v

# Run all API tests
pytest tests/test_api_endpoints.py -v
```

---

## Step 3: Start Flask API Server (1 minute)

### 3.1 Start Development Server

```bash
# Option 1: Direct Flask (with hot reload)
python api/app.py

# Option 2: Uvicorn (production-like)
uvicorn api.asgi:app --host 0.0.0.0 --port 5000 --reload
```

**Expected Output**:
```
 * Running on http://0.0.0.0:5000
 * Restarting with stat
 * Debugger is active!
```

### 3.2 Verify API Health

Open a new terminal and run:

```bash
# Test API health endpoint
curl http://localhost:5000/api/health

# Expected: {"status": "ok", "version": "0.8.1"}
```

---

## Step 4: Test Baseline API Endpoints (3 minutes)

### 4.1 Test Valid Historical Baseline

```bash
# Test gantry flow_mean (should have historical data)
curl "http://localhost:5000/api/kpi/trend?dimension=gantry&pattern_type=workday&kpi_name=flow_mean&entity_id=G000551001000110010" | python -m json.tool
```

**Expected Response**:
```json
{
  "baseline": {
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
  },
  "trend_data": [...]
}
```

### 4.2 Test Ideal Value Baseline

```bash
# Test capacity_utilization (should return 85% ideal value)
curl "http://localhost:5000/api/kpi/trend?dimension=gantry&pattern_type=workday&kpi_name=capacity_utilization&entity_id=G000551001000110010" | python -m json.tool
```

**Expected Response**:
```json
{
  "baseline": {
    "baseline_mean": 85.0,
    "baseline_std": 0,
    "upper_threshold": 93.5,
    "lower_threshold": 76.5,
    "batch_count": null,
    "data_available": true,
    "baseline_type": "ideal_value",
    "message": "HCM理论阈值 (Level of Service C)"
  }
}
```

### 4.3 Test Invalid KPI-Dimension Combination

```bash
# Test mtt_mean on gantry (should reject - travel time only for OD)
curl "http://localhost:5000/api/kpi/trend?dimension=gantry&pattern_type=workday&kpi_name=mtt_mean&entity_id=G000551001000110010" | python -m json.tool
```

**Expected Response**:
```json
{
  "baseline": {
    "baseline_mean": null,
    "data_available": false,
    "baseline_type": "invalid",
    "reason": "incompatible_dimension",
    "message": "行程时间KPI仅适用于OD维度"
  }
}
```

### 4.4 Test No Historical Data

```bash
# Test with a nonexistent entity (should return null baseline)
curl "http://localhost:5000/api/kpi/trend?dimension=gantry&pattern_type=workday&kpi_name=flow_mean&entity_id=NONEXISTENT_GANTRY" | python -m json.tool
```

**Expected Response**:
```json
{
  "baseline": {
    "baseline_mean": null,
    "batch_count": 0,
    "data_available": false,
    "reason": "no_historical_data",
    "message": "该实体缺少历史基准数据(至少需要3个批次)"
  }
}
```

---

## Step 5: Start Frontend Server (1 minute)

### 5.1 Start HTTP Server

```bash
# Open new terminal
cd /d/projects/homds

# Start http-server
npx http-server web/ -p 8080 -c-1
```

**Expected Output**:
```
Starting up http-server, serving web/
Available on:
  http://127.0.0.1:8080
```

### 5.2 Open KPI Trend Page

Navigate to: **http://localhost:8080/monitoring/kpi_trend.html**

---

## Step 6: Frontend Verification (5 minutes)

### 6.1 Test Valid Baseline Display

1. **Select Dimension**: `门架 (Gantry)`
2. **Select Pattern**: `工作日 (Workday)`
3. **Select KPI**: `flow_mean (平均流量)`
4. **Select Entity**: Any gantry with historical data

**Expected Result**:
- ✅ Chart shows KPI trend line (blue, thick)
- ✅ Chart shows baseline line (gray, dashed)
- ✅ Chart shows upper/lower threshold lines (orange, dotted)
- ✅ Baseline value is **not zero** (e.g., ~350 veh/h)
- ✅ Legend shows "历史基准 (Historical Baseline)"

### 6.2 Test Ideal Value Baseline

1. **Select KPI**: `capacity_utilization (容量利用率)`
2. **Observe Chart**

**Expected Result**:
- ✅ Baseline line is **green** (not gray)
- ✅ Baseline value is **85.0%**
- ✅ Legend shows "理想基准 (Ideal Baseline)"
- ✅ Tooltip shows "HCM理论阈值"

### 6.3 Test Invalid KPI-Dimension

1. **Select Dimension**: `门架 (Gantry)`
2. **Try to select KPI**: `mtt_mean (平均行程时间)`

**Expected Result** (depends on implementation):
- Option A: KPI is **disabled/grayed out** in dropdown
- Option B: Selecting shows **error message**: "行程时间KPI仅适用于OD维度"
- Option C: Chart shows **no baseline**, console logs warning

### 6.4 Test No Historical Data

1. **Select Entity**: A newly added gantry or nonexistent entity
2. **Observe Chart**

**Expected Result**:
- ✅ Chart shows KPI trend line only
- ✅ **No baseline line** rendered
- ✅ Console shows info message: "No baseline available: insufficient historical data"
- ✅ No misleading zero baseline

---

## Step 7: Database Verification (2 minutes)

### 7.1 Check Historical Baseline Coverage

```sql
-- Verify historical_baseline table has data
SELECT
    dimension,
    pattern_type,
    COUNT(DISTINCT entity_id) as entity_count,
    COUNT(CASE WHEN flow_baseline_mean IS NOT NULL THEN 1 END) as flow_count,
    COUNT(CASE WHEN speed_baseline_mean IS NOT NULL THEN 1 END) as speed_count,
    COUNT(CASE WHEN mtt_baseline_mean IS NOT NULL THEN 1 END) as mtt_count,
    ROUND(100.0 * COUNT(CASE WHEN flow_baseline_mean IS NOT NULL THEN 1 END) / NULLIF(COUNT(DISTINCT entity_id), 0), 2) as flow_coverage_pct
FROM highway.historical_baseline
GROUP BY dimension, pattern_type
ORDER BY dimension, pattern_type;
```

**Expected Output** (should have >95% coverage):
```
 dimension | pattern_type   | entity_count | flow_count | speed_count | mtt_count | flow_coverage_pct
-----------+----------------+--------------+------------+-------------+-----------+-------------------
 gantry    | workday        |          246 |        246 |         240 |         0 |            100.00
 od        | workday        |         3000 |       3000 |           0 |      2950 |            100.00
 tollsq... | workday        |           14 |         14 |           0 |         0 |            100.00
```

### 7.2 Verify KPI Value Ranges

```sql
-- Check for unreasonable KPI values (should be empty or minimal)
SELECT
    dimension,
    COUNT(*) as invalid_count,
    STRING_AGG(DISTINCT kpi_type, ', ') as invalid_kpis
FROM highway.batch_kpi_summary
WHERE
    (speed_mean IS NOT NULL AND (speed_mean < 10 OR speed_mean > 150))
    OR (flow_mean IS NOT NULL AND flow_mean < 0)
    OR (mtt_mean IS NOT NULL AND (mtt_mean < 0.1 OR mtt_mean > 1440))
GROUP BY dimension;
```

**Expected Output** (should be 0 rows after validation fixes):
```
(0 rows)
```

---

## Step 8: Smoke Test Checklist

### Backend Tests
- [ ] API server starts without errors
- [ ] `/api/health` endpoint responds
- [ ] `/api/kpi/trend` with valid params returns 200
- [ ] Baseline response includes new fields (`data_available`, `baseline_type`)
- [ ] Invalid KPI-dimension returns appropriate error
- [ ] Null baseline_mean for entities without data

### Frontend Tests
- [ ] KPI trend page loads without errors
- [ ] Chart renders with valid baseline (non-zero, gray dashed line)
- [ ] Ideal baseline renders in green (capacity_utilization)
- [ ] No baseline rendered when data unavailable
- [ ] Console shows no JavaScript errors

### Database Tests
- [ ] `historical_baseline` table has >95% coverage
- [ ] No invalid KPI values outside reasonable ranges
- [ ] Queries execute in <100ms (check with `EXPLAIN ANALYZE`)

---

## Common Issues & Troubleshooting

### Issue 1: API Returns "baseline_mean": 0 (Not Fixed)

**Symptom**: Baseline value is still zero even after changes

**Diagnosis**:
```bash
# Check if baseline_service.py changes are applied
grep -n "data_available" api/services/baseline_service.py

# Check if historical_baseline table has data
psql -c "SELECT COUNT(*) FROM highway.historical_baseline WHERE flow_baseline_mean IS NOT NULL;"
```

**Fix**:
1. Verify `baseline_service.py` has updated return statements
2. Check that `historical_baseline` table is populated
3. Restart Flask API server to reload code

### Issue 2: Frontend Shows Baseline = 0 Line

**Symptom**: Chart still renders a zero baseline despite API returning null

**Diagnosis**:
```javascript
// Open browser console (F12)
console.log(baseline);  // Should show {data_available: false, baseline_mean: null}
```

**Fix**:
1. Clear browser cache (Ctrl+Shift+R)
2. Verify `kpi_trend.html` has updated rendering logic:
   ```javascript
   if (baseline && baseline.data_available) { /* render baseline */ }
   ```
3. Check browser console for JavaScript errors

### Issue 3: KPI-Dimension Validation Not Working

**Symptom**: mtt_mean on gantry returns baseline instead of error

**Diagnosis**:
```bash
# Check if validator module exists
ls api/services/baseline_validator.py

# Check if validation is called
grep -n "validate_kpi_dimension_compatibility" api/services/baseline_service.py
```

**Fix**:
1. Ensure `baseline_validator.py` module is created
2. Import validator in `baseline_service.py`
3. Add validation call at beginning of `fetch_baseline_stats()`

### Issue 4: Database Connection Error

**Symptom**: API returns 500 error, logs show "Failed to connect to database"

**Diagnosis**:
```bash
# Check DATABASE_URL environment variable
python -c "from api.config import Config; print(Config.DATABASE_URL)"

# Test direct connection
psql $DATABASE_URL -c "SELECT 1;"
```

**Fix**:
1. Verify `.env` file exists and has correct `DATABASE_URL`
2. Check PostgreSQL service is running
3. Verify database credentials and permissions

---

## Performance Benchmarks

After setup, verify performance meets requirements:

```bash
# Benchmark API response time (requires `apache2-utils`)
ab -n 100 -c 10 "http://localhost:5000/api/kpi/trend?dimension=gantry&pattern_type=workday&kpi_name=flow_mean&entity_id=G000551001000110010"
```

**Expected Results**:
- **p50 (median)**: <50ms
- **p95**: <150ms
- **p99**: <200ms
- **Failures**: 0%

---

## Next Steps After Verification

1. **Run Full Test Suite**:
   ```bash
   pytest tests/ -v --cov=api --cov-report=html
   open htmlcov/index.html  # View coverage report
   ```

2. **Code Review**:
   - Submit PR for `005-docs-04-kpi` branch
   - Link to specification: `specs/005-docs-04-kpi/spec.md`
   - Include test results and performance benchmarks

3. **Update Documentation**:
   - Add baseline strategy section to CLAUDE.md
   - Update CHANGELOG.md with v0.8.1 entry
   - Document any deviations from plan

4. **Deployment Preparation**:
   - Tag release: `git tag v0.8.1-baseline-fix`
   - Verify backward compatibility
   - Plan zero-downtime deployment (backend first, then frontend)

---

## Quick Reference: Key Files

```
api/
├── services/
│   ├── baseline_service.py         # PRIMARY CHANGE: Multi-strategy logic
│   └── baseline_validator.py       # NEW: KPI-dimension validation
├── utils/
│   ├── validators.py                # NEW: Range validation
│   └── kpi_matrix.py                # EXISTING: Compatibility matrix

web/
└── monitoring/
    └── kpi_trend.html               # PRIMARY CHANGE: Conditional rendering

tests/
├── test_baseline_service.py         # NEW: Unit tests
└── test_api_endpoints.py            # UPDATE: Baseline API tests

specs/005-docs-04-kpi/
├── spec.md                          # Feature specification
├── plan.md                          # Implementation plan
├── research.md                      # Architecture decisions
├── data-model.md                    # Data schemas
├── contracts/baseline-api-v2.json   # OpenAPI contract
└── quickstart.md                    # This file
```

---

## Support

- **Documentation**: [specs/005-docs-04-kpi/](.)
- **Analysis Report**: [docs/04-分析报告/KPI趋势分析基准线问题深度分析报告.md](../../docs/04-分析报告/KPI趋势分析基准线问题深度分析报告.md)
- **Issues**: GitHub Issues (if applicable)

**Status**: Quickstart guide complete. Ready for development and testing.
