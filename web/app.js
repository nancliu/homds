// G4202 HOMDS 数据分析系统 - 主应用逻辑

// 全局数据缓存
const dataCache = {};

// 加载JSON数据
async function loadData(module) {
    if (dataCache[module]) {
        return dataCache[module];
    }

    try {
        const response = await fetch(`api_data/${module}.json`);
        const data = await response.json();
        dataCache[module] = data.data;
        return data.data;
    } catch (error) {
        console.error(`加载${module}数据失败:`, error);
        return null;
    }
}

// 切换模块显示
function showModule(moduleName) {
    // 隐藏所有模块
    document.querySelectorAll('.module').forEach(m => m.classList.add('hidden'));

    // 更新导航按钮状态
    document.querySelectorAll('.nav-btn').forEach(btn => btn.classList.remove('active'));
    event.target.classList.add('active');

    // 显示目标模块
    const targetModule = document.getElementById(`${moduleName}-module`);
    if (targetModule) {
        targetModule.classList.remove('hidden');

        // 加载对应模块数据
        switch(moduleName) {
            case 'overview':
                loadOverview();
                break;
            case 'nodes':
                loadNodes();
                break;
            case 'facilities':
                loadFacilities();
                break;
            case 'network':
                loadNetwork();
                break;
            case 'risk':
                loadRisk();
                break;
            case 'recommendations':
                loadRecommendations();
                break;
        }
    }
}

// 系统概览模块
async function loadOverview() {
    const data = await loadData('overview');
    if (!data) return;

    // 渲染KPI卡片
    const kpiGrid = document.getElementById('kpi-grid');
    kpiGrid.innerHTML = `
        <div class="kpi-card">
            <h3>门架总数</h3>
            <div class="value">${data.stats.gantry_count || 0}</div>
        </div>
        <div class="kpi-card">
            <h3>节点单元</h3>
            <div class="value">${data.stats.node_count || 0}</div>
        </div>
        <div class="kpi-card">
            <h3>设施单元</h3>
            <div class="value">${data.stats.facility_count || 0}</div>
        </div>
        <div class="kpi-card">
            <h3>路网记录</h3>
            <div class="value">${data.stats.network_count || 0}</div>
        </div>
    `;

    // LOS分布饼图
    renderLOSChart(data.los_distribution);

    // 风险分布饼图
    renderRiskChart(data.risk_distribution);
}

// LOS等级分布图表
function renderLOSChart(data) {
    const chartDom = document.getElementById('los-chart');
    const chart = echarts.init(chartDom);

    const option = {
        title: {
            text: 'LOS等级分布',
            left: 'center'
        },
        tooltip: {
            trigger: 'item',
            formatter: '{b}: {c} ({d}%)'
        },
        legend: {
            orient: 'vertical',
            left: 'left'
        },
        series: [{
            name: 'LOS等级',
            type: 'pie',
            radius: '50%',
            data: data.map(item => ({
                name: `LOS ${item.los_level}`,
                value: item.count
            })),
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
}

// 风险等级分布图表
function renderRiskChart(data) {
    const chartDom = document.getElementById('risk-chart');
    const chart = echarts.init(chartDom);

    const option = {
        title: {
            text: '风险等级分布',
            left: 'center'
        },
        tooltip: {
            trigger: 'item',
            formatter: '{b}: {c} ({d}%)'
        },
        legend: {
            orient: 'vertical',
            left: 'left'
        },
        series: [{
            name: '风险等级',
            type: 'pie',
            radius: '50%',
            data: data.map(item => ({
                name: item.risk_level,
                value: item.count
            })),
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
}

// 节点分析模块
async function loadNodes() {
    const data = await loadData('nodes');
    if (!data) return;

    // 节点排名柱状图
    renderNodesRankingChart(data.ranking.slice(0, 10));

    // 节点列表表格
    renderNodesTable(data.list.slice(0, 20));
}

function renderNodesRankingChart(data) {
    const chartDom = document.getElementById('nodes-ranking-chart');
    const chart = echarts.init(chartDom);

    const option = {
        title: {
            text: '节点V/C比排名 TOP10',
            left: 'center'
        },
        tooltip: {
            trigger: 'axis',
            axisPointer: {
                type: 'shadow'
            }
        },
        grid: {
            left: '3%',
            right: '4%',
            bottom: '3%',
            containLabel: true
        },
        xAxis: {
            type: 'value'
        },
        yAxis: {
            type: 'category',
            data: data.map(item => item.unit_id.substring(0, 20))
        },
        series: [{
            name: 'V/C比',
            type: 'bar',
            data: data.map(item => item.max_vc_ratio),
            itemStyle: {
                color: new echarts.graphic.LinearGradient(0, 0, 1, 0, [
                    { offset: 0, color: '#667eea' },
                    { offset: 1, color: '#764ba2' }
                ])
            }
        }]
    };

    chart.setOption(option);
}

function renderNodesTable(data) {
    const table = document.getElementById('nodes-table');

    let html = `
        <thead>
            <tr>
                <th>节点ID</th>
                <th>V/C比</th>
                <th>平均流量</th>
                <th>P85流量</th>
                <th>容量</th>
                <th>LOS等级</th>
            </tr>
        </thead>
        <tbody>
    `;

    data.forEach(node => {
        html += `
            <tr>
                <td>${node.unit_id}</td>
                <td>${(node.max_vc_ratio || 0).toFixed(4)}</td>
                <td>${(node.avg_flow || 0).toFixed(0)}</td>
                <td>${(node.p85_flow || 0).toFixed(0)}</td>
                <td>${node.capacity || 'N/A'}</td>
                <td><span class="los-badge los-${node.los || 'A'}">${node.los || 'A'}</span></td>
            </tr>
        `;
    });

    html += '</tbody>';
    table.innerHTML = html;
}

// 设施分析模块
async function loadFacilities() {
    const data = await loadData('facilities');
    if (!data) return;

    // 设施类型分布图表
    renderFacilitiesChart(data.types);

    // 设施列表表格
    renderFacilitiesTable(data.list.slice(0, 20));
}

function renderFacilitiesChart(data) {
    const chartDom = document.getElementById('facilities-chart');
    const chart = echarts.init(chartDom);

    const option = {
        title: {
            text: '设施类型分布',
            left: 'center'
        },
        tooltip: {
            trigger: 'item'
        },
        legend: {
            orient: 'vertical',
            left: 'left'
        },
        series: [{
            name: '设施数量',
            type: 'pie',
            radius: '50%',
            data: data.map(item => ({
                name: item.facility_type,
                value: item.count
            }))
        }]
    };

    chart.setOption(option);
}

function renderFacilitiesTable(data) {
    const table = document.getElementById('facilities-table');

    let html = `
        <thead>
            <tr>
                <th>设施ID</th>
                <th>V/C比</th>
                <th>平均流量</th>
                <th>平均速度</th>
            </tr>
        </thead>
        <tbody>
    `;

    data.forEach(facility => {
        html += `
            <tr>
                <td>${facility.facility_id}</td>
                <td>${(facility.max_vc_ratio || 0).toFixed(4)}</td>
                <td>${(facility.avg_flow || 0).toFixed(0)}</td>
                <td>${(facility.avg_speed || 0).toFixed(0)} km/h</td>
            </tr>
        `;
    });

    html += '</tbody>';
    table.innerHTML = html;
}

// 路网分析模块
async function loadNetwork() {
    const data = await loadData('network');
    if (!data) return;

    // 路网性能趋势图
    renderNetworkChart(data.performance);

    // 路网汇总表格
    renderNetworkTable(data.summary);
}

function renderNetworkChart(data) {
    const chartDom = document.getElementById('network-chart');
    const chart = echarts.init(chartDom);

    const hours = [...new Set(data.map(item => item.hour))].sort((a, b) => a - b);
    const patterns = [...new Set(data.map(item => item.pattern_type))];

    const series = patterns.map(pattern => ({
        name: pattern,
        type: 'line',
        data: hours.map(hour => {
            const item = data.find(d => d.pattern_type === pattern && d.hour === hour);
            return item ? item.peak_vc_network : null;
        })
    }));

    const option = {
        title: {
            text: '路网V/C比时段分布',
            left: 'center'
        },
        tooltip: {
            trigger: 'axis'
        },
        legend: {
            data: patterns,
            bottom: 10
        },
        grid: {
            left: '3%',
            right: '4%',
            bottom: '15%',
            containLabel: true
        },
        xAxis: {
            type: 'category',
            boundaryGap: false,
            data: hours
        },
        yAxis: {
            type: 'value',
            name: 'V/C比'
        },
        series: series
    };

    chart.setOption(option);
}

function renderNetworkTable(data) {
    const table = document.getElementById('network-table');

    let html = `
        <thead>
            <tr>
                <th>路网ID</th>
                <th>模式类型</th>
                <th>平均V/C比</th>
                <th>平均流量</th>
                <th>平均速度</th>
            </tr>
        </thead>
        <tbody>
    `;

    data.forEach(item => {
        html += `
            <tr>
                <td>${item.network_id}</td>
                <td>${item.pattern_type}</td>
                <td>${(item.avg_vc_ratio || 0).toFixed(4)}</td>
                <td>${(item.avg_flow || 0).toFixed(0)}</td>
                <td>${(item.avg_speed || 0).toFixed(0)} km/h</td>
            </tr>
        `;
    });

    html += '</tbody>';
    table.innerHTML = html;
}

// 风险评估模块
async function loadRisk() {
    const data = await loadData('risk');
    if (!data) return;

    // 风险评分分布图
    renderRiskDetailChart(data.assessments);

    // 风险评估表格
    renderRiskTable(data.assessments);
}

function renderRiskDetailChart(data) {
    const chartDom = document.getElementById('risk-detail-chart');
    const chart = echarts.init(chartDom);

    const option = {
        title: {
            text: '风险评分分布',
            left: 'center'
        },
        tooltip: {
            trigger: 'axis',
            axisPointer: {
                type: 'shadow'
            }
        },
        grid: {
            left: '3%',
            right: '4%',
            bottom: '3%',
            containLabel: true
        },
        xAxis: {
            type: 'category',
            data: data.map(item => item.unit_id.substring(0, 15))
        },
        yAxis: {
            type: 'value',
            name: '风险评分'
        },
        series: [{
            name: '风险评分',
            type: 'bar',
            data: data.map(item => item.risk_score || 0),
            itemStyle: {
                color: function(params) {
                    const score = params.value;
                    if (score >= 80) return '#f5222d';
                    if (score >= 60) return '#fa8c16';
                    if (score >= 40) return '#faad14';
                    return '#52c41a';
                }
            }
        }]
    };

    chart.setOption(option);
}

function renderRiskTable(data) {
    const table = document.getElementById('risk-table');

    let html = `
        <thead>
            <tr>
                <th>节点ID</th>
                <th>评估日期</th>
                <th>风险等级</th>
                <th>风险评分</th>
                <th>建议措施</th>
            </tr>
        </thead>
        <tbody>
    `;

    data.forEach(item => {
        html += `
            <tr>
                <td>${item.unit_id}</td>
                <td>${item.assessment_date}</td>
                <td><span class="risk-badge risk-${item.risk_level}">${item.risk_level}</span></td>
                <td>${item.risk_score || 'N/A'}</td>
                <td>${item.recommendations || '无'}</td>
            </tr>
        `;
    });

    html += '</tbody>';
    table.innerHTML = html;
}

// 优化建议模块
async function loadRecommendations() {
    const data = await loadData('recommendations');
    if (!data) return;

    renderRecommendationsTable(data.recommendations);
}

function renderRecommendationsTable(data) {
    const table = document.getElementById('recommendations-table');

    let html = `
        <thead>
            <tr>
                <th>ID</th>
                <th>目标类型</th>
                <th>目标ID</th>
                <th>类别</th>
                <th>优先级</th>
                <th>状态</th>
                <th>描述</th>
            </tr>
        </thead>
        <tbody>
    `;

    if (data && data.length > 0) {
        data.forEach(item => {
            html += `
                <tr>
                    <td>${item.id}</td>
                    <td>${item.target_type}</td>
                    <td>${item.target_id}</td>
                    <td>${item.category}</td>
                    <td><span class="risk-badge risk-${item.priority_level}">${item.priority_level}</span></td>
                    <td>${item.status}</td>
                    <td>${item.description || '暂无描述'}</td>
                </tr>
            `;
        });
    } else {
        html += '<tr><td colspan="7" style="text-align:center">暂无优化建议数据</td></tr>';
    }

    html += '</tbody>';
    table.innerHTML = html;
}

// 页面加载时初始化
document.addEventListener('DOMContentLoaded', function() {
    loadOverview();
});
