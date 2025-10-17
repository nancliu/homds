# Implementation Plan: Speed Percentile KPI Enhancement

**Branch**: `006-speed-percentile-kpi` | **Date**: 2025-10-17 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/006-speed-percentile-kpi/spec.md`

**Note**: This template is filled in by the `/speckit.plan` command. See `.specify/templates/commands/plan.md` for the execution workflow.

## Summary

This feature extends the HOMDS batch KPI system to include speed percentile metrics (P50 median and P85 85th percentile) for gantry dimension analysis. The enhancement involves:

1. **Database Schema Extension**: Adding `speed_p50` and `speed_p85` columns to `highway.batch_kpi_summary` table
2. **Calculation Function Update**: Modifying the batch KPI calculation function to compute PERCENTILE_CONT(0.50/0.85) on speed values
3. **Historical Backfill**: Re-running batch calculations for 16 historical batches (2025-W24 to W39) to populate percentile data
4. **API Integration**: Adding speed percentiles to the "Speed Group" KPI configuration
5. **Frontend Display**: Updating KPI dashboard and grouping views to display the new metrics
6. **Baseline Calculation**: Extending historical baseline system to track speed percentile baselines using historical_mean strategy

This feature complements existing speed metrics (speed_mean, speed_std, free_flow_speed) by providing distribution analysis capabilities, enabling analysts to better understand speed variability and operational patterns at 246 gantry locations.

## Technical Context

**Language/Version**:
- SQL: PostgreSQL 14+ (with PostGIS extension)
- Python: 3.11+ (for API layer)
- JavaScript: ES6+ (for frontend)

**Primary Dependencies**:
- Database: PostgreSQL/PostGIS (existing)
- Python: psycopg2-binary, Flask, Flask-CORS (existing)
- Frontend: Bootstrap 5.3, Chart.js 3.9.1, Font Awesome 6.4 (existing)
- Testing: pytest (existing)

**Storage**:
- PostgreSQL database schemas:
  - `highway` schema (read-write): batch_kpi_summary, historical_baseline tables
  - `baseline` schema (read-only): baseflow_pattern_gantry source data
  - `dim` schema (read-only): gantry dimension reference data

**Testing**:
- pytest for Python API tests (existing framework)
- Manual frontend testing via http-server
- SQL validation queries for data quality checks

**Target Platform**:
- Backend: Windows development environment with PostgreSQL 14+
- Frontend: Modern web browsers (Chrome, Firefox, Edge)
- Deployment: Local development server (Flask on port 5000, http-server on port 8080)

**Project Type**: Web application (existing Flask backend + vanilla JavaScript frontend)

**Performance Goals**:
- Batch KPI calculation: Processing time increase ≤15% compared to v0.8.0 baseline
- API response time: ≤2 seconds for KPI dashboard queries
- Frontend chart rendering: <1 second for 1000 data points
- Backfill operation: Complete 16 batches within 2 hours

**Constraints**:
- Data quality: Speed percentile calculations only valid when speed coverage ≥50%
- Dimension restriction: Speed percentiles apply only to gantry dimension (246 entities)
- Range validation: All speed values must be within 10-150 km/h reasonable range
- NULL handling: Return NULL (not zero) for insufficient data coverage
- Consistency validation: speed_p50 ≤ speed_p85 ≤ free_flow_speed (or all NULL)

**Scale/Scope**:
- Historical batches: 16 batches (2025-W24 to 2025-W39)
- Gantry entities: 246 gantries
- Expected records: ~15,744 (246 gantries × 16 batches × 4 pattern_types)
- Pattern types: 4 (workday, weekend, holiday_free, holiday_nofree)
- Time granularity: 24 hourly aggregations per pattern-batch-entity combination

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### I. SQL-First Development ✅ PASS
- **Requirement**: All data processing logic in PostgreSQL
- **Compliance**: Speed percentile calculations implemented as SQL PERCENTILE_CONT() aggregations in batch KPI function
- **Rationale**: Leverages PostgreSQL's native statistical functions for optimal performance

### II. SOLID Principles ✅ PASS
- **Requirement**: Single responsibility, readable, maintainable code
- **Compliance**: Batch KPI function maintains single responsibility (KPI aggregation), speed percentiles are natural extension
- **Rationale**: Adding two percentile calculations does not violate SRP; maintains function cohesion

### III. Test-First (NON-NEGOTIABLE) ✅ PASS
- **Requirement**: API test pass rate = 100%, unit test coverage ≥80%, E2E for critical paths
- **Compliance Plan**:
  - Add API endpoint tests for speed_p50/p85 in `/api/kpi/dashboard`
  - Add SQL validation tests for percentile calculation accuracy
  - Add frontend tests for KPI grouping view with new metrics
  - Target: Maintain 100% API test pass rate, achieve 85%+ coverage for new code
- **Test Strategy**: Test-driven development - write tests before implementing percentile logic

### IV. Version Control & Deprecation ✅ PASS
- **Requirement**: v0.8.0 current version, proper deprecation management
- **Compliance**: This is a v0.8.1 enhancement, builds on v0.8.0 foundation without breaking changes
- **Migration**: Backward compatible - existing columns remain unchanged, new columns default to NULL

### V. Dependency Minimization ✅ PASS
- **Requirement**: Avoid new third-party dependencies
- **Compliance**: No new dependencies required - uses existing PostgreSQL, Python, JavaScript stack
- **Rationale**: Speed percentiles calculated with native SQL functions (PERCENTILE_CONT)

### VI. Maintainability Contract ✅ PASS
- **Requirement**: Code readable after 6 months, clear comments, see names from names
- **Compliance Plan**:
  - SQL function comments explain percentile calculation methodology
  - Clear variable names: `speed_p50`, `speed_p85` (industry-standard terminology)
  - Inline comments for 50% coverage threshold logic
  - Documentation in quickstart.md for operational procedures

### VII. Configuration & Secret Management ✅ PASS
- **Requirement**: .env/.env.example alignment, environment variable support
- **Compliance**: No new configuration parameters required - uses existing database connection
- **Portability**: Changes work on any environment with existing v0.8.0 setup

### VIII. Spatial Index Enforcement ✅ PASS (NOT APPLICABLE)
- **Requirement**: All spatial queries must use GiST indexes
- **Compliance**: This feature does not involve spatial queries - aggregates speed values from gantry dimension
- **Rationale**: Speed percentile calculations are statistical aggregations, not spatial operations

### Performance Standards ✅ PASS
- **Database Performance**: Batch analysis query time <5s maintained (percentile adds ~15% overhead, target <6s)
- **API Performance**: Query response time <2s maintained (new columns don't affect query complexity)
- **Data Quality**: Speed coverage ≥95% baseline already achieved (v0.7.5), percentiles inherit this quality

### Security & Data Protection ✅ PASS
- **Database Safety**: No modifications to protected schemas (dim, baseline, zngs)
- **Highway Schema**: Changes limited to `highway.batch_kpi_summary` and `highway.historical_baseline` (authorized for modification)
- **Transaction Safety**: Backfill operations use transactions with ROLLBACK capability

### Quality Gates ✅ PASS (DEFERRED TO MERGE)
- Before Merge: API tests 100%, unit tests ≥80%, code review, docs update, CHANGELOG
- Before Deploy: DB migration tested, performance benchmarks met, security scan clean

**GATE RESULT**: ✅ **ALL GATES PASSED** - Proceed to Phase 0 Research

**Complexity Justification**: NOT REQUIRED - No constitutional violations to justify

## Project Structure

### Documentation (this feature)

```
specs/006-speed-percentile-kpi/
├── plan.md              # This file (/speckit.plan command output)
├── research.md          # Phase 0 output - Technical decisions and SQL best practices
├── data-model.md        # Phase 1 output - Schema changes and entity relationships
├── quickstart.md        # Phase 1 output - Implementation and backfill procedures
├── contracts/           # Phase 1 output - API contract specifications
│   └── kpi-api.yaml     # OpenAPI spec for updated KPI endpoints
├── checklists/          # Quality validation checklists
│   └── requirements.md  # Specification quality checklist (already completed)
└── tasks.md             # Phase 2 output (/speckit.tasks command - NOT YET CREATED)
```

### Source Code (repository root)

This feature modifies existing HOMDS v0.8.0 codebase structure:

```
sql/
├── v0.8.0_kpi_system/
│   ├── 01_schema/
│   │   └── 10_alter_batch_kpi_summary_speed_percentiles.sql  # NEW: Add speed_p50/p85 columns
│   ├── 02_functions/
│   │   └── 11_calculate_batch_kpi.sql                       # MODIFIED: Add percentile calculations
│   └── 03_backfill/
│       └── 30_backfill_speed_percentiles.sql                # NEW: Backfill 16 batches
│
api/
├── routes/
│   ├── kpi.py                    # MODIFIED: Return speed_p50/p85 in dashboard endpoint
│   └── kpi_group.py              # MODIFIED: Add percentiles to speed group
├── utils/
│   ├── kpi_groups.py             # MODIFIED: Update speed group config
│   └── validators.py             # MODIFIED: Add speed_p50/p85 validation rules
└── services/
    └── baseline_service.py       # MODIFIED: Add speed percentile baseline calculation

web/
├── monitoring/
│   ├── kpi_dashboard.html        # MODIFIED: Display speed_p50/p85 in gantry cards
│   └── kpi_group_view.html       # MODIFIED: Add percentiles to speed group chart
└── js/
    ├── api-client.js             # MODIFIED: Handle speed_p50/p85 in API responses
    └── chart-utils.js            # MODIFIED: Add percentile series to charts

tests/
├── test_api_endpoints.py         # MODIFIED: Add speed percentile API tests
├── test_batch_kpi_calculation.py # NEW: SQL function validation tests
└── test_speed_percentile_validation.py # NEW: Data quality validation tests

docs/
├── 05-执行记录/
│   └── Speed_Percentile_KPI_Implementation_Report.md  # NEW: Feature implementation report
└── CLAUDE.md                     # MODIFIED: Update KPI documentation section
```

**Structure Decision**: This feature extends the existing v0.8.0 web application structure. The project follows a three-tier architecture:

1. **Database Tier** (`sql/`): SQL scripts for schema changes, function updates, and data backfill
2. **Backend Tier** (`api/`): Flask API routes, services, and utilities for KPI data access
3. **Frontend Tier** (`web/`): HTML pages and JavaScript modules for KPI visualization

All changes are additive (new files) or localized modifications (updating existing functions/files) to minimize risk and maintain backward compatibility.

## Complexity Tracking

*Fill ONLY if Constitution Check has violations that must be justified*

**NOT APPLICABLE**: No constitutional violations detected. All gates passed without requiring complexity justification.
