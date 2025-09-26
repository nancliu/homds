$ErrorActionPreference = 'Stop'

# 设置工作目录为项目根（本脚本位于 scripts/powershell/）
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent $scriptDir
Set-Location -Path $projectRoot

function Invoke-HomdsSql {
    param([string]$RelativePath)
    & scripts/sql_runner/psql_exec.ps1 -SqlFile $RelativePath
}

Invoke-HomdsSql 'sql/01_schema/01_create_highway_schema.sql'             # 基础模型/字典
Invoke-HomdsSql 'sql/02_mapping/02_map_stage4_to_highway.sql'            # 数据映射
Invoke-HomdsSql 'sql/03_analysis/03_01_node_analysis.sql'                # 节点层分析（四类结构节点）
Invoke-HomdsSql 'sql/03_analysis/03_02_facility_analysis.sql'            # 设施层分析
Invoke-HomdsSql 'sql/03_analysis/03_03_network_analysis.sql'             # 路网层分析
Invoke-HomdsSql 'sql/03_analysis/03_04_safety_risk_analysis.sql'         # 安全风险评估
Invoke-HomdsSql 'sql/03_analysis/03_05_optimization_recommendations.sql' # 优化建议
