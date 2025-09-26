#!/bin/bash

echo "开始执行第五阶段SQL脚本..."

# 性能分析
echo "执行节点层性能分析..."
psql -h localhost -U postgres -d mapconvert -f scripts/stage5/05_01_node_performance_analysis.sql

echo "执行设施层性能分析..."
psql -h localhost -U postgres -d mapconvert -f scripts/stage5/05_02_facility_performance_analysis.sql

echo "执行路网层性能分析..."
psql -h localhost -U postgres -d mapconvert -f scripts/stage5/05_03_network_performance_analysis.sql

# 瓶颈识别和优化
echo "执行关键瓶颈识别..."
psql -h localhost -U postgres -d mapconvert -f scripts/stage5/05_04_critical_bottlenecks_identification.sql

echo "执行优化建议生成..."
psql -h localhost -U postgres -d mapconvert -f scripts/stage5/05_05_optimization_recommendations.sql

# 可视化数据准备
echo "执行地图可视化数据准备..."
psql -h localhost -U postgres -d mapconvert -f scripts/stage5/05_06_visualization_data_preparation.sql

echo "执行统计图表数据准备..."
psql -h localhost -U postgres -d mapconvert -f scripts/stage5/05_07_chart_data_preparation.sql

# 决策支持
echo "执行场景分析..."
psql -h localhost -U postgres -d mapconvert -f scripts/stage5/05_08_scenario_analysis.sql

echo "执行政策建议生成..."
psql -h localhost -U postgres -d mapconvert -f scripts/stage5/05_09_policy_recommendations.sql

echo "第五阶段SQL脚本执行完成！"
