@echo off
REM HOMDS 系统初始化脚本 - Windows 批处理版本
REM 版本: v0.5.0
REM 说明: 绕过 PowerShell 执行策略限制

echo.
echo ╔═══════════════════════════════════════════════════════════╗
echo ║                                                           ║
echo ║   🛣️  HOMDS 系统初始化                                    ║
echo ║   高速公路运营管理决策支持系统                            ║
echo ║   版本: v0.5.0                                            ║
echo ║                                                           ║
echo ╚═══════════════════════════════════════════════════════════╝
echo.

echo [步骤 1/2] 执行 SQL 脚本（定义函数和表结构）...
echo.

echo   正在创建 highway schema...
psql -P pager=off -f sql/01_schema/01_create_highway_schema_g4202.sql
if errorlevel 1 goto error

echo   正在创建基准分析模块...
psql -P pager=off -f sql/03_analysis/03_01_baseline_analysis.sql
if errorlevel 1 goto error

echo   正在创建节点分析模块...
psql -P pager=off -f sql/03_analysis/03_02_node_analysis.sql
if errorlevel 1 goto error

echo   正在创建设施与路网分析模块...
psql -P pager=off -f sql/03_analysis/03_03_facility_network_analysis.sql
if errorlevel 1 goto error

echo   正在创建决策支持模块...
psql -P pager=off -f sql/03_analysis/03_04_decision_support.sql
if errorlevel 1 goto error

echo.
echo   ✅ SQL 脚本执行完成（函数和表已定义）
echo.

echo [步骤 2/2] 执行数据处理（调用核心函数）...
echo.

psql -P pager=off -c "SELECT highway.run_baseline_analysis_pipeline();"
if errorlevel 1 goto error

echo.
echo ╔═══════════════════════════════════════════════════════════╗
echo ║                                                           ║
echo ║   ✅ HOMDS 系统初始化完成！                               ║
echo ║                                                           ║
echo ╚═══════════════════════════════════════════════════════════╝
echo.
echo   📊 访问仪表板:
echo      web\dashboard.html       (统一入口 - 推荐)
echo      web\index.html           (G4202 专项)
echo.
echo   🔧 日常数据更新命令:
echo      psql -P pager=off -c "SELECT highway.run_baseline_analysis_pipeline();"
echo.

pause
exit /b 0

:error
echo.
echo ╔═══════════════════════════════════════════════════════════╗
echo ║                                                           ║
echo ║   ❌ 初始化失败                                           ║
echo ║                                                           ║
echo ╚═══════════════════════════════════════════════════════════╝
echo.
echo   故障排查建议:
echo   1. 检查 PostgreSQL 环境变量 (DB_HOST, DB_NAME, DB_USER, DB_PASSWORD)
echo   2. 确认数据库 dim schema 已存在
echo   3. 查看上方输出的错误信息
echo   4. 参考文档: INSTALL.md
echo.
pause
exit /b 1
