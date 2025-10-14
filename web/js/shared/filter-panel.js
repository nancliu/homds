/**
 * T033-T035: 统一筛选器面板组件 (US4)
 * 
 * 功能：
 * - 提供维度/模式/批次/路线四维筛选器
 * - 实现维度切换联动（自动更新路线列表）
 * - 路线去重逻辑（防止前端显示重复）
 * - 支持事件监听（filterChange事件）
 * 
 * 符合Constitution XI (SRP): 每个方法单一职责
 */

class FilterPanel {
    constructor(options = {}) {
        this.containerId = options.containerId || 'filter-panel';
        this.defaultDimension = options.defaultDimension || 'gantry';
        this.defaultPattern = options.defaultPattern || 'workday';
        this.defaultBatch = options.defaultBatch || null;
        this.defaultRoute = options.defaultRoute || null;
        
        // 当前筛选状态
        this.currentFilters = {
            dimension: this.defaultDimension,
            pattern_type: this.defaultPattern,
            batch_id: this.defaultBatch,
            route_code: this.defaultRoute
        };
        
        // 可用选项缓存
        this.availableOptions = {
            patterns: [],
            batches: [],
            routes: []
        };
        
        // 事件回调
        this.callbacks = {
            onChange: options.onChange || null
        };
        
        this.isInitialized = false;
    }

    /**
     * T033: 初始化筛选器面板
     */
    async init() {
        if (this.isInitialized) {
            console.warn('FilterPanel already initialized');
            return;
        }
        
        try {
            // 加载初始选项
            await this.loadFilterOptions(this.currentFilters.dimension);
            
            // 渲染UI
            this.render();
            
            // 绑定事件
            this.bindEvents();
            
            this.isInitialized = true;
            
            console.log('FilterPanel initialized successfully', this.currentFilters);
        } catch (error) {
            console.error('Failed to initialize FilterPanel:', error);
            this.showError('筛选器初始化失败');
        }
    }

    /**
     * T033: 加载筛选器选项（调用 /api/kpi/filter-options）
     * FIX: 使用API_CONFIG.buildUrl构建正确的API URL
     * @param {string} dimension - 维度
     */
    async loadFilterOptions(dimension) {
        const startTime = performance.now();

        try {
            // 检查API_CONFIG是否已加载
            if (typeof API_CONFIG === 'undefined') {
                throw new Error('API_CONFIG not loaded. Ensure config.js is loaded before filter-panel.js');
            }

            // 使用API_CONFIG构建完整URL
            const url = API_CONFIG.buildUrl(API_CONFIG.endpoints.filterOptions, { dimension });

            API_CONFIG.logStructured('INFO', 'FilterPanel', 'loading_filter_options', {
                dimension: dimension,
                url: url
            });

            const response = await fetch(url);
            const data = await response.json();

            if (data.code === 0) {
                this.availableOptions = {
                    patterns: data.data.available_patterns || [],
                    batches: data.data.available_batches || [],
                    routes: data.data.available_routes || []
                };

                const loadTime = performance.now() - startTime;
                API_CONFIG.logStructured('INFO', 'FilterPanel', 'filter_options_loaded', {
                    dimension: dimension,
                    load_time_ms: Math.round(loadTime),
                    patterns_count: this.availableOptions.patterns.length,
                    batches_count: this.availableOptions.batches.length,
                    routes_count: this.availableOptions.routes.length
                });
            } else {
                throw new Error(data.message || '加载筛选选项失败');
            }
        } catch (error) {
            // NFR-011: 结构化错误日志
            API_CONFIG.logStructured('ERROR', 'FilterPanel', 'load_filter_options_failed', {
                dimension: dimension,
                error: error.message,
                load_time_ms: Math.round(performance.now() - startTime)
            });

            // T032: 处理空结果情况 - 设置空数组
            this.availableOptions = {
                patterns: [],
                batches: [],
                routes: []
            };
            throw error;
        }
    }

    /**
     * T033: 渲染筛选器UI
     */
    render() {
        const container = document.getElementById(this.containerId);
        if (!container) {
            console.error(`Container #${this.containerId} not found`);
            return;
        }
        
        container.innerHTML = `
            <div class="filter-panel card shadow-sm">
                <div class="card-body">
                    <div class="row g-3">
                        <!-- 维度筛选 -->
                        <div class="col-md-3">
                            <label class="form-label small fw-bold">维度</label>
                            <select id="filter-dimension" class="form-select form-select-sm">
                                <option value="gantry">门架</option>
                                <option value="od">OD对</option>
                                <option value="tollsquare_on">收费广场（入口）</option>
                                <option value="tollsquare_off">收费广场（出口）</option>
                            </select>
                        </div>
                        
                        <!-- 模式筛选 -->
                        <div class="col-md-3">
                            <label class="form-label small fw-bold">模式</label>
                            <select id="filter-pattern" class="form-select form-select-sm">
                                <option value="">加载中...</option>
                            </select>
                        </div>
                        
                        <!-- 批次筛选 -->
                        <div class="col-md-3">
                            <label class="form-label small fw-bold">批次</label>
                            <select id="filter-batch" class="form-select form-select-sm">
                                <option value="">全部批次</option>
                            </select>
                        </div>
                        
                        <!-- 路线筛选 -->
                        <div class="col-md-3">
                            <label class="form-label small fw-bold">路线</label>
                            <select id="filter-route" class="form-select form-select-sm">
                                <option value="">全部路线</option>
                            </select>
                        </div>
                    </div>
                    
                    <!-- 错误提示 -->
                    <div id="filter-error-msg" class="alert alert-warning mt-3" style="display: none;">
                        <i class="fas fa-exclamation-triangle me-2"></i>
                        <span id="filter-error-text"></span>
                    </div>
                </div>
            </div>
        `;
        
        // 设置初始值
        this.updateUI();
    }

    /**
     * T033: 更新UI显示（基于当前筛选状态和可用选项）
     */
    updateUI() {
        // 更新维度下拉框
        const dimensionSelect = document.getElementById('filter-dimension');
        if (dimensionSelect) {
            dimensionSelect.value = this.currentFilters.dimension;
        }
        
        // 更新模式下拉框
        this.renderPatternOptions();
        
        // 更新批次下拉框
        this.renderBatchOptions();
        
        // T035: 更新路线下拉框（带去重逻辑）
        this.renderRouteOptions();
    }

    /**
     * T033: 渲染模式选项
     */
    renderPatternOptions() {
        const patternSelect = document.getElementById('filter-pattern');
        if (!patternSelect) return;
        
        const patterns = this.availableOptions.patterns;
        
        if (patterns.length === 0) {
            patternSelect.innerHTML = '<option value="">暂无可用模式</option>';
            return;
        }
        
        // 模式显示名称映射
        const patternLabels = {
            'workday': '工作日',
            'weekend': '周末',
            'holiday_free': '节假日（免费）',
            'holiday_nofree': '节假日（收费）'
        };
        
        patternSelect.innerHTML = patterns.map(pattern => 
            `<option value="${pattern}">${patternLabels[pattern] || pattern}</option>`
        ).join('');
        
        // 设置当前值
        if (this.currentFilters.pattern_type && patterns.includes(this.currentFilters.pattern_type)) {
            patternSelect.value = this.currentFilters.pattern_type;
        } else {
            // 默认选择第一个
            this.currentFilters.pattern_type = patterns[0];
            patternSelect.value = patterns[0];
        }
    }

    /**
     * T033: 渲染批次选项
     */
    renderBatchOptions() {
        const batchSelect = document.getElementById('filter-batch');
        if (!batchSelect) return;
        
        const batches = this.availableOptions.batches;
        
        if (batches.length === 0) {
            batchSelect.innerHTML = '<option value="">暂无可用批次</option>';
            return;
        }
        
        batchSelect.innerHTML = '<option value="">全部批次</option>' + 
            batches.map(batch => 
                `<option value="${batch}">${batch}</option>`
            ).join('');
        
        // 设置当前值
        if (this.currentFilters.batch_id && batches.includes(this.currentFilters.batch_id)) {
            batchSelect.value = this.currentFilters.batch_id;
        }
    }

    /**
     * T035: 渲染路线选项（使用Set去重，防止前端显示重复）
     */
    renderRouteOptions() {
        const routeSelect = document.getElementById('filter-route');
        if (!routeSelect) return;
        
        const routes = this.availableOptions.routes;
        
        // T032: 处理空结果情况
        if (routes.length === 0) {
            routeSelect.innerHTML = '<option value="">暂无可用路线</option>';
            return;
        }
        
        // T035: 使用Set去重（按route_code）
        const uniqueRoutes = [];
        const seenCodes = new Set();
        
        for (const route of routes) {
            if (!seenCodes.has(route.route_code)) {
                uniqueRoutes.push(route);
                seenCodes.add(route.route_code);
            }
        }
        
        routeSelect.innerHTML = '<option value="">全部路线</option>' + 
            uniqueRoutes.map(route => 
                `<option value="${route.route_code}">${route.route_code} - ${route.route_name || ''}</option>`
            ).join('');
        
        // 设置当前值
        if (this.currentFilters.route_code && seenCodes.has(this.currentFilters.route_code)) {
            routeSelect.value = this.currentFilters.route_code;
        }
    }

    /**
     * T034: 实现维度切换联动
     */
    async onDimensionChange(newDimension) {
        console.log(`Dimension changed to: ${newDimension}`);
        
        try {
            // 显示加载状态
            this.showLoading();
            
            // T034: 调用loadRoutes(newDimension)，重新渲染路线下拉框
            await this.loadFilterOptions(newDimension);
            
            // 更新当前筛选状态
            this.currentFilters.dimension = newDimension;
            this.currentFilters.route_code = null;  // 重置路线选择
            
            // 重新渲染UI
            this.updateUI();
            
            // 隐藏加载状态
            this.hideLoading();
            
            // 触发变化事件
            this.notifyChange();
        } catch (error) {
            console.error('Failed to change dimension:', error);
            this.showError('切换维度失败');
            this.hideLoading();
        }
    }

    /**
     * T033: 绑定事件监听
     */
    bindEvents() {
        // 维度变化事件
        const dimensionSelect = document.getElementById('filter-dimension');
        if (dimensionSelect) {
            dimensionSelect.addEventListener('change', (e) => {
                this.onDimensionChange(e.target.value);
            });
        }
        
        // 模式变化事件
        const patternSelect = document.getElementById('filter-pattern');
        if (patternSelect) {
            patternSelect.addEventListener('change', (e) => {
                this.currentFilters.pattern_type = e.target.value;
                this.notifyChange();
            });
        }
        
        // 批次变化事件
        const batchSelect = document.getElementById('filter-batch');
        if (batchSelect) {
            batchSelect.addEventListener('change', (e) => {
                this.currentFilters.batch_id = e.target.value || null;
                this.notifyChange();
            });
        }
        
        // 路线变化事件
        const routeSelect = document.getElementById('filter-route');
        if (routeSelect) {
            routeSelect.addEventListener('change', (e) => {
                this.currentFilters.route_code = e.target.value || null;
                this.notifyChange();
            });
        }
    }

    /**
     * T033: 触发筛选变化事件
     */
    notifyChange() {
        // 触发回调
        if (this.callbacks.onChange) {
            this.callbacks.onChange(this.currentFilters);
        }
        
        // 触发自定义事件
        const event = new CustomEvent('filterChange', {
            detail: this.currentFilters
        });
        document.dispatchEvent(event);
        
        console.log('Filter changed:', this.currentFilters);
    }

    /**
     * 获取当前筛选值
     */
    getCurrentFilters() {
        return { ...this.currentFilters };
    }

    /**
     * 显示加载状态
     */
    showLoading() {
        const routeSelect = document.getElementById('filter-route');
        if (routeSelect) {
            routeSelect.innerHTML = '<option value="">加载中...</option>';
            routeSelect.disabled = true;
        }
    }

    /**
     * 隐藏加载状态
     */
    hideLoading() {
        const routeSelect = document.getElementById('filter-route');
        if (routeSelect) {
            routeSelect.disabled = false;
        }
    }

    /**
     * 显示错误提示
     * @param {string} message - 错误消息
     */
    showError(message) {
        const errorMsg = document.getElementById('filter-error-msg');
        const errorText = document.getElementById('filter-error-text');
        
        if (errorMsg && errorText) {
            errorText.textContent = message;
            errorMsg.style.display = 'block';
            
            // 3秒后自动隐藏
            setTimeout(() => {
                errorMsg.style.display = 'none';
            }, 3000);
        }
    }
}

// 导出为全局变量
window.FilterPanel = FilterPanel;

