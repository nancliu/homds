/**
 * API工具类 - 用于前端与后端API通信
 * 提供统一的API调用接口和错误处理
 */
class APIClient {
    constructor(baseURL = 'http://127.0.0.1:5000/api') {
        this.baseURL = baseURL;
        this.defaultHeaders = {
            'Content-Type': 'application/json'
        };
    }

    /**
     * 通用API请求方法
     * @param {string} endpoint - API端点
     * @param {Object} options - 请求选项
     * @returns {Promise} API响应
     */
    async request(endpoint, options = {}) {
        const url = `${this.baseURL}${endpoint}`;
        const config = {
            method: 'GET',
            headers: { ...this.defaultHeaders, ...options.headers },
            ...options
        };

        try {
            const response = await fetch(url, config);
            const data = await response.json();
            
            if (!response.ok) {
                throw new Error(data.message || `HTTP ${response.status}`);
            }
            
            return data;
        } catch (error) {
            console.error(`API请求失败 [${endpoint}]:`, error);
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
 * 错误处理工具
 */
class ErrorHandler {
    static show(elementId, error, fallbackMessage = '数据加载失败') {
        const element = document.getElementById(elementId);
        if (element) {
            const errorMessage = error.message || error || fallbackMessage;
            element.innerHTML = `<div class="error">❌ ${errorMessage}</div>`;
        }
    }

    static log(error, context = '') {
        console.error(`[${context}]`, error);
    }
}

// 导出到全局
window.ErrorHandler = ErrorHandler;

