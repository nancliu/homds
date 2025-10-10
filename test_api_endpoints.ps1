# HOMDS v0.8.0 API自动化测试脚本
# ============================================================================
# 功能: 测试所有后端API端点是否正常工作
# 作者: 自动化测试脚本
# 日期: 2025-10-09
# ============================================================================

# 设置错误处理
$ErrorActionPreference = "Stop"

# API基础URL
$BASE_URL = "http://127.0.0.1:5000"
$API_BASE = "$BASE_URL/api"

# 测试结果统计
$TestResults = @{
    Total = 0
    Passed = 0
    Failed = 0
    Errors = @()
}

# 颜色输出函数
function Write-Success {
    param([string]$Message)
    Write-Host "✅ $Message" -ForegroundColor Green
}

function Write-Error-Custom {
    param([string]$Message)
    Write-Host "❌ $Message" -ForegroundColor Red
}

function Write-Warning-Custom {
    param([string]$Message)
    Write-Host "⚠️  $Message" -ForegroundColor Yellow
}

function Write-Info {
    param([string]$Message)
    Write-Host "ℹ️  $Message" -ForegroundColor Cyan
}

# 测试单个API端点
function Test-APIEndpoint {
    param(
        [string]$Method = "GET",
        [string]$Endpoint,
        [hashtable]$Headers = @{},
        [string]$Body,
        [string]$Description,
        [switch]$ExpectError = $false
    )

    $TestResults.Total++

    try {
        $uri = "$API_BASE$Endpoint"
        Write-Info "测试: $Description"
        Write-Info "请求: $Method $uri"

        $params = @{
            Uri = $uri
            Method = $Method
            ContentType = "application/json"
        }

        if ($Headers.Count -gt 0) {
            $params.Headers = $Headers
        }

        if ($Body) {
            $params.Body = $Body
        }

        $response = Invoke-RestMethod @params

        if ($ExpectError) {
            Write-Error-Custom "$Description - 期望错误但得到了成功响应"
            $TestResults.Failed++
            $TestResults.Errors += "$Description - 期望错误但得到了成功响应"
        } else {
            if ($response.code -eq 0) {
                Write-Success "$Description - 成功"
                $TestResults.Passed++
            } else {
                Write-Error-Custom "$Description - API返回错误: $($response.message)"
                $TestResults.Failed++
                $TestResults.Errors += "$Description - API返回错误: $($response.message)"
            }
        }
    }
    catch {
        if ($ExpectError) {
            Write-Success "$Description - 正确返回了错误（如预期）"
            $TestResults.Passed++
        } else {
            Write-Error-Custom "$Description - 请求失败: $($_.Exception.Message)"
            $TestResults.Failed++
            $TestResults.Errors += "$Description - 请求失败: $($_.Exception.Message)"
        }
    }

    Write-Host ""
}

# 主测试函数
function Test-AllAPIs {
    Write-Host "=========================================" -ForegroundColor Cyan
    Write-Host "HOMDS v0.8.0 API自动化测试" -ForegroundColor Cyan
    Write-Host "=========================================" -ForegroundColor Cyan
    Write-Host ""

    # 1. 测试健康检查端点（注意：健康检查端点在根路径，不是/api下）
    $BASE_URL = "http://127.0.0.1:5000"
    try {
        $response = Invoke-RestMethod -Uri "$BASE_URL/health" -Method GET
        Write-Success "健康检查 - 成功"
        $TestResults.Passed++
    } catch {
        Write-Error-Custom "健康检查 - 请求失败: $($_.Exception.Message)"
        $TestResults.Failed++
        $TestResults.Errors += "健康检查 - 请求失败: $($_.Exception.Message)"
    }
    $TestResults.Total++

    # 2. 测试KPI仪表板数据
    Test-APIEndpoint -Method "GET" -Endpoint "/kpi/dashboard?dimension=gantry&pattern_type=workday&limit=5" -Description "KPI仪表板数据"

    # 3. 测试实体列表
    Test-APIEndpoint -Method "GET" -Endpoint "/kpi/entities?dimension=gantry" -Description "实体列表"

    # 4. 测试KPI趋势数据（需要entity_id）
    # 先获取一个实体ID
    try {
        $entitiesResponse = Invoke-RestMethod -Uri "$API_BASE/kpi/entities?dimension=gantry" -Method GET
        if ($entitiesResponse.code -eq 0 -and $entitiesResponse.data.entities.Count -gt 0) {
            $entityId = $entitiesResponse.data.entities[0]
            Test-APIEndpoint -Method "GET" -Endpoint "/kpi/trend?entity_id=$entityId&dimension=gantry&pattern_type=workday&kpi_name=speed_mean&limit=10" -Description "KPI趋势数据"
        } else {
            Write-Warning-Custom "跳过趋势数据测试 - 无法获取实体ID"
        }
    }
    catch {
        Write-Warning-Custom "跳过趋势数据测试 - 获取实体列表失败"
    }

    # 5. 测试批次对比数据
    Test-APIEndpoint -Method "GET" -Endpoint "/kpi/comparison?batch_ids=20250922_20250928,20250915_20250921&dimension=gantry&pattern_type=workday" -Description "批次对比数据"

    # 6. 测试周模式数据
    Test-APIEndpoint -Method "GET" -Endpoint "/kpi/weekly-pattern?dimension=gantry&entity_id=G000551002000110010" -Description "周模式数据"

    # 7. 测试数据质量数据
    Test-APIEndpoint -Method "GET" -Endpoint "/kpi/data-quality?dimension=gantry&pattern_type=workday" -Description "数据质量数据"

    # 8. 测试趋势数据接口
    Test-APIEndpoint -Method "GET" -Endpoint "/kpi/trend?entity_id=G000551002000110010&dimension=gantry&pattern_type=workday&kpi_name=speed_mean&limit=16" -Description "趋势数据"

    # 9. 测试异常批次列表接口
    Test-APIEndpoint -Method "GET" -Endpoint "/kpi/alerts?entity_id=G000551002000110010&dimension=gantry&pattern_type=workday&kpi_name=speed_mean&limit=20" -Description "异常批次列表"

    # 10. 测试无效参数的情况（期望错误）
    Test-APIEndpoint -Method "GET" -Endpoint "/kpi/trend?dimension=gantry" -Description "趋势数据（缺少entity_id）" -ExpectError

    # 11. 测试无效KPI名称（期望错误）
    Test-APIEndpoint -Method "GET" -Endpoint "/kpi/trend?entity_id=G000551002000110010&dimension=gantry&pattern_type=workday&kpi_name=invalid_kpi" -Description "趋势数据（无效KPI）" -ExpectError

    # 12. 测试不存在的端点（期望错误）
    Test-APIEndpoint -Method "GET" -Endpoint "/nonexistent" -Description "不存在的端点" -ExpectError

    # 输出测试结果摘要
    Write-Host "=========================================" -ForegroundColor Cyan
    Write-Host "测试结果摘要" -ForegroundColor Cyan
    Write-Host "=========================================" -ForegroundColor Cyan
    Write-Host "总测试数: $($TestResults.Total)" -ForegroundColor White
    Write-Host "通过测试: $($TestResults.Passed)" -ForegroundColor Green
    Write-Host "失败测试: $($TestResults.Failed)" -ForegroundColor Red

    if ($TestResults.Errors.Count -gt 0) {
        Write-Host ""
        Write-Host "错误详情:" -ForegroundColor Yellow
        foreach ($error in $TestResults.Errors) {
            Write-Host "  - $error" -ForegroundColor Red
        }
    }

    $successRate = ($TestResults.Passed / $TestResults.Total) * 100
    Write-Host ""
    Write-Host "成功率: $([math]::Round($successRate, 2))%" -ForegroundColor $(if ($successRate -ge 80) { "Green" } elseif ($successRate -ge 60) { "Yellow" } else { "Red" })

    if ($TestResults.Failed -eq 0) {
        Write-Host ""
        Write-Success "🎉 所有API测试通过！"
        return $true
    } else {
        Write-Host ""
        Write-Error-Custom "❌ 部分API测试失败，请检查后端服务。"
        return $false
    }
}

# 执行测试
try {
    $success = Test-AllAPIs
    exit $(if ($success) { 0 } else { 1 })
}
catch {
    Write-Error-Custom "测试脚本执行失败: $($_.Exception.Message)"
    exit 1
}
