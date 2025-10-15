# HOMDS v0.8.0 服务管理脚本 (PowerShell版本)
# 支持启动、停止、重启、状态检查等功能

param(
    [Parameter(Position=0)]
    [ValidateSet("start", "stop", "restart", "status", "api", "web", "stop-api", "stop-web")]
    [string]$Command = "status"
)

# 设置控制台编码为UTF-8，避免中文字符重复问题
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $OutputEncoding = [System.Text.Encoding]::UTF8
    # 设置PowerShell控制台编码
    chcp 65001 | Out-Null
} catch {
    # 忽略编码设置错误
}

# 配置
$API_PORT = 5000
$WEB_PORT = 8080
$PROJECT_ROOT = "D:\projects\homds"

# 日志函数
function Write-Log {
    param(
        [string]$Message,
        [string]$Level = "INFO"
    )
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Write-Host "[$timestamp] [$Level] $Message"
}

# 检查端口是否被占用
function Test-Port {
    param([int]$Port)
    $connection = Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue
    return $connection -ne $null
}

# 获取占用端口的进程
function Get-ProcessOnPort {
    param([int]$Port)
    try {
        $connection = Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue
        if ($connection) {
            # 如果返回数组，取第一个元素的OwningProcess
            if ($connection -is [array]) {
                $processId = $connection[0].OwningProcess
            } else {
                $processId = $connection.OwningProcess
            }
            
            # 验证进程ID是否有效且进程确实存在
            if ($processId -and $processId -gt 0) {
                $process = Get-Process -Id $processId -ErrorAction SilentlyContinue
                if ($process) {
                    return $processId
                }
            }
        }
    }
    catch {
        # 忽略错误，返回null
    }
    return $null
}

# 终止占用端口的进程
function Stop-ProcessOnPort {
    param([int]$Port)
    $processId = Get-ProcessOnPort -Port $Port
    if ($processId) {
        try {
            Stop-Process -Id $processId -Force
            Write-Log "已终止端口 $Port 上的进程 (PID: $processId)"
            return $true
        }
        catch {
            Write-Log "无法终止进程 $processId : $($_.Exception.Message)" "WARNING"
            return $false
        }
    }
    return $false
}

# 检查环境
function Test-Environment {
    Write-Log "检查运行环境..."
    
    # 检查并激活homds环境
    $condaEnv = $env:CONDA_DEFAULT_ENV
    if ($condaEnv -ne "homds") {
        Write-Log "当前环境: $condaEnv，尝试激活homds环境..." "WARNING"
        try {
            # 尝试激活homds环境
            conda activate homds
            Start-Sleep -Seconds 2
            $newEnv = $env:CONDA_DEFAULT_ENV
            if ($newEnv -eq "homds") {
                Write-Log "成功激活homds环境" "INFO"
            } else {
                Write-Log "无法激活homds环境，当前环境: $newEnv" "WARNING"
            }
        }
        catch {
            Write-Log "激活homds环境失败: $($_.Exception.Message)" "WARNING"
        }
    } else {
        Write-Log "当前已在homds环境中" "INFO"
    }
    
    # 检查Python环境
    $pythonPath = (Get-Command python).Source
    if ($pythonPath -notlike "*homds*") {
        Write-Log "警告: 当前Python环境可能不是homds环境: $pythonPath" "WARNING"
    } else {
        Write-Log "Python环境正确: $pythonPath" "INFO"
    }
    
    # 检查项目文件
    $requiredFiles = @(
        "api\app.py",
        "api\routes\kpi.py",
        "web\monitoring\kpi_dashboard.html"
    )
    
    foreach ($file in $requiredFiles) {
        $filePath = Join-Path $PROJECT_ROOT $file
        if (-not (Test-Path $filePath)) {
            Write-Log "缺少必要文件: $file" "ERROR"
            return $false
        }
    }
    
    # 检查数据库连接
    try {
        $env:PGHOST = if ($env:PGHOST) { $env:PGHOST } else { "10.149.235.123" }
        $env:PGPORT = if ($env:PGPORT) { $env:PGPORT } else { "5432" }
        $env:PGDATABASE = if ($env:PGDATABASE) { $env:PGDATABASE } else { "sdzg" }
        $env:PGUSER = if ($env:PGUSER) { $env:PGUSER } else { "ln" }
        
        python -c "import psycopg2; conn = psycopg2.connect(host='$env:PGHOST', port='$env:PGPORT', database='$env:PGDATABASE', user='$env:PGUSER', password='$env:PGPASSWORD'); conn.close(); print('数据库连接正常')"
        if ($LASTEXITCODE -eq 0) {
            Write-Log "数据库连接正常"
        } else {
            Write-Log "数据库连接失败" "ERROR"
            return $false
        }
    }
    catch {
        Write-Log "数据库连接检查失败: $($_.Exception.Message)" "ERROR"
        return $false
    }
    
    Write-Log "环境检查通过"
    return $true
}

# 启动API服务器
function Start-APIServer {
    Write-Log "启动API服务器..."
    
    # 检查端口是否被占用
    if (Test-Port -Port $API_PORT) {
        Write-Log "端口 $API_PORT 已被占用，尝试终止现有进程" "WARNING"
        Stop-ProcessOnPort -Port $API_PORT
    }
    
    try {
        # 使用专门的启动脚本解决相对导入问题
        $process = Start-Process -FilePath "python" -ArgumentList "start_api.py" -WorkingDirectory $PROJECT_ROOT -PassThru -WindowStyle Normal
        
        # 等待服务启动
        Start-Sleep -Seconds 3
        
        # 检查服务是否正常启动
        if (Test-Port -Port $API_PORT) {
            Write-Log "API服务器启动成功 (端口: $API_PORT)"
            return $true
        } else {
            Write-Log "API服务器启动失败" "ERROR"
            return $false
        }
    }
    catch {
        Write-Log "启动API服务器时出错: $($_.Exception.Message)" "ERROR"
        return $false
    }
}

# 启动Web服务器
function Start-WebServer {
    Write-Log "启动Web服务器..."
    
    # 检查端口是否被占用
    if (Test-Port -Port $WEB_PORT) {
        Write-Log "端口 $WEB_PORT 已被占用，尝试终止现有进程" "WARNING"
        Stop-ProcessOnPort -Port $WEB_PORT
    }
    
    try {
        $webDir = Join-Path $PROJECT_ROOT "web"
        $process = Start-Process -FilePath "python" -ArgumentList "-m", "http.server", $WEB_PORT -WorkingDirectory $webDir -PassThru -WindowStyle Normal
        
        # 等待服务启动
        Start-Sleep -Seconds 2
        
        # 检查服务是否正常启动
        if (Test-Port -Port $WEB_PORT) {
            Write-Log "Web服务器启动成功 (端口: $WEB_PORT)"
            return $true
        } else {
            Write-Log "Web服务器启动失败" "ERROR"
            return $false
        }
    }
    catch {
        Write-Log "启动Web服务器时出错: $($_.Exception.Message)" "ERROR"
        return $false
    }
}

# 停止API服务器
function Stop-APIServer {
    Write-Log "停止API服务器..."
    if (Stop-ProcessOnPort -Port $API_PORT) {
        Write-Log "API服务器已停止"
    } else {
        Write-Log "API服务器未运行"
    }
}

# 停止Web服务器
function Stop-WebServer {
    Write-Log "停止Web服务器..."
    if (Stop-ProcessOnPort -Port $WEB_PORT) {
        Write-Log "Web服务器已停止"
    } else {
        Write-Log "Web服务器未运行"
    }
}

# 停止所有服务
function Stop-AllServices {
    Write-Log "停止所有服务..."
    Stop-APIServer
    Stop-WebServer
}

# 启动所有服务
function Start-AllServices {
    Write-Log "启动HOMDS v0.8.0服务..."
    Write-Log "=" * 50
    
    # 检查环境
    if (-not (Test-Environment)) {
        return $false
    }
    
    # 启动API服务器
    if (-not (Start-APIServer)) {
        return $false
    }
    
    # 启动Web服务器
    if (-not (Start-WebServer)) {
        Stop-APIServer
        return $false
    }
    
    # 验证服务
    if (Test-Services) {
        Write-Log "=" * 50
        Write-Log "🎉 所有服务启动成功！"
        Write-Log "📊 API服务: http://127.0.0.1:$API_PORT"
        Write-Log "🌐 Web服务: http://127.0.0.1:$WEB_PORT"
        Write-Log "📈 KPI仪表板: http://127.0.0.1:$WEB_PORT/monitoring/kpi_dashboard.html"
        Write-Log "📊 KPI趋势: http://127.0.0.1:$WEB_PORT/monitoring/kpi_trend.html"
        Write-Log "🔧 API测试: http://127.0.0.1:$WEB_PORT/monitoring/api_test.html"
        return $true
    } else {
        Write-Log "服务验证失败" "ERROR"
        Stop-AllServices
        return $false
    }
}

# 验证服务
function Test-Services {
    Write-Log "验证服务状态..."
    
    try {
        # 验证API服务
        $response = Invoke-WebRequest -Uri "http://127.0.0.1:$API_PORT/health" -TimeoutSec 5 -ErrorAction Stop
        if ($response.StatusCode -eq 200) {
            Write-Log "✅ API服务正常"
        } else {
            Write-Log "❌ API服务异常: HTTP $($response.StatusCode)" "ERROR"
            return $false
        }
        
        # 验证Web服务
        $response = Invoke-WebRequest -Uri "http://127.0.0.1:$WEB_PORT/monitoring/kpi_dashboard.html" -TimeoutSec 5 -ErrorAction Stop
        if ($response.StatusCode -eq 200) {
            Write-Log "✅ Web服务正常"
        } else {
            Write-Log "❌ Web服务异常: HTTP $($response.StatusCode)" "ERROR"
            return $false
        }
        
        return $true
    }
    catch {
        Write-Log "服务验证失败: $($_.Exception.Message)" "ERROR"
        return $false
    }
}

# 显示服务状态
function Show-Status {
    Write-Log "检查服务状态..."
    Write-Log "=" * 50
    
    # API服务状态
    $apiPid = Get-ProcessOnPort -Port $API_PORT
    if ($apiPid) {
        Write-Log "📊 API服务: 运行中 (PID: $apiPid, 端口: $API_PORT)"
    } else {
        Write-Log "📊 API服务: 未运行 (端口: $API_PORT)"
    }
    
    # Web服务状态
    $webPid = Get-ProcessOnPort -Port $WEB_PORT
    if ($webPid) {
        Write-Log "🌐 Web服务: 运行中 (PID: $webPid, 端口: $WEB_PORT)"
    } else {
        Write-Log "🌐 Web服务: 未运行 (端口: $WEB_PORT)"
    }
    
    # 服务URL
    if ($apiPid -and $webPid) {
        Write-Log ""
        Write-Log "🔗 服务访问地址:"
        Write-Log "   API健康检查: http://127.0.0.1:$API_PORT/health"
        Write-Log "   KPI仪表板: http://127.0.0.1:$WEB_PORT/monitoring/kpi_dashboard.html"
        Write-Log "   KPI趋势: http://127.0.0.1:$WEB_PORT/monitoring/kpi_trend.html"
        Write-Log "   API测试: http://127.0.0.1:$WEB_PORT/monitoring/api_test.html"
    }
}

# 重启所有服务
function Restart-AllServices {
    Write-Log "重启HOMDS服务..."
    Stop-AllServices
    Start-Sleep -Seconds 2
    return Start-AllServices
}

# 主逻辑
try {
    # 清除之前的错误
    $Error.Clear()
    
    switch ($Command.ToLower()) {
        "start" {
            $result = Start-AllServices
            if (-not $result) {
                Write-Log "服务启动失败" "ERROR"
                exit 1
            }
        }
        "stop" {
            Stop-AllServices
        }
        "restart" {
            $result = Restart-AllServices
            if (-not $result) {
                Write-Log "服务重启失败" "ERROR"
                exit 1
            }
        }
        "status" {
            Show-Status
        }
        "api" {
            $result = Start-APIServer
            if (-not $result) {
                Write-Log "API服务启动失败" "ERROR"
                exit 1
            }
        }
        "web" {
            $result = Start-WebServer
            if (-not $result) {
                Write-Log "Web服务启动失败" "ERROR"
                exit 1
            }
        }
        "stop-api" {
            Stop-APIServer
        }
        "stop-web" {
            Stop-WebServer
        }
        default {
            Write-Host "HOMDS v0.8.0 服务管理脚本"
            Write-Host "=" * 50
            Write-Host "用法:"
            Write-Host "  .\service_manager.ps1 start     - 启动所有服务"
            Write-Host "  .\service_manager.ps1 stop      - 停止所有服务"
            Write-Host "  .\service_manager.ps1 restart   - 重启所有服务"
            Write-Host "  .\service_manager.ps1 status    - 查看服务状态"
            Write-Host "  .\service_manager.ps1 api       - 仅启动API服务"
            Write-Host "  .\service_manager.ps1 web      - 仅启动Web服务"
            Write-Host "  .\service_manager.ps1 stop-api  - 仅停止API服务"
            Write-Host "  .\service_manager.ps1 stop-web  - 仅停止Web服务"
        }
    }
}
catch {
    Write-Log "执行命令时出错: $($_.Exception.Message)" "ERROR"
    exit 1
}
