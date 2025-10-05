#!/usr/bin/env pwsh
# ========================================
# HOMDS v0.7.0 一键启动脚本 (PowerShell)
# ========================================
# 功能：启动本地HTTP服务器并打开v0.7.0前端系统
# 依赖：Node.js + http-server (自动检测安装)
# ========================================

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  HOMDS v0.7.0 启动脚本" -ForegroundColor Cyan
Write-Host "  高速公路运营管理决策支持系统" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# 切换到脚本所在目录
Set-Location $PSScriptRoot

# 检查Node.js
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Host "[错误] 未检测到Node.js，请先安装Node.js" -ForegroundColor Red
    Write-Host "下载地址: https://nodejs.org/" -ForegroundColor Yellow
    Read-Host "按Enter键退出"
    exit 1
}

# 检查http-server
if (-not (Get-Command http-server -ErrorAction SilentlyContinue)) {
    Write-Host "[提示] 正在安装http-server..." -ForegroundColor Yellow
    npm install -g http-server
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[错误] http-server安装失败" -ForegroundColor Red
        Read-Host "按Enter键退出"
        exit 1
    }
}

Write-Host "[信息] 正在启动HTTP服务器..." -ForegroundColor Green
Write-Host "[端口] http://127.0.0.1:8080" -ForegroundColor Cyan
Write-Host "[目录] $PWD\web" -ForegroundColor Cyan
Write-Host ""
Write-Host "----------------------------------------" -ForegroundColor Gray
Write-Host "可用页面:" -ForegroundColor White
Write-Host "----------------------------------------" -ForegroundColor Gray
Write-Host "  主入口:     " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/index.html" -ForegroundColor Cyan
Write-Host ""
Write-Host "  [4维度监测系统]" -ForegroundColor Yellow
Write-Host "  - 门架层:    http://127.0.0.1:8080/monitoring/gantry_overview.html"
Write-Host "  - 路段层:    http://127.0.0.1:8080/monitoring/section_analysis.html"
Write-Host "  - 路线层:    http://127.0.0.1:8080/monitoring/route_analysis.html"
Write-Host "  - 示范段层:  http://127.0.0.1:8080/monitoring/demonstration_analysis.html"
Write-Host ""
Write-Host "  [独立分析维度]" -ForegroundColor Yellow
Write-Host "  - 批次分析:  http://127.0.0.1:8080/monitoring/batch_analysis.html"
Write-Host "----------------------------------------" -ForegroundColor Gray
Write-Host ""
Write-Host "[提示] 按 Ctrl+C 停止服务器" -ForegroundColor Yellow
Write-Host "[提示] 正在自动打开主页..." -ForegroundColor Yellow
Write-Host ""

# 等待2秒后打开浏览器
Start-Sleep -Seconds 2
Start-Process "http://127.0.0.1:8080/monitoring/index.html"

# 启动HTTP服务器
Set-Location web
http-server -p 8080 -c-1
