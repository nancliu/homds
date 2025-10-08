param(
    [string]$SchemaDir = 'sql/v0.8.0_kpi_system/01_schema',
    [switch]$Execute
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

# 获取SQL文件（按名称排序）
$sqlFiles = Get-ChildItem -Path $targetPath -Filter '*.sql' | Sort-Object Name
if ($sqlFiles.Count -eq 0) {
    Write-Error "No SQL files found under $targetPath"
    exit 1
}

Write-Host "KPI架构分步执行向导（默认不自动执行）" -ForegroundColor Cyan
Write-Host "目录: $targetPath" -ForegroundColor Cyan

# 展示清单与逐条命令
$index = 1
foreach ($file in $sqlFiles) {
    $rel = $file.FullName.Replace($projectRoot + [System.IO.Path]::DirectorySeparatorChar, '')
    Write-Host ("[{0}] {1}" -f $index, $rel) -ForegroundColor Yellow
    Write-Host ("    命令: scripts\\sql_runner\\psql_exec.ps1 -SqlFile `"{0}`"" -f $rel) -ForegroundColor DarkGray
    $index += 1
}

if (-not $Execute) {
    Write-Host "\n说明: 为避免不可挽回错误，本向导默认不执行任何SQL。请复制上方命令逐条执行。" -ForegroundColor Green
    exit 0
}

# 执行模式：逐条确认
Write-Host "\n进入执行模式：每个SQL会单独确认，拒绝将跳过该文件。" -ForegroundColor Green

$index = 1
foreach ($file in $sqlFiles) {
    $rel = $file.FullName.Replace($projectRoot + [System.IO.Path]::DirectorySeparatorChar, '')
    Write-Host ("\n[{0}] 准备执行: {1}" -f $index, $rel) -ForegroundColor Yellow
    $answer = Read-Host "是否执行该SQL? 输入 y 继续，其他键跳过"
    if ($answer -ne 'y') {
        Write-Host "跳过: $rel" -ForegroundColor DarkYellow
        $index += 1
        continue
    }
    & scripts/sql_runner/psql_exec.ps1 -SqlFile $rel
    $index += 1
}

Write-Host "\n分步执行完成。" -ForegroundColor Green
exit 0


