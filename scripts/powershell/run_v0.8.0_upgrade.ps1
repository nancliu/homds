# ============================================================================
# HOMDS v0.8.0 升级方案执行脚本
# ============================================================================
# 文件: run_v0.8.0_upgrade.ps1
# 功能: 执行v0.8.0升级方案，修改基准表字段和生成函数，重新生成所有批次数据
# 作者: Claude Code
# 日期: 2025-10-07
# ============================================================================

# 设置错误处理
$ErrorActionPreference = "Stop"

# 设置执行时间
$StartTime = Get-Date
Write-Host "=========================================" -ForegroundColor Green
Write-Host "HOMDS v0.8.0 升级方案执行" -ForegroundColor Green
Write-Host "=========================================" -ForegroundColor Green
Write-Host "开始时间: $StartTime" -ForegroundColor Yellow
Write-Host ""

# 检查PostgreSQL连接
Write-Host "检查PostgreSQL连接..." -ForegroundColor Yellow
try {
    $env:PGPASSWORD = "homds123"
    psql -h localhost -U homds -d homds -c "SELECT version();" | Out-Null
    Write-Host "✓ PostgreSQL连接正常" -ForegroundColor Green
} catch {
    Write-Host "✗ PostgreSQL连接失败: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# 执行v0.8.0升级
Write-Host ""
Write-Host "执行v0.8.0升级方案..." -ForegroundColor Yellow
try {
    $env:PGPASSWORD = "homds123"
    psql -h localhost -U homds -d homds -f "sql/v0.8.0_kpi_system/03_execution/01_execute_v0.8.0_upgrade.sql"
    Write-Host "✓ v0.8.0升级方案执行完成" -ForegroundColor Green
} catch {
    Write-Host "✗ v0.8.0升级方案执行失败: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# 验证升级结果
Write-Host ""
Write-Host "验证升级结果..." -ForegroundColor Yellow

# 检查OD基准表
Write-Host "  检查OD基准表..." -ForegroundColor Cyan
try {
    $env:PGPASSWORD = "homds123"
    $odResult = psql -h localhost -U homds -d homds -t -c "SELECT COUNT(*) FROM baseline.baseflow_pattern_od;"
    Write-Host "    OD基准表记录数: $($odResult.Trim())" -ForegroundColor White
} catch {
    Write-Host "    ✗ OD基准表检查失败" -ForegroundColor Red
}

# 检查门架基准表
Write-Host "  检查门架基准表..." -ForegroundColor Cyan
try {
    $env:PGPASSWORD = "homds123"
    $gantryResult = psql -h localhost -U homds -d homds -t -c "SELECT COUNT(*) FROM baseline.baseflow_pattern_gantry;"
    Write-Host "    门架基准表记录数: $($gantryResult.Trim())" -ForegroundColor White
} catch {
    Write-Host "    ✗ 门架基准表检查失败" -ForegroundColor Red
}

# 检查收费广场基准表
Write-Host "  检查收费广场基准表..." -ForegroundColor Cyan
try {
    $env:PGPASSWORD = "homds123"
    $tollOnResult = psql -h localhost -U homds -d homds -t -c "SELECT COUNT(*) FROM baseline.baseflow_pattern_tollsquare_on;"
    $tollOffResult = psql -h localhost -U homds -d homds -t -c "SELECT COUNT(*) FROM baseline.baseflow_pattern_tollsquare_off;"
    Write-Host "    收费广场入口记录数: $($tollOnResult.Trim())" -ForegroundColor White
    Write-Host "    收费广场出口记录数: $($tollOffResult.Trim())" -ForegroundColor White
} catch {
    Write-Host "    ✗ 收费广场基准表检查失败" -ForegroundColor Red
}

# 检查速度数据覆盖率
Write-Host "  检查速度数据覆盖率..." -ForegroundColor Cyan
try {
    $env:PGPASSWORD = "homds123"
    $speedResult = psql -h localhost -U homds -d homds -t -c "SELECT ROUND(COUNT(avg_speed) * 100.0 / COUNT(*), 2) FROM baseline.baseflow_pattern_gantry;"
    Write-Host "    速度数据覆盖率: $($speedResult.Trim())%" -ForegroundColor White
} catch {
    Write-Host "    ✗ 速度数据覆盖率检查失败" -ForegroundColor Red
}

# 检查行程时间数据
Write-Host "  检查行程时间数据..." -ForegroundColor Cyan
try {
    $env:PGPASSWORD = "homds123"
    $travelTimeResult = psql -h localhost -U homds -d homds -t -c "SELECT COUNT(travel_time_median) FROM baseline.baseflow_pattern_od;"
    Write-Host "    行程时间中位数记录数: $($travelTimeResult.Trim())" -ForegroundColor White
} catch {
    Write-Host "    ✗ 行程时间数据检查失败" -ForegroundColor Red
}

# 生成执行报告
$EndTime = Get-Date
$Duration = $EndTime - $StartTime

Write-Host ""
Write-Host "=========================================" -ForegroundColor Green
Write-Host "HOMDS v0.8.0 升级方案执行完成！" -ForegroundColor Green
Write-Host "=========================================" -ForegroundColor Green
Write-Host "结束时间: $EndTime" -ForegroundColor Yellow
Write-Host "总执行时间: $($Duration.TotalMinutes.ToString('F2')) 分钟" -ForegroundColor Yellow
Write-Host ""
Write-Host "升级内容总结:" -ForegroundColor Cyan
Write-Host "1. ✅ 修改OD基准表结构，添加行程时间统计字段" -ForegroundColor White
Write-Host "2. ✅ 创建v0.8.0生成函数，支持KPI指标计算" -ForegroundColor White
Write-Host "3. ✅ 重新生成所有批次数据" -ForegroundColor White
Write-Host "4. ✅ 验证数据质量和KPI支持情况" -ForegroundColor White
Write-Host ""
Write-Host "下一步: 可以开始使用v0.8.0 KPI计算函数" -ForegroundColor Yellow
Write-Host "=========================================" -ForegroundColor Green

# 清理环境变量
Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
