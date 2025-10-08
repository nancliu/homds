# ============================================================================
# v0.8.0 KPI系统 - 批量计算所有批次的基础KPI
# ============================================================================
# 功能: 循环所有批次，并为每个批次计算gantry, tollsquare, 和 od 的KPI
# 用法: powershell -File scripts/powershell/run_all_kpi_calculations.ps1
# ============================================================================

$ErrorActionPreference = 'Stop'

# 进入项目根目录
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent (Split-Path -Parent $scriptDir)
Set-Location -Path $projectRoot

# 1. 从数据库获取所有唯一的批次ID
Write-Host "Fetching all batch IDs from baseline tables..." -ForegroundColor Cyan
$batchIdsQuery = "SELECT DISTINCT batch_id FROM baseline.baseflow_pattern_gantry UNION SELECT DISTINCT batch_id FROM baseline.baseflow_pattern_tollsquare_on UNION SELECT DISTINCT batch_id FROM baseline.baseflow_pattern_od ORDER BY 1;"
$batchIds = psql -t -c $batchIdsQuery | ForEach-Object { $_.Trim() } | Where-Object { $_ }

if ($batchIds.Count -eq 0) {
    Write-Error "No batch IDs found. Aborting."
    exit 1
}

Write-Host ("Found {0} batch IDs to process." -f $batchIds.Count) -ForegroundColor Green

# 2. 循环遍历每个批次ID并执行计算
foreach ($batchId in $batchIds) {
    Write-Host ("`nProcessing batch: {0}" -f $batchId) -ForegroundColor Yellow
    
    # 2.1 计算 Gantry KPI
    try {
        Write-Host "  - Calculating gantry KPIs..."
        psql -v ON_ERROR_STOP=1 -c "SELECT highway.calculate_batch_kpi('$batchId', 'gantry');"
    } catch {
        Write-Warning "    Failed to calculate gantry KPIs for batch $batchId. Error: $_"
    }

    # 已移除：收费广场与OD KPI单独汇总，统一由 batch_kpi_summary 覆盖
}

Write-Host "`nAll KPI calculations completed for all batches." -ForegroundColor Green
exit 0
