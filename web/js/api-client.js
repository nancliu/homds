/**
 * API工具类 - 用于前端与后端API通信
 * 提供统一的API调用接口和错误处理
 * FIX: 使用API_CONFIG.baseUrl替代硬编码URL
 */
class APIClient {
    constructor(baseURL = null) {
        // FIX: 优先使用API_CONFIG，回退到传入参数或默认值
        if (typeof API_CONFIG !== 'undefined' && API_CONFIG.baseUrl) {
            this.baseURL = API_CONFIG.baseUrl + '/api';
        } else {
            this.baseURL = baseURL || 'http://localhost:5000/api';
        }

        this.defaultHeaders = {
            'Content-Type': 'application/json'
        };

        // 记录初始化日志
        if (typeof API_CONFIG !== 'undefined' && API_CONFIG.logStructured) {
            API_CONFIG.logStructured('INFO', 'APIClient', 'initialized', {
                baseURL: this.baseURL
            });
        }
    }

    /**
     * 通用API请求方法
     * @param {string} endpoint - API端点
     * @param {Object} options - 请求选项
     * @returns {Promise} API响应
     * NFR-011: 添加结构化日志
     */
    async request(endpoint, options = {}) {
        const url = `${this.baseURL}${endpoint}`;
        const config = {
            method: 'GET',
            headers: { ...this.defaultHeaders, ...options.headers },
            ...options
        };

        const startTime = performance.now();

        try {
            const response = await fetch(url, config);
            const data = await response.json();

            const loadTime = performance.now() - startTime;

            if (!response.ok) {
                // NFR-011: 结构化错误日志（4xx/5xx）
                if (typeof API_CONFIG !== 'undefined' && API_CONFIG.logStructured) {
                    API_CONFIG.logStructured('ERROR', 'APIClient', 'api_error', {
                        endpoint: endpoint,
                        status_code: response.status,
                        error_message: data.message || `HTTP ${response.status}`,
                        load_time_ms: Math.round(loadTime)
                    });
                }

                throw new Error(data.message || `HTTP ${response.status}`);
            }

            // NFR-011: 成功请求日志
            if (typeof API_CONFIG !== 'undefined' && API_CONFIG.logStructured) {
                API_CONFIG.logStructured('INFO', 'APIClient', 'api_success', {
                    endpoint: endpoint,
                    load_time_ms: Math.round(loadTime)
                });
            }

            return data;
        } catch (error) {
            // NFR-011: 网络错误或JSON解析错误
            const loadTime = performance.now() - startTime;

            if (typeof API_CONFIG !== 'undefined' && API_CONFIG.logStructured) {
                API_CONFIG.logStructured('ERROR', 'APIClient', 'api_request_failed', {
                    endpoint: endpoint,
                    error: error.message,
                    load_time_ms: Math.round(loadTime)
                });
            } else {
                console.error(`API请求失败 [${endpoint}]:`, error);
            }

            throw error;
        }
    }

    /**
     * GET请求
     * @param {string} endpoint - API端点
     * @param {Object} params - 查询参数
     * @returns {Promise} API响应
     */
    async get(endpoint, params = {}) {
        const queryString = new URLSearchParams(params).toString();
        const url = queryString ? `${endpoint}?${queryString}` : endpoint;
        return this.request(url);
    }

    /**
     * POST请求
     * @param {string} endpoint - API端点
     * @param {Object} data - 请求数据
     * @returns {Promise} API响应
     */
    async post(endpoint, data = {}) {
        return this.request(endpoint, {
            method: 'POST',
            body: JSON.stringify(data)
        });
    }

    /**
     * KPI仪表板数据
     * @param {Object} params - 查询参数
     * @returns {Promise} KPI仪表板数据
     */
    async getKPIDashboard(params = {}) {
        return this.get('/kpi/dashboard', params);
    }

    /**
     * KPI总览聚合（只读）
     * @param {Object} params - { pattern_type, batch_id? }
     * @returns {Promise}
     */
    async getKPIOverview(params = {}) {
        return this.get('/kpi/overview', params);
    }

    async getAvailableBatches(params = {}) {
        return this.get('/kpi/batches', params);
    }

    /**
     * 获取实体列表
     * @param {Object} params - 查询参数 { dimension }
     * @returns {Promise} 实体列表
     */
    async getEntities(params = {}) {
        return this.get('/kpi/entities', params);
    }

    /**
     * 获取筛选选项
     * @param {Object} params - 查询参数 { dimension }
     * @returns {Promise} 筛选选项
     */
    async getFilterOptions(params = {}) {
        return this.get('/kpi/filter-options', params);
    }

    /**
     * KPI趋势数据
     * @param {Object} params - 查询参数
     * @returns {Promise} KPI趋势数据
     */
    async getKPITrend(params = {}) {
        return this.get('/kpi/trend', params);
    }

    /**
     * KPI异常批次列表
     * @param {Object} params - 查询参数
     * @returns {Promise} 异常批次列表
     */
    async getKPIAlerts(params = {}) {
        return this.get('/kpi/alerts', params);
    }

    /**
     * 批次对比数据
     * @param {Object} params - 查询参数
     * @returns {Promise} 批次对比数据
     */
    async getKPIComparison(params = {}) {
        return this.get('/kpi/comparison', params);
    }

    /**
     * 周模式数据
     * @param {Object} params - 查询参数
     * @returns {Promise} 周模式数据
     */
    async getKPIWeeklyPattern(params = {}) {
        return this.get('/kpi/weekly-pattern', params);
    }

    /**
     * 批次清单
     * @param {Object} params - 查询参数 { dimension }
     * @returns {Promise} 批次列表
     */
    async getKPIBatchList(params = {}) {
        return this.get('/kpi/batches', params);
    }

    /**
     * OD 批次聚合
     */
    async getKPIAggregatesByBatch(data = {}) {
        return this.post('/kpi/kpi-aggregates-by-batch', data);
    }

    /**
     * 数据质量数据
     * @param {Object} params - 查询参数
     * @returns {Promise} 数据质量数据
     */
    async getKPIDataQuality(params = {}) {
        return this.get('/kpi/data-quality', params);
    }

    /**
     * 趋势驱动因素分析
     * @param {Object} params - 查询参数
     * @returns {Promise} 驱动因素数据
     */
    async getTrendDriver(params = {}) {
        return this.post('/trend/driver', params);
    }

    /**
     * 获取实体列表
     * @param {Object} params - 查询参数
     * @returns {Promise} 实体列表
     */
    async getEntities(params = {}) {
        return this.get('/kpi/entities', params);
    }

    /**
     * 趋势检测
     * @param {Object} data - 请求数据
     * @returns {Promise} 趋势检测结果
     */
    async runTrendDetection(data = {}) {
        return this.post('/trend/run', data);
    }

    /**
     * 驱动因素分析
     * @param {Object} data - 请求数据
     * @returns {Promise} 驱动因素分析结果
     */
    async analyzeDriver(data = {}) {
        return this.post('/trend/driver', data);
    }
}

// 创建全局API客户端实例
window.apiClient = new APIClient();

/**
 * 加载状态管理
 */
class LoadingManager {
    constructor() {
        this.loadingElements = new Set();
    }

    show(elementId, message = '加载中...') {
        const element = document.getElementById(elementId);
        if (element) {
            element.innerHTML = `<div class="loading">${message}</div>`;
            this.loadingElements.add(elementId);
        }
    }

    hide(elementId) {
        this.loadingElements.delete(elementId);
    }

    showAll(message = '加载中...') {
        document.querySelectorAll('.chart-container, .stats-row').forEach(el => {
            if (el.id) {
                this.show(el.id, message);
            }
        });
    }

    hideAll() {
        this.loadingElements.forEach(elementId => {
            this.hide(elementId);
        });
    }
}

// 创建全局加载管理器实例
window.loadingManager = new LoadingManager();

/**
 * 错误处理工具 (T052: Enhanced error handling)
 */
class ErrorHandler {
    /**
     * 显示错误信息并提供重试选项
     * @param {string} elementId - 元素ID
     * @param {Error|string} error - 错误对象或消息
     * @param {Function} retryCallback - 重试回调函数
     * @param {string} fallbackMessage - 默认错误消息
     */
    static show(elementId, error, retryCallback = null, fallbackMessage = '数据加载失败') {
        const element = document.getElementById(elementId);
        if (!element) return;

        const errorMessage = this.parseError(error, fallbackMessage);
        const errorType = this.categorizeError(error);

        let html = `
            <div class="alert alert-${errorType.style} error-placeholder" role="alert">
                <div class="d-flex align-items-center">
                    <i class="${errorType.icon} fa-2x me-3"></i>
                    <div class="flex-grow-1">
                        <h6 class="mb-1">${errorType.title}</h6>
                        <p class="mb-0">${errorMessage}</p>
                    </div>
                </div>
        `;

        if (retryCallback) {
            html += `
                <div class="mt-2">
                    <button class="btn btn-sm btn-outline-${errorType.style}" onclick="(${retryCallback.toString()})()">
                        <i class="fas fa-redo-alt"></i> 重试
                    </button>
                </div>
            `;
        }

        html += '</div>';
        element.innerHTML = html;
    }

    /**
     * 解析错误消息
     */
    static parseError(error, fallbackMessage) {
        if (typeof error === 'string') return error;
        if (error.message) return error.message;
        if (error.toString) return error.toString();
        return fallbackMessage;
    }

    /**
     * 分类错误类型（T052: Error categorization）
     */
    static categorizeError(error) {
        const errorStr = this.parseError(error, '').toLowerCase();

        // Network errors
        if (errorStr.includes('network') || errorStr.includes('fetch')) {
            return {
                type: 'network',
                title: '网络错误',
                icon: 'fas fa-wifi',
                style: 'danger'
            };
        }

        // Timeout errors
        if (errorStr.includes('timeout') || errorStr.includes('超时')) {
            return {
                type: 'timeout',
                title: '请求超时',
                icon: 'fas fa-clock',
                style: 'warning'
            };
        }

        // Server errors (5xx)
        if (errorStr.includes('500') || errorStr.includes('503')) {
            return {
                type: 'server',
                title: '服务器错误',
                icon: 'fas fa-server',
                style: 'danger'
            };
        }

        // Data errors
        if (errorStr.includes('data') || errorStr.includes('数据')) {
            return {
                type: 'data',
                title: '数据错误',
                icon: 'fas fa-database',
                style: 'info'
            };
        }

        // Default error
        return {
            type: 'unknown',
            title: '错误',
            icon: 'fas fa-exclamation-triangle',
            style: 'warning'
        };
    }

    /**
     * 记录错误日志
     */
    static log(error, context = '') {
        const timestamp = new Date().toISOString();
        const errorType = this.categorizeError(error);
        console.error(`[${timestamp}] [${context}] [${errorType.type}]`, error);
    }

    /**
     * 处理API错误（统一错误处理入口）
     */
    static async handleApiError(error, elementId, retryCallback = null, context = '') {
        this.log(error, context);
        this.show(elementId, error, retryCallback);

        // 如果是严重错误，可以显示全局提示
        const errorType = this.categorizeError(error);
        if (errorType.type === 'network' || errorType.type === 'server') {
            // Optional: Show global toast notification
            console.warn(`Critical error in ${context}:`, error);
        }
    }
}

// 导出到全局
window.ErrorHandler = ErrorHandler;

