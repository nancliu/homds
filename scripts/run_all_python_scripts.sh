#!/bin/bash

echo "开始执行第五阶段Python脚本..."

# 结果导出
echo "执行最终结果导出..."
python scripts/stage5/05_10_export_final_results.py

# 报告生成
echo "执行分析报告生成..."
python scripts/stage5/05_11_generate_analysis_reports.py

echo "第五阶段Python脚本执行完成！"
