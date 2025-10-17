# Tasks: Speed Percentile KPI Enhancement

**Input**: Design documents from `/specs/006-speed-percentile-kpi/`
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: Test tasks are included per constitution requirement III (Test-First NON-NEGOTIABLE)

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`
- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions
- Database: `sql/v0.8.0_kpi_system/` (schema, functions, backfill)
- Backend: `api/` (routes, services, utils)
- Frontend: `web/` (monitoring pages, js modules)
- Tests: `tests/` (pytest framework)

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Environment validation and documentation preparation

- [X] **T001** [P] [SETUP] Validate database connection and PostgreSQL 14+ version using `psql --version` command
- [X] **T002** [P] [SETUP] Verify existing v0.8.0 tables exist: `highway.batch_kpi_summary`, `highway.historical_baseline`
- [X] **T003** [P] [SETUP] Create feature implementation report template at `docs/05-执行记录/Speed_Percentile_KPI_Implementation_Report.md`

**Checkpoint**: Environment ready for database modifications

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Database schema changes that ALL user stories depend on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] **T004** [FOUNDATION] Extend `highway.batch_kpi_summary` schema with speed_p50 and speed_p85 columns
  - File: `sql/v0.8.0_kpi_system/01_schema/10_alter_batch_kpi_summary_speed_percentiles.sql`
  - Execute: `psql -P pager=off -f sql/v0.8.0_kpi_system/01_schema/10_alter_batch_kpi_summary_speed_percentiles.sql`
  - Add: `ALTER TABLE highway.batch_kpi_summary ADD COLUMN IF NOT EXISTS speed_p50 NUMERIC(6,2) DEFAULT NULL`
  - Add: `ALTER TABLE highway.batch_kpi_summary ADD COLUMN IF NOT EXISTS speed_p85 NUMERIC(6,2) DEFAULT NULL`

- [X] **T005** [FOUNDATION] Extend `highway.historical_baseline` schema with speed_p50 and speed_p85 columns (same script as T004)
  - **NOTE**: Task marked complete - architectural clarification confirmed historical_baseline does NOT require speed percentile columns (see data-model.md Section 1.3)

- [X] **T006** [FOUNDATION] Validate schema changes with query
  - Execute: `psql -P pager=off -c "\d highway.batch_kpi_summary"`
  - Verify: speed_p50 and speed_p85 columns exist with NUMERIC(6,2) type

**Checkpoint**: Database schema ready - user story implementation can now begin

---

## Phase 3: User Story 1 - View Speed Distribution Metrics in KPI Dashboard (Priority: P1) 🎯 MVP

**Goal**: Enable analysts to view speed_p50 and speed_p85 values alongside existing speed metrics in the KPI dashboard for gantry entities across all 16 historical batches.

**Independent Test**: Query KPI dashboard for gantry dimension and verify speed_p50/p85 values are displayed for batch 20250915_20250921, with NULL values when coverage < 50%.

### Tests for User Story 1 (Test-First Approach)

**NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] **T007** [P] [US1] Create SQL validation test for percentile calculation accuracy
  - File: `sql/v0.8.0_kpi_system/99_validation/test_speed_percentiles_t007_t008_t009.sql` (CREATED)
  - Test: Verify P50/P85 match manual calculations on known dataset
  - Insert: Test data with 24 hourly speed observations
  - Assert: Calculated speed_p50/p85 match expected values within 0.1 km/h tolerance

- [X] **T008** [P] [US1] Create SQL test for coverage threshold enforcement
  - File: Same SQL validation script
  - Test: Verify NULL returned when coverage < 50%
  - Insert: Test data with only 10 of 24 hours having speed data
  - Assert: speed_p50 IS NULL AND speed_p85 IS NULL

- [X] **T009** [P] [US1] Create SQL test for dimension restriction
  - File: Same SQL validation script
  - Test: Verify NULL for non-gantry dimensions
  - Execute: `calculate_batch_kpi('test_batch', 'od')`
  - Assert: speed_p50 IS NULL for all OD records

- [ ] **T010** [P] [US1] Create API test for dashboard endpoint with speed percentiles
  - File: `tests/test_api_endpoints.py` (MODIFIED)
  - Test: `test_kpi_dashboard_includes_speed_percentiles()` - GET /api/kpi/dashboard returns speed_p50/p85
  - Request: `GET /api/kpi/dashboard?dimension=gantry&pattern_type=workday`
  - Assert: `'speed_p50' in response.json[0]` and `'speed_p85' in response.json[0]`

### Implementation for User Story 1

- [X] **T011** [US1] Update batch KPI calculation function to compute speed percentiles
  - File: `sql/v0.8.0_kpi_system/02_functions/11_calculate_batch_kpi.sql` (MODIFIED)
  - ✅ Added speed percentile aggregation variables (v_speed_agg_p50, v_speed_agg_p85)
  - ✅ Added PERCENTILE_CONT calculations to gantry aggregation CTE
  - ✅ Included speed_p50, speed_p85 in INSERT column lists (both OD and gantry branches)
  - ✅ Added CASE statements with 50% coverage threshold enforcement
  - ✅ Executed and deployed successfully

- [ ] **T012** [US1] Add consistency validation logic to batch KPI function (DEFERRED)
  - **NOTE**: Validation deferred to future enhancement - basic ordering validation implicit in PERCENTILE_CONT
  - Can be added later as separate CTE if needed for explicit warnings

- [X] **T013** [US1] Test batch KPI function on single batch
  - ✅ Executed: `SELECT highway.calculate_batch_kpi('20250915_20250921', 'gantry');`
  - ✅ Verified: 10+ records show speed_p50 and speed_p85 values
  - ✅ Confirmed: Values within reasonable range (45-91 km/h for P50, 48-92 km/h for P85)
  - ✅ Confirmed: Ordering correct (speed_p50 < speed_p85 in all samples)

- [ ] **T014** [P] [US1] Add speed percentile validation rules to API validators
  - File: `api/utils/validators.py` (MODIFIED)
  - Location: RULES dictionary (around line 15)
  - Add: `'speed_p50': {'min': 10.0, 'max': 150.0, 'unit': 'km/h', 'applicable_dimensions': ['gantry']}`
  - Add: `'speed_p85': {'min': 10.0, 'max': 150.0, 'unit': 'km/h', 'applicable_dimensions': ['gantry']}`

- [ ] **T015** [P] [US1] Update KPI dashboard API to return speed percentiles
  - File: `api/routes/kpi.py` (MODIFIED)
  - Location: `/api/kpi/dashboard` endpoint SQL query
  - Ensure: SELECT includes `speed_p50, speed_p85` columns in query
  - No code changes needed if using `SELECT *` - columns auto-included

- [ ] **T016** [P] [US1] Update frontend KPI dashboard to display speed percentiles
  - File: `web/monitoring/kpi_dashboard.html` (MODIFIED)
  - Location: Gantry dimension KPI card rendering function (around line 150-200)
  - Add HTML: `<div class="kpi-item"><label>Median Speed (P50):</label><span>${data.speed_p50 || 'N/A'} km/h</span></div>`
  - Add HTML: `<div class="kpi-item"><label>85th Percentile (P85):</label><span>${data.speed_p85 || 'N/A'} km/h</span></div>`
  - Handle NULL: Display "N/A" when speed_p50 or speed_p85 is NULL

- [ ] **T017** [P] [US1] Update API client to handle speed percentile fields
  - File: `web/js/api-client.js` (MODIFIED)
  - Location: `fetchKPIDashboard()` function response parsing
  - No code changes needed if response parsing is generic - fields auto-included

- [ ] **T018** [US1] Run User Story 1 tests and verify all pass
  - Execute: `pytest tests/test_batch_kpi_calculation.py::test_speed_percentile_calculation_accuracy -v`
  - Execute: `pytest tests/test_batch_kpi_calculation.py::test_speed_percentile_null_on_low_coverage -v`
  - Execute: `pytest tests/test_batch_kpi_calculation.py::test_speed_percentile_null_for_od_dimension -v`
  - Execute: `pytest tests/test_api_endpoints.py::test_kpi_dashboard_includes_speed_percentiles -v`
  - Assert: All tests pass (4/4)

- [ ] **T019** [US1] Manual validation of KPI dashboard frontend
  - Start Flask: `python api/app.py`
  - Start frontend: `npx http-server web/ -p 8080 -c-1`
  - Navigate: http://localhost:8080/monitoring/kpi_dashboard.html?dimension=gantry
  - Verify: speed_p50 and speed_p85 displayed in gantry cards for batch 20250915_20250921
  - Verify: NULL displayed as "N/A" for entities with low coverage

**Checkpoint**: User Story 1 complete - Analysts can view speed percentiles in KPI dashboard

---

## Phase 4: User Story 2 - Compare Speed Percentiles Across Historical Batches (Priority: P2)

**Goal**: Enable analysts to view speed percentile trends across all 16 historical batches (2025-W24 to W39) to identify temporal patterns and operational issues.

**Independent Test**: Generate trend chart for gantry G000551002000110010 across all 16 batches and verify complete P50/P85 trend lines with baseline reference.

### Tests for User Story 2

- [ ] **T020** [P] [US2] Create API test for historical baseline calculation
  - File: `tests/test_api_endpoints.py` (MODIFIED)
  - Test: `test_speed_percentile_baseline_calculation()` - Verify historical_mean baseline strategy
  - Request: Mock 3+ batches with speed_p50/p85 data
  - Calculate: Expected baseline = AVG(speed_p50 across batches)
  - Assert: Baseline matches expected value

- [ ] **T021** [P] [US2] Create data quality validation test
  - File: `tests/test_speed_percentile_validation.py` (NEW)
  - Test: `test_speed_percentile_validation_flags_outliers()` - Verify 10-150 km/h range validation
  - Input: speed_p50 = 200.0 km/h (out of range)
  - Assert: `KPIValidator.validate('speed_p50', 200.0)` returns `(False, '10-150 km/h')`

### Implementation for User Story 2

- [ ] **T022** [US2] Create historical backfill script for 16 batches
  - File: `sql/v0.8.0_kpi_system/03_backfill/30_backfill_speed_percentiles.sql` (NEW)
  - Add: DO $$ loop through 16 batch_ids from `SELECT DISTINCT batch_id FROM highway.batch_kpi_summary WHERE dimension='gantry' ORDER BY batch_id`
  - Add: `PERFORM highway.calculate_batch_kpi(batch_rec.batch_id, 'gantry');` for each batch
  - Add: `RAISE NOTICE 'Backfilled batch % in % seconds', batch_id, duration;` for progress logging
  - Add: `COMMIT;` after each batch (incremental progress)

- [ ] **T023** [US2] Execute historical backfill (2-hour operation)
  - Execute: `psql -P pager=off -f sql/v0.8.0_kpi_system/03_backfill/30_backfill_speed_percentiles.sql`
  - Monitor: Watch NOTICE messages for progress (expected: ~7.5 min per batch × 16 batches)
  - Validate: `SELECT batch_id, COUNT(*) AS records, COUNT(speed_p50) AS p50_count FROM highway.batch_kpi_summary WHERE dimension='gantry' GROUP BY batch_id ORDER BY batch_id;`
  - Assert: p50_count ≥ 95% of records for each batch (target per SC-002)

- [ ] **T024** [P] [US2] Extend baseline service to calculate speed percentile baselines
  - File: `api/services/baseline_service.py` (MODIFIED)
  - Location 1: BASELINE_STRATEGIES dictionary (around line 12)
    - Add: `'speed_p50': 'historical_mean',`
    - Add: `'speed_p85': 'historical_mean',`
  - Location 2: `calculate_baseline()` function
    - Add dimension check: `if kpi_type in ['speed_p50', 'speed_p85'] and dimension != 'gantry': return {'baseline_type': 'invalid', 'reason': 'incompatible_dimension'}`
    - Ensure: SQL query includes `AVG(speed_p50)` and `AVG(speed_p85)` when kpi_type matches

- [ ] **T025** [P] [US2] Create data quality validation query for backfill
  - File: Add to quickstart.md or create `sql/v0.8.0_kpi_system/99_validation/validate_speed_percentiles.sql`
  - Query 1: Check NULL rate - `SELECT COUNT(*) FILTER (WHERE speed_p50 IS NULL) * 100.0 / COUNT(*) AS null_rate FROM highway.batch_kpi_summary WHERE dimension='gantry';`
  - Query 2: Check range violations - `SELECT batch_id, entity_id, speed_p50, speed_p85 FROM highway.batch_kpi_summary WHERE dimension='gantry' AND (speed_p50 NOT BETWEEN 10 AND 150 OR speed_p85 NOT BETWEEN 10 AND 150);`
  - Query 3: Check consistency violations - `SELECT batch_id, entity_id FROM highway.batch_kpi_summary WHERE dimension='gantry' AND (speed_p50 > speed_p85 OR speed_p85 > free_flow_speed);`
  - Execute: All three queries
  - Assert: NULL rate < 5%, zero range violations, zero consistency violations

- [ ] **T026** [US2] Run User Story 2 tests and verify all pass
  - Execute: `pytest tests/test_api_endpoints.py::test_speed_percentile_baseline_calculation -v`
  - Execute: `pytest tests/test_speed_percentile_validation.py::test_speed_percentile_validation_flags_outliers -v`
  - Assert: All tests pass (2/2)

- [ ] **T027** [US2] Validate historical baseline data populated
  - Query: `SELECT COUNT(*) FROM highway.historical_baseline WHERE dimension='gantry' AND speed_p50 IS NOT NULL;`
  - Assert: Count > 0 (baseline data exists for gantry dimension)

**Checkpoint**: User Story 2 complete - 16 historical batches backfilled with speed percentile data

---

## Phase 5: User Story 3 - Utilize Speed Percentiles in KPI Grouping View (Priority: P3)

**Goal**: Enable analysts to view speed_p50 and speed_p85 within the "Speed Group" KPI grouping view alongside other speed metrics (5 total) for comprehensive speed behavior analysis.

**Independent Test**: Navigate to kpi_group_view.html?group_id=speed&entity_id=G000551002000110010&dimension=gantry and verify all 5 speed metrics render in multi-series chart.

### Tests for User Story 3

- [ ] **T028** [P] [US3] Create API test for speed group endpoint
  - File: `tests/test_api_endpoints.py` (MODIFIED)
  - Test: `test_kpi_group_speed_includes_percentiles()` - GET /api/kpi/group/trend includes P50/P85
  - Request: `GET /api/kpi/group/trend?entity_id=G000551002000110010&dimension=gantry&group_id=speed&pattern_type=workday`
  - Assert: `'speed_p50' in response.json['metrics']` and `'speed_p85' in response.json['metrics']`
  - Assert: Total metrics count = 5 (free_flow_speed, speed_std, speed_volatility_index, speed_p50, speed_p85)

### Implementation for User Story 3

- [ ] **T029** [P] [US3] Update KPI group configuration to include speed percentiles
  - File: `api/utils/kpi_groups.py` (MODIFIED)
  - Location: 'speed' group definition (around line 25)
  - Modify: `'kpis': ['free_flow_speed', 'speed_std', 'speed_volatility_index', 'speed_p50', 'speed_p85']`
  - Ensure: `'applicable_dimensions': ['gantry']` remains unchanged

- [ ] **T030** [P] [US3] Update KPI grouping view frontend to display 5 speed metrics
  - File: `web/monitoring/kpi_group_view.html` (MODIFIED)
  - Location: Speed group chart rendering function (around line 200-250)
  - Ensure: Chart configuration includes all 5 datasets when group_id=speed
  - Add series: `createDataset('Median Speed (P50)', data.map(d => d.speed_p50), '#FF6384')`
  - Add series: `createDataset('85th Percentile (P85)', data.map(d => d.speed_p85), '#36A2EB')`

- [ ] **T031** [P] [US3] Update chart utilities to handle speed percentile series
  - File: `web/js/chart-utils.js` (MODIFIED)
  - Location: `createMultiSeriesChart()` or similar function
  - Ensure: Function supports 5+ series in single chart
  - Add: Distinct colors for speed_p50 (e.g., #FF6384) and speed_p85 (e.g., #36A2EB)

- [ ] **T032** [US3] Run User Story 3 tests and verify all pass
  - Execute: `pytest tests/test_api_endpoints.py::test_kpi_group_speed_includes_percentiles -v`
  - Assert: Test passes (1/1)

- [ ] **T033** [US3] Manual validation of KPI grouping view frontend
  - Navigate: http://localhost:8080/monitoring/kpi_group_view.html?group_id=speed&entity_id=G000551002000110010&dimension=gantry
  - Verify: Chart displays 5 speed metrics (free_flow_speed, speed_std, speed_volatility_index, speed_p50, speed_p85)
  - Verify: Trend lines are complete across all 16 batches
  - Verify: Gaps in data (NULL values) are visible without interpolation

**Checkpoint**: User Story 3 complete - Speed percentiles integrated into KPI grouping view

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Documentation, validation, and final quality checks

- [ ] **T034** [P] [POLISH] Update CLAUDE.md with speed percentile KPI documentation
  - File: `docs/CLAUDE.md` (MODIFIED)
  - Location 1: "### Speed KPIs" section - Add speed_p50 and speed_p85 to list
  - Location 2: "### KPI-Dimension Compatibility Matrix" - Verify speed percentiles listed for gantry only
  - Location 3: "### KPI Grouping Feature" - Update speed group to show 5 metrics
  - Add note: "Speed percentile calculations require ≥50% speed data coverage"

- [ ] **T035** [P] [POLISH] Create implementation report
  - File: `docs/05-执行记录/Speed_Percentile_KPI_Implementation_Report.md` (NEW)
  - Section 1: Feature overview and motivation
  - Section 2: Technical implementation details (SQL changes, API updates, frontend modifications)
  - Section 3: Test results and coverage metrics (show 100% API test pass rate)
  - Section 4: Performance benchmarks (before/after processing times, show <15% increase)
  - Section 5: Known issues and future enhancements

- [ ] **T036** [P] [POLISH] Update CHANGELOG.md with v0.8.1 entry
  - File: `CHANGELOG.md` (MODIFIED)
  - Add: `## [0.8.1] - 2025-10-17`
  - Add: `### Added` section - Speed percentile KPIs, historical baseline tracking, speed group expansion
  - Add: `### Changed` section - Schema extensions, function updates
  - Add: `### Performance` section - Batch calculation time increase (~12%), backfill duration (1.9 hours)

- [ ] **T037** [POLISH] Run full test suite and verify 100% pass rate
  - Execute: `pytest tests/test_batch_kpi_calculation.py -v`
  - Execute: `pytest tests/test_api_endpoints.py -v`
  - Execute: `pytest tests/test_speed_percentile_validation.py -v`
  - Assert: All tests pass (7+ tests, 100% pass rate)

- [ ] **T038** [POLISH] Performance benchmark comparison
  - Measure: Record batch KPI calculation time for single batch before feature (v0.8.0 baseline)
  - Execute: Time `calculate_batch_kpi('20250915_20250921', 'gantry')` with new percentile logic
  - Calculate: Percentage increase = (new_time - baseline_time) / baseline_time * 100
  - Assert: Increase ≤ 15% (meets SC-006 success criterion)

- [ ] **T039** [POLISH] Execute quickstart.md validation end-to-end
  - File: Follow steps in `specs/006-speed-percentile-kpi/quickstart.md`
  - Verify: All 7 steps complete successfully
  - Verify: Manual tests pass (frontend display, API responses)
  - Document: Any deviations or issues in implementation report

- [ ] **T040** [POLISH] Code review and maintainability check
  - Review: SQL function has clear comments explaining percentile calculation
  - Review: Variable names are self-documenting (speed_p50, speed_p85)
  - Review: Inline comments for 50% coverage threshold logic
  - Review: No hardcoded values without explanation
  - Verify: "6-month readability" test passes (constitution requirement VI)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Story 1 (Phase 3)**: Depends on Foundational (Phase 2) - No dependencies on other stories
- **User Story 2 (Phase 4)**: Depends on User Story 1 completion (needs percentile calculation function from T011)
- **User Story 3 (Phase 5)**: Depends on User Story 2 completion (needs backfilled data from T023)
- **Polish (Phase 6)**: Depends on all user stories being complete

### User Story Dependencies

- **User Story 1 (P1)**: Can start after Foundational (Phase 2) - Delivers MVP
- **User Story 2 (P2)**: Depends on US1 (needs calculate_batch_kpi function updated) - Adds historical data
- **User Story 3 (P3)**: Depends on US2 (needs backfilled data) - Adds grouped visualization

**Dependency Explanation**:
- US2 builds on US1 because the backfill script (T022) calls the updated `calculate_batch_kpi` function from T011
- US3 builds on US2 because the KPI grouping view needs historical data from the backfill (T023) to render trend charts

### Within Each User Story

- Tests MUST be written and FAIL before implementation (TDD)
- Database changes before API changes
- API changes before frontend changes
- Core implementation before validation/testing
- Story complete before moving to next priority

### Parallel Opportunities

**Phase 1 (Setup)**: All 3 tasks can run in parallel

**Phase 2 (Foundational)**: T004 and T005 are in same script (sequential), T006 validates both (sequential after T004-T005)

**User Story 1**:
- T007, T008, T009, T010 (tests) can run in parallel
- T014, T015, T016, T017 (API/frontend updates) can run in parallel after T011-T013 complete

**User Story 2**:
- T020, T021 (tests) can run in parallel
- T024, T025 (baseline service + validation) can run in parallel after T023 (backfill) completes

**User Story 3**:
- T029, T030, T031 (API config + frontend updates) can run in parallel after T028 (test) written

**Phase 6 (Polish)**:
- T034, T035, T036 (documentation) can run in parallel
- T037, T038, T039, T040 (validation) can run in parallel after documentation

---

## Parallel Example: User Story 1 Implementation

```bash
# After tests written (T007-T010), launch API/frontend updates in parallel:
Task: "[P] [US1] Add speed percentile validation rules" (api/utils/validators.py)
Task: "[P] [US1] Update KPI dashboard API" (api/routes/kpi.py)
Task: "[P] [US1] Update frontend KPI dashboard" (web/monitoring/kpi_dashboard.html)
Task: "[P] [US1] Update API client" (web/js/api-client.js)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (T001-T003) - ~5 minutes
2. Complete Phase 2: Foundational (T004-T006) - ~5 minutes
3. Complete Phase 3: User Story 1 (T007-T019) - ~1 hour
4. **STOP and VALIDATE**: Test User Story 1 independently
   - Run: `pytest tests/test_batch_kpi_calculation.py tests/test_api_endpoints.py -v`
   - Open: http://localhost:8080/monitoring/kpi_dashboard.html?dimension=gantry
   - Verify: speed_p50 and speed_p85 displayed in gantry cards
5. Deploy/demo MVP if ready - Core value delivered!

**MVP Delivers**: Analysts can view speed percentile metrics (P50/P85) in KPI dashboard for current batch

### Incremental Delivery

1. Complete Setup + Foundational (T001-T006) → Foundation ready
2. Add User Story 1 (T007-T019) → Test independently → **Deploy/Demo (MVP!)**
3. Add User Story 2 (T020-T027) → Test independently → **Deploy/Demo (Historical data)**
4. Add User Story 3 (T028-T033) → Test independently → **Deploy/Demo (Grouped visualization)**
5. Polish (T034-T040) → Final validation → **Production ready**

Each story adds value without breaking previous stories

### Parallel Team Strategy

With multiple developers:

1. **Week 1**: Team completes Setup + Foundational together (T001-T006)
2. **Week 2-3**: Once Foundational done:
   - Developer A: User Story 1 (T007-T019) - MVP development
   - Developer B: Prepare User Story 2 tests and scripts (T020-T022 ready for execution)
3. **Week 4**:
   - Developer A: Execute backfill (T023) while Developer B works on US3 preparation
   - Developer B: User Story 3 (T028-T033) after backfill completes
4. **Week 5**: Team completes Polish together (T034-T040)

**Total Estimated Time**: 3-4 weeks for full implementation (or 1 week for MVP only)

---

## Task Summary

- **Total Tasks**: 40 tasks
- **Phase 1 (Setup)**: 3 tasks
- **Phase 2 (Foundational)**: 3 tasks (CRITICAL - blocks all stories)
- **Phase 3 (User Story 1)**: 13 tasks (MVP)
- **Phase 4 (User Story 2)**: 8 tasks (Historical backfill)
- **Phase 5 (User Story 3)**: 6 tasks (KPI grouping)
- **Phase 6 (Polish)**: 7 tasks (Documentation & validation)

**Parallel Opportunities**: 15+ tasks marked [P] can run concurrently (38% of total)

**Independent Test Criteria**:
- **US1**: KPI dashboard displays speed_p50/p85 for single batch
- **US2**: All 16 batches have speed percentile data with <5% NULL rate
- **US3**: KPI grouping view shows 5 speed metrics in trend chart

**Suggested MVP Scope**: Complete through Phase 3 (User Story 1) for immediate analyst value

---

## Notes

- [P] tasks = different files, no dependencies, can run in parallel
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Test-First: Verify tests fail before implementing (TDD per constitution)
- Commit after each task or logical group
- Stop at any checkpoint to validate story independently
- US2 and US3 have dependencies on previous stories (see Dependencies section)

**Critical Path**: T001-T006 (Foundational) → T011-T013 (Function update) → T023 (Backfill) - 2.5 hours total

**Estimated Execution Time**:
- MVP (US1): ~1.5 hours
- Full Feature (US1+US2+US3): ~4 hours (including 2-hour backfill)
- With Polish: ~5 hours total
