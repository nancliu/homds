# HOMDS v0.8.0 API测试脚本
# 用于启动API服务器并运行端点测试

param(
    [string]$ApiUrl = "http://127.0.0.1:5000",
    [string]$TestType = "all",
    [switch]$StartServer = $false,
    [switch]$Help = $false
)

if ($Help) {
    Write-Host @"
HOMDS v0.8.0 API测试脚本

用法:
    .\test-api.ps1 [参数]

参数:
    -ApiUrl <url>      API服务器地址 (默认: http://127.0.0.1:5000)
    -TestType <type>   测试类型: all, kpi_dashboard, kpi_trend, kpi_comparison, weekly_pattern, data_quality, entities, trend_detection, driver_analysis (默认: all)
    -StartServer       启动API服务器
    -Help              显示此帮助信息

示例:
    .\test-api.ps1 -StartServer                    # 启动服务器并运行所有测试
    .\test-api.ps1 -TestType kpi_dashboard         # 只测试KPI仪表板端点
    .\test-api.ps1 -ApiUrl http://localhost:8080  # 测试不同端口的服务器
"@
    exit 0
}

Write-Host "🚀 HOMDS v0.8.0 API测试脚本" -ForegroundColor Green
Write-Host "=" * 50

# 检查Python环境
try {
    $pythonVersion = python --version 2>&1
    Write-Host "✅ Python环境: $pythonVersion" -ForegroundColor Green
} catch {
    Write-Host "❌ 未找到Python环境，请确保Python已安装并添加到PATH" -ForegroundColor Red
    exit 1
}

# 检查API服务器是否运行
function Test-ApiServer {
    param([string]$Url)
    
    try {
        $response = Invoke-WebRequest -Uri "$Url/health" -Method GET -TimeoutSec 5
        return $response.StatusCode -eq 200
    } catch {
        return $false
    }
}

# 启动API服务器
if ($StartServer) {
    Write-Host "🔧 启动API服务器..." -ForegroundColor Yellow
    
    # 检查是否已有服务器运行
    if (Test-ApiServer -Url $ApiUrl) {
        Write-Host "✅ API服务器已在运行: $ApiUrl" -ForegroundColor Green
    } else {
        Write-Host "🚀 启动新的API服务器..." -ForegroundColor Yellow
        
        # 设置环境变量
        $env:FLASK_ENV = "development"
        $env:FLASK_DEBUG = "1"
        
        # 启动服务器（后台运行）
        $serverJob = Start-Job -ScriptBlock {
            param($ApiUrl)
            Set-Location $PSScriptRoot
            # 使用uvicorn启动ASGI应用
            uvicorn api.asgi:asgi_app --host 127.0.0.1 --port 5000 --reload
        } -ArgumentList $ApiUrl
        
        # 等待服务器启动
        Write-Host "⏳ 等待服务器启动..." -ForegroundColor Yellow
        $timeout = 30
        $elapsed = 0
        
        while ($elapsed -lt $timeout) {
            Start-Sleep -Seconds 2
            $elapsed += 2
            
            if (Test-ApiServer -Url $ApiUrl) {
                Write-Host "✅ API服务器启动成功: $ApiUrl" -ForegroundColor Green
                break
            }
            
            Write-Host "." -NoNewline -ForegroundColor Yellow
        }
        
        if ($elapsed -ge $timeout) {
            Write-Host "`n❌ API服务器启动超时" -ForegroundColor Red
            Stop-Job $serverJob
            Remove-Job $serverJob
            exit 1
        }
    }
} else {
    # 检查服务器是否运行
    if (-not (Test-ApiServer -Url $ApiUrl)) {
        Write-Host "❌ API服务器未运行: $ApiUrl" -ForegroundColor Red
        Write-Host "💡 请先启动API服务器或使用 -StartServer 参数" -ForegroundColor Yellow
        exit 1
    } else {
        Write-Host "✅ API服务器运行正常: $ApiUrl" -ForegroundColor Green
    }
}

# 运行API测试
Write-Host "`n🧪 运行API端点测试..." -ForegroundColor Yellow
Write-Host "=" * 50

try {
    if ($TestType -eq "all") {
        python tests/test_api_endpoints.py --url $ApiUrl
    } else {
        python tests/test_api_endpoints.py --url $ApiUrl --test $TestType
    }
    
    $testResult = $LASTEXITCODE
    
    if ($testResult -eq 0) {
        Write-Host "`n🎉 所有测试通过！" -ForegroundColor Green
        Write-Host "💡 可以开始前端集成测试了" -ForegroundColor Cyan
    } else {
        Write-Host "`n⚠️  部分测试失败，请检查API端点" -ForegroundColor Yellow
    }
    
} catch {
    Write-Host "`n❌ 测试执行失败: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# 清理
if ($StartServer -and $serverJob) {
    Write-Host "`n🧹 清理资源..." -ForegroundColor Yellow
    Stop-Job $serverJob
    Remove-Job $serverJob
    Write-Host "✅ 清理完成" -ForegroundColor Green
}

Write-Host "`n🏁 测试完成" -ForegroundColor Green

