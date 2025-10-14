# API Contracts: KPI Dashboard Improvements

**Feature**: 003-kpi-kpi
**Date**: 2025-10-14

## Overview

This directory contains OpenAPI 3.0 specifications for the API endpoints used in the KPI Dashboard Improvements feature.

## Files

### 1. `kpi-batches-api.yaml`

**Endpoint**: `GET /api/kpi/batches`

**Purpose**: Enhanced batch listing with current/previous batch labeling

**Changes**:
- ✅ **Added**: `is_current` boolean flag
- ✅ **Added**: `is_previous` boolean flag
- ✅ **Added**: `label` field with Chinese markers "(当前批次)" and "(上一批次)"
- ✅ **Preserved**: All existing fields for backward compatibility

**Example Request**:
```bash
curl "http://localhost:5000/api/kpi/batches?pattern_type=workday&dimension=gantry"
```

**Example Response** (truncated):
```json
{
  "code": 0,
  "message": "success",
  "data": {
    "batches": [
      {
        "batch_id": "20250922_20250928",
        "pattern_type": "workday",
        "is_current": true,
        "is_previous": false,
        "label": "20250922_20250928 (当前批次)",
        "data_quality_score": 85.3,
        "total_records": 246,
        "valid_records": 221
      },
      {
        "batch_id": "20250915_20250921",
        "pattern_type": "workday",
        "is_current": false,
        "is_previous": true,
        "label": "20250915_20250921 (上一批次)",
        "data_quality_score": 83.7,
        "total_records": 246,
        "valid_records": 218
      }
    ],
    "count": 16
  }
}
```

### 2. `kpi-overview-api.yaml`

**Endpoint**: `GET /api/kpi/overview`

**Purpose**: Fetch current or historical KPI data for all 4 dimensions

**Changes**: **None** (existing endpoint, no breaking changes)

**Usage in Feature**:
- **Current KPIs**: `GET /api/kpi/overview?pattern_type=workday`
- **Historical KPIs** (for comparison): `GET /api/kpi/overview?pattern_type=workday&batch_id=20250915_20250921`

**Example Request** (current batch):
```bash
curl "http://localhost:5000/api/kpi/overview?pattern_type=workday"
```

**Example Request** (historical batch):
```bash
curl "http://localhost:5000/api/kpi/overview?pattern_type=workday&batch_id=20250915_20250921"
```

**Example Response** (truncated):
```json
{
  "code": 0,
  "data": [
    {
      "dimension": "gantry",
      "entity_count": 246,
      "speed_mean": 85.3,
      "free_flow_speed": 92.5,
      "flow_p85": 520.5,
      "capacity_utilization": 0.72
    },
    {
      "dimension": "tollsquare_on",
      "entity_count": 14,
      "flow_p85": 380.2,
      "capacity_utilization": 0.68
    }
  ],
  "latest_batch_id": "20250922_20250928",
  "prev_batch_id": "20250915_20250921"
}
```

## Validation

### Using Swagger Editor

1. Visit https://editor.swagger.io/
2. Copy/paste the YAML content
3. Verify no syntax errors in right panel
4. Test example requests using "Try it out" feature

### Using OpenAPI Generator (CLI)

```bash
# Install OpenAPI Generator
npm install -g @openapitools/openapi-generator-cli

# Validate spec
openapi-generator-cli validate -i kpi-batches-api.yaml

# Generate TypeScript client (optional)
openapi-generator-cli generate \
  -i kpi-batches-api.yaml \
  -g typescript-fetch \
  -o ../generated-client/
```

## Testing Endpoints

### Prerequisites

1. Ensure Flask API is running:
   ```bash
   python api/app.py
   ```

2. Verify database connection is active

### Test Script (Bash)

```bash
#!/bin/bash

API_BASE="http://localhost:5000/api"

echo "Test 1: Get batches for workday pattern"
curl -s "${API_BASE}/kpi/batches?pattern_type=workday&dimension=gantry" | jq '.data.batches[] | select(.is_current or .is_previous)'

echo ""
echo "Test 2: Get current KPI overview"
curl -s "${API_BASE}/kpi/overview?pattern_type=workday" | jq '.latest_batch_id, .prev_batch_id'

echo ""
echo "Test 3: Get historical KPI overview"
PREV_BATCH=$(curl -s "${API_BASE}/kpi/batches?pattern_type=workday&dimension=gantry" | jq -r '.data.batches[] | select(.is_previous) | .batch_id')
curl -s "${API_BASE}/kpi/overview?pattern_type=workday&batch_id=${PREV_BATCH}" | jq '.batch_id'
```

### Test Script (PowerShell)

```powershell
$API_BASE = "http://localhost:5000/api"

Write-Host "Test 1: Get batches for workday pattern"
$batches = Invoke-RestMethod -Uri "$API_BASE/kpi/batches?pattern_type=workday&dimension=gantry"
$batches.data.batches | Where-Object { $_.is_current -or $_.is_previous } | Format-Table batch_id, label, is_current, is_previous

Write-Host "`nTest 2: Get current KPI overview"
$overview = Invoke-RestMethod -Uri "$API_BASE/kpi/overview?pattern_type=workday"
Write-Host "Latest batch: $($overview.latest_batch_id)"
Write-Host "Previous batch: $($overview.prev_batch_id)"

Write-Host "`nTest 3: Get historical KPI overview"
$prevBatch = ($batches.data.batches | Where-Object { $_.is_previous }).batch_id
$historical = Invoke-RestMethod -Uri "$API_BASE/kpi/overview?pattern_type=workday&batch_id=$prevBatch"
Write-Host "Historical batch: $($historical.batch_id)"
```

## Contract Compliance Checklist

Before marking API implementation complete, verify:

- [ ] `/api/kpi/batches` returns `is_current` and `is_previous` flags
- [ ] Current batch marked with `is_current=true`
- [ ] Previous batch (immediate predecessor) marked with `is_previous=true`
- [ ] Labels include Chinese markers: "(当前批次)" and "(上一批次)"
- [ ] `/api/kpi/overview` accepts optional `batch_id` parameter
- [ ] Historical data returns correct batch KPIs when `batch_id` provided
- [ ] Response times meet performance criteria (< 2 seconds per Constitution SC-004)
- [ ] Error responses follow consistent structure
- [ ] CORS headers present (for frontend access)

## Notes

- **Backward Compatibility**: Existing API clients continue to work (new fields are additive)
- **Caching**: Both endpoints use 5-minute in-memory cache (per existing implementation)
- **Database Views**: Both endpoints query `highway.v_kpi_overview_*` views (no raw table access)
- **Constitution Compliance**: Follows principle I (SQL-First Development) - aggregation in database, not application layer

## References

- Feature Specification: [../spec.md](../spec.md)
- Data Model: [../data-model.md](../data-model.md)
- Research Decisions: [../research.md](../research.md)
- OpenAPI 3.0 Specification: https://swagger.io/specification/
