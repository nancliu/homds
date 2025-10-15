/**
 * FilterManager - Multi-dimensional entity filter state management
 * FR-003: Centralized filter state with URL synchronization
 *
 * Features:
 * - Client-side filter state management
 * - URL parameter synchronization (FR-007)
 * - Change event notifications
 * - Cascading filter logic (FR-004)
 * - AbortController for race condition handling (SC-007)
 *
 * @author Claude Code
 * @date 2025-10-15
 */

class FilterManager {
    constructor(options = {}) {
        // FR-003.1: Initialize filter state
        this.state = {
            dimension: options.defaultDimension || 'gantry',
            pattern_type: options.defaultPattern || 'workday',
            kpi_name: options.defaultKPI || null,
            route_code: null,
            direction: null,
            od_type: null,
            entity_id: null
        };

        // FR-006: Change event handlers
        this.onChangeCallback = options.onChange || null;

        // SC-007: AbortController for canceling pending requests
        this.abortController = null;

        // KPI applicability matrix (FR-002.1)
        // Synchronized with backend api/utils/kpi_matrix.py
        this.kpiApplicabilityMatrix = {
            'gantry': [
                'speed_mean', 'speed_std', 'free_flow_speed', 'speed_volatility_index',
                'flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization', 'congestion_hours'
            ],
            'tollsquare_on': [
                'flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'
            ],
            'tollsquare_off': [
                'flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'
            ],
            'od': [
                'mtt_mean', 'mtt_std', 'tt50', 'tt85', 'tt95',
                'flow_mean', 'flow_p85', 'flow_p95', 'capacity_utilization'
            ]
        };

        // KPI display names (Chinese labels)
        this.kpiDisplayNames = {
            // Speed KPIs
            'speed_mean': '平均速度',
            'speed_std': '速度标准差',
            'free_flow_speed': '自由流速度',
            'speed_volatility_index': '速度波动指数',
            // Flow KPIs
            'flow_mean': '平均流量',
            'flow_p85': 'P85流量',
            'flow_p95': 'P95流量',
            'capacity_utilization': '容量利用率',
            'congestion_hours': '拥堵小时数',
            // Travel time KPIs
            'mtt_mean': '平均行程时间',
            'mtt_std': '行程时间标准差',
            'tt50': 'P50行程时间',
            'tt85': 'P85行程时间',
            'tt95': 'P95行程时间'
        };

        // FR-007.1: Initialize from URL parameters
        this.loadFromURL();
    }

    /**
     * FR-007.1: Load filter state from URL query parameters
     * Supports bookmarking and direct links
     */
    loadFromURL() {
        const url = new URL(window.location.href);
        const params = url.searchParams;

        // Load each filter parameter if present in URL
        if (params.has('dimension')) this.state.dimension = params.get('dimension');
        if (params.has('pattern_type')) this.state.pattern_type = params.get('pattern_type');
        if (params.has('kpi_name')) this.state.kpi_name = params.get('kpi_name');
        if (params.has('route_code')) this.state.route_code = params.get('route_code');
        if (params.has('direction')) this.state.direction = params.get('direction');
        if (params.has('od_type')) this.state.od_type = params.get('od_type');
        if (params.has('entity_id')) this.state.entity_id = params.get('entity_id');

        // FR-002.4: Validate KPI applicability after loading from URL
        if (this.state.kpi_name && !this.isKPIApplicable(this.state.kpi_name, this.state.dimension)) {
            console.warn(`KPI '${this.state.kpi_name}' not applicable to dimension '${this.state.dimension}'. Clearing KPI filter.`);
            this.state.kpi_name = null;
        }
    }

    /**
     * FR-007.4: Update URL without polluting browser history
     * Uses replaceState to avoid creating multiple history entries
     */
    syncToURL() {
        const url = new URL(window.location.href);
        const params = url.searchParams;

        // Update or remove parameters based on state
        Object.keys(this.state).forEach(key => {
            if (this.state[key]) {
                params.set(key, this.state[key]);
            } else {
                params.delete(key);
            }
        });

        // Update URL without creating history entry
        window.history.replaceState({}, '', url);
    }

    /**
     * FR-003.2: Update filter state and trigger change callback
     *
     * @param {string} key - Filter parameter name
     * @param {*} value - New value
     * @param {boolean} syncURL - Whether to update URL (default: true)
     */
    updateFilter(key, value, syncURL = true) {
        // FR-004.1: Dimension change triggers cascading updates
        if (key === 'dimension' && value !== this.state.dimension) {
            this.handleDimensionChange(value);
            return;
        }

        // Update state
        const oldValue = this.state[key];
        this.state[key] = value;

        // FR-002.4: Validate KPI applicability when KPI changes
        if (key === 'kpi_name' && value) {
            if (!this.isKPIApplicable(value, this.state.dimension)) {
                console.error(`KPI '${value}' is not applicable to dimension '${this.state.dimension}'`);
                this.state.kpi_name = oldValue; // Revert
                return;
            }
        }

        // FR-007.4: Sync to URL if requested
        if (syncURL) {
            this.syncToURL();
        }

        // FR-006.1: Trigger change callback
        if (this.onChangeCallback) {
            this.onChangeCallback({
                key: key,
                oldValue: oldValue,
                newValue: value,
                state: this.getState()
            });
        }
    }

    /**
     * FR-004.1: Handle dimension change with cascading updates
     * When dimension changes:
     * 1. Clear KPI if not applicable to new dimension
     * 2. Clear dimension-specific filters (route, direction, od_type)
     * 3. Clear entity selection
     *
     * @param {string} newDimension - New dimension value
     */
    handleDimensionChange(newDimension) {
        const oldDimension = this.state.dimension;

        // Update dimension
        this.state.dimension = newDimension;

        // FR-004.2: Clear incompatible KPI
        if (this.state.kpi_name && !this.isKPIApplicable(this.state.kpi_name, newDimension)) {
            console.log(`Clearing KPI '${this.state.kpi_name}' (not applicable to '${newDimension}')`);
            this.state.kpi_name = null;
        }

        // FR-004.3: Clear dimension-specific filters
        this.state.route_code = null;
        this.state.direction = null;
        this.state.od_type = null;
        this.state.entity_id = null;

        // FR-007.4: Sync to URL
        this.syncToURL();

        // FR-006.1: Trigger change callback
        if (this.onChangeCallback) {
            this.onChangeCallback({
                key: 'dimension',
                oldValue: oldDimension,
                newValue: newDimension,
                state: this.getState(),
                cascaded: true  // Signal that this triggered cascading updates
            });
        }
    }

    /**
     * FR-002.2: Check if a KPI is applicable to a given dimension
     *
     * @param {string} kpiName - KPI metric name
     * @param {string} dimension - Dimension name
     * @returns {boolean} True if applicable
     */
    isKPIApplicable(kpiName, dimension) {
        const applicableKPIs = this.kpiApplicabilityMatrix[dimension];
        return applicableKPIs && applicableKPIs.includes(kpiName);
    }

    /**
     * FR-002.3: Get list of applicable KPIs for current dimension
     *
     * @returns {Array} List of KPI objects with {value, label}
     */
    getApplicableKPIs() {
        const kpiNames = this.kpiApplicabilityMatrix[this.state.dimension] || [];
        return kpiNames.map(name => ({
            value: name,
            label: this.kpiDisplayNames[name] || name
        }));
    }

    /**
     * FR-003.3: Get current filter state (immutable copy)
     *
     * @returns {Object} Current filter state
     */
    getState() {
        return { ...this.state };
    }

    /**
     * FR-003.4: Reset filter state to defaults
     *
     * @param {Object} options - Optional overrides for defaults
     */
    reset(options = {}) {
        const newState = {
            dimension: options.defaultDimension || 'gantry',
            pattern_type: options.defaultPattern || 'workday',
            kpi_name: options.defaultKPI || null,
            route_code: null,
            direction: null,
            od_type: null,
            entity_id: null
        };

        this.state = newState;
        this.syncToURL();

        if (this.onChangeCallback) {
            this.onChangeCallback({
                key: 'reset',
                state: this.getState()
            });
        }
    }

    /**
     * SC-007: Cancel pending API requests
     * Used to prevent race conditions when filters change rapidly
     */
    cancelPendingRequests() {
        if (this.abortController) {
            this.abortController.abort();
            console.debug('FilterManager: Cancelled pending API requests');
        }
        this.abortController = new AbortController();
    }

    /**
     * Get AbortController signal for fetch requests
     *
     * @returns {AbortSignal} Signal to pass to fetch()
     */
    getAbortSignal() {
        if (!this.abortController) {
            this.abortController = new AbortController();
        }
        return this.abortController.signal;
    }

    /**
     * FR-008: Get filter parameters formatted for API requests
     *
     * @param {boolean} includeNulls - Include null values (default: false)
     * @returns {Object} Filter parameters ready for API calls
     */
    getAPIParams(includeNulls = false) {
        const params = {};

        Object.keys(this.state).forEach(key => {
            const value = this.state[key];
            if (value !== null || includeNulls) {
                params[key] = value;
            }
        });

        return params;
    }

    /**
     * Utility: Get display name for current dimension
     *
     * @returns {string} Chinese display name
     */
    getCurrentDimensionLabel() {
        const labels = {
            'gantry': '门架',
            'tollsquare_on': '收费广场（入口）',
            'tollsquare_off': '收费广场（出口）',
            'od': 'OD对'
        };
        return labels[this.state.dimension] || this.state.dimension;
    }

    /**
     * Utility: Get display name for current pattern
     *
     * @returns {string} Chinese display name
     */
    getCurrentPatternLabel() {
        const labels = {
            'workday': '工作日',
            'weekend': '周末',
            'holiday_free': '节假日（免费）',
            'holiday_nofree': '节假日（收费）'
        };
        return labels[this.state.pattern_type] || this.state.pattern_type;
    }
}

// Export to global scope for use in HTML pages
window.FilterManager = FilterManager;
