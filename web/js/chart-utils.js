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

        const chart = echarts.init(container, this.defaultTheme, {
            renderer: 'canvas',
            useDirtyRect: false
        });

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
     * 创建趋势折线图
     * @param {string} containerId - 容器ID
     * @param {Object} data - 数据
     */
    createTrendChart(containerId, data) {
        const chart = this.initChart(containerId);
        if (!chart) return;

        const option = {
            title: {
                text: 'KPI 趋势分析',
                left: 'center'
            },
            tooltip: {
                trigger: 'axis',
                axisPointer: { type: 'cross' }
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
                type: 'value'
            },
            series: data.series || []
        };

        chart.setOption(option);
        return chart;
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
