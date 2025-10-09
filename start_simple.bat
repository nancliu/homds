@echo off
chcp 65001 >nul
title HOMDS v0.8.0 服务管理

echo.
echo ========================================
echo    HOMDS v0.8.0 服务管理脚本
echo ========================================
echo.

if "%1"=="" (
    echo 用法:
    echo   start.bat start     - 启动所有服务
    echo   start.bat stop      - 停止所有服务
    echo   start.bat restart   - 重启所有服务
    echo   start.bat status    - 查看服务状态
    echo.
    echo 示例:
    echo   start.bat start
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
    start "HOMDS API Server" cmd /k "python -c \"from api.app import app; app.run(host='127.0.0.1', port=5000, debug=True)\""
    
    REM 等待API服务器启动
    timeout /t 5 /nobreak >nul
    
    REM 启动Web服务器
    echo [INFO] 启动Web服务器...
    start "HOMDS Web Server" cmd /k "cd web && python -m http.server 8080"
    
    REM 等待Web服务器启动
    timeout /t 3 /nobreak >nul
    
    echo [INFO] 服务启动完成！
    echo.
    echo 🔗 服务访问地址:
    echo    API健康检查: http://127.0.0.1:5000/health
    echo    KPI仪表板: http://127.0.0.1:8080/monitoring/kpi_dashboard.html
    echo    KPI趋势: http://127.0.0.1:8080/monitoring/kpi_trend.html
    echo    API测试: http://127.0.0.1:8080/monitoring/api_test.html
    echo.
    echo 按任意键退出...
    pause >nul
)

if "%1"=="stop" (
    echo [INFO] 停止所有服务...
    
    REM 停止API服务器 (端口5000)
    for /f "tokens=5" %%a in ('netstat -ano ^| findstr :5000') do (
        taskkill /PID %%a /F >nul 2>&1
    )
    
    REM 停止Web服务器 (端口8080)
    for /f "tokens=5" %%a in ('netstat -ano ^| findstr :8080') do (
        taskkill /PID %%a /F >nul 2>&1
    )
    
    echo [INFO] 所有服务已停止
    echo.
    echo 按任意键退出...
    pause >nul
)

if "%1"=="restart" (
    echo [INFO] 重启所有服务...
    call %0 stop
    timeout /t 2 /nobreak >nul
    call %0 start
)

if "%1"=="status" (
    echo [INFO] 检查服务状态...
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
    echo 按任意键退出...
    pause >nul
)

if "%1"=="api" (
    echo [INFO] 启动API服务器...
    start "HOMDS API Server" cmd /k "python -c \"from api.app import app; app.run(host='127.0.0.1', port=5000, debug=True)\""
    echo [INFO] API服务器启动完成
    echo.
    echo 按任意键退出...
    pause >nul
)

if "%1"=="web" (
    echo [INFO] 启动Web服务器...
    start "HOMDS Web Server" cmd /k "cd web && python -m http.server 8080"
    echo [INFO] Web服务器启动完成
    echo.
    echo 按任意键退出...
    pause >nul
)

if "%1"=="stop-api" (
    echo [INFO] 停止API服务器...
    for /f "tokens=5" %%a in ('netstat -ano ^| findstr :5000') do (
        taskkill /PID %%a /F >nul 2>&1
    )
    echo [INFO] API服务器已停止
    echo.
    echo 按任意键退出...
    pause >nul
)

if "%1"=="stop-web" (
    echo [INFO] 停止Web服务器...
    for /f "tokens=5" %%a in ('netstat -ano ^| findstr :8080') do (
        taskkill /PID %%a /F >nul 2>&1
    )
    echo [INFO] Web服务器已停止
    echo.
    echo 按任意键退出...
    pause >nul
)
