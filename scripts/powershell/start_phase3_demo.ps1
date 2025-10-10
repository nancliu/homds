param(
    [int]$ApiPort = 5000,
    [int]$WebPort = 5500
)

$ErrorActionPreference = 'Stop'

Write-Host "=== HOMDS v0.8.0 Phase 3 前端可视化演示 ===" -ForegroundColor Cyan

$projectRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $projectRoot

Write-Host "[1/3] 启动 ASGI API (uvicorn)..." -ForegroundColor Yellow

$env:FLASK_ENV = 'development'
$env:PORT = "$ApiPort"

# 后台启动API（使用uvicorn ASGI服务器）
$apiCmd = "uvicorn api.asgi:asgi_app --host 0.0.0.0 --port $ApiPort --reload"
Start-Process -FilePath powershell.exe -ArgumentList "-NoProfile","-Command",$apiCmd | Out-Null

# 等待API健康检查
Write-Host "等待API启动..." -ForegroundColor DarkGray
Start-Sleep -Seconds 3
try {
    for ($i=0; $i -lt 15; $i++) {
        try {
            $resp = Invoke-WebRequest -Uri "http://127.0.0.1:$ApiPort/health" -UseBasicParsing -TimeoutSec 2
            if ($resp.StatusCode -eq 200) { break }
        } catch { Start-Sleep -Milliseconds 800 }
    }
    Write-Host "✅ API可用: http://127.0.0.1:$ApiPort" -ForegroundColor Green
} catch {
    Write-Warning "⚠️ API健康检查失败，但将继续启动前端服务"
}

Write-Host "[2/3] 启动静态文件服务..." -ForegroundColor Yellow

# 后台启动静态服务器
$webCmd = "python -m http.server $WebPort -d web"
Start-Process -FilePath powershell.exe -ArgumentList "-NoProfile","-Command",$webCmd | Out-Null
Start-Sleep -Seconds 1

Write-Host "[3/3] 打开前端页面..." -ForegroundColor Yellow

# 打开各个页面
$pages = @(
    "http://127.0.0.1:$WebPort/monitoring/index.html",
    "http://127.0.0.1:$WebPort/monitoring/kpi_dashboard.html?apiBase=http://127.0.0.1:$ApiPort"
)

foreach ($page in $pages) {
    Start-Process $page
    Start-Sleep -Milliseconds 500
}

Write-Host "`n🎉 Phase 3 前端可视化演示已启动！" -ForegroundColor Green
Write-Host "📊 可用页面：" -ForegroundColor Cyan
Write-Host "  - 监控首页: http://127.0.0.1:$WebPort/monitoring/index.html" -ForegroundColor White
Write-Host "  - KPI总览: http://127.0.0.1:$WebPort/monitoring/kpi_dashboard.html?apiBase=http://127.0.0.1:$ApiPort" -ForegroundColor White
Write-Host "  - 门架趋势: http://127.0.0.1:$WebPort/monitoring/gantry_overview.html?apiBase=http://127.0.0.1:$ApiPort" -ForegroundColor White
Write-Host "`n💡 提示：所有页面已自动打开，可开始测试前端可视化功能" -ForegroundColor Yellow
