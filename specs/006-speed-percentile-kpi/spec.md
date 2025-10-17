# Feature Specification: Speed Percentile KPI Enhancement

**Feature Branch**: `006-speed-percentile-kpi`
**Created**: 2025-10-17
**Status**: Draft
**Input**: User description: "Speed Percentile KPI Enhancement: Add speed_p50 and speed_p85 columns to highway.batch_kpi_summary table with historical backfill for 16 batches"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - View Speed Distribution Metrics in KPI Dashboard (Priority: P1)

Highway operations analysts need to view median speed (P50) and 85th percentile speed (P85) alongside existing speed metrics to understand speed distribution patterns and identify operational anomalies at gantry locations across historical batches.

**Why this priority**: This is the core value delivery - providing speed distribution visibility that was previously missing. The P50 (median) and P85 (near-peak) speeds are industry-standard metrics for traffic analysis and roadway design, complementing the existing average speed metric.

**Independent Test**: Can be fully tested by querying the KPI dashboard for gantry dimension data and verifying that speed_p50 and speed_p85 values are displayed for all 16 historical batches (2025-W24 to 2025-W39), delivering immediate analytical value.

**Acceptance Scenarios**:

1. **Given** a gantry entity with sufficient speed coverage in batch 20250915_20250921, **When** analyst views KPI dashboard for this gantry, **Then** speed_p50 and speed_p85 values are displayed alongside speed_mean and free_flow_speed
2. **Given** a gantry entity with less than 50% speed coverage in a batch, **When** analyst views KPI metrics, **Then** speed_p50 and speed_p85 are shown as NULL (not zero)
3. **Given** an OD dimension entity is selected, **When** analyst requests speed percentile metrics, **Then** system returns incompatible_dimension error since speed metrics only apply to gantry dimension

---

### User Story 2 - Compare Speed Percentiles Across Historical Batches (Priority: P2)

Analysts need to view speed percentile trends across all 16 historical batches to identify temporal patterns, seasonal variations, and potential speed-related operational issues over the 16-week period.

**Why this priority**: Historical comparison provides context for current measurements and enables trend analysis. This builds upon P1 by adding temporal analysis capabilities.

**Independent Test**: Can be tested by generating a trend chart for a single gantry across all 16 batches and verifying that speed_p50 and speed_p85 trend lines are complete and match recalculated values from raw data.

**Acceptance Scenarios**:

1. **Given** all 16 historical batches have been backfilled with speed percentile data, **When** analyst requests batch trend comparison for gantry G000551002000110010, **Then** system displays complete P50 and P85 trend lines from 2025-W24 to 2025-W39
2. **Given** historical baseline data exists for a gantry, **When** analyst views speed_p85 trend, **Then** baseline reference line is shown for comparison using historical_mean strategy
3. **Given** speed percentile values violate range checks (outside 10-150 km/h), **When** data validation runs, **Then** anomalous values are flagged in data quality reports

---

### User Story 3 - Utilize Speed Percentiles in KPI Grouping View (Priority: P3)

Analysts need to view speed_p50 and speed_p85 within the "Speed Group" KPI grouping view alongside free_flow_speed, speed_std, and speed_volatility_index to understand comprehensive speed behavior patterns.

**Why this priority**: This enhances the existing KPI grouping feature (v0.8.1) but is lower priority since the core speed percentile data viewing (P1) and trending (P2) provide the essential value. This adds convenience through grouped visualization.

**Independent Test**: Can be tested by navigating to kpi_group_view.html with group_id=speed and verifying that all 5 speed metrics (including the new P50/P85) render correctly in a multi-series chart for gantry entities.

**Acceptance Scenarios**:

1. **Given** speed_p50 and speed_p85 are added to the speed KPI group configuration, **When** analyst selects "Speed Group" view for a gantry, **Then** all 5 speed metrics (free_flow_speed, speed_std, speed_volatility_index, speed_p50, speed_p85) are displayed in the same chart
2. **Given** an analyst clicks on a speed_p50 or speed_p85 data point in KPI dashboard, **When** auto-jump to group view is triggered, **Then** user is redirected to kpi_group_view.html with speed group pre-selected
3. **Given** speed percentile data is missing for some hours in a batch, **When** grouped chart is rendered, **Then** gaps in trend lines are clearly visible without interpolation

---

### Edge Cases

- **Insufficient Speed Coverage**: What happens when a gantry has less than 30% speed data availability in a batch? System must return NULL for speed_p50/p85 rather than calculating from sparse data.
- **Non-Gantry Dimensions**: How does the system handle requests for speed percentiles on OD, tollsquare_on, or tollsquare_off dimensions? Must return dimension incompatibility error with clear user message.
- **Free Flow Speed Conflicts**: When speed_p85 (calculated from all conditions) differs significantly from free_flow_speed (P85 under low-flow conditions), how should analysts interpret this? Documentation must clarify that free_flow_speed represents uncongested conditions while speed_p85 reflects overall distribution including congestion.
- **Historical Batch Failures**: What happens if historical backfill fails for 1-2 batches out of 16? System must log specific batch failures and allow partial backfill without blocking the entire operation.
- **Hourly Aggregation Gaps**: When calculating P50/P85 across 24 hourly records for a pattern_type, if 5+ hours are missing speed data, should the batch-level percentile still be calculated? Assume yes if at least 50% of hours have valid data, otherwise return NULL.
- **Speed Outliers**: When raw speed data contains obvious outliers (e.g., 5 km/h or 180 km/h at a highway gantry), how should percentile calculation handle these? Apply existing baseline layer validation rules (10-150 km/h reasonable range) before aggregation.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: System MUST extend highway.batch_kpi_summary table schema to include two new columns: speed_p50 (NUMERIC(6,2)) and speed_p85 (NUMERIC(6,2))
- **FR-002**: System MUST update the batch KPI calculation function (sql/v0.8.0_kpi_system/02_functions/11_calculate_batch_kpi.sql) to compute PERCENTILE_CONT(0.50) and PERCENTILE_CONT(0.85) on speed values for gantry dimension entities
- **FR-003**: System MUST restrict speed percentile calculations to gantry dimension only, returning NULL for OD and tollsquare dimensions
- **FR-004**: System MUST backfill speed_p50 and speed_p85 values for all 16 existing historical batches (20250609_20250615 through 20250922_20250928) by re-running batch KPI calculation for gantry dimension
- **FR-005**: System MUST apply speed data validation rules (10-150 km/h reasonable range) to speed_p50 and speed_p85 values, flagging violations in data quality reports
- **FR-006**: System MUST return NULL (not zero or empty string) for speed percentile columns when speed data coverage is below 50% for a given entity-batch-pattern combination
- **FR-007**: API layer (api/utils/kpi_groups.py) MUST add speed_p50 and speed_p85 to the "Speed Group" configuration for KPI grouping view
- **FR-008**: Frontend KPI dashboard MUST display speed_p50 and speed_p85 values in gantry dimension cards alongside existing speed metrics (speed_mean, speed_std, free_flow_speed)
- **FR-009**: System MUST calculate baseline values for speed_p50 and speed_p85 using the "historical_mean" strategy (averaging across available historical batches, minimum 3 batches required for baseline)
- **FR-010**: System MUST validate that speed_p50 ≤ speed_p85 ≤ free_flow_speed (or all three are NULL) during batch calculation, logging violations as data quality warnings
- **FR-011**: System MUST update historical_baseline table to include speed_p50 and speed_p85 snapshots for each batch-dimension-entity-pattern combination where gantry dimension is involved

### Key Entities

- **batch_kpi_summary Record**: Represents aggregated KPI metrics for a specific entity (gantry/OD/tollsquare) in a particular batch and pattern_type. Key attributes: batch_id, dimension, entity_id, pattern_type, existing speed fields (speed_mean, speed_std, free_flow_speed), new speed_p50/p85 fields.
- **Speed Percentile (P50/P85)**: Statistical measures representing the 50th percentile (median) and 85th percentile of speed values aggregated across hourly observations within a batch-pattern combination. Relationships: derived from baseline.baseflow_pattern_gantry raw data, used in KPI grouping analysis, compared against free_flow_speed.
- **Gantry Entity**: Physical highway gantry location where speed measurements are collected. Constraint: only dimension type where speed percentile calculations are applicable (246 gantries in system).
- **Historical Baseline**: Time-series snapshot of KPI values across batches, enabling trend analysis and baseline comparisons. Relationship: must be synchronized when batch_kpi_summary is updated with new speed percentile columns.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Analysts can view median speed (P50) and 85th percentile speed (P85) for all gantry entities across all 16 historical batches within 2 seconds of loading the KPI dashboard
- **SC-002**: System successfully backfills speed percentile data for at least 95% of gantry-batch-pattern combinations in the historical dataset (approximately 15,744 expected records: 246 gantries × 16 batches × 4 pattern_types)
- **SC-003**: Speed percentile calculations return NULL (not zero) in 100% of cases where speed data coverage is below 50%, ensuring data quality transparency
- **SC-004**: Speed Group KPI view displays all 5 speed metrics (including new P50/P85) in a single comparative chart, enabling analysts to assess speed distribution patterns in under 30 seconds
- **SC-005**: Data validation identifies and flags at least 99% of speed percentile values that violate reasonable range constraints (10-150 km/h) or internal consistency rules (P50 ≤ P85 ≤ FreeFlowSpeed)
- **SC-006**: Batch KPI calculation processing time increases by no more than 15% compared to v0.8.0 baseline when computing additional percentile metrics

## Assumptions

1. **Data Availability**: Assumes that the underlying baseline.baseflow_pattern_gantry table contains sufficient raw speed data (avg_speed field) for the 16 historical batches with 98.23% coverage as documented in v0.7.5
2. **Coverage Threshold**: Assumes 50% speed data coverage as the minimum threshold for calculating valid percentiles, consistent with existing system quality standards
3. **Percentile Calculation Method**: Assumes PERCENTILE_CONT (continuous interpolation) is appropriate rather than PERCENTILE_DISC (discrete selection), following existing free_flow_speed calculation methodology
4. **Baseline Strategy**: Assumes "historical_mean" baseline strategy (averaging across batches) is suitable for speed percentiles, similar to other speed-related KPIs, rather than requiring an "ideal_value" approach
5. **Dimension Exclusivity**: Assumes speed percentile metrics are exclusively meaningful for gantry dimension, not for OD or tollsquare dimensions, based on the nature of speed measurement at point locations
6. **Backfill Scope**: Assumes historical backfill is limited to the 16 documented batches (2025-W24 to 2025-W39) and does not include future batch generation modifications
7. **UI Integration**: Assumes existing KPI dashboard and grouping view frontend components can accommodate additional speed metrics without major architectural changes
8. **Performance Impact**: Assumes that adding two PERCENTILE_CONT calculations per gantry-batch aggregation will not cause unacceptable performance degradation (targeting <15% increase in batch processing time)

## Out of Scope

- Calculation of other speed percentiles (P95, P99) beyond P50 and P85
- Extending speed percentile calculations to non-gantry dimensions (OD, tollsquare)
- Real-time speed percentile updates (limited to batch calculation cycle)
- Speed distribution histograms or visualizations beyond trend lines
- Predictive modeling or forecasting based on speed percentiles
- Mobile or offline access to speed percentile data
- Export of speed percentile data to external formats (CSV, Excel)
- Integration with external traffic management systems
- Automated alerting based on speed percentile thresholds
