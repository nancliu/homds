# Implementation Plan: KPI Dashboard Improvements

**Branch**: `003-kpi-kpi` | **Date**: 2025-10-14 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/003-kpi-kpi/spec.md`

**Note**: This template is filled in by the `/speckit.plan` command. See `.specify/templates/commands/plan.md` for the execution workflow.

## Summary

This feature improves the KPI dashboard with three key enhancements:

1. **Remove KPI filter** - Display all applicable KPI metrics simultaneously for each dimension (FR-001, FR-002)
2. **Enhanced batch comparison** - Load all 16 historical batches with clear current/previous labels (FR-003, FR-004)
3. **KPI card drill-down** - Click individual KPI metrics to navigate to trend analysis with pre-populated filters showing aggregate trends (FR-007, FR-008, FR-009, FR-010)

**Technical Approach** (from [research.md](./research.md)):
- **Frontend-heavy implementation** - Primary changes in `kpi_dashboard.html` and `kpi_trend.html`
- **Minimal backend changes** - Only `/api/kpi/trend` endpoint needs modification to support aggregate trends
- **No database changes** - Reuse existing `highway.batch_kpi_summary` table and views
- **Performance target** - <2s for comparison data, <3s for aggregate trend calculation

## Technical Context

**Language/Version**:
- Frontend: JavaScript ES6+ (vanilla, no framework), HTML5, CSS3
- Backend: Python 3.11+
- Database: PostgreSQL 14+ with PostGIS extension

**Primary Dependencies**:
- Frontend: Bootstrap 5.3.0 (CDN), ECharts 5.4.3 (CDN)
- Backend: Flask 2.3+, psycopg2-binary, Flask-CORS
- Existing utilities: `api-client.js`, `chart-utils.js`, `config.js`

**Storage**: PostgreSQL database
- `highway.batch_kpi_summary` - Main KPI data table (210k rows)
- `highway.v_kpi_overview_aggregate` - Aggregated view for dashboard
- `highway.batch_quality_summary` - Quality metrics (16 batches)

**Testing**:
- Backend: pytest (target coverage ≥ 80%)
- Frontend: Manual browser testing (Chrome 90+, Firefox 88+, Edge 90+)
- E2E: Planned manual testing (Playwright available but not required for this feature)

**Target Platform**: Modern web browsers (desktop/tablet/mobile)
- Primary: Chrome 90+, Firefox 88+, Edge 90+
- Secondary: Safari 14+ (macOS)
- Responsive design: 375px+ viewport width

**Project Type**: Web application (frontend + backend API)

**Performance Goals**:
- Initial page load: <2 seconds (SC-001)
- Batch comparison data load: <2 seconds (SC-004)
- KPI card click-through: <1 second (SC-003)
- Aggregate trend calculation: <3 seconds (target)

**Constraints**:
- No new backend API endpoints allowed (reuse existing)
- No database schema changes (Constitution principle: read-only baseline schema)
- No new npm dependencies (Constitution principle V: Dependency Minimization)
- Must maintain responsive design for mobile viewports

**Scale/Scope**:
- 4 dimension cards per dashboard view
- 9-12 KPI metrics per dimension card (varies by applicability)
- 16 historical batches available (20250609-20250928)
- 246 gantries, 14 tollsquares, 3000 OD pairs
- Target users: 5-10 concurrent highway operations analysts

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### Gate 1: SQL-First Development (Principle I)
**Status**: ✅ PASS

- All data aggregation uses existing PostgreSQL views (`v_kpi_overview_aggregate`)
- No complex calculations moved to application layer
- Percentage change calculations done client-side (acceptable: presentation logic)
- Aggregate trend will use SQL `GROUP BY` (backend implementation)

### Gate 2: SOLID Principles (Principle II)
**Status**: ✅ PASS

- Existing code follows single responsibility (verified in `api/routes/kpi.py`)
- Helper functions clearly separated: `_validate_kpi_trend_params()`, `_get_kpi_unit()`
- New changes maintain separation: UI removal, batch labeling, click handlers
- No "god functions" introduced

### Gate 3: Test-First (Principle III) - NON-NEGOTIABLE
**Status**: ⚠️ CONDITIONAL PASS

**Current state**:
- Existing API tests: 8/9 passing (88.9%) - documented in test reports
- Frontend tests: Manual testing checklist provided
- Unit test coverage: Not measured (Python backend lacks coverage report)

**Required for merge**:
- [ ] Backend: Add unit tests for `/api/kpi/trend` aggregate functionality (if modified)
- [ ] Frontend: Manual test checklist executed and documented (3 user stories)
- [ ] Integration: API + Frontend workflow tested end-to-end

**Justification**: Frontend changes are low-risk (UI removal, click handlers). Backend changes (if any) must have unit tests.

### Gate 4: Version Control & Deprecation (Principle IV)
**Status**: ✅ PASS

- Current version: v0.8.0 (documented in `VERSION` file)
- This feature targets v0.8.1 (minor enhancement, no breaking changes)
- No deprecations (KPI filter removal is feature removal, not API deprecation)
- Branch `003-kpi-kpi` already created and checked out

### Gate 5: Dependency Minimization (Principle V)
**Status**: ✅ PASS

- No new npm dependencies
- No new Python packages
- Uses existing CDN libraries (Bootstrap 5.3, ECharts 5.4.3)
- Reuses existing utilities (`api-client.js`, `chart-utils.js`)

### Gate 6: Maintainability Contract (Principle VI)
**Status**: ✅ PASS

**"半年后我自己读,能否5分钟读懂逻辑"**:
- Existing code has clear comments and structure (verified)
- research.md provides detailed technical decisions documentation
- plan.md (this file) documents implementation approach
- Code changes will follow existing patterns (no new paradigms)

### Gate 7: Configuration & Secret Management (Principle VII)
**Status**: ✅ PASS

**"换一台电脑能否2分钟跑起来"**:
- No configuration changes required
- Uses existing `API_CONFIG.baseUrl` from `config.js`
- Database connection via existing `.env` file (already aligned with `.env.example`)
- No new environment variables

### Gate 8: Spatial Index Enforcement (Principle VIII)
**Status**: ✅ N/A

- No spatial queries in this feature
- All queries use standard indexes: `idx_batch_kpi_batch`, `idx_batch_kpi_entity`
- No GiST indexes required

### Performance Standards
**Status**: ✅ PASS

- Batch analysis query: Expected <2s (target: <5s per constitution)
- API response: Expected <2s (target: <2s per constitution)
- Frontend rendering: Expected <1s (target: <1s per constitution)

### Data Quality Gates
**Status**: ✅ N/A

- No changes to data quality pipelines
- Reuses existing quality metrics from `batch_quality_summary`

### Security & Data Protection
**Status**: ✅ PASS

**Database Safety Protocol**:
- No writes to protected schemas (dim, baseline, zngs remain read-only)
- No TRUNCATE, DROP, or DELETE operations
- All queries use parameterized statements (SQL injection safe)
- No changes to `highway` schema structure

**Validation**: All constitution gates passed or N/A. Conditional gate (Test-First) requires test execution before merge.

## Project Structure

### Documentation (this feature)

```text
specs/003-kpi-kpi/
├── plan.md              # ✅ This file (implementation plan)
├── spec.md              # ✅ Feature specification (user stories, requirements)
├── research.md          # ✅ Technical decisions & architecture reference
├── data-model.md        # ❌ N/A (no new data entities)
├── quickstart.md        # 🔄 TODO (quick start guide for developers)
├── contracts/           # ❌ N/A (no new API contracts)
└── tasks.md             # 🔄 TODO (generated by /speckit.tasks command)
```

### Source Code (repository root)

This is a **web application** with frontend and backend components.

```text
web/monitoring/
├── kpi_dashboard.html         # 🎯 PRIMARY: Remove KPI filter, enhance batch dropdown
├── kpi_trend.html             # 🎯 PRIMARY: Accept kpi_name parameter, show aggregate trend
├── kpi_comparison.html        # ✅ No changes
├── weekly_pattern.html        # ✅ No changes
└── [other 6 pages]            # ✅ No changes

web/js/
├── api-client.js              # ✅ No changes (already supports all needed endpoints)
├── chart-utils.js             # ✅ No changes
├── config.js                  # ✅ No changes
└── shared/
    ├── filter-panel.js        # ✅ No changes (NOT used in dashboard)
    └── batch-selector.js      # ✅ No changes (NOT used - inline implementation)

api/routes/
├── kpi.py                     # 🔶 MINOR: Enhance /trend endpoint for aggregate support
├── trend.py                   # ✅ No changes
├── overview.py                # ✅ No changes
├── risk.py                    # ✅ No changes
└── recommendations.py         # ✅ No changes

api/
├── app.py                     # ✅ No changes (Flask application)
├── database.py                # ✅ No changes (DB connection)
└── config.py                  # ✅ No changes (configuration)

tests/
├── test_api_endpoints.py      # 🔶 UPDATE: Add tests for aggregate trend endpoint
├── test_frontend_functionality.py  # ✅ Existing (manual execution)
└── test_batch_selector_detailed.py # ✅ Existing (manual execution)
```

**Structure Decision**: Web application (Option 2)

- **Frontend changes**: `web/monitoring/kpi_dashboard.html`, `web/monitoring/kpi_trend.html`
- **Backend changes**: `api/routes/kpi.py` (optional, only if aggregate trend implemented)
- **No new files**: All changes are modifications to existing files
- **Test updates**: Add unit tests for backend changes (if any)

### Files NOT Modified (for clarity)

```text
✅ web/js/api-client.js         - Already supports all needed API calls
✅ web/js/shared/filter-panel.js - Not used in dashboard (used in trend page only)
✅ api/app.py                    - No Flask app changes needed
✅ api/database.py               - No DB connection changes
✅ sql/**/*.sql                  - No database schema changes
✅ .env / .env.example           - No configuration changes
```

## Complexity Tracking

*Fill ONLY if Constitution Check has violations that must be justified*

**No violations detected** ✅

All constitution gates passed. This feature follows existing architectural patterns and introduces no new complexity.
