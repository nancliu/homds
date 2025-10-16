# Tasks: KPI Baseline Correction System

**Input**: Design documents from `/specs/005-docs-04-kpi/`
**Prerequisites**: plan.md, spec.md (with 4 user stories), research.md, data-model.md, contracts/baseline-api-v2.json

**Tests**: Tests are included as per constitution requirement (Principle III: Test-First is NON-NEGOTIABLE)

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`
- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3, US4)
- Include exact file paths in descriptions

## Path Conventions
- **Web app**: `api/` (Flask backend), `web/` (vanilla JavaScript frontend), `tests/` at repository root
- Paths follow existing HOMDS project structure

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Project initialization and environment verification

- [ ] T001 Verify Python environment (conda/mamba activate homds) and dependencies (Flask 2.3+, psycopg2-binary 2.9+, pytest)
- [ ] T002 Verify PostgreSQL database connectivity and confirm `highway.historical_baseline` and `highway.batch_kpi_summary` tables exist
- [ ] T003 [P] Create test fixtures directory `tests/fixtures/` for baseline test data
- [ ] T004 [P] Verify frontend http-server setup (npx http-server web/ -p 8080 -c-1)

**Checkpoint**: Environment ready for development

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core infrastructure that MUST be complete before ANY user story can be implemented

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T005 Create new baseline validator module `api/services/baseline_validator.py` with empty file structure (imports, logger setup)
- [ ] T006 Add KPI-dimension compatibility matrix constants to `api/utils/kpi_matrix.py` (may already exist - verify and document location)
- [ ] T007 [P] Create KPI validation rules module `api/utils/validators.py` with `KPIValidator` class structure
- [ ] T008 [P] Create baseline strategy constants in `api/services/baseline_service.py` (BASELINE_STRATEGIES dict, IDEAL_BASELINE_VALUES dict)
- [ ] T009 Add helper function `get_db()` verification in `api/database.py` (confirm connection pool available for baseline queries)
- [ ] T010 Create test utilities module `tests/test_utils/baseline_helpers.py` for shared test data generators (mock baselines, sample entities)

**Checkpoint**: Foundation ready - all modules created, constants defined, test infrastructure in place

---

## Phase 3: User Story 1 - View Valid KPI Baselines for Traffic Analysis (Priority: P1) 🎯 MVP

**Goal**: Fix zero baseline bug - return meaningful historical averages or NULL instead of zero

**Independent Test**: Load KPI trend chart for gantry flow_mean - verify baseline shows historical average (e.g., 350 veh/h) not zero, or shows trend-only with informative message if no data

### Tests for User Story 1 (TDD - Write First)

**NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T011 [P] [US1] Unit test `test_null_handling()` in `tests/test_baseline_service.py` - verify fetch_baseline_stats() returns `{baseline_mean: null, data_available: false}` when no historical data exists (entity='NONEXISTENT')
- [ ] T012 [P] [US1] Unit test `test_historical_baseline_query()` in `tests/test_baseline_service.py` - verify fetch_baseline_stats() returns valid baseline_mean > 0 for known entity with historical data
- [ ] T013 [P] [US1] Unit test `test_fallback_mechanism()` in `tests/test_baseline_service.py` - verify fallback to batch_kpi_summary when historical_baseline table empty for entity
- [ ] T014 [P] [US1] API integration test `test_baseline_api_null_response()` in `tests/test_api_endpoints.py` - verify `/api/kpi/trend?entity_id=NONEXISTENT&dimension=gantry&kpi_name=flow_mean` returns 200 with `baseline.data_available=false`
- [ ] T015 [P] [US1] API integration test `test_baseline_api_valid_response()` in `tests/test_api_endpoints.py` - verify `/api/kpi/trend` with known entity returns non-zero baseline_mean and `data_available=true`

### Implementation for User Story 1

- [ ] T016 [US1] Modify `fetch_baseline_stats()` in `api/services/baseline_service.py` - change default return from `{baseline_mean: 0}` to `{baseline_mean: null, data_available: false, reason: "no_historical_data", message: "该实体缺少历史基准数据(至少需要3个批次)"}`
- [ ] T017 [US1] Add `data_available` boolean field to baseline response dict in `fetch_baseline_stats()` - set to true when baseline_mean is not null
- [ ] T018 [US1] Add `reason` and `message` fields to baseline response dict for null cases (no_historical_data, insufficient_data, query_error)
- [ ] T019 [US1] Implement fallback query to `highway.batch_kpi_summary` in `fetch_baseline_stats()` when `historical_baseline` returns no rows - use AVG/STDDEV aggregation with WHERE clause filtering by entity_id, dimension, pattern_type
- [ ] T020 [US1] Add `batch_count` field to baseline response - count number of batches used in calculation (0 if no data)
- [ ] T021 [US1] Update `/api/kpi/trend` route in `api/routes/kpi.py` to include new baseline response fields in JSON output (backward compatible - additive only)
- [ ] T022 [US1] Modify `updateTrendChart()` function in `web/monitoring/kpi_trend.html` - add null check: `if (baseline && baseline.data_available)` before rendering baseline series
- [ ] T023 [US1] Add conditional baseline series rendering in `web/monitoring/kpi_trend.html` - omit baseline series entirely if `data_available=false`, only show trend line
- [ ] T024 [US1] Add console.info() log in `web/monitoring/kpi_trend.html` when baseline unavailable: `console.info('No baseline available: ' + baseline.message)`
- [ ] T025 [US1] Run US1 tests to verify all pass - fix any failures

**Checkpoint**: User Story 1 complete - baselines no longer show zero, display meaningful values or trend-only mode

---

## Phase 4: User Story 2 - Distinguish Between Historical and Ideal Baselines (Priority: P2)

**Goal**: Implement multi-strategy baseline system - different colors/labels for historical (gray) vs. ideal (green) baselines

**Independent Test**: View capacity_utilization KPI - verify green baseline at 85%, view flow_mean - verify gray baseline at historical average

### Tests for User Story 2 (TDD - Write First)

- [ ] T026 [P] [US2] Unit test `test_ideal_baseline_strategy()` in `tests/test_baseline_service.py` - verify fetch_baseline_stats() for capacity_utilization returns `{baseline_mean: 85.0, baseline_type: "ideal_value"}`
- [ ] T027 [P] [US2] Unit test `test_historical_baseline_strategy()` in `tests/test_baseline_service.py` - verify fetch_baseline_stats() for flow_mean returns `{baseline_type: "historical_mean"}`
- [ ] T028 [P] [US2] Unit test `test_no_baseline_strategy()` in `tests/test_baseline_service.py` - verify fetch_baseline_stats() for distance_km returns `{data_available: false, baseline_type: "no_baseline"}`
- [ ] T029 [P] [US2] API integration test `test_baseline_api_ideal_value()` in `tests/test_api_endpoints.py` - verify `/api/kpi/trend?kpi_name=capacity_utilization` returns `baseline_mean=85.0, baseline_type="ideal_value"`
- [ ] T030 [P] [US2] Frontend E2E test `test_ideal_baseline_green_color()` in `tests/test_frontend_functionality.py` - verify capacity_utilization chart shows green baseline line (color=#2e7d32)

### Implementation for User Story 2

- [ ] T031 [P] [US2] Add `BASELINE_STRATEGIES` dict to `api/services/baseline_service.py` - map each KPI name to strategy type ('historical_mean', 'ideal_value', 'no_baseline')
- [ ] T032 [P] [US2] Add `IDEAL_BASELINE_VALUES` dict to `api/services/baseline_service.py` - define constants for capacity_utilization (85.0), vc_ratio (1.0), congestion_hours (0.0), free_flow_speed (120.0)
- [ ] T033 [US2] Create `calculate_ideal_baseline(kpi_name)` helper function in `api/services/baseline_service.py` - return ideal value dict with `baseline_mean`, `baseline_type="ideal_value"`, `data_available=true`, `batch_count=null`
- [ ] T034 [US2] Create `calculate_historical_baseline(entity_id, dimension, pattern, kpi_name, db)` helper function in `api/services/baseline_service.py` - extract existing historical query logic
- [ ] T035 [US2] Create `no_baseline()` helper function in `api/services/baseline_service.py` - return `{baseline_mean: null, data_available: false, baseline_type: "no_baseline", reason: "not_applicable"}`
- [ ] T036 [US2] Refactor `fetch_baseline_stats()` in `api/services/baseline_service.py` - dispatch to appropriate strategy function based on `BASELINE_STRATEGIES[kpi_name]`
- [ ] T037 [US2] Add `baseline_type` field to all baseline response dicts (historical_mean, ideal_value, no_baseline, invalid)
- [ ] T038 [US2] Update `renderBaselineSeries()` helper function in `web/monitoring/kpi_trend.html` - accept baseline object, check `baseline_type` field
- [ ] T039 [US2] Add conditional color logic in `web/monitoring/kpi_trend.html` - set `itemStyle.color='#2e7d32'` (green) if `baseline_type=="ideal_value"`, else `'#999'` (gray)
- [ ] T040 [US2] Add conditional label logic in `web/monitoring/kpi_trend.html` - set series name to "理想基准" if ideal_value, else "历史基准"
- [ ] T041 [US2] Add lineStyle differentiation in `web/monitoring/kpi_trend.html` - ideal baselines use solid line (`type: 'solid'`), historical baselines use dashed line (`type: 'dashed'`)
- [ ] T042 [US2] Run US2 tests to verify all pass - fix any failures

**Checkpoint**: User Story 2 complete - users can visually distinguish historical vs. ideal baselines by color and label

---

## Phase 5: User Story 3 - Prevent Invalid KPI-Dimension Combinations (Priority: P2)

**Goal**: Validate KPI-dimension compatibility before querying - reject invalid combinations (e.g., mtt_mean on gantry)

**Independent Test**: Attempt to view mtt_mean (travel time) for gantry entity - verify error message or KPI disabled in selector

### Tests for User Story 3 (TDD - Write First)

- [ ] T043 [P] [US3] Unit test `test_kpi_dimension_validation_invalid()` in `tests/test_baseline_validator.py` - verify `validate_kpi_dimension_compatibility('mtt_mean', 'gantry')` returns `(False, 'Travel time KPIs are only available for OD dimension')`
- [ ] T044 [P] [US3] Unit test `test_kpi_dimension_validation_valid()` in `tests/test_baseline_validator.py` - verify `validate_kpi_dimension_compatibility('speed_mean', 'gantry')` returns `(True, None)`
- [ ] T045 [P] [US3] Unit test `test_baseline_service_rejects_invalid_combo()` in `tests/test_baseline_service.py` - verify fetch_baseline_stats('G123', 'gantry', 'workday', 'mtt_mean') returns `{data_available: false, baseline_type: "invalid", reason: "incompatible_dimension"}`
- [ ] T046 [P] [US3] API integration test `test_baseline_api_invalid_combo()` in `tests/test_api_endpoints.py` - verify `/api/kpi/trend?dimension=gantry&kpi_name=mtt_mean` returns baseline with `data_available=false, reason="incompatible_dimension"`

### Implementation for User Story 3

- [ ] T047 [P] [US3] Verify `KPI_DIMENSION_COMPATIBILITY` constant exists in `api/utils/kpi_matrix.py` - document structure (dict mapping dimension to list of valid KPIs)
- [ ] T048 [US3] Implement `validate_kpi_dimension_compatibility(kpi_name, dimension)` function in `api/services/baseline_validator.py` - return tuple (is_valid: bool, error_message: str | None)
- [ ] T049 [US3] Add error message mapping dict in `baseline_validator.py` - predefined messages for common invalid combos (mtt_mean+gantry, speed_mean+od, etc.)
- [ ] T050 [US3] Add logging in `baseline_validator.py` - logger.warning() for invalid combinations with KPI and dimension details
- [ ] T051 [US3] Add validation call at start of `fetch_baseline_stats()` in `api/services/baseline_service.py` - `is_valid, error_msg = validate_kpi_dimension_compatibility(kpi_name, dimension)`
- [ ] T052 [US3] Add early return in `fetch_baseline_stats()` if validation fails - return `{baseline_mean: null, data_available: false, baseline_type: "invalid", reason: "incompatible_dimension", message: error_msg}`
- [ ] T053 [US3] Optional: Add frontend KPI selector filtering in `web/monitoring/kpi_trend.html` - disable/hide incompatible KPIs in dropdown based on selected dimension (use KPI_DIMENSION_COMPATIBILITY matrix via API or embedded JS constant)
- [ ] T054 [US3] Run US3 tests to verify all pass - fix any failures

**Checkpoint**: User Story 3 complete - system prevents invalid KPI-dimension requests with clear error messages

---

## Phase 6: User Story 4 - View Multi-Strategy Baseline Configurations (Priority: P3)

**Goal**: Add tooltips showing baseline type and metadata (e.g., "Historical Average (16 batches): 350 veh/h ± 45")

**Independent Test**: Hover over baseline in chart - verify tooltip shows baseline type, batch count, and value with standard deviation

### Tests for User Story 4 (TDD - Write First)

- [ ] T055 [P] [US4] Frontend E2E test `test_tooltip_historical_baseline()` in `tests/test_frontend_functionality.py` - verify hovering over historical baseline shows tooltip with "Historical Average (16 batches)" text
- [ ] T056 [P] [US4] Frontend E2E test `test_tooltip_ideal_baseline()` in `tests/test_frontend_functionality.py` - verify hovering over ideal baseline shows tooltip with "Ideal Threshold (HCM Theory): 85%" text
- [ ] T057 [P] [US4] Frontend E2E test `test_legend_baseline_type()` in `tests/test_frontend_functionality.py` - verify chart legend shows correct baseline type label ("理想基准" or "历史基准")

### Implementation for User Story 4

- [ ] T058 [US4] Add tooltip formatter to baseline series in `web/monitoring/kpi_trend.html` - use Chart.js `tooltip.formatter` option to show custom text
- [ ] T059 [US4] Add conditional tooltip content in `web/monitoring/kpi_trend.html` - if `baseline_type=="historical_mean"`, show "历史基准 (${batch_count}批次): ${baseline_mean} ± ${baseline_std}"
- [ ] T060 [US4] Add conditional tooltip content for ideal baselines in `web/monitoring/kpi_trend.html` - if `baseline_type=="ideal_value"`, show "理想基准 (HCM理论): ${baseline_mean}${unit}"
- [ ] T061 [US4] Add markPoint annotation for ideal baselines in `web/monitoring/kpi_trend.html` - display ideal threshold value at end of chart with label
- [ ] T062 [US4] Update chart legend rendering in `web/monitoring/kpi_trend.html` - ensure legend displays correct baseline type label from series.name
- [ ] T063 [US4] Add tooltip for no-baseline case in `web/monitoring/kpi_trend.html` - if `baseline_type=="no_baseline"`, show info icon with "此指标无需基准线" message
- [ ] T064 [US4] Run US4 tests to verify all pass - fix any failures

**Checkpoint**: User Story 4 complete - users can see baseline metadata via tooltips and understand baseline strategy

---

## Phase 7: Data Quality & Validation (Cross-Cutting)

**Purpose**: Implement FR-010 reasonable range validation and data quality checks

- [ ] T065 [P] Implement `KPIValidator` class in `api/utils/validators.py` - add `RULES` dict with min/max/unit for each KPI type
- [ ] T066 [P] Implement `validate(kpi_name, value)` method in `KPIValidator` class - return (is_valid: bool, error_message: str | None)
- [ ] T067 [P] Implement `validate_baseline(baseline_dict)` method in `KPIValidator` class - validate baseline_mean, upper_threshold, lower_threshold against reasonable ranges
- [ ] T068 Add validation call in `fetch_baseline_stats()` - call `KPIValidator.validate_baseline(result)` before returning
- [ ] T069 Add `validation_warnings` field to baseline response - list of validation error messages if any
- [ ] T070 Add logging in `baseline_service.py` - logger.error() for validation failures with KPI name and value
- [ ] T071 [P] Unit test `test_range_validation_valid()` in `tests/test_validators.py` - verify KPIValidator.validate('speed_mean', 85.0) returns (True, None)
- [ ] T072 [P] Unit test `test_range_validation_invalid()` in `tests/test_validators.py` - verify KPIValidator.validate('speed_mean', 200.0) returns (False, 'speed_mean value 200.0 km/h is outside reasonable range [10-150 km/h]')
- [ ] T073 Run validation tests to verify all pass

**Checkpoint**: Data quality validation complete - invalid baseline values are caught and flagged

---

## Phase 8: Temporary Baseline Fallback (Edge Case Handling)

**Purpose**: Implement FR-009 temporary baseline using current batch when insufficient historical data

- [ ] T074 Implement temporary baseline logic in `calculate_historical_baseline()` - if batch_count < 3, use current batch value as temporary baseline
- [ ] T075 Add `is_temporary_baseline` boolean field to baseline response - set to true when using fallback
- [ ] T076 Add `reason` field value "limited_data" and `message` field value "基于当前批次的临时基准(批次数不足)" for temporary baselines
- [ ] T077 Add warning log in `baseline_service.py` - logger.warning() when temporary baseline is used
- [ ] T078 [P] Unit test `test_temporary_baseline()` in `tests/test_baseline_service.py` - verify entity with 1-2 batches returns `{is_temporary_baseline: true, batch_count: 1-2}`
- [ ] T079 Add visual indicator in `web/monitoring/kpi_trend.html` - display warning icon or dashed line for temporary baselines
- [ ] T080 Run temporary baseline tests to verify all pass

**Checkpoint**: Temporary baseline fallback complete - system handles low-data scenarios gracefully

---

## Phase 9: Frontend Visual Polish

**Purpose**: Final visual refinements per FR-008 requirements

- [ ] T081 [P] Add threshold lines (±2σ) to historical baselines in `web/monitoring/kpi_trend.html` - render upper_threshold and lower_threshold as dotted orange lines if available
- [ ] T082 [P] Adjust baseline line styling in `web/monitoring/kpi_trend.html` - ensure gray dashed (historical) and green solid (ideal) are clearly distinguishable
- [ ] T083 [P] Add baseline legend styling in `web/monitoring/kpi_trend.html` - use icons or colors in legend to match line styling
- [ ] T084 Add loading state handling in `web/monitoring/kpi_trend.html` - show spinner while baseline data is fetching
- [ ] T085 Add error state handling in `web/monitoring/kpi_trend.html` - display error message if API call fails
- [ ] T086 Test visual polish across browsers (Chrome, Firefox, Edge) - verify styling consistency

**Checkpoint**: Frontend polish complete - visual requirements met

---

## Phase 10: Documentation & Deployment Preparation

**Purpose**: Update documentation and prepare for deployment

- [ ] T087 [P] Update CLAUDE.md with baseline strategy section - document BASELINE_STRATEGIES, IDEAL_BASELINE_VALUES constants
- [ ] T088 [P] Update CHANGELOG.md with v0.8.1 entry - document baseline fix, new API fields, breaking changes (none)
- [ ] T089 [P] Create `sql/maintenance/verify_baseline_coverage.sql` script - query to check historical_baseline table coverage (must be ≥95%)
- [ ] T090 [P] Create `docs/05-执行记录/baseline_fix_v0.8.1.md` completion report - document implementation, tests, deployment notes
- [ ] T091 Run full test suite - `pytest tests/ -v --cov=api --cov-report=html` - verify 100% test pass rate, ≥80% coverage
- [ ] T092 Run performance benchmark - test API response time < 200ms (p99) using ab tool or similar
- [ ] T093 Run data quality check - execute verify_baseline_coverage.sql, confirm ≥95% coverage
- [ ] T094 Run quickstart.md validation - follow all steps in quickstart guide, verify commands work
- [ ] T095 [P] Code review - submit PR for `005-docs-04-kpi` branch, request review from team
- [ ] T096 Address code review feedback - make any required changes

**Checkpoint**: Documentation complete, tests passing, ready for deployment

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3-6)**: All depend on Foundational phase completion
  - User Story 1 (P1): Can start after Foundational - No dependencies on other stories
  - User Story 2 (P2): Can start after Foundational - May integrate with US1 but is independently testable
  - User Story 3 (P2): Can start after Foundational - May integrate with US1/US2 but is independently testable
  - User Story 4 (P3): Can start after Foundational - Depends on US2 (baseline_type field), but is independently testable
- **Data Quality (Phase 7)**: Can start after Foundational - No dependencies on user stories
- **Temporary Baseline (Phase 8)**: Depends on US1 completion (extends historical baseline logic)
- **Visual Polish (Phase 9)**: Depends on US2 completion (visual styling based on baseline types)
- **Documentation (Phase 10)**: Depends on all desired user stories being complete

### User Story Dependencies

- **User Story 1 (P1)**: Can start after Foundational (Phase 2) - No dependencies on other stories - **MVP CANDIDATE**
- **User Story 2 (P2)**: Can start after Foundational (Phase 2) - Extends US1 but independently testable
- **User Story 3 (P2)**: Can start after Foundational (Phase 2) - Orthogonal to US1/US2, independently testable
- **User Story 4 (P3)**: Depends on US2 (uses baseline_type field) - Enhancement, not critical

### Within Each User Story

- Tests MUST be written and FAIL before implementation (TDD)
- Helper functions before main implementation
- Backend changes before frontend changes
- Core implementation before integration
- Story complete before moving to next priority

### Parallel Opportunities

- **Phase 1 (Setup)**: All T001-T004 can run in parallel
- **Phase 2 (Foundational)**: T007, T008 can run in parallel (different files)
- **User Story 1 Tests**: T011-T015 can run in parallel (independent test files)
- **User Story 1 Implementation**: T016-T020 are sequential (same file), but T022-T024 can run in parallel with backend tests
- **User Story 2 Tests**: T026-T030 can run in parallel
- **User Story 2 Implementation**: T031-T032 can run in parallel (constants definition)
- **User Story 3 Tests**: T043-T046 can run in parallel
- **User Story 4 Tests**: T055-T057 can run in parallel
- **Phase 7 (Validation)**: T065-T067, T071-T072 can run in parallel (different test files)
- **Phase 10 (Documentation)**: T087-T090, T095 can run in parallel

---

## Parallel Example: User Story 1

```bash
# Launch all tests for User Story 1 together (TDD - write first):
Task: "Unit test test_null_handling() in tests/test_baseline_service.py"
Task: "Unit test test_historical_baseline_query() in tests/test_baseline_service.py"
Task: "Unit test test_fallback_mechanism() in tests/test_baseline_service.py"
Task: "API integration test test_baseline_api_null_response() in tests/test_api_endpoints.py"
Task: "API integration test test_baseline_api_valid_response() in tests/test_api_endpoints.py"

# After tests written and failing, implement backend changes sequentially:
Task: "Modify fetch_baseline_stats() - change default return to null"
Task: "Add data_available field to baseline response"
Task: "Add reason and message fields for null cases"
Task: "Implement fallback query to batch_kpi_summary"
Task: "Add batch_count field to response"
Task: "Update /api/kpi/trend route to include new fields"

# Then launch frontend changes in parallel with test verification:
Task: "Modify updateTrendChart() - add null check"
Task: "Add conditional baseline series rendering"
Task: "Add console.info() log for unavailable baseline"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

**🎯 Minimum Viable Product - Fix Zero Baseline Bug**

1. Complete Phase 1: Setup (~15 minutes)
2. Complete Phase 2: Foundational (~1 hour - create modules, constants)
3. Complete Phase 3: User Story 1 (~3-4 hours - TDD tests + implementation)
4. **STOP and VALIDATE**: Test User Story 1 independently
   - Load KPI trend chart for known entity → verify non-zero baseline
   - Load KPI trend chart for nonexistent entity → verify trend-only mode
   - Check API response includes new fields (data_available, reason, message)
5. Deploy/demo MVP if ready

**Estimated MVP Time**: 4-6 hours (emergency fix timeframe)

### Incremental Delivery

1. **Phase 1+2: Foundation** (~1.5 hours) → Environment + modules ready
2. **Phase 3: User Story 1** (~3-4 hours) → Test independently → Deploy/Demo (MVP! Core issue fixed)
3. **Phase 4: User Story 2** (~4-5 hours) → Test independently → Deploy/Demo (Visual differentiation added)
4. **Phase 5: User Story 3** (~3-4 hours) → Test independently → Deploy/Demo (Validation added)
5. **Phase 6: User Story 4** (~2-3 hours) → Test independently → Deploy/Demo (Tooltips added)
6. **Phase 7-9: Polish** (~4-5 hours) → Data quality, edge cases, visual polish
7. **Phase 10: Documentation** (~2 hours) → Final review, deploy

**Total Estimated Time**: 20-26 hours (2-3 days for complete implementation)

### Parallel Team Strategy

With 3 developers after Foundational phase complete:

1. **Team completes Setup + Foundational together** (~1.5 hours)
2. Once Foundational is done:
   - **Developer A**: User Story 1 (P1 - MVP) → ~4 hours
   - **Developer B**: User Story 2 (P2 - Visual diff) → ~5 hours
   - **Developer C**: User Story 3 (P2 - Validation) → ~4 hours
3. Developer A (finishes first) → User Story 4 (P3) → ~3 hours
4. Team regroups → Phase 7-9 (Polish) → ~5 hours
5. Final → Phase 10 (Documentation) → ~2 hours

**Total Team Time**: ~10-12 hours with 3 developers (1.5 days)

---

## Notes

- [P] tasks = different files, no dependencies → can run in parallel
- [Story] label maps task to specific user story (US1, US2, US3, US4) for traceability
- Each user story is independently completable and testable
- TDD approach: Write tests first, verify they fail, then implement to make them pass
- Commit after each task or logical group
- Stop at checkpoints to validate story independently before proceeding
- **Constitution compliance**: Test-First (Principle III) enforced - all tests written before implementation
- **File change summary** (from plan.md):
  - 2 primary changes: `api/services/baseline_service.py`, `web/monitoring/kpi_trend.html`
  - 1 new module: `api/services/baseline_validator.py`
  - 3 new test files: `tests/test_baseline_service.py`, `tests/test_baseline_validator.py`, `tests/test_validators.py`
  - Updates to: `api/utils/validators.py`, `api/utils/kpi_matrix.py`, `tests/test_api_endpoints.py`, `tests/test_frontend_functionality.py`
- Avoid: vague tasks, same-file conflicts, cross-story dependencies that break independence

**Status**: Task generation complete. Ready for implementation via `/speckit.implement`.
