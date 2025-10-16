# Implementation Plan: KPI Baseline Correction System

**Branch**: `005-docs-04-kpi` | **Date**: 2025-10-15 | **Spec**: [spec.md](spec.md)
**Input**: Feature specification from `/specs/005-docs-04-kpi/spec.md`

**Note**: This template is filled in by the `/speckit.plan` command. See `.specify/templates/commands/plan.md` for the execution workflow.

## Summary

The KPI Baseline Correction System fixes a critical issue where all KPI trend charts display misleading zero baselines, preventing traffic analysts from identifying anomalous batches. The system implements three baseline strategies (historical average, ideal values, no baseline) with proper null handling, KPI-dimension validation, and visual differentiation. The solution modifies existing baseline calculation logic in `api/services/baseline_service.py` and chart rendering in `web/monitoring/kpi_trend.html` to return and display meaningful baseline values or omit baselines entirely when data is unavailable.

## Technical Context

**Language/Version**: Python 3.11 (backend), JavaScript ES6 (frontend)
**Primary Dependencies**:
- Backend: Flask 2.3+, psycopg2-binary 2.9+ (PostgreSQL adapter)
- Frontend: Chart.js 3.9.1, Bootstrap 5.3
- Database: PostgreSQL 14+ with PostGIS extension

**Storage**: PostgreSQL database with two primary tables:
- `highway.historical_baseline` - Pre-calculated baseline statistics (preferred)
- `highway.batch_kpi_summary` - Fallback source for real-time calculation

**Testing**:
- Backend: pytest with API endpoint tests (`tests/test_api_endpoints.py`)
- Frontend: Playwright for E2E tests (`tests/test_frontend_functionality.py`)
- Integration: Database fixture-based tests

**Target Platform**:
- Backend: Windows development environment (production: Linux server)
- Frontend: Modern browsers (Chrome 90+, Firefox 88+, Edge 90+)

**Project Type**: Web application (Flask backend + vanilla JavaScript frontend)

**Performance Goals**:
- API baseline query response time < 200ms (p99)
- Frontend chart rendering < 1 second for 16 data points
- Database query execution < 100ms (with proper indexing)

**Constraints**:
- Must maintain backward compatibility with existing API contracts
- Cannot modify database schema (work with existing tables)
- Must support 4 dimensions × 4 patterns × 8+ KPI types (128+ combinations)
- Zero downtime deployment requirement

**Scale/Scope**:
- 246 gantry entities, 3000 OD pairs, 28 tollsquare entities (on/off)
- 16 historical batches per entity
- ~10-20 concurrent analyst users
- Sub-second API response time requirement

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### ✅ PASS: SQL-First Development (Principle I)
- Baseline statistics are calculated in PostgreSQL via `highway.historical_baseline` table
- Fallback calculations use SQL aggregations (AVG, STDDEV) not application-level loops
- ✓ Compliant: Data processing stays in the database

### ✅ PASS: SOLID Principles (Principle II)
- `baseline_service.py` follows Single Responsibility: only handles baseline calculations
- Proposed changes maintain function-level SRP (null handling, validation, strategy selection are separate concerns)
- ✓ Compliant: No "god functions" introduced

### ⚠️ CONDITIONAL PASS: Test-First (Principle III - NON-NEGOTIABLE)
- Existing tests: `tests/test_api_endpoints.py` covers 8/9 API endpoints (88.9%)
- **Action Required**: Must add baseline-specific tests before implementation
  - Test null handling (FR-001)
  - Test KPI-dimension validation (FR-002)
  - Test multi-strategy baseline logic (FR-003)
  - Test frontend null value rendering (FR-004)
- **Gate**: Write tests in Phase 1, implement in Phase 2

### ✅ PASS: Version Control & Deprecation (Principle IV)
- Changes target v0.8.0 (current version)
- No deprecation of existing functionality, only bug fixes
- ✓ Compliant: No version conflicts

### ✅ PASS: Dependency Minimization (Principle V)
- No new third-party dependencies required
- Uses existing Flask, psycopg2, Chart.js stack
- ✓ Compliant: Zero new dependencies

### ✅ PASS: Maintainability Contract (Principle VI)
- Baseline strategy configuration externalized to constant dictionaries (not hardcoded)
- Clear function names: `validate_kpi_dimension_compatibility()`, `apply_baseline_strategy()`
- Code changes include inline comments explaining null handling logic
- ✓ Compliant: "5-minute read" standard met

### ✅ PASS: Configuration & Secret Management (Principle VII)
- No new configuration required (uses existing `DATABASE_URL` from `.env`)
- Ideal values (85%, 120 km/h) documented in code comments as constants
- ✓ Compliant: No configuration drift

### ✅ N/A: Spatial Index Enforcement (Principle VIII)
- Feature does not involve spatial queries (works with KPI summary tables, not GIS data)
- ✓ Not Applicable

### Performance Standards

**Database Performance**:
- Baseline query uses indexed columns (`entity_id`, `dimension`, `pattern_type`)
- Fallback query aggregates pre-filtered data (WHERE clause before AVG/STDDEV)
- Expected query time: <100ms (verified via EXPLAIN in Phase 1)

**Data Quality Gates**:
- FR-010 enforces reasonable range validation (speed 10-150 km/h, no negative flow)
- SC-006 requires 95%+ historical baseline coverage
- **Gate**: Verify coverage before deployment

### Security & Data Protection

**Database Safety Protocol**:
- ✅ No TRUNCATE or DROP operations
- ✅ Read-only queries to `historical_baseline` and `batch_kpi_summary`
- ✅ No modifications to protected `dim`, `baseline`, or `zngs` schemas
- ✓ Compliant: Safe read-only operations only

### Development Workflow

**SQL Script Execution**:
- No new SQL scripts required (works with existing tables)
- Optional: Add index verification script (`EXPLAIN ANALYZE` for baseline queries)

**API Development**:
- Changes to existing `/api/kpi/trend` endpoint (additive fields only)
- New response fields: `baseline_type`, `data_available`, `is_temporary_baseline`
- ✓ Compliant: RESTful backward-compatible changes

**Frontend Development**:
- Changes to `web/monitoring/kpi_trend.html` (conditional baseline rendering)
- Uses existing Chart.js library (no framework changes)
- ✓ Compliant: Componentized, async data loading

### Quality Gates

**Before Merge**:
- [ ] All API tests pass (100%) - Must add 4+ new baseline tests
- [ ] Unit test coverage ≥ 80% - Current: unknown, must verify
- [ ] Code review (1+ reviewer)
- [ ] Documentation updates: CLAUDE.md (add baseline strategy section)
- [ ] CHANGELOG.md entry for v0.8.1 (baseline fix)

**Before Deploy**:
- [ ] Performance test: <200ms baseline query (p99)
- [ ] Data quality check: `SELECT COUNT(*) FROM highway.historical_baseline` ≥ 95% coverage
- [ ] Frontend smoke test: View 10 random KPI charts, verify non-zero baselines
- [ ] Security scan: No SQL injection in dynamic KPI field names

## Project Structure

### Documentation (this feature)

```
specs/005-docs-04-kpi/
├── plan.md              # This file (/speckit.plan output)
├── research.md          # Phase 0: Baseline strategy patterns, null handling best practices
├── data-model.md        # Phase 1: Baseline response schema, KPI compatibility matrix
├── quickstart.md        # Phase 1: Developer setup for baseline testing
├── contracts/           # Phase 1: API contract changes (baseline response schema)
│   └── baseline-api-v2.json   # OpenAPI schema for enhanced baseline response
└── tasks.md             # Phase 2: Implementation task breakdown (NOT created by /speckit.plan)
```

### Source Code (repository root)

```
# Web application structure (Flask backend + vanilla JS frontend)

api/
├── services/
│   ├── baseline_service.py         # PRIMARY CHANGE: Multi-strategy baseline logic
│   └── baseline_validator.py       # NEW: KPI-dimension validation (FR-002)
├── routes/
│   └── kpi.py                       # MINOR CHANGE: Add baseline_type to response
├── utils/
│   └── kpi_matrix.py                # EXISTING: May need KPI compatibility constants
└── tests/
    ├── test_baseline_service.py     # NEW: Unit tests for baseline logic
    └── test_api_endpoints.py        # UPDATE: Add baseline validation tests

web/
├── monitoring/
│   └── kpi_trend.html               # PRIMARY CHANGE: Conditional baseline rendering
└── js/
    ├── chart-utils.js               # MINOR CHANGE: Baseline style differentiation
    └── shared/
        └── filter-panel.js          # POTENTIAL CHANGE: Disable invalid KPI-dimension combos

sql/
└── maintenance/
    └── verify_baseline_coverage.sql  # NEW: Data quality check script

docs/
├── 04-分析报告/
│   └── KPI趋势分析基准线问题深度分析报告.md   # EXISTING: Source document
└── 05-执行记录/
    └── baseline_fix_v0.8.1.md       # NEW: Implementation completion report
```

**Structure Decision**: Web application structure selected. Backend changes concentrated in `api/services/baseline_service.py` (existing file) with one new validator module. Frontend changes in `web/monitoring/kpi_trend.html` (existing file). No database schema changes required.

**File Change Summary**:
- **2 primary changes**: `baseline_service.py`, `kpi_trend.html`
- **1 new module**: `baseline_validator.py` (KPI-dimension validation)
- **3 new test files**: Unit tests, integration tests, E2E tests
- **0 schema changes**: Work with existing tables

## Complexity Tracking

*No Constitution violations requiring justification. All changes align with existing architecture and principles.*

## Phase 0: Research & Architecture Decisions

**Research Topics** (to be detailed in `research.md`):

1. **Null Handling Patterns in REST APIs**
   - Decision: Return `null` vs. omit field vs. return sentinel value
   - Research: Industry standards (JSON:API, GraphQL, OpenAPI best practices)
   - Recommendation: Return `null` with `data_available: false` flag

2. **Baseline Strategy Pattern**
   - Decision: How to select baseline calculation method per KPI type
   - Research: Strategy pattern implementation in Python, configuration-driven vs. class-based
   - Recommendation: Dictionary-based configuration (simpler, maintainable)

3. **Frontend Null Value Visualization**
   - Decision: How to handle missing baselines in Chart.js
   - Research: Chart.js null value handling, conditional series rendering
   - Recommendation: Omit series entirely (cleaner than showing gaps)

4. **KPI-Dimension Compatibility Matrix**
   - Decision: Where to store compatibility rules (database vs. code)
   - Research: Maintenance tradeoffs, performance implications
   - Recommendation: Python constant (faster, simpler for fixed rules)

5. **Reasonable Range Validation**
   - Decision: Validation location (database constraint vs. application layer)
   - Research: Tradeoffs between database CHECK constraints and Python validation
   - Recommendation: Application layer (flexibility, better error messages)

**Unknowns to Resolve**:
- ✅ Current baseline_service.py implementation details (read in previous step)
- ❓ Existing test coverage percentage (run pytest with coverage report)
- ❓ Chart.js version compatibility for conditional rendering
- ❓ KPI field naming conventions in batch_kpi_summary table (verify schema)

## Phase 1: Design Artifacts

**Deliverables**:

1. **data-model.md**: Define baseline response schema
   ```json
   {
     "baseline_mean": number | null,
     "baseline_std": number | null,
     "upper_threshold": number | null,
     "lower_threshold": number | null,
     "batch_count": number,
     "baseline_type": "historical_mean" | "ideal_value" | "no_baseline",
     "data_available": boolean,
     "is_temporary_baseline": boolean
   }
   ```

2. **contracts/baseline-api-v2.json**: OpenAPI schema for enhanced response

3. **quickstart.md**: Developer setup for testing baseline changes
   - Step 1: Set up test database with sample historical_baseline data
   - Step 2: Run baseline service tests: `pytest tests/test_baseline_service.py -v`
   - Step 3: Start Flask API: `python api/app.py`
   - Step 4: Test baseline endpoint: `curl http://localhost:5000/api/kpi/trend?entity_id=...`
   - Step 5: Open frontend: `http://localhost:8080/monitoring/kpi_trend.html`

4. **Agent Context Update**: Add baseline strategy constants to CLAUDE.md

## Phase 2: Task Generation (Deferred to `/speckit.tasks`)

Task generation will be handled by the `/speckit.tasks` command, which will create dependency-ordered implementation tasks based on this plan and the design artifacts from Phase 1.

**Expected Task Categories**:
1. Backend changes (baseline_service.py modifications)
2. Frontend changes (kpi_trend.html conditional rendering)
3. Validation logic (baseline_validator.py)
4. Test implementation (unit, integration, E2E)
5. Documentation updates
6. Deployment verification

## Implementation Phases (High-Level)

### Phase 1: Emergency Fix (P1 - 2 hours)
- Fix default return value from 0 to null
- Add frontend null check before rendering baseline
- Deploy to production (hotfix)

### Phase 2: Multi-Strategy Baseline (P2 - 1 day)
- Implement baseline strategy configuration
- Add ideal value baseline logic
- Visual differentiation (gray vs. green lines)

### Phase 3: Validation & Polish (P2-P3 - 1 day)
- KPI-dimension compatibility validation
- Baseline type tooltips
- Comprehensive test coverage

## Success Metrics

**Technical Metrics**:
- Baseline query performance: <200ms (p99)
- Test coverage: 100% for baseline logic
- Zero baseline value: 0% of responses with historical data

**Business Metrics**:
- User support tickets: 0 "baseline showing zero" complaints (2 weeks post-deploy)
- Analyst satisfaction: Can interpret trends without training

## Risks & Mitigation

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| Insufficient historical_baseline data | Medium | High | Implement robust fallback to batch_kpi_summary |
| Performance regression (complex queries) | Low | Medium | Add query caching, verify EXPLAIN plans |
| Frontend rendering inconsistency | Low | Low | Test across browsers, add fallback rendering |
| Breaking change in API response | Low | High | Add new fields only (additive), maintain defaults |

## Dependencies

**External**:
- Data Engineering team: Verify historical_baseline table population schedule
- DevOps: Deploy baseline fix without downtime (rolling deployment)

**Internal**:
- Existing tests must pass before baseline changes
- Code review from system architect (complexity approval)

## Next Steps

1. **Immediate**: Run `/speckit.plan` Phase 0 to generate research.md
2. **Phase 0**: Resolve unknowns (test coverage, schema verification)
3. **Phase 1**: Generate design artifacts (data-model.md, contracts/)
4. **Phase 1**: Update agent context with baseline constants
5. **Handoff**: Ready for `/speckit.tasks` to generate implementation tasks

**Status**: Planning complete, ready for Phase 0 research execution.
