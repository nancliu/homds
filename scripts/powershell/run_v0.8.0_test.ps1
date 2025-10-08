# ============================================================================
# v0.8.0 KPI系统 - 测试脚本
# ============================================================================
# 文件: run_v0.8.0_test.ps1
# 功能: 执行v0.8.0 KPI系统的测试
# 作者: Claude Code
# 日期: 2025-10-07
# ============================================================================

param(
    [string]$Database = "homds",
    [string]$Host = "localhost",
    [int]$Port = 5432,
    [string]$Username = "postgres"
)

Write-Host "========================================" -ForegroundColor Green
Write-Host "v0.8.0 KPI系统 - 测试脚本" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""

# 设置数据库连接参数
$env:PGPASSWORD = Read-Host "请输入数据库密码" -AsSecureString | ConvertFrom-SecureString -AsPlainText
$connectionString = "host=$Host port=$Port dbname=$Database user=$Username"

Write-Host "连接数据库: $Database@$Host`:$Port" -ForegroundColor Yellow
Write-Host ""

# 测试1: 单批次数据测试
Write-Host "测试1: 单批次数据测试..." -ForegroundColor Cyan
Write-Host "执行文件: sql/v0.8.0_kpi_system/04_testing/01_test_single_batch.sql" -ForegroundColor Gray

try {
    psql -h $Host -p $Port -d $Database -U $Username -f "sql/v0.8.0_kpi_system/04_testing/01_test_single_batch.sql"
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✓ 单批次数据测试完成" -ForegroundColor Green
    } else {
        Write-Host "✗ 单批次数据测试失败" -ForegroundColor Red
        exit 1
    }
} catch {
    Write-Host "✗ 单批次数据测试执行失败: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Write-Host ""

# 测试2: KPI指标计算验证
Write-Host "测试2: KPI指标计算验证..." -ForegroundColor Cyan
Write-Host "执行文件: sql/v0.8.0_kpi_system/04_testing/02_validate_kpi_calculations.sql" -ForegroundColor Gray

try {
    psql -h $Host -p $Port -d $Database -U $Username -f "sql/v0.8.0_kpi_system/04_testing/02_validate_kpi_calculations.sql"
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✓ KPI指标计算验证完成" -ForegroundColor Green
    } else {
        Write-Host "✗ KPI指标计算验证失败" -ForegroundColor Red
        exit 1
    }
} catch {
    Write-Host "✗ KPI指标计算验证执行失败: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Write-Host ""

# 测试3: 数据质量检查
Write-Host "测试3: 数据质量检查..." -ForegroundColor Cyan

$qualityCheckQuery = @"
-- 数据质量检查
SELECT 
    '数据质量检查' as check_type,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_od WHERE batch_id IS NOT NULL) as od_records,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_gantry WHERE batch_id IS NOT NULL) as gantry_records,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_tollsquare_on WHERE batch_id IS NOT NULL) as tollsquare_on_records,
    (SELECT COUNT(*) FROM baseline.baseflow_pattern_tollsquare_off WHERE batch_id IS NOT NULL) as tollsquare_off_records,
    (SELECT COUNT(DISTINCT batch_id) FROM baseline.baseflow_pattern_od) as od_batches,
    (SELECT COUNT(DISTINCT batch_id) FROM baseline.baseflow_pattern_gantry) as gantry_batches,
    (SELECT COUNT(DISTINCT batch_id) FROM baseline.baseflow_pattern_tollsquare_on) as tollsquare_on_batches,
    (SELECT COUNT(DISTINCT batch_id) FROM baseline.baseflow_pattern_tollsquare_off) as tollsquare_off_batches;
"@

try {
    $result = psql -h $Host -p $Port -d $Database -U $Username -c $qualityCheckQuery
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✓ 数据质量检查完成" -ForegroundColor Green
        Write-Host $result -ForegroundColor Gray
    } else {
        Write-Host "✗ 数据质量检查失败" -ForegroundColor Red
        exit 1
    }
} catch {
    Write-Host "✗ 数据质量检查执行失败: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Write-Host ""

# 测试完成
Write-Host "========================================" -ForegroundColor Green
Write-Host "v0.8.0 KPI系统测试完成！" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "测试项目:" -ForegroundColor Yellow
Write-Host "  ✓ 单批次数据生成测试" -ForegroundColor Green
Write-Host "  ✓ KPI指标计算验证" -ForegroundColor Green
Write-Host "  ✓ 数据质量检查" -ForegroundColor Green
Write-Host ""
Write-Host "请检查上述测试结果，确认KPI指标计算是否合理。" -ForegroundColor Yellow
Write-Host ""

# 清理环境变量
Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
