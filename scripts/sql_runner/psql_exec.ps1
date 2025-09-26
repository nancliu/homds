param(
    [Parameter(Mandatory = $true)]
    [string]$SqlFile
)

$ErrorActionPreference = 'Stop'

# 定位项目根目录（脚本所在目录的上两级）
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location -Path $projectRoot

# 解析 SQL 文件路径（相对项目根）
$resolvedSqlPath = Resolve-Path -Path $SqlFile -ErrorAction SilentlyContinue
if (-not $resolvedSqlPath) {
    $candidate = Join-Path -Path $projectRoot -ChildPath $SqlFile
    if (Test-Path $candidate) {
        $resolvedSqlPath = Resolve-Path -Path $candidate
    }
}
if (-not $resolvedSqlPath) {
    Write-Error "SQL not found: $SqlFile"
    exit 1
}

# 从环境变量读取（仅 DB_*）
$dbHost = $env:DB_HOST
$dbPort = $env:DB_PORT
$dbName = $env:DB_NAME
$dbUser = $env:DB_USER
$dbPassword = $env:DB_PASSWORD

if (-not ($dbHost -and $dbPort -and $dbName -and $dbUser -and $dbPassword)) {
    # 回退读取 TOML 配置
    $tomlPath = Join-Path -Path $projectRoot -ChildPath 'config/database.toml'
    if (Test-Path $tomlPath) {
        $content = Get-Content -Path $tomlPath -Raw
        if (-not $dbHost) { $dbHost = [regex]::Match($content, 'host\s*=\s*"?([^"\r\n]+)"?').Groups[1].Value }
        if (-not $dbPort) { $dbPort = [regex]::Match($content, 'port\s*=\s*([0-9]+)').Groups[1].Value }
        if (-not $dbName) { $dbName = [regex]::Match($content, 'database\s*=\s*"?([^"\r\n]+)"?').Groups[1].Value }
        if (-not $dbUser) { $dbUser = [regex]::Match($content, 'user\s*=\s*"?([^"\r\n]+)"?').Groups[1].Value }
        if (-not $dbPassword) { $dbPassword = [regex]::Match($content, 'password\s*=\s*"?([^"\r\n]+)"?').Groups[1].Value }
    }
}

if (-not ($dbHost -and $dbPort -and $dbName -and $dbUser -and $dbPassword)) {
    Write-Error 'Database configuration is incomplete. Please set HOMDS_DB_* env vars or config/database.toml.'
    exit 1
}

# 为 psql 提供密码（仅当前进程环境）
$env:PGPASSWORD = $dbPassword

# 构建 psql 参数
$psqlArgs = @(
    '-h', $dbHost,
    '-p', $dbPort,
    '-U', $dbUser,
    '-d', $dbName,
    '--set=ON_ERROR_STOP=1',
    '-P', 'pager=off',
    '-v', "schema_search_path='public,highway'",
    '-c', 'SET search_path TO public,highway;',
    '-f', $resolvedSqlPath
)

Write-Host "Executing: psql $($psqlArgs -join ' ')" -ForegroundColor Cyan

# 执行 psql
& psql @psqlArgs | Out-Host
$exitCode = $LASTEXITCODE

if ($exitCode -ne 0) {
    Write-Error "psql exited with code $exitCode"
    exit $exitCode
}

exit 0
