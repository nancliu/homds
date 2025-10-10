#!/usr/bin/env pwsh
# ========================================
# HOMDS v0.8.0 服务管理脚本 (PowerShell)
# ========================================
# 功能：启动v0.8.0历史批次KPI分析与趋势监测系统
# 依赖：Python + Node.js + PostgreSQL
# ========================================

param(
    [Parameter(Position=0)]
    [ValidateSet("start", "stop", "restart", "status", "upgrade", "kpi")]
    [string]$Action = ""
)

# 设置错误处理
$ErrorActionPreference = "Stop"

# 设置控制台编码
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  HOMDS v0.8.0 服务管理脚本" -ForegroundColor Cyan
Write-Host "  历史批次KPI分析与趋势监测系统" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# 切换到脚本所在目录
Set-Location $PSScriptRoot

# 检查工具函数
function Test-ToolExists {
    param([string]$Name)
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    return [bool]$cmd
}

# 检查服务状态函数
function Get-ServiceStatus {
    param([int]$Port)
    
    try {
        $connection = Test-NetConnection -ComputerName "127.0.0.1" -Port $Port -InformationLevel Quiet -WarningAction SilentlyContinue
        return $connection
    } catch {
        return $false
    }
}

# 停止服务函数
function Stop-ServiceByPort {
    param([int]$Port, [string]$ServiceName)
    
    try {
        $processes = Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue | 
                    Select-Object -ExpandProperty OwningProcess -Unique
        
        if ($processes) {
            foreach ($processId in $processes) {
                Stop-Process -Id $processId -Force -ErrorAction SilentlyContinue
                Write-Host "  ✓ 停止 $ServiceName (PID: $processId)" -ForegroundColor Green
            }
        } else {
            Write-Host "  ℹ $ServiceName 未运行" -ForegroundColor Yellow
        }
    } catch {
        Write-Host "  ⚠ 停止 $ServiceName 时出错: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

# 显示帮助信息
if ([string]::IsNullOrEmpty($Action)) {
    Write-Host "用法:" -ForegroundColor White
    Write-Host "  .\start_v0.8.0.ps1 start     - 启动所有服务" -ForegroundColor Cyan
    Write-Host "  .\start_v0.8.0.ps1 stop      - 停止所有服务" -ForegroundColor Cyan
    Write-Host "  .\start_v0.8.0.ps1 restart   - 重启所有服务" -ForegroundColor Cyan
    Write-Host "  .\start_v0.8.0.ps1 status   - 查看服务状态" -ForegroundColor Cyan
    Write-Host "  .\start_v0.8.0.ps1 upgrade  - 执行v0.8.0升级" -ForegroundColor Cyan
    Write-Host "  .\start_v0.8.0.ps1 kpi      - 运行KPI计算引擎" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "示例:" -ForegroundColor White
    Write-Host "  .\start_v0.8.0.ps1 start" -ForegroundColor Green
    Write-Host ""
    exit 0
}

# 启动服务
if ($Action -eq "start") {
    Write-Host "[INFO] 启动HOMDS v0.8.0服务..." -ForegroundColor Green
    Write-Host "[INFO] 检查环境..." -ForegroundColor Yellow
    
    # 检查Python环境
    if (-not (Test-ToolExists -Name 'python')) {
        Write-Host "[ERROR] Python未安装或不在PATH中" -ForegroundColor Red
        Write-Host "请安装Python: https://python.org/" -ForegroundColor Yellow
        Read-Host "按Enter键退出"
        exit 1
    }
    
    # 检查Node.js环境
    if (-not (Test-ToolExists -Name 'node')) {
        Write-Host "[ERROR] Node.js未安装或不在PATH中" -ForegroundColor Red
        Write-Host "请安装Node.js: https://nodejs.org/" -ForegroundColor Yellow
        Read-Host "按Enter键退出"
        exit 1
    }
    
    # 检查项目文件
    if (-not (Test-Path "api\app.py")) {
        Write-Host "[ERROR] 缺少api\app.py文件" -ForegroundColor Red
        Read-Host "按Enter键退出"
        exit 1
    }
    
    if (-not (Test-Path "web\monitoring\kpi_dashboard.html")) {
        Write-Host "[ERROR] 缺少web\monitoring\kpi_dashboard.html文件" -ForegroundColor Red
        Read-Host "按Enter键退出"
        exit 1
    }
    
    Write-Host "[INFO] 环境检查通过" -ForegroundColor Green
    
    # 启动API服务器
    Write-Host "[INFO] 启动API服务器..." -ForegroundColor Yellow
    
    # 创建API启动脚本（使用uvicorn ASGI服务器）
    $apiScriptPath = "temp_api_start.py"
    $apiScript = @"
import sys
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import uvicorn
from api.asgi import asgi_app

if __name__ == "__main__":
    uvicorn.run(asgi_app, host="127.0.0.1", port=5000, reload=True)
"@
    
    $apiScript | Out-File -FilePath $apiScriptPath -Encoding UTF8
    Start-Process -FilePath "python" -ArgumentList $apiScriptPath -WindowStyle Normal -PassThru | Out-Null
    
    # 等待API服务器启动
    Write-Host "[INFO] 等待API服务器启动..." -ForegroundColor Yellow
    Start-Sleep -Seconds 5
    
    # 启动Web服务器
    Write-Host "[INFO] 启动Web服务器..." -ForegroundColor Yellow
    Start-Process -FilePath "python" -ArgumentList "-m", "http.server", "8080" -WorkingDirectory "web" -WindowStyle Normal -PassThru | Out-Null
    
    # 等待Web服务器启动
    Start-Sleep -Seconds 3
    
    Write-Host "[INFO] 服务启动完成！" -ForegroundColor Green
    Write-Host ""
    Write-Host "🔗 v0.8.0服务访问地址:" -ForegroundColor Cyan
    Write-Host "   API健康检查 (uvicorn): " -NoNewline; Write-Host "http://127.0.0.1:5000/health" -ForegroundColor White
    Write-Host "   主页面: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/index.html" -ForegroundColor White
    Write-Host "   KPI仪表板: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/kpi_dashboard.html" -ForegroundColor White
    Write-Host "   KPI趋势分析: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/kpi_trend.html" -ForegroundColor White
    Write-Host "   KPI对比分析: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/kpi_comparison.html" -ForegroundColor White
    Write-Host "   驱动因素分析: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/driver_analysis.html" -ForegroundColor White
    Write-Host "   周模式分析: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/weekly_pattern.html" -ForegroundColor White
    Write-Host "   数据质量: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/data_quality.html" -ForegroundColor White
    Write-Host "   API测试: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/api_test.html" -ForegroundColor White
    Write-Host ""
    Write-Host "📊 v0.8.0新功能:" -ForegroundColor Yellow
    Write-Host "   - 历史批次KPI分析" -ForegroundColor White
    Write-Host "   - 趋势监测与异常检测" -ForegroundColor White
    Write-Host "   - 货车影响分析" -ForegroundColor White
    Write-Host "   - 天气影响分析" -ForegroundColor White
    Write-Host "   - 周模式KPI分析" -ForegroundColor White
    Write-Host ""
    Write-Host "按Enter键退出..."
    Read-Host
}

# 停止服务
if ($Action -eq "stop") {
    Write-Host "[INFO] 停止所有v0.8.0服务..." -ForegroundColor Yellow
    
    Stop-ServiceByPort -Port 5000 -ServiceName "API服务"
    Stop-ServiceByPort -Port 8080 -ServiceName "Web服务"
    
    # 清理临时文件
    if (Test-Path "temp_api_start.py") {
        Remove-Item "temp_api_start.py" -Force
        Write-Host "  ✓ 清理临时文件" -ForegroundColor Green
    }
    
    Write-Host "[INFO] 所有v0.8.0服务已停止" -ForegroundColor Green
    Write-Host ""
    Write-Host "按Enter键退出..."
    Read-Host
}

# 重启服务
if ($Action -eq "restart") {
    Write-Host "[INFO] 重启所有v0.8.0服务..." -ForegroundColor Yellow

    # 停止现有服务
    Write-Host "[INFO] 停止现有服务..." -ForegroundColor Yellow
    Stop-ServiceByPort -Port 5000 -ServiceName "API服务"
    Stop-ServiceByPort -Port 8080 -ServiceName "Web服务"

    # 等待进程完全停止
    Write-Host "[INFO] 等待进程停止..." -ForegroundColor Yellow
    Start-Sleep -Seconds 3

    # 验证服务已停止
    $apiStatus = Get-ServiceStatus -Port 5000
    $webStatus = Get-ServiceStatus -Port 8080

    if ($apiStatus -or $webStatus) {
        Write-Host "[WARNING] 部分服务仍在运行，重启可能失败" -ForegroundColor Yellow
        Start-Sleep -Seconds 2
    }

    # 启动服务
    Write-Host "[INFO] 启动服务..." -ForegroundColor Green
    try {
        # 启动API服务器（使用Flask内置服务器而不是uvicorn）
        Write-Host "[INFO] 启动API服务器..." -ForegroundColor Yellow
        $apiProcess = Start-Process -FilePath "python" -ArgumentList "-m", "api.app" -WorkingDirectory $PSScriptRoot -PassThru -NoNewWindow

        if ($apiProcess) {
            Write-Host "  ✓ API服务已启动，PID: $($apiProcess.Id)" -ForegroundColor Green
        }

        # 等待API服务器启动
        Write-Host "[INFO] 等待API服务器启动..." -ForegroundColor Yellow
        Start-Sleep -Seconds 5

        # 启动Web服务器
        Write-Host "[INFO] 启动Web服务器..." -ForegroundColor Yellow
        $webProcess = Start-Process -FilePath "python" -ArgumentList "-m", "http.server", "8080" -WorkingDirectory "$PSScriptRoot\web" -PassThru -NoNewWindow

        if ($webProcess) {
            Write-Host "  ✓ Web服务已启动，PID: $($webProcess.Id)" -ForegroundColor Green
        }

        # 等待Web服务器启动
        Start-Sleep -Seconds 3

        # 显示服务状态
        Write-Host "[INFO] 服务重启完成！" -ForegroundColor Green
        Write-Host ""
        Write-Host "🔗 v0.8.0服务访问地址:" -ForegroundColor Cyan
        Write-Host "   API健康检查: " -NoNewline; Write-Host "http://127.0.0.1:5000/health" -ForegroundColor White
        Write-Host "   主页面: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/index.html" -ForegroundColor White
        Write-Host "   KPI仪表板: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/kpi_dashboard.html" -ForegroundColor White
        Write-Host "   KPI趋势分析: " -NoNewline; Write-Host "http://127.0.0.1:8080/monitoring/kpi_trend.html" -ForegroundColor White

    } catch {
        Write-Host "[ERROR] 重启服务失败: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "[INFO] 请手动检查进程状态或重试" -ForegroundColor Yellow
        exit 1
    }

    Write-Host ""
    Write-Host "按Enter键退出..."
    Read-Host
}

# 查看服务状态
if ($Action -eq "status") {
    Write-Host "[INFO] 检查v0.8.0服务状态..." -ForegroundColor Yellow
    Write-Host ""
    
    # 检查API服务
    $apiStatus = Get-ServiceStatus -Port 5000
    if ($apiStatus) {
        Write-Host "📊 API服务: " -NoNewline; Write-Host "运行中 (端口: 5000)" -ForegroundColor Green
    } else {
        Write-Host "📊 API服务: " -NoNewline; Write-Host "未运行 (端口: 5000)" -ForegroundColor Red
    }
    
    # 检查Web服务
    $webStatus = Get-ServiceStatus -Port 8080
    if ($webStatus) {
        Write-Host "🌐 Web服务: " -NoNewline; Write-Host "运行中 (端口: 8080)" -ForegroundColor Green
    } else {
        Write-Host "🌐 Web服务: " -NoNewline; Write-Host "未运行 (端口: 8080)" -ForegroundColor Red
    }
    
    Write-Host ""
    Write-Host "📋 v0.8.0功能状态:" -ForegroundColor Cyan
    Write-Host "   - KPI计算引擎: " -NoNewline; Write-Host "scripts/powershell/run_v0.8.0_kpi_engine.ps1" -ForegroundColor White
    Write-Host "   - 升级脚本: " -NoNewline; Write-Host "scripts/powershell/run_v0.8.0_upgrade.ps1" -ForegroundColor White
    Write-Host ""
    Write-Host "按Enter键退出..."
    Read-Host
}

# 执行升级
if ($Action -eq "upgrade") {
    Write-Host "[INFO] 执行v0.8.0升级..." -ForegroundColor Yellow
    Write-Host "[WARNING] 这将修改数据库结构和重新生成数据" -ForegroundColor Red
    Write-Host ""
    
    $confirm = Read-Host "确认继续执行v0.8.0升级? (y/N)"
    if ($confirm -ne "y" -and $confirm -ne "Y") {
        Write-Host "升级已取消" -ForegroundColor Yellow
        Read-Host "按Enter键退出"
        exit 0
    }
    
    Write-Host "[INFO] 运行v0.8.0升级脚本..." -ForegroundColor Yellow
    try {
        & "scripts\powershell\run_v0.8.0_upgrade.ps1"
        Write-Host ""
        Write-Host "[INFO] v0.8.0升级完成" -ForegroundColor Green
    } catch {
        Write-Host "[ERROR] v0.8.0升级失败: $($_.Exception.Message)" -ForegroundColor Red
    }
    
    Write-Host ""
    Write-Host "按Enter键退出..."
    Read-Host
}

# 运行KPI计算引擎
if ($Action -eq "kpi") {
    Write-Host "[INFO] 运行v0.8.0 KPI计算引擎..." -ForegroundColor Yellow
    Write-Host "[WARNING] 这将计算所有批次的KPI数据" -ForegroundColor Red
    Write-Host ""
    
    $confirm = Read-Host "确认继续执行KPI计算? (y/N)"
    if ($confirm -ne "y" -and $confirm -ne "Y") {
        Write-Host "KPI计算已取消" -ForegroundColor Yellow
        Read-Host "按Enter键退出"
        exit 0
    }
    
    Write-Host "[INFO] 运行KPI计算引擎..." -ForegroundColor Yellow
    try {
        & "scripts\powershell\run_v0.8.0_kpi_engine.ps1"
        Write-Host ""
        Write-Host "[INFO] KPI计算完成" -ForegroundColor Green
    } catch {
        Write-Host "[ERROR] KPI计算失败: $($_.Exception.Message)" -ForegroundColor Red
    }
    
    Write-Host ""
    Write-Host "按Enter键退出..."
    Read-Host
}
