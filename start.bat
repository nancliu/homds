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

echo 执行命令: %1
echo.

powershell -ExecutionPolicy Bypass -File "%~dp0service_manager.ps1" %1

echo.
echo 按任意键退出...
pause >nul
