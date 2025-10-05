@echo off
REM ========================================
REM HOMDS v0.7.0 一键启动脚本
REM ========================================
REM 功能：启动本地HTTP服务器并打开v0.7.0前端系统
REM 依赖：Node.js + http-server (自动检测安装)
REM ========================================

echo.
echo ========================================
echo   HOMDS v0.7.0 启动脚本
echo   高速公路运营管理决策支持系统
echo ========================================
echo.

REM 切换到项目根目录
cd /d "%~dp0"

REM 检查Node.js是否安装
where node >nul 2>&1
if %errorlevel% neq 0 (
    echo [错误] 未检测到Node.js，请先安装Node.js
    echo 下载地址: https://nodejs.org/
    pause
    exit /b 1
)

REM 检查http-server是否安装
where http-server >nul 2>&1
if %errorlevel% neq 0 (
    echo [提示] 正在安装http-server...
    call npm install -g http-server
    if %errorlevel% neq 0 (
        echo [错误] http-server安装失败
        pause
        exit /b 1
    )
)

echo [信息] 正在启动HTTP服务器...
echo [端口] http://127.0.0.1:8080
echo [目录] %cd%\web
echo.
echo ----------------------------------------
echo 可用页面:
echo ----------------------------------------
echo   主入口:     http://127.0.0.1:8080/monitoring/index.html
echo.
echo   [4维度监测系统]
echo   - 门架层:    http://127.0.0.1:8080/monitoring/gantry_overview.html
echo   - 路段层:    http://127.0.0.1:8080/monitoring/section_analysis.html
echo   - 路线层:    http://127.0.0.1:8080/monitoring/route_analysis.html
echo   - 示范段层:  http://127.0.0.1:8080/monitoring/demonstration_analysis.html
echo.
echo   [独立分析维度]
echo   - 批次分析:  http://127.0.0.1:8080/monitoring/batch_analysis.html
echo ----------------------------------------
echo.
echo [提示] 按 Ctrl+C 停止服务器
echo [提示] 正在自动打开主页...
echo.

REM 等待2秒后打开浏览器
timeout /t 2 /nobreak >nul

REM 打开主页
start http://127.0.0.1:8080/monitoring/index.html

REM 启动HTTP服务器（占据当前窗口）
cd web
http-server -p 8080 -c-1
