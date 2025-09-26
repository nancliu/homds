#!/bin/bash

echo "开始执行第五阶段完整流程..."

# 执行SQL脚本
echo "=== 执行SQL脚本 ==="
bash scripts/stage5/run_all_sql_scripts.sh

# 检查SQL脚本执行结果
if [ $? -eq 0 ]; then
    echo "SQL脚本执行成功"
else
    echo "SQL脚本执行失败，请检查错误信息"
    exit 1
fi

# 执行Python脚本
echo "=== 执行Python脚本 ==="
bash scripts/stage5/run_all_python_scripts.sh

# 检查Python脚本执行结果
if [ $? -eq 0 ]; then
    echo "Python脚本执行成功"
else
    echo "Python脚本执行失败，请检查错误信息"
    exit 1
fi

echo "第五阶段完整流程执行完成！"
echo "结果文件保存在 output/08_deep_analysis/ 目录下"
