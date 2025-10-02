$ErrorActionPreference = 'Stop'

# 设置工作目录为项目根（本脚本位于 scripts/powershell/）
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent (Split-Path -Parent $scriptDir)
Set-Location -Path $projectRoot

Write-Host ""
Write-Host "╔═══════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║                                                           ║" -ForegroundColor Cyan
Write-Host "║   ⚠️  HOMDS v0.6.0 重构中                                 ║" -ForegroundColor Cyan
Write-Host "║                                                           ║" -ForegroundColor Cyan
Write-Host "╚═══════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

Write-Host "系统正在进行架构重构..." -ForegroundColor Yellow
Write-Host ""
Write-Host "重构说明：" -ForegroundColor White
Write-Host "  - 已废弃基于 SUMO 仿真的分析框架" -ForegroundColor Gray
Write-Host "  - 新架构使用真实收费站流量数据 (zngs schema)" -ForegroundColor Gray
Write-Host "  - 采用分位数统计方法 (P50/P85/P95)" -ForegroundColor Gray
Write-Host "  - 支持多时间尺度 (15min/hourly/daily/weekly)" -ForegroundColor Gray
Write-Host ""
Write-Host "📖 查看重构方案：" -ForegroundColor Green
Write-Host "   docs/03-开发方案/基准评估体系重构方案-v0.6.0.md" -ForegroundColor White
Write-Host ""
Write-Host "📁 v0.5.0 归档：" -ForegroundColor Green
Write-Host "   docs/05-执行记录/archived/v0.5.0/" -ForegroundColor White
Write-Host ""
Write-Host "此脚本暂不可用，请等待 v0.6.0 实现完成。" -ForegroundColor Yellow
Write-Host ""
