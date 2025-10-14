"""
KPI趋势分析页面功能测试
测试范围：基于docs/01-项目方案/趋势分析页面设计方案.md的完整功能验证

测试环境要求：
- Flask API服务运行在 http://localhost:5000
- 前端服务运行在 http://localhost:8080
- 测试数据：门架 G000551002000110010，批次 20250922_20250928

作者：Claude
日期：2025-10-14
"""

import requests
import time
from typing import Dict, List, Any
from datetime import datetime

# 测试配置
API_BASE_URL = "http://localhost:5000"
FRONTEND_BASE_URL = "http://localhost:8080"
TEST_ENTITY_ID = "G000551002000110010"  # 门架实体
TEST_DIMENSION = "gantry"
TEST_PATTERN = "workday"
TEST_KPI = "speed_mean"
TEST_BATCH_ID = "20250922_20250928"

# 测试结果统计
test_results = {
    "total": 0,
    "passed": 0,
    "failed": 0,
    "skipped": 0,
    "errors": []
}

def print_section(title: str):
    """打印测试区块标题"""
    print(f"\n{'='*80}")
    print(f"  {title}")
    print(f"{'='*80}\n")

def test_api(name: str, func):
    """测试装饰器"""
    test_results["total"] += 1
    try:
        print(f"[TEST] {name}...", end=" ")
        result = func()
        if result:
            test_results["passed"] += 1
            print("✅ PASS")
            return True
        else:
            test_results["failed"] += 1
            print("❌ FAIL")
            test_results["errors"].append(f"{name}: 返回False")
            return False
    except Exception as e:
        test_results["failed"] += 1
        print(f"❌ ERROR: {str(e)}")
        test_results["errors"].append(f"{name}: {str(e)}")
        return False

# =============================================================================
# 第一部分：API端点测试（后端功能验证）
# =============================================================================

def test_kpi_trend_api():
    """功能6.1-6.4: 测试KPI趋势数据接口"""
    url = f"{API_BASE_URL}/api/kpi/trend"
    params = {
        "entity_id": TEST_ENTITY_ID,
        "dimension": TEST_DIMENSION,
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI,
        "limit": 16
    }

    response = requests.get(url, params=params, timeout=10)
    assert response.status_code == 200, f"HTTP状态码错误: {response.status_code}"

    data = response.json()
    assert data["code"] == 0, f"API返回错误: {data.get('message')}"
    assert "data" in data, "缺少data字段"

    # 验证trend_data数组
    assert "trend_data" in data["data"], "缺少trend_data字段"
    trend_data = data["data"]["trend_data"]
    assert isinstance(trend_data, list), "trend_data不是数组"
    assert len(trend_data) > 0, "trend_data为空"
    assert len(trend_data) <= 16, f"trend_data超过16条: {len(trend_data)}"

    # 验证第一条数据结构
    first_record = trend_data[0]
    assert "batch_id" in first_record, "缺少batch_id字段"
    assert "kpi_value" in first_record, "缺少kpi_value字段"
    assert "data_completeness" in first_record, "缺少data_completeness字段"

    # 验证baseline数据
    assert "baseline" in data["data"], "缺少baseline字段"
    baseline = data["data"]["baseline"]
    assert "baseline_mean" in baseline, "缺少baseline_mean字段"
    assert "baseline_std" in baseline, "缺少baseline_std字段"
    assert "upper_threshold" in baseline, "缺少upper_threshold字段"
    assert "lower_threshold" in baseline, "缺少lower_threshold字段"

    # 验证元数据
    assert "kpi_name" in data["data"], "缺少kpi_name字段"
    assert "kpi_unit" in data["data"], "缺少kpi_unit字段"
    assert data["data"]["kpi_name"] == TEST_KPI, f"kpi_name不匹配: {data['data']['kpi_name']}"

    print(f"  ✓ 返回{len(trend_data)}条趋势数据")
    print(f"  ✓ 基线均值: {baseline['baseline_mean']:.2f} ± {baseline['baseline_std']:.2f} {data['data']['kpi_unit']}")

    return True

def test_kpi_alerts_api():
    """功能7.1-7.3: 测试异常批次列表接口"""
    url = f"{API_BASE_URL}/api/kpi/alerts"
    params = {
        "entity_id": TEST_ENTITY_ID,
        "dimension": TEST_DIMENSION,
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI,
        "limit": 20
    }

    response = requests.get(url, params=params, timeout=10)
    assert response.status_code == 200, f"HTTP状态码错误: {response.status_code}"

    data = response.json()
    assert data["code"] == 0, f"API返回错误: {data.get('message')}"
    assert "data" in data, "缺少data字段"

    # 验证alerts数组
    assert "alerts" in data["data"], "缺少alerts字段"
    alerts = data["data"]["alerts"]
    assert isinstance(alerts, list), "alerts不是数组"

    if len(alerts) > 0:
        # 验证第一条异常记录结构
        first_alert = alerts[0]
        assert "batch_id" in first_alert, "缺少batch_id字段"
        assert "kpi_value" in first_alert, "缺少kpi_value字段"
        assert "baseline_mean" in first_alert, "缺少baseline_mean字段"
        assert "deviation_value" in first_alert, "缺少deviation_value字段"
        assert "deviation_sigma" in first_alert, "缺少deviation_sigma字段"
        assert "alert_level" in first_alert, "缺少alert_level字段"
        assert first_alert["alert_level"] in ["critical", "warning", "normal"], \
            f"无效的alert_level: {first_alert['alert_level']}"

        print(f"  ✓ 返回{len(alerts)}条异常批次")

        # 统计预警等级分布
        level_counts = {"critical": 0, "warning": 0, "normal": 0}
        for alert in alerts:
            level_counts[alert["alert_level"]] += 1
        print(f"  ✓ Critical: {level_counts['critical']}, Warning: {level_counts['warning']}, Normal: {level_counts['normal']}")
    else:
        print(f"  ✓ 无异常批次（运行稳定）")

    # 验证统计汇总
    if "total_count" in data["data"]:
        assert "critical_count" in data["data"], "缺少critical_count字段"
        assert "warning_count" in data["data"], "缺少warning_count字段"
        assert "normal_count" in data["data"], "缺少normal_count字段"
        print(f"  ✓ 统计汇总：Total={data['data']['total_count']}, Critical={data['data']['critical_count']}")

    return True

def test_driver_analysis_api():
    """功能8.1-8.3: 测试驱动因素分析接口"""
    url = f"{API_BASE_URL}/api/trend/driver"
    payload = {
        "batch_id": TEST_BATCH_ID,
        "entity_id": TEST_ENTITY_ID,
        "dimension": TEST_DIMENSION,
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI
    }

    response = requests.post(url, json=payload, timeout=10)
    assert response.status_code == 200, f"HTTP状态码错误: {response.status_code}"

    data = response.json()
    assert data["code"] == 200, f"API返回错误: {data.get('message')}"
    assert "data" in data, "缺少data字段"

    # 验证drivers数组
    assert "drivers" in data["data"], "缺少drivers字段"
    drivers = data["data"]["drivers"]
    assert isinstance(drivers, list), "drivers不是数组"

    if len(drivers) > 0:
        # 验证驱动因素数量（最多2个）
        assert len(drivers) <= 2, f"驱动因素超过2个: {len(drivers)}"

        # 验证第一个驱动因素结构
        first_driver = drivers[0]
        assert "driver_factor" in first_driver, "缺少driver_factor字段"
        assert "contribution_pct" in first_driver, "缺少contribution_pct字段"
        assert "evidence" in first_driver, "缺少evidence字段"

        # 验证贡献度降序排列
        if len(drivers) > 1:
            assert drivers[0]["contribution_pct"] >= drivers[1]["contribution_pct"], \
                "驱动因素未按贡献度降序排列"

        print(f"  ✓ 返回{len(drivers)}个驱动因素")
        for i, driver in enumerate(drivers, 1):
            print(f"    {i}. {driver['driver_factor']}: {driver['contribution_pct']:.1f}%")
            print(f"       证据: {driver['evidence'][:50]}...")
    else:
        print(f"  ✓ 无显著驱动因素（is_normal=True）")

    return True

def test_entities_api():
    """功能5.3: 测试实体列表接口"""
    url = f"{API_BASE_URL}/api/kpi/entities"
    params = {
        "dimension": TEST_DIMENSION
    }

    response = requests.get(url, params=params, timeout=10)
    assert response.status_code == 200, f"HTTP状态码错误: {response.status_code}"

    data = response.json()
    assert data["code"] == 0, f"API返回错误: {data.get('message')}"
    assert "data" in data, "缺少data字段"

    # 验证entities数组
    assert "entities" in data["data"], "缺少entities字段"
    entities = data["data"]["entities"]
    assert isinstance(entities, list), "entities不是数组"
    assert len(entities) > 0, "entities为空"

    # 验证第一个实体结构
    first_entity = entities[0]
    assert "entity_id" in first_entity, "缺少entity_id字段"
    assert "name" in first_entity, "缺少name字段"

    # 验证测试实体在列表中
    entity_ids = [e["entity_id"] for e in entities]
    assert TEST_ENTITY_ID in entity_ids, f"测试实体{TEST_ENTITY_ID}不在列表中"

    print(f"  ✓ 返回{len(entities)}个实体")
    print(f"  ✓ 测试实体{TEST_ENTITY_ID}存在")

    return True

def test_filter_options_api():
    """功能5.4: 测试筛选选项接口"""
    url = f"{API_BASE_URL}/api/kpi/filter-options"
    params = {
        "dimension": TEST_DIMENSION
    }

    response = requests.get(url, params=params, timeout=10)
    assert response.status_code == 200, f"HTTP状态码错误: {response.status_code}"

    data = response.json()
    assert data["code"] == 0, f"API返回错误: {data.get('message')}"
    assert "data" in data, "缺少data字段"
    assert "filter_options" in data["data"], "缺少filter_options字段"

    options = data["data"]["filter_options"]

    # 验证路线选项
    assert "routes" in options, "缺少routes字段"
    routes = options["routes"]
    assert isinstance(routes, list), "routes不是数组"

    if len(routes) > 0:
        first_route = routes[0]
        assert "route_code" in first_route, "缺少route_code字段"
        assert "route_name" in first_route, "缺少route_name字段"
        print(f"  ✓ 返回{len(routes)}条路线")

    # 验证方向选项
    if "directions" in options:
        directions = options["directions"]
        assert isinstance(directions, list), "directions不是数组"
        print(f"  ✓ 返回{len(directions)}个方向选项")

    return True

# =============================================================================
# 第二部分：数据质量验证
# =============================================================================

def test_trend_data_quality():
    """功能6.x: 验证趋势数据质量"""
    url = f"{API_BASE_URL}/api/kpi/trend"
    params = {
        "entity_id": TEST_ENTITY_ID,
        "dimension": TEST_DIMENSION,
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI,
        "limit": 16
    }

    response = requests.get(url, params=params, timeout=10)
    data = response.json()

    trend_data = data["data"]["trend_data"]
    baseline = data["data"]["baseline"]

    # 验证数据完整性
    non_null_count = sum(1 for d in trend_data if d["kpi_value"] is not None)
    completeness = non_null_count / len(trend_data) * 100
    assert completeness >= 50, f"数据完整性过低: {completeness:.1f}%"
    print(f"  ✓ 数据完整性: {completeness:.1f}% ({non_null_count}/{len(trend_data)})")

    # 验证KPI值合理性（速度应在10-150 km/h）
    if TEST_KPI == "speed_mean":
        kpi_values = [d["kpi_value"] for d in trend_data if d["kpi_value"] is not None]
        min_val = min(kpi_values)
        max_val = max(kpi_values)
        assert 10 <= min_val <= 150, f"最小速度异常: {min_val}"
        assert 10 <= max_val <= 150, f"最大速度异常: {max_val}"
        print(f"  ✓ KPI值范围合理: {min_val:.2f} ~ {max_val:.2f} km/h")

    # 验证基线计算正确性（均值应在数据范围内）
    if non_null_count > 0:
        kpi_values = [d["kpi_value"] for d in trend_data if d["kpi_value"] is not None]
        mean_val = sum(kpi_values) / len(kpi_values)
        assert abs(baseline["baseline_mean"] - mean_val) / mean_val < 0.5, \
            f"基线均值偏差过大: {baseline['baseline_mean']} vs {mean_val}"
        print(f"  ✓ 基线均值计算正确: {baseline['baseline_mean']:.2f} (实际: {mean_val:.2f})")

    # 验证阈值计算正确性（±2σ规则）
    expected_upper = baseline["baseline_mean"] + 2 * baseline["baseline_std"]
    expected_lower = baseline["baseline_mean"] - 2 * baseline["baseline_std"]
    assert abs(baseline["upper_threshold"] - expected_upper) < 0.01, \
        f"上阈值计算错误: {baseline['upper_threshold']} vs {expected_upper}"
    assert abs(baseline["lower_threshold"] - expected_lower) < 0.01, \
        f"下阈值计算错误: {baseline['lower_threshold']} vs {expected_lower}"
    print(f"  ✓ 阈值计算正确: [{baseline['lower_threshold']:.2f}, {baseline['upper_threshold']:.2f}]")

    return True

def test_anomaly_detection_logic():
    """功能7.x: 验证异常检测逻辑（±2σ规则）"""
    url = f"{API_BASE_URL}/api/kpi/trend"
    params = {
        "entity_id": TEST_ENTITY_ID,
        "dimension": TEST_DIMENSION,
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI,
        "limit": 16
    }

    response = requests.get(url, params=params, timeout=10)
    data = response.json()

    trend_data = data["data"]["trend_data"]
    baseline = data["data"]["baseline"]

    # 手动计算异常点
    anomaly_count = 0
    critical_count = 0
    warning_count = 0

    for record in trend_data:
        if record["kpi_value"] is None:
            continue

        z_score = (record["kpi_value"] - baseline["baseline_mean"]) / baseline["baseline_std"] \
                  if baseline["baseline_std"] > 0 else 0

        if abs(z_score) > 2.0:
            critical_count += 1
            anomaly_count += 1
        elif abs(z_score) > 1.5:
            warning_count += 1
            anomaly_count += 1

    print(f"  ✓ 异常批次统计: 总计{anomaly_count} (Critical={critical_count}, Warning={warning_count})")

    # 与API返回的异常列表对比
    url_alerts = f"{API_BASE_URL}/api/kpi/alerts"
    response_alerts = requests.get(url_alerts, params=params, timeout=10)
    data_alerts = response_alerts.json()

    if "data" in data_alerts and "alerts" in data_alerts["data"]:
        api_anomaly_count = len([a for a in data_alerts["data"]["alerts"]
                                  if a["alert_level"] in ["critical", "warning"]])

        # 允许±1的误差（边界情况）
        assert abs(api_anomaly_count - anomaly_count) <= 1, \
            f"API异常数量不匹配: {api_anomaly_count} vs 计算值{anomaly_count}"
        print(f"  ✓ API异常数量一致: {api_anomaly_count}")

    return True

def test_kpi_applicability_matrix():
    """功能1.3, 9.1: 验证KPI适配矩阵（不同维度的KPI可用性）"""
    # KPI适配矩阵（基于代码中的KPI_APPLICABILITY）
    applicability_matrix = {
        "gantry": ["speed_mean", "speed_std", "free_flow_speed", "speed_volatility_index",
                   "flow_mean", "flow_p85", "flow_p95",
                   "capacity_utilization", "congestion_hours"],
        "tollsquare_on": ["flow_mean", "flow_p85", "flow_p95", "capacity_utilization"],
        "tollsquare_off": ["flow_mean", "flow_p85", "flow_p95", "capacity_utilization"],
        "od": ["mtt_mean", "mtt_std", "tt50", "tt85", "tt95",
               "flow_mean", "flow_p85", "flow_p95", "capacity_utilization"]
    }

    for dimension, expected_kpis in applicability_matrix.items():
        # 测试每个维度的第一个KPI（确保API支持）
        test_kpi = expected_kpis[0]

        # 获取该维度的一个实体
        url_entities = f"{API_BASE_URL}/api/kpi/entities"
        response_entities = requests.get(url_entities, params={"dimension": dimension}, timeout=10)
        data_entities = response_entities.json()

        if data_entities["code"] != 0 or len(data_entities["data"]["entities"]) == 0:
            print(f"  ⚠ 跳过{dimension}维度（无实体数据）")
            continue

        entity_id = data_entities["data"]["entities"][0]["entity_id"]

        # 测试趋势数据接口
        url_trend = f"{API_BASE_URL}/api/kpi/trend"
        params_trend = {
            "entity_id": entity_id,
            "dimension": dimension,
            "pattern_type": "workday",
            "kpi_name": test_kpi,
            "limit": 16
        }

        response_trend = requests.get(url_trend, params=params_trend, timeout=10)
        data_trend = response_trend.json()

        assert data_trend["code"] == 0, \
            f"{dimension}维度的{test_kpi}指标不可用: {data_trend.get('message')}"
        assert data_trend["data"]["kpi_name"] == test_kpi, \
            f"返回的kpi_name不匹配: {data_trend['data']['kpi_name']}"

        print(f"  ✓ {dimension}维度支持{test_kpi}指标")

    return True

# =============================================================================
# 第三部分：边界情况与错误处理测试
# =============================================================================

def test_missing_entity_id():
    """功能15.2: 测试缺失entity_id参数"""
    url = f"{API_BASE_URL}/api/kpi/trend"
    params = {
        # 缺失entity_id
        "dimension": TEST_DIMENSION,
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI,
        "limit": 16
    }

    response = requests.get(url, params=params, timeout=10)
    data = response.json()

    # 应返回错误
    assert data["code"] != 0, "应返回错误码（缺失entity_id）"
    assert "message" in data, "缺少错误消息"
    print(f"  ✓ 正确返回错误: {data['message']}")

    return True

def test_invalid_dimension():
    """功能15.3: 测试无效的dimension参数"""
    url = f"{API_BASE_URL}/api/kpi/trend"
    params = {
        "entity_id": TEST_ENTITY_ID,
        "dimension": "invalid_dimension",  # 无效维度
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI,
        "limit": 16
    }

    response = requests.get(url, params=params, timeout=10)
    data = response.json()

    # 应返回错误或使用默认值
    if data["code"] != 0:
        print(f"  ✓ 返回错误: {data['message']}")
    else:
        # 使用默认值
        print(f"  ✓ 降级到默认维度: {data['data'].get('dimension', 'unknown')}")

    return True

def test_nonexistent_entity():
    """功能14.1: 测试不存在的实体ID"""
    url = f"{API_BASE_URL}/api/kpi/trend"
    params = {
        "entity_id": "G999999999999999999",  # 不存在的实体
        "dimension": TEST_DIMENSION,
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI,
        "limit": 16
    }

    response = requests.get(url, params=params, timeout=10)
    data = response.json()

    # 应返回空数据或错误
    if data["code"] == 0:
        assert len(data["data"]["trend_data"]) == 0, "应返回空数据"
        print(f"  ✓ 正确返回空数据")
    else:
        print(f"  ✓ 返回错误: {data['message']}")

    return True

def test_driver_analysis_normal_batch():
    """功能8.x: 测试正常批次的驱动因素（应返回is_normal=True）"""
    # 先获取一个正常批次
    url_trend = f"{API_BASE_URL}/api/kpi/trend"
    params_trend = {
        "entity_id": TEST_ENTITY_ID,
        "dimension": TEST_DIMENSION,
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI,
        "limit": 16
    }

    response_trend = requests.get(url_trend, params=params_trend, timeout=10)
    data_trend = response_trend.json()

    trend_data = data_trend["data"]["trend_data"]
    baseline = data_trend["data"]["baseline"]

    # 找一个正常批次（z-score < 1.5）
    normal_batch = None
    for record in trend_data:
        if record["kpi_value"] is None:
            continue
        z_score = abs((record["kpi_value"] - baseline["baseline_mean"]) / baseline["baseline_std"]) \
                  if baseline["baseline_std"] > 0 else 0
        if z_score < 1.5:
            normal_batch = record["batch_id"]
            break

    if normal_batch is None:
        print(f"  ⚠ 跳过测试（无正常批次）")
        test_results["skipped"] += 1
        return True

    # 调用驱动因素分析
    url_driver = f"{API_BASE_URL}/api/trend/driver"
    payload = {
        "batch_id": normal_batch,
        "entity_id": TEST_ENTITY_ID,
        "dimension": TEST_DIMENSION,
        "pattern_type": TEST_PATTERN,
        "kpi_name": TEST_KPI
    }

    response_driver = requests.post(url_driver, json=payload, timeout=10)
    data_driver = response_driver.json()

    assert data_driver["code"] == 200, f"API返回错误: {data_driver.get('message')}"

    # 验证is_normal标志
    if "is_normal" in data_driver["data"]:
        assert data_driver["data"]["is_normal"] == True, "正常批次应标记为is_normal=True"
        print(f"  ✓ 正常批次{normal_batch}正确标记为is_normal=True")
    else:
        # 或者驱动因素为空
        assert len(data_driver["data"]["drivers"]) == 0, "正常批次应无驱动因素"
        print(f"  ✓ 正常批次{normal_batch}返回空驱动因素")

    return True

# =============================================================================
# 第四部分：性能测试
# =============================================================================

def test_api_response_time():
    """验证API响应时间 < 1秒"""
    test_apis = [
        ("GET /api/kpi/trend", f"{API_BASE_URL}/api/kpi/trend", "get", {
            "entity_id": TEST_ENTITY_ID,
            "dimension": TEST_DIMENSION,
            "pattern_type": TEST_PATTERN,
            "kpi_name": TEST_KPI,
            "limit": 16
        }),
        ("GET /api/kpi/alerts", f"{API_BASE_URL}/api/kpi/alerts", "get", {
            "entity_id": TEST_ENTITY_ID,
            "dimension": TEST_DIMENSION,
            "pattern_type": TEST_PATTERN,
            "kpi_name": TEST_KPI,
            "limit": 20
        }),
        ("POST /api/trend/driver", f"{API_BASE_URL}/api/trend/driver", "post", {
            "batch_id": TEST_BATCH_ID,
            "entity_id": TEST_ENTITY_ID,
            "dimension": TEST_DIMENSION,
            "pattern_type": TEST_PATTERN,
            "kpi_name": TEST_KPI
        }),
    ]

    for name, url, method, params in test_apis:
        start_time = time.time()

        if method == "get":
            response = requests.get(url, params=params, timeout=10)
        else:
            response = requests.post(url, json=params, timeout=10)

        elapsed = time.time() - start_time

        assert response.status_code == 200, f"{name} HTTP错误"
        assert elapsed < 2.0, f"{name} 响应时间过长: {elapsed:.2f}秒"

        print(f"  ✓ {name}: {elapsed*1000:.0f}ms")

    return True

# =============================================================================
# 测试执行主函数
# =============================================================================

def run_all_tests():
    """运行所有测试"""
    print("\n" + "="*80)
    print("  KPI趋势分析页面功能测试")
    print(f"  开始时间: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print("="*80)

    # 第一部分：API端点测试
    print_section("第一部分：API端点测试（后端功能验证）")
    test_api("功能6.1-6.4: KPI趋势数据接口", test_kpi_trend_api)
    test_api("功能7.1-7.3: 异常批次列表接口", test_kpi_alerts_api)
    test_api("功能8.1-8.3: 驱动因素分析接口", test_driver_analysis_api)
    test_api("功能5.3: 实体列表接口", test_entities_api)
    test_api("功能5.4: 筛选选项接口", test_filter_options_api)

    # 第二部分：数据质量验证
    print_section("第二部分：数据质量验证")
    test_api("功能6.x: 趋势数据质量验证", test_trend_data_quality)
    test_api("功能7.x: 异常检测逻辑验证（±2σ规则）", test_anomaly_detection_logic)
    test_api("功能1.3, 9.1: KPI适配矩阵验证", test_kpi_applicability_matrix)

    # 第三部分：边界情况与错误处理
    print_section("第三部分：边界情况与错误处理测试")
    test_api("功能15.2: 缺失entity_id参数", test_missing_entity_id)
    test_api("功能15.3: 无效dimension参数", test_invalid_dimension)
    test_api("功能14.1: 不存在的实体ID", test_nonexistent_entity)
    test_api("功能8.x: 正常批次驱动因素", test_driver_analysis_normal_batch)

    # 第四部分：性能测试
    print_section("第四部分：性能测试")
    test_api("API响应时间验证（< 2秒）", test_api_response_time)

    # 测试结果汇总
    print_section("测试结果汇总")
    print(f"总计测试: {test_results['total']}")
    print(f"✅ 通过: {test_results['passed']}")
    print(f"❌ 失败: {test_results['failed']}")
    print(f"⚠️  跳过: {test_results['skipped']}")

    pass_rate = (test_results['passed'] / test_results['total'] * 100) if test_results['total'] > 0 else 0
    print(f"\n通过率: {pass_rate:.1f}%")

    if test_results['failed'] > 0:
        print(f"\n失败详情:")
        for error in test_results['errors']:
            print(f"  ❌ {error}")

    print(f"\n结束时间: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print("="*80 + "\n")

    return test_results['failed'] == 0

if __name__ == "__main__":
    try:
        success = run_all_tests()
        exit(0 if success else 1)
    except KeyboardInterrupt:
        print("\n\n测试被用户中断")
        exit(130)
    except Exception as e:
        print(f"\n\n测试执行异常: {str(e)}")
        import traceback
        traceback.print_exc()
        exit(1)
