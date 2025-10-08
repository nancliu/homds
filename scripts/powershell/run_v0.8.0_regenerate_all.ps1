# ============================================================================
# v0.8.0 KPI系统 - 重新生成所有批次基准数据
# ============================================================================
# 文件: run_v0.8.0_regenerate_all.ps1
# 功能: 重新生成所有批次的基准数据
# 作者: Claude Code
# 日期: 2025-10-07
# ============================================================================

param(
    [string]$Database = "homds",
    [string]$Host = "localhost",
    [int]$Port = 5432,
    [string]$Username = "postgres",
    [switch]$Confirm = $false
)

Write-Host "========================================" -ForegroundColor Red
Write-Host "v0.8.0 KPI系统 - 重新生成所有批次基准数据" -ForegroundColor Red
Write-Host "========================================" -ForegroundColor Red
Write-Host ""
Write-Host "⚠️  警告: 此操作将删除所有现有基准数据并重新生成！" -ForegroundColor Yellow
Write-Host ""

# 确认操作
if (-not $Confirm) {
    $confirmation = Read-Host "确定要继续吗？输入 'YES' 确认"
    if ($confirmation -ne "YES") {
        Write-Host "操作已取消。" -ForegroundColor Yellow
        exit 0
    }
}

Write-Host "开始重新生成所有批次基准数据..." -ForegroundColor Green
Write-Host ""

# 设置数据库连接参数
$env:PGPASSWORD = Read-Host "请输入数据库密码" -AsSecureString | ConvertFrom-SecureString -AsPlainText
$connectionString = "host=$Host port=$Port dbname=$Database user=$Username"

Write-Host "连接数据库: $Database@$Host`:$Port" -ForegroundColor Yellow
Write-Host ""

# 记录开始时间
$startTime = Get-Date
Write-Host "开始时间: $startTime" -ForegroundColor Cyan
Write-Host ""

# 执行重新生成脚本
Write-Host "执行重新生成脚本..." -ForegroundColor Cyan
Write-Host "执行文件: sql/v0.8.0_kpi_system/03_execution/02_regenerate_all_batches.sql" -ForegroundColor Gray
Write-Host ""

try {
    # 执行SQL脚本
    psql -h $Host -p $Port -d $Database -U $Username -f "sql/v0.8.0_kpi_system/03_execution/02_regenerate_all_batches.sql"
    
    if ($LASTEXITCODE -eq 0) {
        # 计算执行时间
        $endTime = Get-Date
        $duration = $endTime - $startTime
        
        Write-Host ""
        Write-Host "========================================" -ForegroundColor Green
        Write-Host "✓ 所有批次基准数据重新生成完成！" -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Green
        Write-Host "开始时间: $startTime" -ForegroundColor Gray
        Write-Host "结束时间: $endTime" -ForegroundColor Gray
        Write-Host "总执行时间: $($duration.ToString('hh\:mm\:ss'))" -ForegroundColor Gray
        Write-Host ""
        
        # 显示最终统计
        Write-Host "最终统计信息:" -ForegroundColor Yellow
        $finalStatsQuery = @"
SELECT 
    'OD基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count
FROM baseline.baseflow_pattern_od
UNION ALL
SELECT 
    '门架基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count
FROM baseline.baseflow_pattern_gantry
UNION ALL
SELECT 
    '收费广场入口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count
FROM baseline.baseflow_pattern_tollsquare_on
UNION ALL
SELECT 
    '收费广场出口基准表' as table_name,
    COUNT(*) as total_records,
    COUNT(DISTINCT batch_id) as batch_count
FROM baseline.baseflow_pattern_tollsquare_off;
"@
        
        try {
            $stats = psql -h $Host -p $Port -d $Database -U $Username -c $finalStatsQuery
            Write-Host $stats -ForegroundColor Gray
        } catch {
            Write-Host "无法获取最终统计信息: $($_.Exception.Message)" -ForegroundColor Yellow
        }
        
        Write-Host ""
        Write-Host "建议下一步:" -ForegroundColor Yellow
        Write-Host "  1. 运行测试脚本验证数据质量" -ForegroundColor Gray
        Write-Host "  2. 检查KPI指标计算是否正确" -ForegroundColor Gray
        Write-Host "  3. 验证分位数计算逻辑" -ForegroundColor Gray
        Write-Host ""
        
    } else {
        Write-Host "✗ 重新生成失败，退出码: $LASTEXITCODE" -ForegroundColor Red
        exit 1
    }
} catch {
    Write-Host "✗ 重新生成执行失败: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
} finally {
    # 清理环境变量
    Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
}

Write-Host "操作完成！" -ForegroundColor Green
