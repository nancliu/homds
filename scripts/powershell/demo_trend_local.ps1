param(
    [int]$ApiPort = 5000,
    [int]$WebPort = 5500
)

$ErrorActionPreference = 'Stop'

Write-Host "[1/4] 启动 Uvicorn (ASGI) API..." -ForegroundColor Cyan

$projectRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $projectRoot

$env:FLASK_ENV = 'development'
$env:PORT = "$ApiPort"

# 后台启动API（Uvicorn，新窗口，支持热重载）
$apiCmd = "uvicorn api.asgi:asgi_app --host 0.0.0.0 --port $ApiPort --reload"
Start-Process -FilePath powershell.exe -ArgumentList "-NoProfile","-Command",$apiCmd | Out-Null

# 等待API健康检查
Write-Host "等待API启动..." -ForegroundColor DarkGray
Start-Sleep -Seconds 2
try {
    for ($i=0; $i -lt 15; $i++) {
        try {
            $resp = Invoke-WebRequest -Uri "http://127.0.0.1:$ApiPort/health" -UseBasicParsing -TimeoutSec 2
            if ($resp.StatusCode -eq 200) { break }
        } catch { Start-Sleep -Milliseconds 800 }
    }
    Write-Host "API可用: http://127.0.0.1:$ApiPort" -ForegroundColor Green
} catch {
    Write-Warning "API健康检查失败，但将继续启动前端静态服务。"
}

Write-Host "[2/4] 启动静态文件服务 (web/) ..." -ForegroundColor Cyan

# 后台启动静态服务器（新窗口）
$webCmd = "python -m http.server $WebPort -d web"
Start-Process -FilePath powershell.exe -ArgumentList "-NoProfile","-Command",$webCmd | Out-Null
Start-Sleep -Seconds 1

Write-Host "[3/4] 打开前端页面..." -ForegroundColor Cyan
$pageUrl = "http://127.0.0.1:$WebPort/monitoring/gantry_overview.html"
Start-Process $pageUrl

Write-Host "[4/4] 就绪：" -ForegroundColor Green
Write-Host " - API:    http://127.0.0.1:$ApiPort/health"
Write-Host " - 前端:  $pageUrl"
Write-Host "提示：按钮调用的接口为 /api/trend/run 与 /api/trend/driver，如遇CORS请在API配置放行 http://127.0.0.1:$WebPort" -ForegroundColor DarkGray


