$ErrorActionPreference = 'Stop'

# 设定工作目录到项目根目录
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location -Path $projectRoot

Write-Host "" 
Write-Host "===============================================" -ForegroundColor Cyan
Write-Host " HOMDS v0.8.0 Phase 1: KPI计算引擎开发" -ForegroundColor Cyan
Write-Host "===============================================" -ForegroundColor Cyan

# 基础检查：psql 与 Node 工具
function Test-ToolExists {
    param([string]$Name)
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    return [bool]$cmd
}

if (-not (Test-ToolExists -Name 'psql')) {
    Write-Host "未检测到 psql，请先安装 PostgreSQL 客户端并配置 PATH。" -ForegroundColor Red
    exit 1
}
if (-not (Test-ToolExists -Name 'node')) {
    Write-Host "未检测到 Node.js，请先安装 Node.js。" -ForegroundColor Red
    exit 1
}
if (-not (Test-ToolExists -Name 'npm')) {
    Write-Host "未检测到 npm，请先安装 Node.js。" -ForegroundColor Red
    exit 1
}

# 使用统一的 psql 执行器
$psqlExec = Join-Path -Path $projectRoot -ChildPath 'scripts/sql_runner/psql_exec.ps1'
if (-not (Test-Path $psqlExec)) {
    Write-Host "缺少执行器: scripts/sql_runner/psql_exec.ps1" -ForegroundColor Red
    exit 1
}

function Invoke-SqlFile {
    param([string]$RelativePath)
    $sqlPath = Join-Path -Path $projectRoot -ChildPath $RelativePath
    if (-not (Test-Path $sqlPath)) {
        Write-Host ("跳过(不存在): {0}" -f $RelativePath) -ForegroundColor DarkGray
        return
    }
    Write-Host ("执行SQL: {0}" -f $RelativePath) -ForegroundColor Yellow
    & powershell -ExecutionPolicy Bypass -File $psqlExec -SqlFile $RelativePath
    if ($LASTEXITCODE -ne 0) { throw "执行失败: $RelativePath" }
}

# ============================================================================
# v0.8.0 Phase 1A: 创建KPI系统表结构
# ============================================================================
Write-Host "\n[1/4] v0.8.0 Phase 1A - 创建KPI系统表结构" -ForegroundColor Green

$kpiTables = @(
    'sql/v0.8.0_kpi_system/01_schema/01_create_batch_kpi_summary.sql',
    'sql/v0.8.0_kpi_system/01_schema/02_create_weekly_pattern_kpi.sql',
    'sql/v0.8.0_kpi_system/01_schema/03_create_truck_impact_analysis.sql',
    'sql/v0.8.0_kpi_system/01_schema/04_create_weather_impact_analysis.sql',
    'sql/v0.8.0_kpi_system/01_schema/05_create_historical_baseline.sql',
    'sql/v0.8.0_kpi_system/01_schema/06_create_kpi_trend_alert.sql',
    'sql/v0.8.0_kpi_system/01_schema/07_create_entity_distance.sql',
    'sql/v0.8.0_kpi_system/01_schema/08_create_kpi_tollsquare.sql',
    'sql/v0.8.0_kpi_system/01_schema/09_create_kpi_od.sql'
)

foreach ($table in $kpiTables) { 
    Invoke-SqlFile -RelativePath $table 
}

# ============================================================================
# v0.8.0 Phase 1B: 创建KPI计算函数
# ============================================================================
Write-Host "\n[2/4] v0.8.0 Phase 1B - 创建KPI计算函数" -ForegroundColor Green

$kpiFunctions = @(
    'sql/v0.8.0_kpi_system/02_functions/01_calculate_batch_kpi.sql',
    'sql/v0.8.0_kpi_system/02_functions/02_calculate_weekly_pattern_kpi.sql',
    'sql/v0.8.0_kpi_system/02_functions/03_calculate_truck_impact.sql',
    'sql/v0.8.0_kpi_system/02_functions/04_update_historical_baseline.sql',
    'sql/v0.8.0_kpi_system/02_functions/05_detect_kpi_trend.sql',
    'sql/v0.8.0_kpi_system/02_functions/06_analyze_trend_driver.sql',
    'sql/v0.8.0_kpi_system/02_functions/07_calculate_kpi_tollsquare.sql',
    'sql/v0.8.0_kpi_system/02_functions/08_calculate_kpi_od.sql'
)

foreach ($func in $kpiFunctions) { 
    Invoke-SqlFile -RelativePath $func 
}

# ============================================================================
# v0.8.0 Phase 1C: 验证KPI系统完整性
# ============================================================================
Write-Host "\n[3/4] v0.8.0 Phase 1C - 验证KPI系统完整性" -ForegroundColor Green

# 验证KPI表是否创建成功
Write-Host "验证KPI表创建状态..." -ForegroundColor Yellow
$requiredTables = @(
    'batch_kpi_summary',
    'weekly_pattern_kpi',
    'truck_impact_analysis',
    'weather_impact_analysis',
    'historical_baseline',
    'kpi_trend_alert',
    'entity_distance',
    'kpi_tollsquare_summary',
    'kpi_od_summary'
)

$missingTables = @()
foreach ($table in $requiredTables) {
    $exists = psql -P pager=off -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'highway' AND table_name = '$table';" 2>$null
    if ($exists -and $exists.Trim() -eq "0") {
        $missingTables += $table
    }
}

if ($missingTables.Count -gt 0) {
    Write-Host "❌ 缺失KPI表: $($missingTables -join ', ')" -ForegroundColor Red
    Write-Host "请检查SQL文件是否正确执行" -ForegroundColor Yellow
    exit 1
} else {
    Write-Host "✅ 所有KPI表已创建" -ForegroundColor Green
}

# 验证KPI函数是否创建成功
Write-Host "验证KPI函数创建状态..." -ForegroundColor Yellow
$requiredFunctions = @(
    'calculate_batch_kpi',
    'calculate_weekly_pattern_kpi', 
    'calculate_truck_impact',
    'update_historical_baseline',
    'detect_kpi_trend',
    'analyze_trend_driver',
    'calculate_kpi_tollsquare',
    'calculate_kpi_od'
)

$missingFunctions = @()
foreach ($func in $requiredFunctions) {
    $exists = psql -P pager=off -t -c "SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema = 'highway' AND routine_name = '$func';" 2>$null
    if ($exists -and $exists.Trim() -eq "0") {
        $missingFunctions += $func
    }
}

if ($missingFunctions.Count -gt 0) {
    Write-Host "❌ 缺失KPI函数: $($missingFunctions -join ', ')" -ForegroundColor Red
    Write-Host "请检查SQL文件是否正确执行" -ForegroundColor Yellow
    exit 1
} else {
    Write-Host "✅ 所有KPI函数已创建" -ForegroundColor Green
}

# ============================================================================
# v0.8.0 Phase 1D: 执行批次KPI计算
# ============================================================================
Write-Host "\n[4/4] v0.8.0 Phase 1D - 执行批次KPI计算" -ForegroundColor Green

# 获取所有可用批次ID
Write-Host "发现可用批次..." -ForegroundColor Yellow
$batchQuery = @"
SELECT DISTINCT batch_id 
FROM baseline.baseflow_pattern_gantry 
WHERE batch_id IS NOT NULL 
ORDER BY batch_id;
"@

$batchIds = @()
try {
    $result = psql -P pager=off -t -c $batchQuery
    if ($LASTEXITCODE -eq 0 -and $result) {
        $batchIds = $result.Trim() -split "`n" | Where-Object { $_.Trim() -ne "" }
        Write-Host "发现 $($batchIds.Count) 个批次: $($batchIds -join ', ')" -ForegroundColor Cyan
    } else {
        Write-Host "未发现批次数据，跳过批次处理" -ForegroundColor Yellow
    }
} catch {
    Write-Host "查询批次失败: $($_.Exception.Message)" -ForegroundColor Red
}

# 处理每个批次
if ($batchIds.Count -gt 0) {
    $totalBatches = $batchIds.Count
    $currentBatch = 0
    
    foreach ($batchId in $batchIds) {
        $currentBatch++
        Write-Host "`n[$currentBatch/$totalBatches] 计算批次KPI: $batchId" -ForegroundColor Green
        
        # 计算Gantry KPI
        Write-Host "  -> 计算Gantry KPI..." -ForegroundColor Yellow
        psql -P pager=off -c "SELECT highway.calculate_batch_kpi('$batchId', 'gantry');"
        
        # 计算Tollsquare KPI
        Write-Host "  -> 计算Tollsquare KPI..." -ForegroundColor Yellow
        psql -P pager=off -c "SELECT highway.calculate_kpi_tollsquare('$batchId');"
        
        # 计算OD KPI
        Write-Host "  -> 计算OD KPI..." -ForegroundColor Yellow
        psql -P pager=off -c "SELECT highway.calculate_kpi_od('$batchId');"
        
        # 计算周模式KPI
        Write-Host "  -> 计算周模式KPI..." -ForegroundColor Yellow
        psql -P pager=off -c "SELECT highway.calculate_weekly_pattern_kpi('$batchId');"
        
        # 计算货车影响分析
        Write-Host "  -> 计算货车影响分析..." -ForegroundColor Yellow
        psql -P pager=off -c "SELECT highway.calculate_truck_impact('$batchId');"
        
        Write-Host "  ✓ 批次 $batchId KPI计算完成" -ForegroundColor Green
    }
    
    # 验证KPI计算结果
    Write-Host "`n验证KPI计算结果..." -ForegroundColor Cyan
    psql -P pager=off -c @"
SELECT 
  'Batch KPI' as data_type,
  batch_id,
  COUNT(*) as records,
  MIN(created_at) as first_update,
  MAX(created_at) as last_update
FROM highway.batch_kpi_summary 
WHERE batch_id IN ($($batchIds -join "','" | ForEach-Object { "'$_'" }))
GROUP BY batch_id 
UNION ALL
SELECT 
  'Weekly Pattern' as data_type,
  batch_id,
  COUNT(*) as records,
  MIN(created_at) as first_update,
  MAX(created_at) as last_update
FROM highway.weekly_pattern_kpi 
WHERE batch_id IN ($($batchIds -join "','" | ForEach-Object { "'$_'" }))
GROUP BY batch_id 
UNION ALL
SELECT 
  'Truck Impact' as data_type,
  batch_id,
  COUNT(*) as records,
  MIN(created_at) as first_update,
  MAX(created_at) as last_update
FROM highway.truck_impact_analysis 
WHERE batch_id IN ($($batchIds -join "','" | ForEach-Object { "'$_'" }))
GROUP BY batch_id 
ORDER BY data_type, batch_id;
"@
} else {
    Write-Host "未发现批次数据，跳过批次处理" -ForegroundColor Yellow
}

# ============================================================================
# 可选：运行E2E测试
# ============================================================================
Write-Host "\n[可选] 运行E2E测试..." -ForegroundColor Green

# 检查是否有E2E测试
if (Test-Path "tests/e2e") {
    Write-Host "安装浏览器并运行E2E测试..." -ForegroundColor Yellow
    & npm run test:install --silent
    if ($LASTEXITCODE -ne 0) { 
        Write-Host "Playwright 浏览器安装失败，跳过测试" -ForegroundColor Yellow
    } else {
        & npx playwright test
        if ($LASTEXITCODE -ne 0) {
            Write-Host "E2E 测试存在失败，用例请参见报告。" -ForegroundColor Yellow
        }
        
        $reportDir = Join-Path -Path $projectRoot -ChildPath 'test-results/html-report'
        Write-Host "HTML测试报告: $reportDir" -ForegroundColor Cyan
    }
} else {
    Write-Host "未发现E2E测试目录，跳过测试" -ForegroundColor Yellow
}

Write-Host "\n===============================================" -ForegroundColor Cyan
Write-Host " v0.8.0 Phase 1: KPI计算引擎开发完成" -ForegroundColor Cyan
Write-Host "===============================================" -ForegroundColor Cyan
Write-Host ""

exit 0
