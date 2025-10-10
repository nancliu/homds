@echo off
chcp 65001 >nul
title HOMDS v0.8.0 服务管理

echo.
echo ========================================
echo    HOMDS v0.8.0 服务管理脚本
echo    历史批次KPI分析与趋势监测系统
echo ========================================
echo.

if "%1"=="" (
    echo 用法:
    echo   start_v0.8.0.bat start     - 启动所有服务
    echo   start_v0.8.0.bat stop       - 停止所有服务
    echo   start_v0.8.0.bat restart    - 重启所有服务
    echo   start_v0.8.0.bat status     - 查看服务状态
    echo   start_v0.8.0.bat upgrade    - 执行v0.8.0升级
    echo   start_v0.8.0.bat kpi       - 运行KPI计算引擎
    echo.
    echo 示例:
    echo   start_v0.8.0.bat start
    echo.
    pause
    exit /b
)

if "%1"=="start" (
    echo [INFO] 启动HOMDS v0.8.0服务...
    echo [INFO] 检查环境...
    
    REM 检查Python环境
    python --version >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Python未安装或不在PATH中
        pause
        exit /b 1
    )
    
    REM 检查Node.js环境
    node --version >nul 2>&1
    if errorlevel 1 (
        echo [ERROR] Node.js未安装或不在PATH中
        pause
        exit /b 1
    )
    
    REM 检查项目文件
    if not exist "api\app.py" (
        echo [ERROR] 缺少api\app.py文件
        pause
        exit /b 1
    )
    
    if not exist "web\monitoring\kpi_dashboard.html" (
        echo [ERROR] 缺少web\monitoring\kpi_dashboard.html文件
        pause
        exit /b 1
    )
    
    echo [INFO] 环境检查通过
    
    REM 启动API服务器
    echo [INFO] 启动API服务器...
    start "HOMDS v0.8.0 API Server" cmd /k "cd /d %~dp0 && uvicorn api.asgi:asgi_app --host 0.0.0.0 --port 5000 --reload"
    
    REM 等待API服务器启动
    timeout /t 5 /nobreak >nul
    
    REM 启动Web服务器
    echo [INFO] 启动Web服务器...
    start "HOMDS v0.8.0 Web Server" cmd /k "cd /d %~dp0\web && python -m http.server 8080"
    
    REM 等待Web服务器启动
    timeout /t 3 /nobreak >nul
    
    echo [INFO] 服务启动完成！
    echo.
    echo 🔗 v0.8.0服务访问地址:
    echo    API健康检查 (uvicorn): http://127.0.0.1:5000/health
    echo    主页面: http://127.0.0.1:8080/monitoring/index.html
    echo    KPI仪表板: http://127.0.0.1:8080/monitoring/kpi_dashboard.html
    echo    KPI趋势分析: http://127.0.0.1:8080/monitoring/kpi_trend.html
    echo    KPI对比分析: http://127.0.0.1:8080/monitoring/kpi_comparison.html
    echo    驱动因素分析: http://127.0.0.1:8080/monitoring/driver_analysis.html
    echo    周模式分析: http://127.0.0.1:8080/monitoring/weekly_pattern.html
    echo    数据质量: http://127.0.0.1:8080/monitoring/data_quality.html
    echo    API测试: http://127.0.0.1:8080/monitoring/api_test.html
    echo.
    echo 📊 v0.8.0新功能:
    echo    - 历史批次KPI分析
    echo    - 趋势监测与异常检测
    echo    - 货车影响分析
    echo    - 天气影响分析
    echo    - 周模式KPI分析
    echo.
    echo 按任意键退出...
    pause >nul
)

if "%1"=="stop" (
    echo [INFO] 停止所有v0.8.0服务...
    
    REM 停止API服务器 (端口5000)
    for /f "tokens=5" %%a in ('netstat -ano ^| findstr :5000') do (
        taskkill /PID %%a /F >nul 2>&1
    )
    
    REM 停止Web服务器 (端口8080)
    for /f "tokens=5" %%a in ('netstat -ano ^| findstr :8080') do (
        taskkill /PID %%a /F >nul 2>&1
    )
    
    echo [INFO] 所有v0.8.0服务已停止
    echo.
    echo 按任意键退出...
    pause >nul
)

if "%1"=="restart" (
    echo [INFO] 重启所有v0.8.0服务...
    call %0 stop
    timeout /t 2 /nobreak >nul
    call %0 start
)

if "%1"=="status" (
    echo [INFO] 检查v0.8.0服务状态...
    echo.
    
    REM 检查API服务
    netstat -ano | findstr :5000 >nul
    if errorlevel 1 (
        echo 📊 API服务: 未运行 (端口: 5000)
    ) else (
        echo 📊 API服务: 运行中 (端口: 5000)
    )
    
    REM 检查Web服务
    netstat -ano | findstr :8080 >nul
    if errorlevel 1 (
        echo 🌐 Web服务: 未运行 (端口: 8080)
    ) else (
        echo 🌐 Web服务: 运行中 (端口: 8080)
    )
    
    echo.
    echo 📋 v0.8.0功能状态:
    echo    - KPI计算引擎: 检查scripts/powershell/run_v0.8.0_kpi_engine.ps1
    echo    - 升级脚本: 检查scripts/powershell/run_v0.8.0_upgrade.ps1
    echo.
    echo 按任意键退出...
    pause >nul
)

if "%1"=="upgrade" (
    echo [INFO] 执行v0.8.0升级...
    echo [WARNING] 这将修改数据库结构和重新生成数据
    echo.
    set /p confirm="确认继续执行v0.8.0升级? (y/N): "
    if /i not "%confirm%"=="y" (
        echo 升级已取消
        pause
        exit /b
    )
    
    echo [INFO] 运行v0.8.0升级脚本...
    powershell -ExecutionPolicy Bypass -File "scripts\powershell\run_v0.8.0_upgrade.ps1"
    
    echo.
    echo [INFO] v0.8.0升级完成
    echo 按任意键退出...
    pause >nul
)

if "%1"=="kpi" (
    echo [INFO] 运行v0.8.0 KPI计算引擎...
    echo [WARNING] 这将计算所有批次的KPI数据
    echo.
    set /p confirm="确认继续执行KPI计算? (y/N): "
    if /i not "%confirm%"=="y" (
        echo KPI计算已取消
        pause
        exit /b
    )
    
    echo [INFO] 运行KPI计算引擎...
    powershell -ExecutionPolicy Bypass -File "scripts\powershell\run_v0.8.0_kpi_engine.ps1"
    
    echo.
    echo [INFO] KPI计算完成
    echo 按任意键退出...
    pause >nul
)
