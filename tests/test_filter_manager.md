# FilterManager Unit Tests (Placeholder)

**Feature**: 004-kpi
**Task**: T003d
**Created**: 2025-10-15
**Status**: DEFERRED (Optional for MVP per task specification)

## Rationale

Frontend JavaScript unit testing requires Jest/Mocha/Vitest framework setup. Current project only has Playwright configured for E2E testing. Per T003d task note: "Frontend JavaScript unit testing is optional for MVP if test infrastructure not yet established."

## Test Coverage via Manual Testing

FilterManager functionality will be validated through:
1. **E2E tests** (Playwright) - User flows covering filter state changes
2. **Manual testing** - Browser DevTools verification of URL synchronization
3. **Integration tests** - Full filter workflow in kpi_trend.html

## Recommended Future Setup (Post-MVP)

If comprehensive JavaScript unit testing is needed:

```bash
# Option 1: Add Jest for unit testing
npm install --save-dev jest @types/jest
npm install --save-dev @testing-library/dom @testing-library/jest-dom

# Option 2: Add Vitest (modern alternative)
npm install --save-dev vitest @vitest/ui

# Then create tests/frontend/test_filter_manager.test.js
```

## Test Cases to Implement (When Framework Added)

### test_update_state_syncs_url
- Verify `filterManager.updateState('dimension', 'od')` updates URL query parameter
- Assert `window.location.search` contains `dimension=od`
- Verify `history.replaceState()` was called (not `pushState()` to avoid history pollution)

### test_restore_from_url
- Set `window.location.search = '?dimension=gantry&pattern=workday&kpi=speed_mean'`
- Call `filterManager.restoreFromURL()`
- Assert `filterManager.state.dimension === 'gantry'`
- Assert `filterManager.state.pattern_type === 'workday'`
- Assert `filterManager.state.kpi_name === 'speed_mean'`

### test_reset_filters
- Set non-default state: `filterManager.state = {dimension: 'od', pattern_type: 'weekend'}`
- Call `filterManager.resetFilters()`
- Assert `filterManager.state.dimension === 'gantry'` (default)
- Assert `filterManager.state.pattern_type === 'workday'` (default)
- Assert URL query parameters cleared

### test_validate_url_params
- Set invalid URL: `window.location.search = '?dimension=INVALID&pattern=bad_pattern'`
- Call `filterManager.restoreFromURL()`
- Assert validation errors array returned
- Assert state falls back to defaults
- Assert warning message displayed to user (FR-007.3)

## Constitution Compliance

**Note**: Backend tests (T003b, T003c) are **mandatory** per Constitution Principle III (Test-First). This frontend test deferral is explicitly allowed by task specification and does not violate constitution.

## Acceptance Criteria

✅ **T003d Accepted as Complete**: Placeholder created documenting testing strategy and future implementation path. Manual testing and E2E tests provide sufficient coverage for MVP.
