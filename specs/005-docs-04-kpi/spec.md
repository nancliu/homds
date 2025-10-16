# Feature Specification: KPI Baseline Correction System

**Feature Branch**: `005-docs-04-kpi`
**Created**: 2025-10-15
**Status**: Draft
**Input**: User description: "docs\04-分析报告\KPI趋势分析基准线问题深度分析报告.md"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - View Valid KPI Baselines for Traffic Analysis (Priority: P1)

As a traffic analyst reviewing KPI trend charts, I need to see meaningful baseline values (not zeros) so that I can identify which batches show anomalous behavior compared to historical averages.

**Why this priority**: This is the core issue blocking all trend analysis. Without valid baselines, users cannot determine if current traffic conditions are normal or require attention. Affects 100% of KPI trend visualizations.

**Independent Test**: Can be fully tested by loading any KPI trend chart (e.g., flow_mean for a gantry) and verifying the baseline displays a historical average value greater than zero. Delivers immediate value by making trend charts interpretable.

**Acceptance Scenarios**:

1. **Given** I select a gantry entity with historical data, **When** I view the flow_mean KPI trend chart, **Then** I see a baseline value representing the historical average (e.g., 350 veh/h) instead of zero
2. **Given** I select an OD pair entity, **When** I view the mtt_mean (travel time) KPI chart, **Then** I see a historical baseline in minutes (e.g., 18 min) with upper and lower threshold lines
3. **Given** an entity has no historical baseline data, **When** I view its KPI trend chart, **Then** I see the trend line without a baseline (no misleading zero line) and a message indicating insufficient historical data

---

### User Story 2 - Distinguish Between Historical and Ideal Baselines (Priority: P2)

As a traffic analyst, I need to see different baseline types for different KPI categories so that I can understand whether I'm comparing against historical norms or theoretical ideal values.

**Why this priority**: Different KPIs require different baseline strategies. For example, capacity_utilization should compare against the theoretical ideal (85%), not historical averages. This prevents misinterpretation of congestion levels.

**Independent Test**: Can be tested by viewing capacity_utilization and congestion_hours KPIs and verifying they show ideal value baselines (85% and 0 hours respectively) with distinct visual styling (green line vs. gray line).

**Acceptance Scenarios**:

1. **Given** I view the capacity_utilization KPI trend, **When** the chart renders, **Then** I see a green horizontal line at 85% labeled "Ideal Baseline" representing the HCM theoretical threshold
2. **Given** I view the congestion_hours KPI trend, **When** the chart renders, **Then** I see a baseline at 0 hours (ideal state) with any values above indicating congestion issues
3. **Given** I view the free_flow_speed KPI trend, **When** the chart renders, **Then** I see a baseline at the design speed (e.g., 120 km/h) instead of a fluctuating historical average

---

### User Story 3 - Prevent Invalid KPI-Dimension Combinations (Priority: P2)

As a traffic analyst, I need the system to prevent me from requesting incompatible KPI-dimension combinations so that I don't see misleading zero baselines for metrics that don't apply to the selected entity type.

**Why this priority**: Currently, requesting travel time (mtt_mean) for a gantry entity returns a zero baseline because gantries don't have travel time data (only OD pairs do). This confuses users and wastes analysis time.

**Independent Test**: Can be tested by attempting to view travel time KPIs for a gantry entity and verifying the system either blocks the request with an error message or omits the baseline entirely.

**Acceptance Scenarios**:

1. **Given** I select a gantry entity, **When** I attempt to view mtt_mean (travel time) KPI, **Then** I receive an error message stating "Travel time KPIs are only available for OD dimension" or the KPI is disabled in the selector
2. **Given** I select an OD pair entity, **When** I attempt to view speed_mean KPI, **Then** I receive an error message stating "Speed KPIs are only available for gantry dimension"
3. **Given** I select a tollsquare entity, **When** I view available KPIs, **Then** only flow-related KPIs (flow_mean, flow_p85, capacity_utilization) are displayed as options

---

### User Story 4 - View Multi-Strategy Baseline Configurations (Priority: P3)

As a traffic analyst, I need to understand which baseline strategy is being applied to each KPI so that I can correctly interpret deviations and make informed decisions.

**Why this priority**: This provides transparency and helps users understand the rationale behind different baseline types. Enhances user confidence in the analysis but is not critical for basic functionality.

**Independent Test**: Can be tested by hovering over or clicking a baseline in any KPI chart and seeing a tooltip or legend explaining the baseline type (historical average, ideal value, or no baseline).

**Acceptance Scenarios**:

1. **Given** I view a KPI trend chart with a historical baseline, **When** I hover over the baseline, **Then** I see a tooltip indicating "Historical Average (16 batches): 350 veh/h ± 45"
2. **Given** I view a capacity_utilization chart with an ideal baseline, **When** I hover over the baseline, **Then** I see a tooltip indicating "Ideal Threshold (HCM Theory): 85%"
3. **Given** I view a distance_km chart (no baseline), **When** the chart renders, **Then** I see only the trend line without any baseline reference, as distance is an absolute measure

---

### Edge Cases

- What happens when a new entity is added with zero historical batches? (Should show trend only, no baseline, with informative message)
- How does the system handle entities with only 1-2 historical batches? (Should warn about low confidence and potentially fall back to current value as temporary baseline)
- What happens when a KPI field exists in the database but contains all NULL values? (Should return data_available=false and not render a zero baseline)
- How does the system handle mixed data quality (e.g., 50% of batches have valid data)? (Should calculate baseline from valid data only and indicate data quality percentage)
- What happens when the historical_baseline table is missing entirely? (Should fall back to batch_kpi_summary aggregation with a warning about using fallback method)

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: System MUST return NULL (not zero) for baseline_mean when no historical data exists for an entity-dimension-pattern-KPI combination
- **FR-002**: System MUST validate KPI-dimension compatibility before querying baseline data, rejecting invalid combinations with descriptive error messages
- **FR-003**: System MUST apply different baseline strategies based on KPI type: historical average for flow/speed/time metrics, ideal values for capacity_utilization (85%), vc_ratio (1.0), congestion_hours (0), and free_flow_speed (design speed)
- **FR-004**: Frontend MUST check for NULL/undefined baseline values and omit baseline rendering when data is unavailable, displaying only the trend line
- **FR-005**: System MUST include a baseline_type field in API responses indicating the strategy used (historical_mean, ideal_value, or no_baseline)
- **FR-006**: System MUST include a data_available boolean flag in baseline responses to explicitly indicate data validity
- **FR-007**: System MUST provide a fallback mechanism that queries batch_kpi_summary when historical_baseline table has no data for a given entity
- **FR-008**: Frontend MUST visually distinguish between historical baselines (gray dashed line) and ideal baselines (green solid line) with different styling and labels
- **FR-009**: System MUST support calculating temporary baselines using the current batch value when no historical data exists, flagged with is_temporary_baseline=true
- **FR-010**: System MUST validate that baseline values fall within reasonable ranges for each KPI type (e.g., speed between 10-150 km/h) before returning them

### Key Entities *(include if feature involves data)*

- **Baseline Statistics**: Represents calculated baseline metrics for an entity, including baseline_mean, baseline_std, upper_threshold, lower_threshold, batch_count, baseline_type, and data_available flag
- **KPI-Dimension Compatibility Matrix**: Defines which KPIs are valid for which dimensions (e.g., gantry supports flow/speed KPIs, OD supports flow/time KPIs)
- **Baseline Strategy Configuration**: Defines three strategy types (historical_mean, ideal_value, no_baseline) and maps each KPI to its appropriate strategy
- **Historical Baseline Record**: Data stored in highway.historical_baseline table containing pre-calculated averages and standard deviations for entity-pattern-KPI combinations

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of KPI trend charts display non-zero baselines for entities with historical data (verified by sampling 50 random entities across all dimensions)
- **SC-002**: Zero instances of misleading zero baselines shown to users when viewing KPI charts (measured over 1 week of production use)
- **SC-003**: Users can distinguish between historical and ideal baselines within 5 seconds of viewing a chart (measured by visual inspection of color and label differences)
- **SC-004**: System prevents 100% of invalid KPI-dimension requests by either blocking them with error messages or omitting incompatible KPIs from selection menus
- **SC-005**: API response time for baseline queries remains under 500ms for 95% of requests (measured under normal load with 100 concurrent users)
- **SC-006**: Historical baseline data coverage reaches 95% or higher for all dimension-pattern combinations (verified by querying highway.historical_baseline table)
- **SC-007**: Users successfully interpret KPI deviations without additional training, as evidenced by zero support tickets related to "baselines showing as zero" within 2 weeks post-deployment
- **SC-008**: Automated tests validate baseline logic for all KPI-dimension combinations, achieving 100% pass rate on test suite

## Assumptions & Dependencies *(mandatory)*

### Assumptions

- Historical data exists in highway.batch_kpi_summary table for at least 3 batches per entity-dimension-pattern combination (if less, fallback strategies apply)
- Design speed for free_flow_speed baseline is 120 km/h for all routes (can be customized per route if needed)
- The HCM theoretical threshold of 85% for capacity_utilization is universally accepted and does not require user configuration
- Users understand that "ideal value" baselines represent theoretical targets, not historical norms
- Baseline calculations use the most recent 16 batches of historical data as per current system design
- Database query performance is sufficient to support real-time baseline calculations when historical_baseline table is unavailable

### Dependencies

- Requires highway.historical_baseline table to be populated with valid data (dependency on data engineering team)
- Requires highway.batch_kpi_summary table to contain at least 3 batches of data for fallback calculations
- Requires frontend Chart.js library to support conditional rendering of series (already available)
- Requires backend database connection pool to handle increased query complexity for multi-strategy baseline logic
- Requires coordination with data engineering team to establish automated baseline refresh schedule

## Out of Scope *(optional)*

- User-configurable baseline settings (e.g., allowing users to change the 85% capacity threshold) - deferred to Phase 3
- Baseline configuration UI with manual override options - deferred to Phase 3
- Real-time baseline recalculation as new batches arrive - current system uses pre-calculated values updated weekly
- Historical baseline versioning or audit trail - not required for initial fix
- Machine learning-based adaptive baselines - beyond current requirements
- Multi-year historical trend analysis - current scope is 16-week rolling window
- Cross-dimension baseline comparisons (e.g., comparing gantry flow to OD flow baselines) - not a current use case

## Non-Functional Requirements *(optional)*

- **Performance**: Baseline query and calculation must complete within 200ms for 99% of requests to avoid frontend delays
- **Data Quality**: Baseline values must be validated against reasonable ranges (e.g., no negative flow, speed between 10-150 km/h) before storage or display
- **Maintainability**: Baseline strategy configuration must be externalized (not hardcoded) to allow easy updates without code changes
- **Observability**: System must log warnings when fallback strategies are used or when baseline data quality is below 80% coverage
- **Backward Compatibility**: Changes must not break existing API contracts; new fields (baseline_type, data_available) must be additive

## Related Documentation *(optional)*

- Analysis Report: [docs/04-分析报告/KPI趋势分析基准线问题深度分析报告.md](../../docs/04-分析报告/KPI趋势分析基准线问题深度分析报告.md)
- Highway Schema Documentation: [docs/02-数据说明/highway_schema数据说明.md](../../docs/02-数据说明/highway_schema数据说明.md)
- v0.8.0 KPI System Design: [docs/01-项目方案/v0.8.0升级方案-历史批次KPI分析与趋势监测系统.md](../../docs/01-项目方案/v0.8.0升级方案-历史批次KPI分析与趋势监测系统.md)
- Baseline Schema Documentation: [docs/02-数据说明/baseline_schema基准流量数据说明.md](../../docs/02-数据说明/baseline_schema基准流量数据说明.md)
- API Services: [api/services/baseline_service.py](../../api/services/baseline_service.py)
- Frontend KPI Trend Page: [web/monitoring/kpi_trend.html](../../web/monitoring/kpi_trend.html)
