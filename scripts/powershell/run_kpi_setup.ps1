param(
    [string]$SchemaDir = 'sql/v0.8.0_kpi_system/01_schema'
)

$ErrorActionPreference = 'Stop'

# 进入项目根目录
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location -Path $projectRoot

# 仅允许白名单目录，防止误用旧版或legacy SQL
$allowedRoot = Join-Path -Path $projectRoot -ChildPath 'sql/v0.8.0_kpi_system/01_schema'
$targetPath = Resolve-Path -Path $SchemaDir
if (-not ($targetPath -like "$allowedRoot*")) {
    Write-Error "Refused to run: target '$targetPath' not under allowed '$allowedRoot'"
    exit 1
}

# 按文件名排序执行，避免依赖问题
$sqlFiles = Get-ChildItem -Path $targetPath -Filter '*.sql' | Sort-Object Name
if ($sqlFiles.Count -eq 0) {
    Write-Error "No SQL files found under $targetPath"
    exit 1
}

Write-Host "Running KPI schema setup from: $targetPath" -ForegroundColor Cyan

foreach ($file in $sqlFiles) {
    $rel = $file.FullName.Replace($projectRoot + [System.IO.Path]::DirectorySeparatorChar, '')
    Write-Host "-> Executing $rel" -ForegroundColor Yellow
    & scripts/sql_runner/psql_exec.ps1 -SqlFile $rel
}

Write-Host "KPI schema setup completed." -ForegroundColor Green
exit 0


