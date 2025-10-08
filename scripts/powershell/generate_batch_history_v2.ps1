# ==========================================
# 批次历程数据生成脚本 v2.0
# ==========================================
# 功能：自动执行批次质量分析并生成前端可视化页面
# 日期：2025-10-06
# ==========================================

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "批次历程数据生成 v2.0" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# 1. 执行批次质量分析SQL
Write-Host "`n[1/4] 执行批次质量分析..." -ForegroundColor Yellow
psql -P pager=off -f sql/03_analysis/batch_quality_metrics_v2.sql 2>&1 | Select-String -Pattern "(ERROR|完成|生成表)"

if ($LASTEXITCODE -ne 0) {
    Write-Host "✗ SQL分析失败" -ForegroundColor Red
    exit 1
}

# 2. 导出JSON数据
Write-Host "`n[2/4] 导出JSON数据..." -ForegroundColor Yellow
psql -P pager=off -f sql/04_exports/export_batch_history_v2.sql

if ($LASTEXITCODE -ne 0) {
    Write-Host "✗ JSON导出失败" -ForegroundColor Red
    exit 1
}

# 3. 清理JSON格式（去除PostgreSQL输出的行继续符）
Write-Host "`n[3/4] 清理JSON格式..." -ForegroundColor Yellow
python -c @"
import json
import re

# 读取JSON文件
with open('output/data/batch_history.json', 'r', encoding='utf-8') as f:
    content = f.read()

# 清理PostgreSQL格式（去除行继续符+）
content = re.sub(r'\s*\+\s*$', '', content, flags=re.MULTILINE)
content = re.sub(r'^\s+', '', content, flags=re.MULTILINE)

# 解析并重新格式化
data = json.loads(content)

# 写回文件
with open('output/data/batch_history.json', 'w', encoding='utf-8') as f:
    json.dump(data, f, ensure_ascii=False, indent=2)

print('✓ JSON文件已清理')
print(f'  批次数量: {len(data[\"batches\"])}')
print(f'  门架详情: {len(data[\"gantry_details\"])}')
print(f'  收费广场入口: {len(data[\"tollsquare_on_details\"])}')
print(f'  收费广场出口: {len(data[\"tollsquare_off_details\"])}')
print(f'  OD详情: {len(data[\"od_details\"])}')
"@

if ($LASTEXITCODE -ne 0) {
    Write-Host "✗ JSON清理失败" -ForegroundColor Red
    exit 1
}

# 4. 复制到web目录
Write-Host "`n[4/4] 复制到web目录..." -ForegroundColor Yellow
Copy-Item output/data/batch_history.json web/data/batch_history.json -Force
Write-Host "✓ 已复制到 web/data/batch_history.json" -ForegroundColor Green

# 完成
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "✓ 批次历程数据生成完成" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "`n生成文件:" -ForegroundColor Cyan
Write-Host "  - highway.batch_analysis_gantry          (门架流量)" -ForegroundColor Gray
Write-Host "  - highway.batch_analysis_tollsquare_on   (收费广场入口)" -ForegroundColor Gray
Write-Host "  - highway.batch_analysis_tollsquare_off  (收费广场出口)" -ForegroundColor Gray
Write-Host "  - highway.batch_analysis_od              (OD流量)" -ForegroundColor Gray
Write-Host "  - highway.batch_quality_summary          (综合汇总)" -ForegroundColor Gray
Write-Host "  - web/data/batch_history.json            (前端数据)" -ForegroundColor Gray
Write-Host "`n查看页面: http://127.0.0.1:8080/baseline/batch_history_v2.html" -ForegroundColor Yellow
