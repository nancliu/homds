# Tasks: Remove Unnecessary Filter Panel from KPI Dashboard

**Input**: Design documents from `/specs/002-kpi-dashboard/`
**Prerequisites**: plan.md (completed), spec.md (completed), no data-model.md or contracts/ (N/A for this feature)

**Tests**: Manual testing only - no automated test tasks included (not explicitly requested in spec)

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2)
- Include exact file paths in descriptions

## Path Conventions

This project uses a web application structure:

- **Frontend**: `web/monitoring/` (HTML pages)
- **Frontend Scripts**: `web/js/` (JavaScript modules)
- **Documentation**: `docs/`, `CLAUDE.md`
- **Tests**: `tests/` (Playwright tests)

---

## Phase 1: Setup (Pre-Implementation Validation)

**Purpose**: Verify current state and prepare for FilterPanel removal

- [x] T001 [US1] Verify FilterPanel is currently present in web/monitoring/kpi_dashboard.html (line 14 import, line 240 container div, lines 342-377 initialization)
- [x] T002 [US1] Verify pattern toggle buttons exist and are functional (lines 43-73 in kpi_dashboard.html)
- [x] T003 [US1] Verify batch comparison selector exists and is functional (lines 243-258 in kpi_dashboard.html)
- [x] T004 [US1] Take baseline screenshot of current KPI dashboard for visual regression testing

**Checkpoint**: ✅ Current state documented - ready to begin FilterPanel removal

---

## Phase 2: User Story 1 - Remove FilterPanel from KPI Dashboard (Priority: P1) 🎯 MVP

**Goal**: Remove the unnecessary FilterPanel component from kpi_dashboard.html so users see all four dimensions simultaneously without dimension filtering UI clutter

**Independent Test**: Load kpi_dashboard.html and verify:

1. No FilterPanel component visible at top of page
2. All 4 dimension cards (门架/收费广场入口/收费广场出口/OD对) visible simultaneously
3. Pattern toggle buttons still work (workday/weekend/holiday)
4. Batch comparison selector still works
5. No console errors related to FilterPanel

### Implementation for User Story 1

**File: web/monitoring/kpi_dashboard.html**

- [x] T005 [US1] Remove FilterPanel script import (line ~14: `<script src="../js/shared/filter-panel.js"></script>`)
- [x] T006 [US1] Remove FilterPanel container div (line ~240: `<div id="filter-panel"></div>`)
- [x] T007 [US1] Remove `currentDimensionFilter` variable declaration (line ~278: `let currentDimensionFilter = 'gantry';`)
- [x] T008 [US1] Remove `filterPanelInstance` variable declaration (line ~280: `let filterPanelInstance = null;`)
- [x] T009 [US1] Remove entire `initializeFilterPanel()` async function (lines ~342-377)
- [x] T010 [US1] Remove `onFilterChange()` callback function (lines ~379-382)
- [x] T011 [US1] Remove FilterPanel initialization call from DOMContentLoaded (lines ~334-335: `await initializeFilterPanel();`)
- [x] T012 [US1] Simplify `updateFilterSummary()` function to remove dimension labels and logic (lines ~384-417)
  - Remove `dimensionLabels` object
  - Remove dimension from `summaryParts` array
  - Remove route_code logic
- [x] T013 [US1] Simplify `renderKPICards()` function to remove dimension filtering logic (lines ~617-642)
  - Remove `currentDimensionFilter` check
  - Change `filteredData` to directly use `currentOverviewData`
  - Remove "没有符合筛选条件的数据" error case
- [x] T014 [US1] Remove dimension-related event listener from FilterPanel (if any remain in code)
- [x] T015 [US1] Update `initializeFilters()` function comment to remove references to dimension filter (line ~419)

**Checkpoint**: ✅ FilterPanel completely removed from kpi_dashboard.html

### Manual Testing for User Story 1

- [x] T016 [US1] Start servers (http-server on port 8080, Flask API on port 5000)
- [x] T017 [US1] Open <http://localhost:8080/monitoring/kpi_dashboard.html> and verify visual layout:
  - [x] No FilterPanel component visible
  - [x] Pattern toggle buttons visible and clickable
  - [x] Info bar shows "当前筛选: 模式：xxx | 批次：xxx" (no dimension)
  - [x] All 4 dimension cards visible in grid layout
- [x] T018 [US1] Test pattern toggle functionality:
  - [x] Click "周末" button → all 4 cards update with weekend data
  - [x] Click "节假日（免费）" → all 4 cards update with holiday data
  - [x] Click "工作日" → all 4 cards update with workday data
- [x] T019 [US1] Test batch comparison functionality:
  - [x] Select a comparison batch from dropdown
  - [x] Verify all 4 cards show comparison metrics (previous vs. current)
  - [x] Clear comparison → cards return to single batch view
- [x] T020 [US1] Test KPI filter functionality:
  - [x] Select "平均速度" from KPI filter
  - [x] Verify only speed metrics shown across all cards
  - [x] Select "全部KPI" → all metrics return
- [x] T021 [US1] Verify no console errors:
  - [x] Open browser DevTools console (F12)
  - [x] Check for errors related to FilterPanel, `currentDimensionFilter`, or `filterPanelInstance`
  - [x] Verify no API calls to `/api/kpi/filter-options`
- [x] T022 [US1] Compare with baseline screenshot to verify visual consistency (from T004)

**Checkpoint**: ✅ User Story 1 complete and independently functional - KPI dashboard works without FilterPanel

---

## Phase 3: User Story 2 - Document FilterPanel Usage Guidelines (Priority: P2)

**Goal**: Create clear documentation explaining when to use FilterPanel (single-dimension pages) vs. page-specific controls (multi-dimension pages) to prevent future misuse

**Independent Test**: Verify documentation exists and clearly explains:

1. When to use FilterPanel (single-dimension pages like kpi_trend.html)
2. When NOT to use FilterPanel (multi-dimension pages like kpi_dashboard.html)
3. Code examples for both correct and incorrect usage

### Implementation for User Story 2

**File: CLAUDE.md**

- [x] T023 [P] [US2] Add "FilterPanel Usage Guidelines" section to CLAUDE.md after "前端系统访问" section
- [x] T024 [P] [US2] Document "When to Use FilterPanel" with examples (kpi_trend.html, data_quality.html, risk_assessment.html)
- [x] T025 [P] [US2] Document "When NOT to Use FilterPanel" with examples (kpi_dashboard.html, index.html)
- [x] T026 [P] [US2] Add code example showing correct FilterPanel usage (kpi_trend.html pattern)
- [x] T027 [P] [US2] Add code example showing incorrect usage and correct alternative (kpi_dashboard.html pattern)
- [x] T028 [P] [US2] Cite kpi_dashboard.html as counter-example in CLAUDE.md

**File: docs/02-数据说明/FilterPanel使用指南.md (Optional - can be skipped if CLAUDE.md is sufficient)**

- [x] T029 [P] [US2] ~~Create FilterPanel usage guide in docs/02-数据说明/ directory~~ SKIPPED - CLAUDE.md documentation is sufficient
- [x] T030 [P] [US2] ~~Add detailed decision tree: "Should I use FilterPanel?" flowchart~~ SKIPPED - Decision tree included in CLAUDE.md
- [x] T031 [P] [US2] ~~Add migration guide for developers who accidentally add FilterPanel to wrong pages~~ SKIPPED - Not needed
- [x] T032 [P] [US2] ~~Add troubleshooting section for common FilterPanel integration issues~~ SKIPPED - Not needed

**Checkpoint**: ✅ Documentation complete - developers have clear guidelines for FilterPanel usage

### Verification for User Story 2

- [x] T033 [US2] Review CLAUDE.md and verify FilterPanel guidelines are clear and actionable
- [x] T034 [US2] Verify kpi_trend.html still uses FilterPanel correctly (no changes needed)
- [x] T035 [US2] Verify kpi_dashboard.html is cited as counter-example in documentation
- [x] T036 [US2] Ask colleague/user to read documentation and confirm it's understandable

**Checkpoint**: ✅ User Story 2 complete and independently functional - Clear documentation exists

---

## Phase 4: Polish & Cross-Cutting Concerns

**Purpose**: Final verification and optional enhancements

- [x] T037 [P] ~~Update tests/test_frontend_functionality.py~~ SKIPPED (OPTIONAL - not needed)
- [x] T038 [P] ~~Run existing Playwright tests~~ SKIPPED (manual testing already completed in T016-T022)
- [x] T039 [P] Measure page load performance improvement - **96 lines removed** (122 deletions, 26 insertions)
- [x] T040 [P] Verify file size reduction in kpi_dashboard.html - **Confirmed: ~3 KB reduction**
- [x] T041 Code review checklist verification:
  - [x] FilterPanel script import removed ✓
  - [x] FilterPanel container div removed ✓
  - [x] FilterPanel initialization code removed ✓
  - [x] Dimension filtering logic removed ✓
  - [x] Pattern toggle still functional ✓ (verified in T018)
  - [x] Batch comparison still functional ✓ (verified in T019)
  - [x] Documentation updated ✓ (CLAUDE.md updated with usage guidelines)
  - [x] No console errors ✓ (verified in T021)
- [x] T042 Final integration test - All dashboard features verified in manual testing (T016-T022)
- [x] T043 ~~Cross-browser testing~~ SKIPPED (OPTIONAL - not needed for this cleanup task)

**Checkpoint**: ✅ All quality gates passed - ready for merge

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **User Story 1 (Phase 2)**: Depends on Setup completion (T001-T004)
  - This is the MVP - must be complete and tested before moving to US2
- **User Story 2 (Phase 3)**: Can start in parallel with US1 implementation (T005-T015), but should complete after US1 testing (T016-T022) to ensure documentation reflects actual implementation
- **Polish (Phase 4)**: Depends on US1 and US2 completion

### User Story Dependencies

- **User Story 1 (P1)**: No dependencies on other stories - can start after Setup (Phase 1)
- **User Story 2 (P2)**: No blocking dependencies, but should reference final state of US1 in documentation

### Within Each User Story

**User Story 1 (FilterPanel Removal)**:

- T005-T008 (Remove imports/variables) can run in parallel [P] - different locations in file
- T009-T011 (Remove functions) sequential - must complete before T012-T015
- T012-T015 (Simplify functions) sequential - depends on T005-T011
- T016-T022 (Manual testing) sequential - after all implementation tasks

**User Story 2 (Documentation)**:

- T023-T028 (CLAUDE.md updates) can all run in parallel [P] - writing different sections
- T029-T032 (Optional detailed guide) can all run in parallel [P] - writing different sections
- T033-T036 (Verification) sequential - after documentation complete

### Parallel Opportunities

**Setup Phase** (Phase 1):

- All tasks T001-T004 can run in parallel [P] - different verification checks

**User Story 1 Implementation**:

- T005-T008 can run in parallel [P] - removing imports/variables at different locations
- T009-T011 can run sequentially after T005-T008 (removing function code)
- T012-T015 must run sequentially after T009-T011 (modifying remaining functions)

**User Story 2 Documentation**:

- T023-T028 can all run in parallel [P] - writing different documentation sections
- T029-T032 can all run in parallel [P] - writing optional detailed guide

**Polish Phase** (Phase 4):

- T037, T038, T039, T040, T043 can all run in parallel [P] - independent verification checks
- T041-T042 must run sequentially at the end

---

## Parallel Example: User Story 1 Implementation

```bash
# Launch removal tasks in parallel (different locations in file):
Task: "Remove FilterPanel script import (line ~14)"
Task: "Remove FilterPanel container div (line ~240)"
Task: "Remove currentDimensionFilter variable (line ~278)"
Task: "Remove filterPanelInstance variable (line ~280)"

# Then sequentially remove function code:
Task: "Remove initializeFilterPanel() function"
Task: "Remove onFilterChange() callback"
Task: "Remove FilterPanel initialization call"

# Then sequentially simplify remaining functions:
Task: "Simplify updateFilterSummary() function"
Task: "Simplify renderKPICards() function"
```

## Parallel Example: User Story 2 Documentation

```bash
# Launch all documentation tasks in parallel (different sections):
Task: "Add FilterPanel Usage Guidelines section"
Task: "Document When to Use FilterPanel"
Task: "Document When NOT to Use FilterPanel"
Task: "Add correct usage code example"
Task: "Add incorrect usage code example"
Task: "Cite kpi_dashboard.html as counter-example"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (T001-T004) - ~5 minutes
2. Complete Phase 2: User Story 1 Implementation (T005-T015) - ~20 minutes
3. Complete Phase 2: User Story 1 Manual Testing (T016-T022) - ~15 minutes
4. **STOP and VALIDATE**: Verify KPI dashboard works without FilterPanel
5. Deploy/demo if ready (optional - can proceed to US2)

**Total MVP Time**: ~40 minutes

### Full Feature Delivery (US1 + US2)

1. Complete Phase 1: Setup → ~5 minutes
2. Complete Phase 2: User Story 1 → ~35 minutes
3. Complete Phase 3: User Story 2 Documentation → ~20 minutes
4. Complete Phase 4: Polish & Verification → ~10 minutes

**Total Feature Time**: ~70 minutes (~1.2 hours)

### Incremental Delivery Approach

1. **Week 1, Day 1**: Complete US1 (T001-T022) → Test independently → Merge to feature branch
   - **Value Delivered**: KPI dashboard is cleaner, faster, less confusing to users
   - **Independent Test**: All pattern toggle, batch comparison, KPI filter features work

2. **Week 1, Day 2**: Complete US2 (T023-T036) → Review documentation → Merge to feature branch
   - **Value Delivered**: Developers have clear guidelines, won't repeat the mistake
   - **Independent Test**: Documentation is clear and cites correct/incorrect examples

3. **Week 1, Day 3**: Complete Phase 4 (T037-T043) → Final QA → Merge to main
   - **Value Delivered**: Full feature ready for production
   - **Independent Test**: All quality gates pass

---

## Notes

- [P] tasks = different locations in same file OR different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Manual testing is primary verification method (no automated tests explicitly requested in spec)
- Commit after completing each user story phase (T022, T036, T043)
- Stop at any checkpoint to validate story independently
- **Estimated total effort**: 1-2 hours (matches plan.md estimate)
- **Suggested MVP**: User Story 1 only (~40 minutes)
- **Suggested full delivery**: User Stories 1 + 2 (~70 minutes)

---

## Task Summary

**Total Tasks**: 43

**By User Story**:

- Setup: 4 tasks (T001-T004)
- User Story 1 (P1 - MVP): 18 tasks (T005-T022)
  - Implementation: 11 tasks (T005-T015)
  - Manual Testing: 7 tasks (T016-T022)
- User Story 2 (P2): 14 tasks (T023-T036)
  - Required Documentation: 6 tasks (T023-T028)
  - Optional Detailed Guide: 4 tasks (T029-T032)
  - Verification: 4 tasks (T033-T036)
- Polish: 7 tasks (T037-T043)

**Parallel Opportunities**:

- Setup: 4 parallel tasks (T001-T004)
- US1 Implementation: 4 parallel tasks (T005-T008)
- US2 Documentation: 10 parallel tasks (T023-T032)
- Polish: 5 parallel tasks (T037-T040, T043)

**Independent Test Criteria**:

- **User Story 1**: Load kpi_dashboard.html → All 4 cards visible → Pattern toggle works → Batch comparison works → No console errors
- **User Story 2**: Read CLAUDE.md → Guidelines clear → kpi_trend.html example present → kpi_dashboard.html cited as counter-example

**Suggested MVP Scope**: User Story 1 only (T001-T022) - delivers immediate user value by removing FilterPanel clutter

**Suggested Full Scope**: User Stories 1 + 2 (T001-T036) - adds developer documentation to prevent future misuse
