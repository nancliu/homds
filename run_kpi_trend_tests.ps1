# HOMDS v0.8.0 - KPI趋势分析E2E测试运行脚本
#
# 功能：
# 1. 检查并启动必要的服务（API + Web）
# 2. 运行Playwright E2E测试
# 3. 生成测试报告和截图
# 4. 可选：测试完成后停止服务

param(
    [Parameter(Position=0)]
    [ValidateSet("run", "ui", "debug", "chromium-only", "report")]
    [string]$Command = "run",

    [switch]$KeepServices,  # 测试后保持服务运行
    [switch]$NoScreenshots  # 不生成截图
)

# 配置
$PROJECT_ROOT = "D:\projects\homds"
$API_PORT = 5000
$WEB_PORT = 8080

# 日志函数
function Write-Log {
    param(
        [string]$Message,
        [string]$Level = "INFO"
    )
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $color = switch ($Level) {
        "INFO" { "White" }
        "SUCCESS" { "Green" }
        "WARNING" { "Yellow" }
        "ERROR" { "Red" }
        default { "White" }
    }
    Write-Host "[$timestamp] [$Level] $Message" -ForegroundColor $color
}

# 检查端口是否被占用
function Test-Port {
    param([int]$Port)
    $connection = Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue
    return $connection -ne $null
}

# 检查服务状态
function Test-Services {
    Write-Log "检查服务状态..."

    $apiRunning = Test-Port -Port $API_PORT
    $webRunning = Test-Port -Port $WEB_PORT

    if ($apiRunning) {
        Write-Log "✅ API服务运行中 (端口: $API_PORT)" "SUCCESS"
    } else {
        Write-Log "❌ API服务未运行 (端口: $API_PORT)" "ERROR"
    }

    if ($webRunning) {
        Write-Log "✅ Web服务运行中 (端口: $WEB_PORT)" "SUCCESS"
    } else {
        Write-Log "❌ Web服务未运行 (端口: $WEB_PORT)" "ERROR"
    }

    return ($apiRunning -and $webRunning)
}

# 启动服务
function Start-TestServices {
    Write-Log "启动测试所需服务..."

    # 使用service_manager.ps1启动服务
    $serviceManagerPath = Join-Path $PROJECT_ROOT "service_manager.ps1"

    if (Test-Path $serviceManagerPath) {
        Write-Log "使用service_manager.ps1启动服务..."
        & $serviceManagerPath start

        # 等待服务启动
        Start-Sleep -Seconds 5

        # 验证服务
        $retries = 0
        $maxRetries = 10

        while (-not (Test-Services) -and $retries -lt $maxRetries) {
            Write-Log "等待服务启动... ($retries/$maxRetries)" "WARNING"
            Start-Sleep -Seconds 2
            $retries++
        }

        if (Test-Services) {
            Write-Log "服务启动成功！" "SUCCESS"
            return $true
        } else {
            Write-Log "服务启动失败！" "ERROR"
            return $false
        }
    } else {
        Write-Log "未找到service_manager.ps1，请手动启动服务" "ERROR"
        return $false
    }
}

# 停止服务
function Stop-TestServices {
    Write-Log "停止测试服务..."

    $serviceManagerPath = Join-Path $PROJECT_ROOT "service_manager.ps1"

    if (Test-Path $serviceManagerPath) {
        & $serviceManagerPath stop
        Write-Log "服务已停止" "SUCCESS"
    }
}

# 创建截图目录
function Initialize-ScreenshotDir {
    $screenshotDir = Join-Path $PROJECT_ROOT "tests\screenshots"

    if (-not (Test-Path $screenshotDir)) {
        New-Item -ItemType Directory -Path $screenshotDir -Force | Out-Null
        Write-Log "已创建截图目录: $screenshotDir" "SUCCESS"
    }
}

# 运行测试
function Invoke-Tests {
    param([string]$TestCommand)

    Write-Log "=" * 80
    Write-Log "开始运行KPI趋势分析E2E测试" "INFO"
    Write-Log "=" * 80

    # 切换到项目根目录
    Set-Location $PROJECT_ROOT

    # 检查node_modules是否存在
    if (-not (Test-Path "node_modules")) {
        Write-Log "检测到node_modules不存在，正在安装依赖..." "WARNING"
        npm install
    }

    # 检查Playwright浏览器是否已安装
    if (-not (Test-Path "$env:LOCALAPPDATA\ms-playwright")) {
        Write-Log "检测到Playwright浏览器未安装，正在安装..." "WARNING"
        npx playwright install
    }

    # 运行测试
    Write-Log "执行测试命令: $TestCommand"

    try {
        Invoke-Expression $TestCommand
        $testExitCode = $LASTEXITCODE

        if ($testExitCode -eq 0) {
            Write-Log "=" * 80
            Write-Log "✅ 测试执行成功！" "SUCCESS"
            Write-Log "=" * 80
        } else {
            Write-Log "=" * 80
            Write-Log "❌ 测试执行失败！退出码: $testExitCode" "ERROR"
            Write-Log "=" * 80
        }

        return $testExitCode
    } catch {
        Write-Log "测试执行出错: $($_.Exception.Message)" "ERROR"
        return 1
    }
}

# 显示测试报告
function Show-TestReport {
    Write-Log "生成测试报告..."

    $reportPath = Join-Path $PROJECT_ROOT "test-results\html-report\index.html"

    if (Test-Path $reportPath) {
        Write-Log "打开测试报告: $reportPath" "SUCCESS"
        Start-Process $reportPath
    } else {
        Write-Log "未找到测试报告" "WARNING"
    }
}

# 主逻辑
try {
    Write-Host ""
    Write-Host "╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║         HOMDS v0.8.0 - KPI趋势分析E2E测试框架           ║" -ForegroundColor Cyan
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    Write-Host ""

    # 1. 检查并启动服务
    if (-not (Test-Services)) {
        Write-Log "服务未运行，尝试启动服务..." "WARNING"

        if (-not (Start-TestServices)) {
            Write-Log "无法启动服务，请手动启动后重试" "ERROR"
            Write-Log "提示：运行 .\service_manager.ps1 start" "WARNING"
            exit 1
        }
    } else {
        Write-Log "服务已运行，无需启动" "SUCCESS"
    }

    # 2. 初始化截图目录
    if (-not $NoScreenshots) {
        Initialize-ScreenshotDir
    }

    # 3. 运行测试
    $testCommand = switch ($Command) {
        "run" { "npm run test:trend" }
        "ui" { "npm run test:trend:ui" }
        "debug" { "npm run test:trend:debug" }
        "chromium-only" { "npm run test:trend:chromium" }
        "report" {
            Show-TestReport
            exit 0
        }
        default { "npm run test:trend" }
    }

    $exitCode = Invoke-Tests -TestCommand $testCommand

    # 4. 显示测试结果
    Write-Host ""
    Write-Log "=" * 80
    Write-Log "测试总结" "INFO"
    Write-Log "=" * 80

    if ($exitCode -eq 0) {
        Write-Log "状态: ✅ 通过" "SUCCESS"
    } else {
        Write-Log "状态: ❌ 失败" "ERROR"
    }

    # 显示截图位置
    if (-not $NoScreenshots) {
        $screenshotDir = Join-Path $PROJECT_ROOT "tests\screenshots"
        if (Test-Path $screenshotDir) {
            $screenshotCount = (Get-ChildItem $screenshotDir -File).Count
            Write-Log "截图数量: $screenshotCount" "INFO"
            Write-Log "截图位置: $screenshotDir" "INFO"
        }
    }

    # 显示报告位置
    $reportPath = Join-Path $PROJECT_ROOT "test-results\html-report\index.html"
    if (Test-Path $reportPath) {
        Write-Log "测试报告: $reportPath" "INFO"
        Write-Log "查看报告: npm run test:report" "INFO"
    }

    Write-Log "=" * 80
    Write-Host ""

    # 5. 可选：停止服务
    if (-not $KeepServices) {
        Write-Log "测试完成，是否停止服务？(Y/N) [默认: N]" "WARNING"
        $response = Read-Host

        if ($response -eq 'Y' -or $response -eq 'y') {
            Stop-TestServices
        } else {
            Write-Log "保持服务运行" "INFO"
            Write-Log "API服务: http://127.0.0.1:$API_PORT" "INFO"
            Write-Log "Web服务: http://127.0.0.1:$WEB_PORT" "INFO"
        }
    } else {
        Write-Log "保持服务运行（--KeepServices）" "INFO"
    }

    exit $exitCode

} catch {
    Write-Log "脚本执行出错: $($_.Exception.Message)" "ERROR"
    Write-Log $_.ScriptStackTrace "ERROR"
    exit 1
}
