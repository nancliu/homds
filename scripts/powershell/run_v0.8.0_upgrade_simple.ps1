# ============================================================================
# HOMDS v0.8.0 升级脚本 - 简化版
# ============================================================================
# 功能: 执行v0.8.0升级，修改现有函数而不是创建新函数
# 作者: Claude Code
# 日期: 2025-10-07
# ============================================================================

# 设置错误处理
$ErrorActionPreference = "Stop"

# 定义数据库连接参数
$DB_HOST = "localhost"
$DB_PORT = "5432"
$DB_NAME = "homds_db"
$DB_USER = "homds_user"
$DB_PASSWORD = "homds_password" # 替换为实际密码

# 定义SQL脚本路径
$SQL_SCRIPT_PATH = "sql/v0.8.0_kpi_system/03_execution/01_execute_v0.8.0_upgrade.sql"

# 检查 psql 是否可用
try {
    & psql --version | Out-Null
    Write-Host "✓ psql 客户端已找到"
} catch {
    Write-Error "错误: 未找到 psql 命令。请确保 PostgreSQL 客户端已安装并在 PATH 中。"
    exit 1
}

# 检查SQL脚本是否存在
if (-not (Test-Path $SQL_SCRIPT_PATH)) {
    Write-Error "错误: SQL脚本不存在: $SQL_SCRIPT_PATH"
    exit 1
}

Write-Host "========================================="
Write-Host "HOMDS v0.8.0 升级脚本 - 简化版"
Write-Host "========================================="
Write-Host "数据库: $DB_NAME@$DB_HOST:$DB_PORT"
Write-Host "用户: $DB_USER"
Write-Host "SQL脚本: $SQL_SCRIPT_PATH"
Write-Host ""

# 确认执行
$confirmation = Read-Host "是否继续执行v0.8.0升级？这将修改现有函数并重新生成数据 (y/N)"
if ($confirmation -ne "y" -and $confirmation -ne "Y") {
    Write-Host "升级已取消。"
    exit 0
}

Write-Host ""
Write-Host "开始执行v0.8.0升级..."
Write-Host ""

# 构建 psql 命令
$psqlCommand = "psql -h $DB_HOST -p $DB_PORT -U $DB_USER -d $DB_NAME -f $SQL_SCRIPT_PATH"

# 执行 SQL 脚本
try {
    # 设置环境变量 PGPASSWORD
    $env:PGPASSWORD = $DB_PASSWORD

    Write-Host "正在执行SQL脚本..."
    Write-Host "命令: $psqlCommand"
    Write-Host ""

    # 执行命令并显示输出
    Invoke-Expression $psqlCommand

    Write-Host ""
    Write-Host "========================================="
    Write-Host "HOMDS v0.8.0 升级完成！"
    Write-Host "========================================="
    Write-Host ""
    Write-Host "升级内容:"
    Write-Host "✓ 修改了OD基准表结构，添加行程时间统计字段"
    Write-Host "✓ 更新了OD基准表生成函数，支持v0.8.0 KPI指标"
    Write-Host "✓ 门架基准表生成函数已支持速度字段（v0.7.5版本）"
    Write-Host "✓ 收费广场基准表生成函数保持现有版本"
    Write-Host "✓ 重新生成了所有批次的基准数据"
    Write-Host ""
    Write-Host "下一步: 可以运行KPI计算和趋势监测功能"

} catch {
    Write-Error "SQL脚本执行过程中发生错误: $($_.Exception.Message)"
    Write-Host ""
    Write-Host "请检查:"
    Write-Host "1. 数据库连接参数是否正确"
    Write-Host "2. 数据库服务是否运行"
    Write-Host "3. 用户权限是否足够"
    Write-Host "4. SQL脚本语法是否正确"
} finally {
    # 清除 PGPASSWORD 环境变量
    Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue
}

Write-Host ""
Write-Host "脚本执行完成。"
