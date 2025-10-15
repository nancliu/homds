/**
 * KPI Applicability Matrix (Frontend)
 * Feature: 004-kpi
 * Task: T007
 * Created: 2025-10-15
 *
 * Defines which KPI metrics are valid for which dimension types with display labels.
 * Synced with backend api/utils/kpi_matrix.py
 */

// KPI Applicability Matrix with display metadata
const KPI_APPLICABILITY = {
    'gantry': [
        // Speed KPIs (gantry-specific)
        { value: 'speed_mean', label: '平均速度', unit: 'km/h', category: 'speed' },
        { value: 'speed_std', label: '速度标准差', unit: 'km/h', category: 'speed' },
        { value: 'free_flow_speed', label: '自由流速度', unit: 'km/h', category: 'speed' },
        { value: 'speed_volatility_index', label: '速度波动指数', unit: '', category: 'speed' },
        // Flow KPIs (common across dimensions)
        { value: 'flow_mean', label: '平均流量', unit: 'veh/5min', category: 'flow' },
        { value: 'flow_p85', label: 'P85流量', unit: 'veh/5min', category: 'flow' },
        { value: 'flow_p95', label: 'P95流量', unit: 'veh/5min', category: 'flow' },
        // Utilization KPIs
        { value: 'capacity_utilization', label: '容量利用率', unit: '%', category: 'utilization' },
        // Congestion KPIs (gantry-specific)
        { value: 'congestion_hours', label: '拥堵小时数', unit: 'hours', category: 'congestion' }
    ],
    'tollsquare_on': [
        // Flow KPIs only (no speed data for tollsquares)
        { value: 'flow_mean', label: '平均流量', unit: 'veh/5min', category: 'flow' },
        { value: 'flow_p85', label: 'P85流量', unit: 'veh/5min', category: 'flow' },
        { value: 'flow_p95', label: 'P95流量', unit: 'veh/5min', category: 'flow' },
        { value: 'capacity_utilization', label: '容量利用率', unit: '%', category: 'utilization' }
    ],
    'tollsquare_off': [
        // Flow KPIs only (no speed data for tollsquares)
        { value: 'flow_mean', label: '平均流量', unit: 'veh/5min', category: 'flow' },
        { value: 'flow_p85', label: 'P85流量', unit: 'veh/5min', category: 'flow' },
        { value: 'flow_p95', label: 'P95流量', unit: 'veh/5min', category: 'flow' },
        { value: 'capacity_utilization', label: '容量利用率', unit: '%', category: 'utilization' }
    ],
    'od': [
        // Travel Time KPIs (OD-specific)
        { value: 'mtt_mean', label: '平均行程时间', unit: 'min', category: 'time' },
        { value: 'mtt_std', label: '行程时间标准差', unit: 'min', category: 'time' },
        { value: 'tt50', label: 'P50行程时间', unit: 'min', category: 'time' },
        { value: 'tt85', label: 'P85行程时间', unit: 'min', category: 'time' },
        { value: 'tt95', label: 'P95行程时间', unit: 'min', category: 'time' },
        // Flow KPIs (common across dimensions)
        { value: 'flow_mean', label: '平均流量', unit: 'veh/5min', category: 'flow' },
        { value: 'flow_p85', label: 'P85流量', unit: 'veh/5min', category: 'flow' },
        { value: 'flow_p95', label: 'P95流量', unit: 'veh/5min', category: 'flow' },
        { value: 'capacity_utilization', label: '容量利用率', unit: '%', category: 'utilization' }
    ]
};

/**
 * Get applicable KPIs for a given dimension
 * @param {string} dimension - Dimension type ('gantry', 'tollsquare_on', 'tollsquare_off', 'od')
 * @returns {Array} Array of KPI objects with value, label, unit, category
 */
function getApplicableKPIs(dimension) {
    return KPI_APPLICABILITY[dimension] || [];
}

/**
 * Check if a KPI is applicable to a dimension
 * @param {string} kpiValue - KPI value (e.g., 'speed_mean')
 * @param {string} dimension - Dimension type
 * @returns {boolean} True if applicable, false otherwise
 */
function isKPIApplicable(kpiValue, dimension) {
    const applicableKPIs = getApplicableKPIs(dimension);
    return applicableKPIs.some(kpi => kpi.value === kpiValue);
}

/**
 * Get KPI display metadata
 * @param {string} kpiValue - KPI value
 * @param {string} dimension - Dimension type (to find the KPI)
 * @returns {Object|null} KPI object with label, unit, category or null if not found
 */
function getKPIMetadata(kpiValue, dimension) {
    const applicableKPIs = getApplicableKPIs(dimension);
    return applicableKPIs.find(kpi => kpi.value === kpiValue) || null;
}

/**
 * Get all valid dimensions
 * @returns {Array} Array of dimension names
 */
function getAllDimensions() {
    return Object.keys(KPI_APPLICABILITY);
}

/**
 * Get KPIs by category for a dimension
 * @param {string} dimension - Dimension type
 * @param {string} category - Category ('speed', 'flow', 'time', 'utilization', 'congestion')
 * @returns {Array} Filtered KPI objects
 */
function getKPIsByCategory(dimension, category) {
    const applicableKPIs = getApplicableKPIs(dimension);
    return applicableKPIs.filter(kpi => kpi.category === category);
}

// Export for ES6 modules
if (typeof module !== 'undefined' && module.exports) {
    module.exports = {
        KPI_APPLICABILITY,
        getApplicableKPIs,
        isKPIApplicable,
        getKPIMetadata,
        getAllDimensions,
        getKPIsByCategory
    };
}

// Also attach to window for non-module usage
if (typeof window !== 'undefined') {
    window.KPI_APPLICABILITY = KPI_APPLICABILITY;
    window.getApplicableKPIs = getApplicableKPIs;
    window.isKPIApplicable = isKPIApplicable;
    window.getKPIMetadata = getKPIMetadata;
    window.getAllDimensions = getAllDimensions;
    window.getKPIsByCategory = getKPIsByCategory;
}
