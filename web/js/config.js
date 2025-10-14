/**
 * 全局API配置
 * Purpose: 集中管理API基础URL，避免硬编码和重复配置
 * Constitution: Principle VII (Configuration Management)
 */

const API_CONFIG = {
    /**
     * API基础URL - 根据当前环境自动判断
     * - 开发环境（localhost/127.0.0.1）: http://localhost:5000
     * - 生产环境: 使用相对路径（与前端同域）
     */
    baseUrl: (function() {
        const hostname = window.location.hostname;
        const isDevelopment = hostname === 'localhost' || hostname === '127.0.0.1';

        // 开发环境：Flask API运行在5000端口
        if (isDevelopment) {
            return 'http://localhost:5000';
        }

        // 生产环境：前后端同域，使用相对路径
        return '';
    })(),

    /**
     * API超时配置（毫秒）
     */
    timeout: 5000,

    /**
     * 重试配置
     */
    retry: {
        maxAttempts: 3,
        delayMs: 1000
    },

    /**
     * API端点路径
     */
    endpoints: {
        kpiDashboard: '/api/kpi/dashboard',
        kpiTrend: '/api/kpi/trend',
        kpiBatches: '/api/kpi/batches',
        kpiComparison: '/api/kpi/comparison',
        filterOptions: '/api/kpi/filter-options',
        entities: '/api/kpi/entities',
        trendDriver: '/api/trend/driver',
        trendMultiDimension: '/api/trend/multi_dimension',
        trendWeeklyPattern: '/api/trend/weekly_pattern',
        overviewQuality: '/api/overview/quality',
        riskAssessment: '/api/risk/assessment',
        recommendationsOptimize: '/api/recommendations/optimize'
    }
};

/**
 * 构建完整API URL
 * @param {string} endpoint - 端点路径（从API_CONFIG.endpoints获取）
 * @param {Object} params - URL查询参数
 * @returns {string} 完整的API URL
 */
API_CONFIG.buildUrl = function(endpoint, params = {}) {
    let url = this.baseUrl + endpoint;

    const queryString = Object.keys(params)
        .filter(key => params[key] !== null && params[key] !== undefined)
        .map(key => `${encodeURIComponent(key)}=${encodeURIComponent(params[key])}`)
        .join('&');

    if (queryString) {
        url += '?' + queryString;
    }

    return url;
};

/**
 * 结构化日志工具（符合NFR-011要求）
 * @param {string} level - 日志级别 (ERROR/WARN/INFO)
 * @param {string} component - 组件名称
 * @param {string} event - 事件描述
 * @param {Object} details - 额外上下文信息
 */
API_CONFIG.logStructured = function(level, component, event, details = {}) {
    const logEntry = {
        timestamp: new Date().toISOString(),
        level: level,
        component: component,
        event: event,
        ...details
    };

    const levelMethod = level.toLowerCase();
    if (console[levelMethod]) {
        console[levelMethod](`[${level}] [${component}] ${event}`, logEntry);
    } else {
        console.log(`[${level}] [${component}] ${event}`, logEntry);
    }
};

// 全局暴露配置对象
window.API_CONFIG = API_CONFIG;

// 开发环境日志
if (API_CONFIG.baseUrl) {
    API_CONFIG.logStructured('INFO', 'config', 'api_config_initialized', {
        baseUrl: API_CONFIG.baseUrl,
        environment: 'development'
    });
}
