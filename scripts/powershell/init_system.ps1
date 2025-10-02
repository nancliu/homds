<#
.SYNOPSIS
    HOMDS 系统完整初始化脚本

.DESCRIPTION
    执行两阶段启动：
    1. 定义函数和表结构（DDL）
    2. 调用函数执行数据处理（DML）

.PARAMETER SkipDataProcessing
    跳过数据处理阶段（仅定义函数和表）

.EXAMPLE
    .\scripts\powershell\init_system.ps1
    # 完整初始化（函数定义 + 数据处理）

.EXAMPLE
    .\scripts\powershell\init_system.ps1 -SkipDataProcessing
    # 仅定义函数和表，不执行数据处理

.NOTES
    版本: v0.5.0
    作者: HOMDS Team
    用途: 首次部署或代码更新后使用
#>

param(
    [switch]$SkipDataProcessing
)

$ErrorActionPreference = 'Stop'

# 设置工作目录（本脚本位于 scripts/powershell/）
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent (Split-Path -Parent $scriptDir)
Set-Location -Path $projectRoot

Write-Host "  工作目录: $projectRoot" -ForegroundColor DarkGray

# 控制台输出函数
function Write-Step {
    param([string]$Message)
    Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray
    Write-Host "  $Message" -ForegroundColor Cyan
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray
}

function Write-Success {
    param([string]$Message)
    Write-Host "  ✅ $Message" -ForegroundColor Green
}

function Write-Info {
    param([string]$Message)
    Write-Host "  ℹ️  $Message" -ForegroundColor Yellow
}

function Write-Error-Custom {
    param([string]$Message)
    Write-Host "  ❌ $Message" -ForegroundColor Red
}

# 检查 psql 是否可用
function Test-PostgreSQL {
    try {
        $result = psql --version 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Success "PostgreSQL 客户端已就绪: $($result -split "`n" | Select-Object -First 1)"
            return $true
        }
    } catch {
        Write-Error-Custom "未找到 psql 命令，请确保 PostgreSQL 已安装并添加到 PATH"
        return $false
    }
    return $false
}

# 主流程
try {
    Write-Host @"

    ╔═══════════════════════════════════════════════════════════╗
    ║                                                           ║
    ║   🛣️  HOMDS 系统初始化                                    ║
    ║   高速公路运营管理决策支持系统                            ║
    ║   Highway Operation Management Decision Support System   ║
    ║                                                           ║
    ║   版本: v0.5.0                                            ║
    ║                                                           ║
    ╚═══════════════════════════════════════════════════════════╝

"@ -ForegroundColor Magenta

    # 步骤 0: 环境检查
    Write-Step "步骤 0/2 - 环境检查"
    if (-not (Test-PostgreSQL)) {
        throw "PostgreSQL 环境检查失败"
    }

    # 步骤 1: 执行 SQL 脚本（定义函数和表）
    Write-Step "步骤 1/2 - 执行 SQL 脚本（定义函数和表结构）"
    Write-Info "这一步会创建/更新以下内容："
    Write-Info "  • highway schema 和核心表"
    Write-Info "  • 基准分析模块函数"
    Write-Info "  • 节点分析模块函数"
    Write-Info "  • 设施与路网分析函数"
    Write-Info "  • 决策支持模块函数"
    Write-Host ""

    & .\scripts\powershell\run_all.ps1

    if ($LASTEXITCODE -ne 0) {
        throw "SQL 脚本执行失败，退出码: $LASTEXITCODE"
    }

    Write-Success "SQL 脚本执行完成（函数和表已定义）"

    # 步骤 2: 调用核心函数（执行数据处理）
    if ($SkipDataProcessing) {
        Write-Info "跳过数据处理阶段（-SkipDataProcessing 参数已指定）"
        Write-Info "若需执行数据处理，请运行："
        Write-Info "  psql -P pager=off -c `"SELECT highway.run_baseline_analysis_pipeline();`""
    } else {
        Write-Step "步骤 2/2 - 执行数据处理（调用核心函数）"
        Write-Info "调用函数: highway.run_baseline_analysis_pipeline()"
        Write-Info "预期处理:"
        Write-Info "  • 54 个 G4202 门架映射"
        Write-Info "  • 1,584 条节点级基准记录"
        Write-Info "  • 1,056 条设施级基准记录"
        Write-Info "  • 48 条路网级基准记录"
        Write-Host ""

        $startTime = Get-Date
        $result = psql -P pager=off -t -c "SELECT highway.run_baseline_analysis_pipeline();" 2>&1

        if ($LASTEXITCODE -ne 0) {
            Write-Error-Custom "数据处理函数调用失败"
            Write-Error-Custom $result
            throw "函数调用失败，退出码: $LASTEXITCODE"
        }

        $endTime = Get-Date
        $duration = ($endTime - $startTime).TotalSeconds

        Write-Success "数据处理完成（耗时: $([math]::Round($duration, 2)) 秒）"
        Write-Host ""
        Write-Host "  处理结果:" -ForegroundColor Cyan
        Write-Host "  $($result.Trim())" -ForegroundColor White
    }

    # 步骤 3: 验证结果
    Write-Step "验证系统状态"

    $verifyQuery = @"
SELECT
    '门架映射' as 项目, COUNT(*)::TEXT as 数量 FROM highway.gantry_to_edge_mapping
UNION ALL
SELECT '节点基准', COUNT(*)::TEXT FROM highway.baseline_node_aggregated
UNION ALL
SELECT '设施基准', COUNT(*)::TEXT FROM highway.baseline_facility_aggregated
UNION ALL
SELECT '路网基准', COUNT(*)::TEXT FROM highway.baseline_network_aggregated;
"@

    $verifyResult = psql -P pager=off -c $verifyQuery 2>&1

    if ($LASTEXITCODE -eq 0) {
        Write-Host ""
        Write-Host $verifyResult
        Write-Success "系统状态验证完成"
    } else {
        Write-Info "状态验证查询执行失败（可能是首次部署且跳过了数据处理）"
    }

    # 完成提示
    Write-Host @"

    ╔═══════════════════════════════════════════════════════════╗
    ║                                                           ║
    ║   ✅ HOMDS 系统初始化完成！                               ║
    ║                                                           ║
    ╚═══════════════════════════════════════════════════════════╝

"@ -ForegroundColor Green

    Write-Host "  📊 访问仪表板:" -ForegroundColor Cyan
    Write-Host "     web/dashboard.html       (统一入口 - 推荐)" -ForegroundColor White
    Write-Host "     web/index.html           (G4202 专项)" -ForegroundColor White
    Write-Host ""
    Write-Host "  📖 查看文档:" -ForegroundColor Cyan
    Write-Host "     docs/05-执行记录/系统启动流程说明-v0.5.0.md" -ForegroundColor White
    Write-Host "     docs/05-执行记录/G4202系统快速开始指南.md" -ForegroundColor White
    Write-Host ""
    Write-Host "  🔧 日常数据更新命令:" -ForegroundColor Cyan
    Write-Host "     psql -P pager=off -c `"SELECT highway.run_baseline_analysis_pipeline();`"" -ForegroundColor White
    Write-Host ""

} catch {
    Write-Host @"

    ╔═══════════════════════════════════════════════════════════╗
    ║                                                           ║
    ║   ❌ 初始化失败                                           ║
    ║                                                           ║
    ╚═══════════════════════════════════════════════════════════╝

"@ -ForegroundColor Red

    Write-Error-Custom $_.Exception.Message
    Write-Host ""
    Write-Host "  故障排查建议:" -ForegroundColor Yellow
    Write-Host "  1. 检查 PostgreSQL 连接配置（环境变量 PGHOST, PGDATABASE, PGUSER）" -ForegroundColor White
    Write-Host "  2. 确认数据库 dim schema 已存在（包含仿真路网数据）" -ForegroundColor White
    Write-Host "  3. 查看详细错误日志: 检查上方输出的错误信息" -ForegroundColor White
    Write-Host "  4. 参考文档: docs/05-执行记录/系统启动流程说明-v0.5.0.md" -ForegroundColor White
    Write-Host ""

    exit 1
}
