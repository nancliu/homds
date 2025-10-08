$ErrorActionPreference = 'Stop'

# 设定工作目录到项目根目录
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location -Path $projectRoot

Write-Host "" 
Write-Host "===============================================" -ForegroundColor Cyan
Write-Host " Phase 2 自动化执行 + E2E 测试报告" -ForegroundColor Cyan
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

# Phase 2A
Write-Host "\n[1/4] Phase 2A - 多尺度基准建立" -ForegroundColor Green
$phase2A = @(
    'sql/01_schema/02_create_route_code_mapping.sql',
    'sql/01_schema/04_create_route_baseline_table.sql',
    'sql/01_schema/04_create_section_baseline_table.sql',
    'sql/01_schema/04_create_demonstration_baseline_table.sql',
    'sql/01_schema/05_create_multidim_aggregation_functions.sql'
)
foreach ($f in $phase2A) { Invoke-SqlFile -RelativePath $f }

# Phase 2B
Write-Host "\n[2/4] Phase 2B - 收费广场基准" -ForegroundColor Green
$phase2B = @(
    'sql/01_schema/06_create_tollsquare_baseline_tables.sql',
    'sql/01_schema/07_create_tollsquare_import_function.sql',
    'sql/01_schema/08_create_multi_batch_import_function.sql'
)
foreach ($f in $phase2B) { Invoke-SqlFile -RelativePath $f }

# Phase 2C
Write-Host "\n[3/4] Phase 2C - OD基准建立" -ForegroundColor Green
$phase2C = @(
    'sql/01_schema/09_create_od_import_function.sql',
    'sql/01_schema/10_create_od_import_function_optimized.sql',
    'sql/01_schema/19_create_od_baseline_v2.sql',
    'sql/01_schema/20_initialize_top3000_od.sql'
)
foreach ($f in $phase2C) { Invoke-SqlFile -RelativePath $f }

# 可选：生成批次历程数据（若存在脚本）
$batchScript = 'scripts/powershell/generate_batch_history_v2.ps1'
if (Test-Path $batchScript) {
    Write-Host "\n[可选] 生成批次历程数据..." -ForegroundColor Green
    & powershell -ExecutionPolicy Bypass -File $batchScript
    if ($LASTEXITCODE -ne 0) {
        Write-Host "批次历程数据生成失败，但不阻断后续测试。" -ForegroundColor Yellow
    }
}

# 安装并运行 E2E 测试，生成 HTML 报告
Write-Host "\n[4/4] 安装浏览器并运行E2E测试" -ForegroundColor Green
& npm run test:install --silent
if ($LASTEXITCODE -ne 0) { throw 'Playwright 浏览器安装失败' }

& npx playwright test
if ($LASTEXITCODE -ne 0) {
    Write-Host "E2E 测试存在失败，用例请参见报告。" -ForegroundColor Yellow
}

$reportDir = Join-Path -Path $projectRoot -ChildPath 'test-results/html-report'
Write-Host "\n✓ 全流程结束。HTML报告: $reportDir" -ForegroundColor Cyan
exit 0


