# ==========================================
# 批次历程分析一键生成脚本
# ==========================================
# 功能：执行批次质量分析 → 导出JSON → 打开页面
# 作者：HOMDS Team
# 日期：2025-10-05
# ==========================================

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "批次历程分析生成器 v0.7.0" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# 0. 检查Chart.js本地库
Write-Host "[0/4] 检查Chart.js依赖..." -ForegroundColor Yellow
if (-not (Test-Path "web\js\chart.min.js")) {
    Write-Host "  - Chart.js本地库不存在，正在下载..." -ForegroundColor Gray
    if (-not (Test-Path "web\js")) {
        New-Item -ItemType Directory -Path "web\js" | Out-Null
    }
    try {
        curl -L -k "https://cdn.bootcdn.net/ajax/libs/Chart.js/4.4.0/chart.umd.min.js" -o "web\js\chart.min.js" --max-time 30 2>$null
        if (Test-Path "web\js\chart.min.js") {
            $chartSize = (Get-Item "web\js\chart.min.js").Length / 1KB
            Write-Host "  - Chart.js下载成功: $($chartSize.ToString('0.0'))KB" -ForegroundColor Green
        } else {
            Write-Host "  - Chart.js下载失败，将使用简化版页面" -ForegroundColor Yellow
        }
    } catch {
        Write-Host "  - Chart.js下载失败: $($_.Exception.Message)" -ForegroundColor Yellow
        Write-Host "  - 将使用简化版页面（纯CSS）" -ForegroundColor Gray
    }
} else {
    $chartSize = (Get-Item "web\js\chart.min.js").Length / 1KB
    Write-Host "  - Chart.js本地库已存在: $($chartSize.ToString('0.0'))KB" -ForegroundColor Green
}
Write-Host ""

# 1. 执行批次质量分析
Write-Host "[1/4] 执行批次质量分析..." -ForegroundColor Yellow
psql -P pager=off -f "sql\03_analysis\batch_quality_metrics.sql" | Select-String -Pattern "(ERROR|NOTICE.*completed|✓|total_score|excellent|good)"

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ 批次分析失败" -ForegroundColor Red
    exit 1
}

Write-Host "✓ 批次质量分析完成" -ForegroundColor Green
Write-Host ""

# 2. 导出批次历程数据
Write-Host "[2/4] 导出批次历程数据到JSON..." -ForegroundColor Yellow
psql -P pager=off -f "sql\04_exports\export_batch_history.sql"

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ 数据导出失败" -ForegroundColor Red
    exit 1
}

# 清理JSON格式（移除PostgreSQL格式化符号）
Write-Host "  - 清理JSON格式..." -ForegroundColor Gray
python -c "import json, re; content = open('output/data/batch_history.json', 'r', encoding='utf-8').read(); content = re.sub(r'\s*\+\s*$', '', content, flags=re.MULTILINE); content = re.sub(r'^\s+', '', content, flags=re.MULTILINE); data = json.loads(content); open('output/data/batch_history.json', 'w', encoding='utf-8').write(json.dumps(data, ensure_ascii=False, indent=2))"

# 复制JSON到web目录（用于HTTP访问）
Write-Host "  - 复制JSON到web目录..." -ForegroundColor Gray
if (-not (Test-Path "web\data")) {
    New-Item -ItemType Directory -Path "web\data" | Out-Null
}
Copy-Item "output\data\batch_history.json" "web\data\batch_history.json" -Force

Write-Host "✓ JSON数据导出完成" -ForegroundColor Green
Write-Host ""

# 3. 验证JSON文件
$jsonPath = "output\data\batch_history.json"
$webJsonPath = "web\data\batch_history.json"
if ((Test-Path $jsonPath) -and (Test-Path $webJsonPath)) {
    $fileSize = (Get-Item $jsonPath).Length
    Write-Host "✓ JSON文件已生成:" -ForegroundColor Green
    Write-Host "    - $jsonPath ($fileSize bytes)" -ForegroundColor Gray
    Write-Host "    - $webJsonPath (HTTP访问)" -ForegroundColor Gray
} else {
    Write-Host "❌ JSON文件未找到" -ForegroundColor Red
    exit 1
}

Write-Host ""

# 4. 打开批次历程页面
Write-Host "[4/4] 打开批次历程页面..." -ForegroundColor Yellow

# 根据Chart.js是否可用选择页面
if (Test-Path "web\js\chart.min.js") {
    $htmlUrl = "http://127.0.0.1:8080/baseline/batch_history.html"
    Write-Host "  - 使用完整版（Chart.js图表）" -ForegroundColor Green
} else {
    $htmlUrl = "http://127.0.0.1:8080/baseline/batch_history_simple.html"
    Write-Host "  - 使用简化版（纯CSS图表）" -ForegroundColor Yellow
}

Write-Host "  - 访问地址: $htmlUrl" -ForegroundColor Gray
Start-Process $htmlUrl
Write-Host "✓ 页面已在浏览器中打开" -ForegroundColor Green

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "批次历程分析已完成！" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "生成内容:" -ForegroundColor White
Write-Host "  • 批次分析表: highway.batch_dwd_overview" -ForegroundColor Gray
Write-Host "  • 基准概览表: highway.batch_baseline_overview" -ForegroundColor Gray
Write-Host "  • 对比分析表: highway.batch_comparison_dwd_baseline" -ForegroundColor Gray
Write-Host "  • 趋势分析表: highway.batch_trends" -ForegroundColor Gray
Write-Host "  • 质量评分表: highway.batch_quality_score" -ForegroundColor Gray
Write-Host "  • JSON数据: output/data/batch_history.json" -ForegroundColor Gray
Write-Host "  • 静态页面: web/baseline/batch_history.html" -ForegroundColor Gray
Write-Host ""

# 显示批次质量汇总
Write-Host "批次质量汇总:" -ForegroundColor White
psql -P pager=off -c "SELECT quality_grade, COUNT(*) as batches FROM highway.batch_quality_score GROUP BY quality_grade ORDER BY quality_grade"
