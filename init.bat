@echo off
REM HOMDS 系统初始化脚本 - Windows 批处理版本
REM 版本: v0.6.0
REM 说明: v0.6.0 重构中 - 此脚本暂不可用

echo.
echo ╔═══════════════════════════════════════════════════════════╗
echo ║                                                           ║
echo ║   🛣️  HOMDS 系统初始化                                    ║
echo ║   高速公路运营管理决策支持系统                            ║
echo ║   版本: v0.6.0 (重构中)                                   ║
echo ║                                                           ║
echo ╚═══════════════════════════════════════════════════════════╝
echo.

echo ⚠️  系统正在 v0.6.0 重构中...
echo.
echo   重构说明：
echo   - 已废弃基于 SUMO 仿真的分析框架
echo   - 新架构使用真实收费站流量数据 (zngs schema)
echo   - 采用分位数统计方法 (P50/P85/P95)
echo   - 支持多时间尺度 (15min/hourly/daily/weekly)
echo.
echo   📖 查看重构方案：
echo      docs/03-开发方案/基准评估体系重构方案-v0.6.0.md
echo.
echo   📁 v0.5.0 归档：
echo      docs/05-执行记录/archived/v0.5.0/
echo.

pause
exit /b 0
