/**
 * HOMDS 图表工具库
 * 基于 ECharts 5.4.3 的通用图表组件
 */

class HOMDSCharts {
    constructor() {
        this.charts = new Map();
        this.defaultTheme = 'light';
    }

    /**
     * 初始化图表容器
     * @param {string} containerId - 容器ID
     * @param {Object} options - 配置选项
     */
    initChart(containerId, options = {}) {
        const container = document.getElementById(containerId);
        if (!container) {
            console.error(`Chart container ${containerId} not found`);
            return null;
        }

        const chart = echarts.init(container, this.defaultTheme);

        // 响应式调整
        window.addEventListener('resize', () => {
            chart.resize();
        });

        this.charts.set(containerId, chart);
        return chart;
    }

    /**
     * 创建KPI总览仪表盘
     * @param {string} containerId - 容器ID
     * @param {Object} data - 数据
     */
    createKPIDashboard(containerId, data) {
        const chart = this.initChart(containerId);
        if (!chart) return;

        const option = {
            title: {
                text: 'KPI 总览',
                left: 'center',
                textStyle: { fontSize: 18, fontWeight: 'bold' }
            },
            tooltip: {
                trigger: 'item',
                formatter: '{a} <br/>{b}: {c} ({d}%)'
            },
            legend: {
                orient: 'vertical',
                left: 'left',
                data: data.categories || []
            },
            series: [{
                name: 'KPI分布',
                type: 'pie',
                radius: ['40%', '70%'],
                center: ['50%', '60%'],
                data: data.series || [],
                emphasis: {
                    itemStyle: {
                        shadowBlur: 10,
                        shadowOffsetX: 0,
                        shadowColor: 'rgba(0, 0, 0, 0.5)'
                    }
                }
            }]
        };

        chart.setOption(option);
        return chart;
    }

    /**
     * 创建趋势折线图（增强版 - 支持异常点标注和基线参考线）
     * @param {string} containerId - 容器ID
     * @param {Object} data - 数据
     */
    createTrendChart(containerId, data) {
        const chart = this.initChart(containerId);
        if (!chart) return;

        // 处理异常点数据
        const anomalyPoints = this._extractAnomalyPoints(data.trend_data || []);
        
        // 添加基线参考线
        const baselineLines = this._createBaselineLines(data.baseline || {});

        const option = {
            title: {
                text: 'KPI 趋势分析',
                left: 'center'
            },
            tooltip: {
                trigger: 'axis',
                axisPointer: { type: 'cross' },
                formatter: (params) => {
                    if (params.length === 0) return '';
                    
                    const param = params[0];
                    const trendData = data.trend_data || [];
                    const dataPoint = trendData.find(d => d.batch_id === param.name);
                    
                    if (dataPoint) {
                        const alertText = dataPoint.alert_level === 'normal' ? '' : 
                            `<br/><span style="color: ${this._getAlertColor(dataPoint.alert_level)}">●</span> 异常等级: ${dataPoint.alert_level}`;
                        
                        return `${param.name}<br/>${param.seriesName}: ${param.value} ${data.kpi_unit || ''}${alertText}`;
                    }
                    
                    return `${param.name}<br/>${param.seriesName}: ${param.value}`;
                }
            },
            legend: {
                data: data.legend || [],
                top: 30
            },
            grid: {
                left: '3%',
                right: '4%',
                bottom: '3%',
                containLabel: true
            },
            xAxis: {
                type: 'category',
                boundaryGap: false,
                data: data.xAxis || []
            },
            yAxis: {
                type: 'value',
                name: data.kpi_unit || '',
                nameLocation: 'middle',
                nameGap: 30
            },
            series: [
                // 主趋势线
                {
                    name: data.kpi_name || 'KPI值',
                    type: 'line',
                    data: data.series?.[0]?.data || [],
                    smooth: true,
                    lineStyle: { width: 2 },
                    itemStyle: { color: '#5470c6' },
                    markPoint: anomalyPoints.length > 0 ? {
                        data: anomalyPoints,
                        symbol: 'circle',
                        symbolSize: (params) => {
                            const level = params.data.alert_level;
                            return level === 'critical' ? 12 : level === 'warning' ? 10 : 6;
                        },
                        itemStyle: {
                            color: (params) => this._getAlertColor(params.data.alert_level)
                        },
                        label: {
                            show: false
                        }
                    } : undefined
                },
                // 基线参考线
                ...baselineLines
            ]
        };

        chart.setOption(option);
        
        // Add click event for driver analysis
        chart.on('click', (params) => {
            if (params.componentType === 'series' && params.seriesType === 'line') {
                this._handleKPIClick(params, data);
            }
        });
        
        return chart;
    }

    /**
     * 提取异常点数据用于markPoint
     * @param {Array} trendData - 趋势数据
     * @returns {Array} 异常点数组
     */
    _extractAnomalyPoints(trendData) {
        return trendData
            .map((point, index) => ({
                name: point.batch_id,
                value: point.kpi_value,
                alert_level: point.alert_level,
                xAxis: index,
                yAxis: point.kpi_value
            }))
            .filter(point => point.alert_level !== 'normal');
    }

    /**
     * 创建基线参考线
     * @param {Object} baseline - 基线统计数据
     * @returns {Array} 基线线系列
     */
    _createBaselineLines(baseline) {
        if (!baseline || !baseline.mean) return [];

        const lines = [
            {
                name: '基线均值',
                type: 'line',
                data: new Array(16).fill(baseline.mean),
                lineStyle: { 
                    type: 'dashed', 
                    color: '#91cc75',
                    width: 1
                },
                itemStyle: { color: '#91cc75' },
                symbol: 'none',
                silent: true
            }
        ];

        // 添加±2σ阈值带
        if (baseline.upper_threshold && baseline.lower_threshold) {
            lines.push({
                name: '上限阈值',
                type: 'line',
                data: new Array(16).fill(baseline.upper_threshold),
                lineStyle: { 
                    type: 'dashed', 
                    color: '#ee6666',
                    width: 1
                },
                itemStyle: { color: '#ee6666' },
                symbol: 'none',
                silent: true
            });

            lines.push({
                name: '下限阈值',
                type: 'line',
                data: new Array(16).fill(baseline.lower_threshold),
                lineStyle: { 
                    type: 'dashed', 
                    color: '#ee6666',
                    width: 1
                },
                itemStyle: { color: '#ee6666' },
                symbol: 'none',
                silent: true
            });
        }

        return lines;
    }

    /**
     * Handle KPI click event for driver analysis
     * @param {Object} params - Click event parameters
     * @param {Object} data - Chart data
     */
    _handleKPIClick(params, data) {
        const batchId = params.name;
        const kpiName = data.kpi_name;
        const entityId = data.entity_id;
        const dimension = data.dimension;
        const patternType = data.pattern_type;
        
        // Show loading state
        this._showDriverAnalysisLoading();
        
        // Call driver analysis API
        this._callDriverAnalysisAPI({
            batch_id: batchId,
            entity_id: entityId,
            dimension: dimension,
            pattern_type: patternType,
            kpi_name: kpiName
        });
    }

    /**
     * Show loading state for driver analysis
     */
    _showDriverAnalysisLoading() {
        // Create a simple loading toast
        const toast = document.createElement('div');
        toast.className = 'toast show position-fixed top-0 end-0 m-3';
        toast.style.zIndex = '9999';
        toast.innerHTML = `
            <div class="toast-header">
                <strong class="me-auto">驱动因素分析</strong>
            </div>
            <div class="toast-body">
                <div class="spinner-border spinner-border-sm me-2" role="status"></div>
                正在分析驱动因素...
            </div>
        `;
        
        document.body.appendChild(toast);
        
        // Auto remove after 3 seconds
        setTimeout(() => {
            toast.remove();
        }, 3000);
    }

    /**
     * Call driver analysis API
     * @param {Object} params - API parameters
     */
    async _callDriverAnalysisAPI(params) {
        try {
            const response = await fetch('/api/driver/analysis', {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json'
                },
                body: JSON.stringify(params)
            });
            
            const data = await response.json();
            
            if (data.code === 200) {
                // Show driver analysis panel
                if (window.DriverAnalysisPanel) {
                    const panel = new window.DriverAnalysisPanel();
                    panel.show(data.data, params.batch_id, params.kpi_name);
                } else {
                    console.error('DriverAnalysisPanel not available');
                }
            } else {
                console.error('Driver analysis failed:', data.message);
                this._showDriverAnalysisError(data.message);
            }
        } catch (error) {
            console.error('Driver analysis API call failed:', error);
            this._showDriverAnalysisError('网络请求失败');
        }
    }

    /**
     * Show driver analysis error
     * @param {string} message - Error message
     */
    _showDriverAnalysisError(message) {
        const toast = document.createElement('div');
        toast.className = 'toast show position-fixed top-0 end-0 m-3';
        toast.style.zIndex = '9999';
        toast.innerHTML = `
            <div class="toast-header bg-danger text-white">
                <strong class="me-auto">分析失败</strong>
                <button type="button" class="btn-close btn-close-white" onclick="this.parentElement.parentElement.remove()"></button>
            </div>
            <div class="toast-body">
                ${message}
            </div>
        `;
        
        document.body.appendChild(toast);
        
        // Auto remove after 5 seconds
        setTimeout(() => {
            toast.remove();
        }, 5000);
    }

    /**
     * 根据异常等级获取颜色
     * @param {string} alertLevel - 异常等级
     * @returns {string} 颜色值
     */
    _getAlertColor(alertLevel) {
        const colors = {
            'critical': '#ff4757',
            'warning': '#ffa502',
            'normal': '#2ed573'
        };
        return colors[alertLevel] || '#2ed573';
    }

    /**
     * 创建批次对比雷达图
     * @param {string} containerId - 容器ID
     * @param {Object} data - 数据
     */
    createComparisonRadar(containerId, data) {
        const chart = this.initChart(containerId);
        if (!chart) return;

        const option = {
            title: {
                text: '批次对比分析',
                left: 'center'
            },
            tooltip: {},
            legend: {
                data: data.legend || [],
                top: 30
            },
            radar: {
                indicator: data.indicators || []
            },
            series: [{
                name: '批次对比',
                type: 'radar',
                data: data.series || []
            }]
        };

        chart.setOption(option);
        return chart;
    }

    /**
     * 创建驱动因素旭日图
     * @param {string} containerId - 容器ID
     * @param {Object} data - 数据
     */
    createDriverSunburst(containerId, data) {
        const chart = this.initChart(containerId);
        if (!chart) return;

        const option = {
            title: {
                text: '驱动因素分析',
                left: 'center'
            },
            tooltip: {
                trigger: 'item',
                formatter: '{a} <br/>{b}: {c} ({d}%)'
            },
            series: [{
                name: '驱动因素',
                type: 'sunburst',
                data: data.series || [],
                radius: [0, '90%'],
                center: ['50%', '50%'],
                roseType: 'area',
                itemStyle: {
                    borderRadius: 7,
                    borderColor: '#fff',
                    borderWidth: 2
                },
                label: {
                    show: false
                },
                emphasis: {
                    focus: 'ancestor'
                },
                data: data.series || []
            }]
        };

        chart.setOption(option);
        return chart;
    }

    /**
     * 创建周模式热力图
     * @param {string} containerId - 容器ID
     * @param {Object} data - 数据
     */
    createWeeklyHeatmap(containerId, data) {
        const chart = this.initChart(containerId);
        if (!chart) return;

        const option = {
            title: {
                text: '周模式热力图',
                left: 'center'
            },
            tooltip: {
                position: 'top',
                formatter: function (params) {
                    return `${params.data[1]}:00 - ${params.data[0]}<br/>值: ${params.data[2]}`;
                }
            },
            grid: {
                height: '50%',
                top: '10%'
            },
            xAxis: {
                type: 'category',
                data: data.hours || [],
                splitArea: { show: true }
            },
            yAxis: {
                type: 'category',
                data: data.days || [],
                splitArea: { show: true }
            },
            visualMap: {
                min: 0,
                max: data.maxValue || 100,
                calculable: true,
                orient: 'horizontal',
                left: 'center',
                bottom: '15%'
            },
            series: [{
                name: '周模式',
                type: 'heatmap',
                data: data.series || [],
                label: { show: true },
                emphasis: {
                    itemStyle: {
                        shadowBlur: 10,
                        shadowColor: 'rgba(0, 0, 0, 0.5)'
                    }
                }
            }]
        };

        chart.setOption(option);
        return chart;
    }

    /**
     * 创建数据质量仪表盘
     * @param {string} containerId - 容器ID
     * @param {Object} data - 数据
     */
    createQualityGauge(containerId, data) {
        const chart = this.initChart(containerId);
        if (!chart) return;

        const option = {
            title: {
                text: '数据质量评分',
                left: 'center'
            },
            series: [{
                name: '数据质量',
                type: 'gauge',
                center: ['50%', '60%'],
                startAngle: 200,
                endAngle: -20,
                min: 0,
                max: 100,
                splitNumber: 10,
                itemStyle: {
                    color: '#FFAB91'
                },
                progress: {
                    show: true,
                    width: 30
                },
                pointer: {
                    show: false
                },
                axisLine: {
                    lineStyle: { width: 30 }
                },
                axisTick: {
                    distance: -30,
                    splitNumber: 5,
                    lineStyle: { width: 2, color: '#999' }
                },
                splitLine: {
                    distance: -30,
                    length: 30,
                    lineStyle: { width: 4, color: '#999' }
                },
                axisLabel: {
                    distance: -20,
                    color: '#999',
                    fontSize: 20
                },
                detail: {
                    valueAnimation: true,
                    formatter: '{value}%',
                    color: 'auto',
                    fontSize: 30
                },
                data: [{
                    value: data.quality || 85,
                    name: '数据质量'
                }]
            }]
        };

        chart.setOption(option);
        return chart;
    }

    /**
     * 销毁图表
     * @param {string} containerId - 容器ID
     */
    disposeChart(containerId) {
        const chart = this.charts.get(containerId);
        if (chart) {
            chart.dispose();
            this.charts.delete(containerId);
        }
    }

    /**
     * 销毁所有图表
     */
    disposeAll() {
        this.charts.forEach((chart, containerId) => {
            chart.dispose();
        });
        this.charts.clear();
    }
}

// 全局实例
window.homdsCharts = new HOMDSCharts();
