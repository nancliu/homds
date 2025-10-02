$ErrorActionPreference = 'Stop'

# 设置工作目录为项目根（本脚本位于 scripts/powershell/）
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$projectRoot = Split-Path -Parent (Split-Path -Parent $scriptDir)
Set-Location -Path $projectRoot

function Invoke-HomdsSql {
    param([string]$RelativePath)
    & scripts/sql_runner/psql_exec.ps1 -SqlFile $RelativePath
}

# G4202 专项系统（v0.5.0+）
Invoke-HomdsSql 'sql/01_schema/01_create_highway_schema_g4202.sql'       # G4202 Schema 创建
Invoke-HomdsSql 'sql/03_analysis/03_01_baseline_analysis.sql'            # 模块①：基准分析（门架映射、流量模式）
Invoke-HomdsSql 'sql/03_analysis/03_02_node_analysis.sql'                # 模块②：节点分析（LOS计算、性能评估）
Invoke-HomdsSql 'sql/03_analysis/03_03_facility_network_analysis.sql'    # 模块③④：设施与路网分析
Invoke-HomdsSql 'sql/03_analysis/03_04_decision_support.sql'             # 模块⑤：决策支持（风险评估、优化建议）

# 注意：旧版通用SQL已迁移至 sql/legacy/（仅供参考）
