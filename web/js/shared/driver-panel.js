/**
 * Driver Analysis Panel Component
 * 
 * Implements driver factor attribution analysis UI following Constitution XI (SRP).
 * Each function has a single responsibility for driver analysis display.
 */

class DriverAnalysisPanel {
    constructor() {
        this.panel = null;
        this.chart = null;
        this.isVisible = false;
    }

    /**
     * Show driver analysis panel with data
     * @param {Object} data - Driver analysis data
     * @param {string} batchId - Batch ID
     * @param {string} kpiName - KPI name
     */
    show(data, batchId, kpiName) {
        if (!data || !data.drivers || data.drivers.length === 0) {
            this.showNoDriversMessage(batchId, kpiName);
            return;
        }

        this.createPanel();
        this.renderDriverData(data, batchId, kpiName);
        this.renderRadarChart(data.drivers);
        this.renderContributionTable(data.drivers);
        this.showPanel();
    }

    /**
     * Create the modal panel structure
     */
    createPanel() {
        if (this.panel) {
            this.panel.remove();
        }

        this.panel = document.createElement('div');
        this.panel.className = 'modal fade';
        this.panel.id = 'driverAnalysisModal';
        this.panel.innerHTML = `
            <div class="modal-dialog modal-lg">
                <div class="modal-content">
                    <div class="modal-header">
                        <h5 class="modal-title">驱动因素分析</h5>
                        <button type="button" class="btn-close" data-bs-dismiss="modal"></button>
                    </div>
                    <div class="modal-body">
                        <div class="row">
                            <div class="col-md-6">
                                <div id="driverRadarChart" style="height: 300px;"></div>
                            </div>
                            <div class="col-md-6">
                                <div id="driverContributionTable"></div>
                            </div>
                        </div>
                        <div class="row mt-3">
                            <div class="col-12">
                                <div id="driverEvidenceText"></div>
                            </div>
                        </div>
                    </div>
                    <div class="modal-footer">
                        <button type="button" class="btn btn-secondary" data-bs-dismiss="modal">关闭</button>
                    </div>
                </div>
            </div>
        `;

        document.body.appendChild(this.panel);
    }

    /**
     * Render driver analysis data
     * @param {Object} data - Driver analysis data
     * @param {string} batchId - Batch ID
     * @param {string} kpiName - KPI name
     */
    renderDriverData(data, batchId, kpiName) {
        const title = this.panel.querySelector('.modal-title');
        title.textContent = `驱动因素分析 - ${batchId}`;
        
        // Update subtitle with KPI info
        const subtitle = this.panel.querySelector('.modal-subtitle') || 
                        this.createSubtitle();
        subtitle.textContent = `目标KPI: ${this.getKPIDisplayName(kpiName)}`;
    }

    /**
     * Create subtitle element
     * @returns {HTMLElement} Subtitle element
     */
    createSubtitle() {
        const subtitle = document.createElement('div');
        subtitle.className = 'modal-subtitle text-muted small';
        const header = this.panel.querySelector('.modal-header');
        header.appendChild(subtitle);
        return subtitle;
    }

    /**
     * Render radar chart for driver factors (T025 - ECharts radar显示Top 2)
     * @param {Array} drivers - Driver factors data (max 2 drivers)
     */
    renderRadarChart(drivers) {
        const container = this.panel.querySelector('#driverRadarChart');

        // Initialize ECharts
        this.chart = echarts.init(container);

        // Prepare radar chart data - indicator for each driver factor
        const indicator = drivers.map(driver => ({
            name: this.getFactorDisplayName(driver.factor_name),
            max: 100  // Contribution percentage max is 100
        }));

        // Series data - all contribution values in a single array
        const contributionValues = drivers.map(driver => driver.contribution_pct);

        const option = {
            title: {
                text: '驱动因素贡献度 (Top 2)',
                left: 'center',
                textStyle: { fontSize: 14 }
            },
            tooltip: {
                trigger: 'item'
            },
            radar: {
                indicator: indicator,
                radius: '65%',
                splitNumber: 4,
                name: {
                    textStyle: {
                        fontSize: 12
                    }
                }
            },
            series: [{
                name: '贡献度',
                type: 'radar',
                data: [{
                    value: contributionValues,
                    name: '驱动因素贡献度',
                    itemStyle: {
                        color: '#5470c6'
                    },
                    areaStyle: {
                        opacity: 0.3
                    }
                }]
            }]
        };

        this.chart.setOption(option);
    }

    /**
     * Render contribution table (T026 - 显示贡献度≥10%、显著性p<0.05)
     * @param {Array} drivers - Driver factors data (already filtered by service)
     */
    renderContributionTable(drivers) {
        const container = this.panel.querySelector('#driverContributionTable');

        const table = document.createElement('table');
        table.className = 'table table-striped table-sm';

        const thead = document.createElement('thead');
        thead.innerHTML = `
            <tr>
                <th>排名</th>
                <th>驱动因素</th>
                <th>贡献度</th>
                <th>相关性 (r)</th>
                <th>显著性</th>
            </tr>
        `;

        const tbody = document.createElement('tbody');
        drivers.forEach((driver, index) => {
            const row = document.createElement('tr');
            const isSignificant = driver.p_value !== undefined && driver.p_value < 0.05;

            row.innerHTML = `
                <td><strong>${index + 1}</strong></td>
                <td>${this.getFactorDisplayName(driver.factor_name)}</td>
                <td>
                    <div class="progress" style="height: 20px;">
                        <div class="progress-bar ${this.getContributionBarClass(driver.contribution_pct)}"
                             role="progressbar"
                             style="width: ${driver.contribution_pct}%"
                             aria-valuenow="${driver.contribution_pct}"
                             aria-valuemin="0" aria-valuemax="100">
                            ${driver.contribution_pct.toFixed(1)}%
                        </div>
                    </div>
                </td>
                <td>
                    <span class="badge ${this.getCorrelationBadgeClass(driver.correlation_coefficient)}">
                        ${driver.correlation_coefficient.toFixed(3)}
                    </span>
                </td>
                <td>
                    ${isSignificant ?
                        '<span class="badge bg-success" title="p<0.05">显著</span>' :
                        '<span class="badge bg-secondary" title="p≥0.05">不显著</span>'}
                    ${driver.p_value !== undefined ?
                        `<br><small class="text-muted">p=${driver.p_value.toFixed(4)}</small>` : ''}
                </td>
            `;
            tbody.appendChild(row);
        });

        table.appendChild(thead);
        table.appendChild(tbody);
        container.innerHTML = '';  // Clear previous content
        container.appendChild(table);

        // Add note about filtering criteria
        const note = document.createElement('div');
        note.className = 'alert alert-info mt-2 small';
        note.innerHTML = `
            <i class="fas fa-info-circle"></i>
            仅显示贡献度≥10%且统计显著性p<0.05的驱动因素（最多2个）
        `;
        container.appendChild(note);
    }

    /**
     * Show evidence text
     * @param {Array} drivers - Driver factors data
     */
    renderEvidenceText(drivers) {
        const container = this.panel.querySelector('#driverEvidenceText');
        
        const evidenceCard = document.createElement('div');
        evidenceCard.className = 'card';
        evidenceCard.innerHTML = `
            <div class="card-header">
                <h6 class="mb-0">分析证据</h6>
            </div>
            <div class="card-body">
                ${drivers.map(driver => `
                    <p class="mb-2">
                        <strong>${this.getFactorDisplayName(driver.factor_name)}:</strong>
                        ${driver.evidence_text}
                    </p>
                `).join('')}
            </div>
        `;
        
        container.appendChild(evidenceCard);
    }

    /**
     * Show panel using Bootstrap modal
     */
    showPanel() {
        const modal = new bootstrap.Modal(this.panel);
        modal.show();
        this.isVisible = true;
        
        // Handle modal close
        this.panel.addEventListener('hidden.bs.modal', () => {
            this.isVisible = false;
            this.cleanup();
        });
    }

    /**
     * Show message when no drivers found
     * @param {string} batchId - Batch ID
     * @param {string} kpiName - KPI name
     */
    showNoDriversMessage(batchId, kpiName) {
        this.createPanel();
        
        const body = this.panel.querySelector('.modal-body');
        body.innerHTML = `
            <div class="text-center py-4">
                <i class="fas fa-info-circle fa-3x text-muted mb-3"></i>
                <h5>无显著驱动因素</h5>
                <p class="text-muted">
                    批次 ${batchId} 的 ${this.getKPIDisplayName(kpiName)} 指标未发现显著驱动因素。
                    该批次可能处于正常状态。
                </p>
            </div>
        `;
        
        this.showPanel();
    }

    /**
     * Get KPI display name
     * @param {string} kpiName - KPI name
     * @returns {string} Display name
     */
    getKPIDisplayName(kpiName) {
        const displayNames = {
            'speed_mean': '平均速度',
            'flow_p85': '流量P85',
            'flow_p95': '流量P95',
            'mtt_mean': '平均行程时间',
            'capacity_utilization': '容量利用率',
            'congestion_hours': '拥堵小时数'
        };
        return displayNames[kpiName] || kpiName;
    }

    /**
     * Get factor display name
     * @param {string} factorName - Factor name
     * @returns {string} Display name
     */
    getFactorDisplayName(factorName) {
        const displayNames = {
            'flow_p85': '流量P85',
            'flow_p95': '流量P95',
            'speed_mean': '平均速度',
            'speed_std': '速度标准差',
            'mtt_mean': '平均行程时间',
            'capacity_utilization': '容量利用率',
            'congestion_hours': '拥堵小时数',
            'speed_volatility_index': '速度波动指数'
        };
        return displayNames[factorName] || factorName;
    }

    /**
     * Get correlation badge class
     * @param {number} correlation - Correlation coefficient
     * @returns {string} Badge class
     */
    getCorrelationBadgeClass(correlation) {
        const absCorr = Math.abs(correlation);
        if (absCorr > 0.7) return 'bg-danger';
        if (absCorr > 0.3) return 'bg-warning';
        return 'bg-secondary';
    }

    /**
     * Get contribution progress bar class
     * @param {number} contribution - Contribution percentage
     * @returns {string} Progress bar class
     */
    getContributionBarClass(contribution) {
        if (contribution >= 50) return 'bg-danger';     // High contribution (red)
        if (contribution >= 30) return 'bg-warning';    // Medium contribution (yellow)
        if (contribution >= 10) return 'bg-info';       // Low-medium contribution (blue)
        return 'bg-secondary';                          // Very low contribution (gray)
    }

    /**
     * Cleanup resources
     */
    cleanup() {
        if (this.chart) {
            this.chart.dispose();
            this.chart = null;
        }
        if (this.panel) {
            this.panel.remove();
            this.panel = null;
        }
    }
}

// Export for global use
window.DriverAnalysisPanel = DriverAnalysisPanel;
