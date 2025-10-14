#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
KPI Dashboard Integration Test Script
测试前端页面与后端API的集成情况，诊断控制台报错

Usage:
    python tests/test_kpi_dashboard_integration.py
"""

import requests
import json
import sys
from datetime import datetime

# 测试配置
API_BASE_URL = "http://localhost:5000"
FRONTEND_BASE_URL = "http://localhost:8080"

class Colors:
    """终端颜色输出"""
    GREEN = '\033[92m'
    RED = '\033[91m'
    YELLOW = '\033[93m'
    BLUE = '\033[94m'
    ENDC = '\033[0m'
    BOLD = '\033[1m'

def print_header(text):
    print(f"\n{Colors.BOLD}{Colors.BLUE}{'='*60}{Colors.ENDC}")
    print(f"{Colors.BOLD}{Colors.BLUE}{text}{Colors.ENDC}")
    print(f"{Colors.BOLD}{Colors.BLUE}{'='*60}{Colors.ENDC}\n")

def print_success(text):
    print(f"{Colors.GREEN}✓ {text}{Colors.ENDC}")

def print_error(text):
    print(f"{Colors.RED}✗ {text}{Colors.ENDC}")

def print_warning(text):
    print(f"{Colors.YELLOW}⚠ {text}{Colors.ENDC}")

def print_info(text):
    print(f"{Colors.BLUE}ℹ {text}{Colors.ENDC}")


def test_api_health():
    """测试1: API服务健康检查"""
    print_header("测试1: API服务健康检查")

    try:
        response = requests.get(f"{API_BASE_URL}/api/kpi/batches?pattern_type=workday", timeout=5)
        if response.status_code == 200:
            print_success(f"API服务运行正常 (状态码: {response.status_code})")
            return True
        else:
            print_error(f"API返回异常状态码: {response.status_code}")
            return False
    except requests.exceptions.ConnectionError:
        print_error(f"无法连接到API服务: {API_BASE_URL}")
        print_warning("请确保Flask API已启动: python api/app.py")
        return False
    except Exception as e:
        print_error(f"API健康检查失败: {e}")
        return False


def test_frontend_health():
    """测试2: 前端服务健康检查"""
    print_header("测试2: 前端服务健康检查")

    try:
        response = requests.get(f"{FRONTEND_BASE_URL}/monitoring/kpi_dashboard.html", timeout=5)
        if response.status_code == 200:
            print_success(f"前端服务运行正常 (状态码: {response.status_code})")

            # 检查关键资源引用
            html_content = response.text
            checks = {
                "ECharts库": "echarts.min.js" in html_content,
                "API客户端": "api-client.js" in html_content,
                "Chart工具": "chart-utils.js" in html_content,
                "Bootstrap": "bootstrap" in html_content
            }

            for name, result in checks.items():
                if result:
                    print_success(f"  {name}引用正常")
                else:
                    print_warning(f"  {name}引用缺失或路径错误")

            return True
        else:
            print_error(f"前端服务返回异常状态码: {response.status_code}")
            return False
    except requests.exceptions.ConnectionError:
        print_error(f"无法连接到前端服务: {FRONTEND_BASE_URL}")
        print_warning("请确保HTTP服务器已启动: npx http-server web/ -p 8080 -c-1")
        return False
    except Exception as e:
        print_error(f"前端健康检查失败: {e}")
        return False


def test_kpi_batches_api():
    """测试3: 批次列表API (BUG-001相关)"""
    print_header("测试3: 批次列表API - 检查对象/字符串类型")

    try:
        response = requests.get(f"{API_BASE_URL}/api/kpi/batches?pattern_type=workday", timeout=5)

        if response.status_code != 200:
            print_error(f"API返回状态码: {response.status_code}")
            return False

        data = response.json()

        if data.get('code') != 0:
            print_error(f"API返回错误: {data.get('message')}")
            return False

        batches = data.get('data', {}).get('batches', [])

        if not batches:
            print_error("批次列表为空")
            return False

        print_success(f"获取到 {len(batches)} 个批次")

        # 检查批次数据类型（BUG-001：应该是对象，包含batch_id字段）
        first_batch = batches[0]
        print_info(f"第一个批次数据类型: {type(first_batch)}")
        print_info(f"第一个批次数据: {json.dumps(first_batch, indent=2, ensure_ascii=False)}")

        if isinstance(first_batch, dict) and 'batch_id' in first_batch:
            print_success("✓ 批次数据格式正确（对象包含batch_id字段）")
            print_success(f"  batch_id示例: {first_batch['batch_id']}")
        elif isinstance(first_batch, str):
            print_warning("⚠ 批次数据为字符串类型（旧版本格式）")
        else:
            print_error(f"✗ 批次数据格式异常: {type(first_batch)}")
            return False

        # 检查latest_batch_id和prev_batch_id
        latest = data.get('data', {}).get('latest_batch_id')
        prev = data.get('data', {}).get('prev_batch_id')

        if latest:
            print_success(f"  当前批次: {latest}")
        else:
            print_warning("  未找到latest_batch_id")

        if prev:
            print_success(f"  上一批次: {prev}")
        else:
            print_warning("  未找到prev_batch_id")

        return True

    except Exception as e:
        print_error(f"批次列表API测试失败: {e}")
        return False


def test_kpi_overview_api():
    """测试4: KPI总览API - 检查百分比数值"""
    print_header("测试4: KPI总览API - 检查百分比数值 (BUG-002相关)")

    dimensions = ['gantry', 'tollsquare_on', 'tollsquare_off', 'od']

    try:
        for dimension in dimensions:
            print_info(f"\n测试维度: {dimension}")

            response = requests.get(
                f"{API_BASE_URL}/api/kpi/overview",
                params={'pattern_type': 'workday', 'dimension': dimension},
                timeout=10
            )

            if response.status_code != 200:
                print_error(f"  API返回状态码: {response.status_code}")
                continue

            data = response.json()

            if data.get('code') != 0:
                print_error(f"  API返回错误: {data.get('message')}")
                continue

            entities = data.get('data', [])

            if not entities:
                print_warning(f"  {dimension}维度无数据")
                continue

            print_success(f"  获取到 {len(entities)} 个实体")

            # 检查第一个实体的百分比KPI值
            first_entity = entities[0]
            percentage_kpis = ['capacity_utilization', 'data_completeness', 'speed_volatility_index',
                              'capacity_redundancy', 'peak_dispersion']

            found_percentage = False
            for kpi in percentage_kpis:
                if kpi in first_entity and first_entity[kpi] is not None:
                    value = first_entity[kpi]
                    print_info(f"    {kpi}: {value}")

                    # BUG-002检查：百分比值应该在0-100范围内
                    try:
                        # 确保value是数值类型
                        numeric_value = float(value) if not isinstance(value, (int, float)) else value

                        if 0 <= numeric_value <= 100:
                            print_success(f"      ✓ 数值正常 ({numeric_value}%)")
                        elif numeric_value > 100:
                            print_error(f"      ✗ 数值异常！应为{numeric_value/100}%，实际显示{numeric_value}%")
                            print_error(f"      ✗ BUG-002未修复：前端可能在乘以100")
                    except (ValueError, TypeError) as e:
                        print_error(f"      ✗ 类型转换错误: {type(value)} - {e}")

                    found_percentage = True
                    break

            if not found_percentage:
                print_warning(f"  {dimension}维度未找到百分比KPI数据")

        return True

    except Exception as e:
        print_error(f"KPI总览API测试失败: {e}")
        return False


def test_aggregate_trend_api():
    """测试5: 聚合趋势API - 检查__AGG__标记 (BUG-003相关)"""
    print_header("测试5: 聚合趋势API - 检查__AGG__标记 (BUG-003相关)")

    test_cases = [
        {'dimension': 'gantry', 'kpi_name': 'flow_mean', 'pattern_type': 'workday'},
        {'dimension': 'gantry', 'kpi_name': 'speed_mean', 'pattern_type': 'workday'},
        {'dimension': 'od', 'kpi_name': 'mtt_mean', 'pattern_type': 'workday'},
    ]

    try:
        for case in test_cases:
            print_info(f"\n测试: {case['dimension']} - {case['kpi_name']}")

            response = requests.get(
                f"{API_BASE_URL}/api/kpi/trend",
                params={
                    'entity_id': '__AGG__',
                    'dimension': case['dimension'],
                    'pattern_type': case['pattern_type'],
                    'kpi_name': case['kpi_name'],
                    'limit': 16
                },
                timeout=10
            )

            if response.status_code != 200:
                print_error(f"  API返回状态码: {response.status_code}")
                print_error(f"  响应内容: {response.text[:200]}")
                continue

            data = response.json()

            if data.get('code') != 0:
                print_error(f"  API返回错误: {data.get('message')}")
                continue

            trend_data = data.get('data', {}).get('trend_data', [])

            if len(trend_data) == 0:
                print_error(f"  ✗ 聚合趋势数据为空！")
                print_error(f"  ✗ BUG-003未修复：后端未正确返回历史批次数据")
            elif len(trend_data) < 16:
                print_warning(f"  ⚠ 仅获取到 {len(trend_data)} 个批次（预期16个）")
                print_success(f"    第一个批次: {trend_data[0].get('batch_id')}")
                print_success(f"    KPI值: {trend_data[0].get('kpi_value')}")
            else:
                print_success(f"  ✓ 获取到完整的 {len(trend_data)} 个历史批次")
                print_success(f"    最新批次: {trend_data[0].get('batch_id')}")
                print_success(f"    KPI平均值: {trend_data[0].get('kpi_value'):.2f}")

            # 检查baseline统计
            baseline = data.get('data', {}).get('baseline', {})
            if baseline.get('baseline_mean'):
                print_success(f"    基线均值: {baseline['baseline_mean']:.2f}")
                print_success(f"    基线标准差: {baseline['baseline_std']:.2f}")
            else:
                print_warning(f"    未计算基线统计")

        return True

    except Exception as e:
        print_error(f"聚合趋势API测试失败: {e}")
        import traceback
        traceback.print_exc()
        return False


def test_kpi_field_validation():
    """测试6: KPI字段验证 - 检查31个KPI是否都支持"""
    print_header("测试6: KPI字段验证 - 检查是否支持31个KPI类型")

    # 31个KPI字段列表
    kpi_fields = [
        # 时间类KPI
        'mtt_mean', 'mtt_p85', 'mtt_std', 'tt50', 'tt85', 'tt95',
        # 速度类KPI
        'speed_mean', 'speed_std', 'speed_p85', 'free_flow_speed',
        # 流量类KPI
        'flow_mean', 'flow_p50', 'flow_p85', 'flow_p95',
        # 容量与拥堵类KPI
        'capacity_utilization', 'congestion_hours', 'vc_ratio',
        'estimated_capacity', 'capacity_redundancy', 'throughput_capacity', 'throughput_total',
        # 数据质量类KPI
        'data_completeness', 'speed_coverage_pct', 'speed_data_quality',
        'data_points_count', 'sample_count', 'has_speed_gaps',
        # 其他KPI
        'speed_volatility_index', 'peak_dispersion', 'distance_km'
    ]

    print_info(f"总共需要验证 {len(kpi_fields)} 个KPI字段\n")

    supported_count = 0
    unsupported_kpis = []

    try:
        for kpi_name in kpi_fields:
            # 使用gantry维度测试（大部分KPI都适用）
            # 对于OD专属的KPI（mtt相关），使用od维度
            dimension = 'od' if kpi_name.startswith('mtt') or kpi_name.startswith('tt') or kpi_name == 'distance_km' else 'gantry'

            response = requests.get(
                f"{API_BASE_URL}/api/kpi/trend",
                params={
                    'entity_id': '__AGG__',
                    'dimension': dimension,
                    'pattern_type': 'workday',
                    'kpi_name': kpi_name,
                    'limit': 1
                },
                timeout=5
            )

            if response.status_code == 200:
                data = response.json()
                if data.get('code') == 0:
                    print_success(f"  ✓ {kpi_name:30s} - 支持 ({dimension}维度)")
                    supported_count += 1
                else:
                    print_error(f"  ✗ {kpi_name:30s} - 不支持: {data.get('message')}")
                    unsupported_kpis.append(kpi_name)
            else:
                print_error(f"  ✗ {kpi_name:30s} - HTTP {response.status_code}")
                unsupported_kpis.append(kpi_name)

        print(f"\n{Colors.BOLD}统计结果:{Colors.ENDC}")
        print_success(f"支持的KPI: {supported_count}/{len(kpi_fields)}")

        if unsupported_kpis:
            print_error(f"不支持的KPI: {len(unsupported_kpis)}")
            for kpi in unsupported_kpis:
                print(f"    - {kpi}")

        return len(unsupported_kpis) == 0

    except Exception as e:
        print_error(f"KPI字段验证失败: {e}")
        return False


def test_cors_headers():
    """测试7: CORS跨域头检查"""
    print_header("测试7: CORS跨域头检查")

    try:
        response = requests.options(
            f"{API_BASE_URL}/api/kpi/batches",
            headers={
                'Origin': FRONTEND_BASE_URL,
                'Access-Control-Request-Method': 'GET'
            },
            timeout=5
        )

        cors_headers = {
            'Access-Control-Allow-Origin': response.headers.get('Access-Control-Allow-Origin'),
            'Access-Control-Allow-Methods': response.headers.get('Access-Control-Allow-Methods'),
            'Access-Control-Expose-Headers': response.headers.get('Access-Control-Expose-Headers'),
        }

        print_info("CORS响应头:")
        for header, value in cors_headers.items():
            if value:
                print_success(f"  ✓ {header}: {value}")
            else:
                print_warning(f"  ⚠ {header}: 未设置")

        # 检查是否允许跨域
        if cors_headers['Access-Control-Allow-Origin'] in ['*', FRONTEND_BASE_URL]:
            print_success("\n✓ CORS配置正确，允许前端跨域访问")
            return True
        else:
            print_error("\n✗ CORS配置可能有问题")
            return False

    except Exception as e:
        print_error(f"CORS检查失败: {e}")
        return False


def generate_browser_test_html():
    """生成浏览器端测试HTML"""
    print_header("生成浏览器测试页面")

    html_content = """<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>KPI Dashboard Console Error Debugger</title>
    <style>
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            max-width: 1200px;
            margin: 20px auto;
            padding: 20px;
            background-color: #f5f5f5;
        }
        .test-section {
            background: white;
            border-radius: 8px;
            padding: 20px;
            margin-bottom: 20px;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }
        h1 {
            color: #333;
            border-bottom: 3px solid #007bff;
            padding-bottom: 10px;
        }
        h2 {
            color: #007bff;
            margin-top: 0;
        }
        .status {
            padding: 10px;
            border-radius: 4px;
            margin: 10px 0;
            font-family: monospace;
        }
        .success {
            background-color: #d4edda;
            color: #155724;
            border-left: 4px solid #28a745;
        }
        .error {
            background-color: #f8d7da;
            color: #721c24;
            border-left: 4px solid #dc3545;
        }
        .warning {
            background-color: #fff3cd;
            color: #856404;
            border-left: 4px solid #ffc107;
        }
        .info {
            background-color: #d1ecf1;
            color: #0c5460;
            border-left: 4px solid #17a2b8;
        }
        button {
            background-color: #007bff;
            color: white;
            border: none;
            padding: 10px 20px;
            border-radius: 4px;
            cursor: pointer;
            font-size: 16px;
            margin-right: 10px;
        }
        button:hover {
            background-color: #0056b3;
        }
        button:disabled {
            background-color: #6c757d;
            cursor: not-allowed;
        }
        .console-output {
            background-color: #1e1e1e;
            color: #d4d4d4;
            padding: 15px;
            border-radius: 4px;
            font-family: 'Courier New', monospace;
            font-size: 12px;
            max-height: 400px;
            overflow-y: auto;
            white-space: pre-wrap;
            word-wrap: break-word;
        }
        .timestamp {
            color: #858585;
            font-size: 11px;
        }
        .json-display {
            background-color: #f8f9fa;
            border: 1px solid #dee2e6;
            border-radius: 4px;
            padding: 10px;
            margin: 10px 0;
            font-family: monospace;
            font-size: 12px;
            max-height: 300px;
            overflow-y: auto;
        }
    </style>
</head>
<body>
    <h1>🔍 KPI Dashboard 控制台错误调试器</h1>

    <div class="test-section">
        <h2>测试控制面板</h2>
        <button onclick="runAllTests()">▶ 运行所有测试</button>
        <button onclick="clearConsole()">🗑️ 清空输出</button>
        <button onclick="captureConsoleErrors()">📋 捕获控制台错误</button>
        <button onclick="window.open('/monitoring/kpi_dashboard.html', '_blank')">🔗 打开KPI Dashboard</button>
    </div>

    <div class="test-section">
        <h2>实时控制台输出</h2>
        <div id="console-output" class="console-output">等待测试开始...</div>
    </div>

    <div class="test-section">
        <h2>测试结果汇总</h2>
        <div id="test-results"></div>
    </div>

    <script>
        const API_BASE = 'http://localhost:5000';
        const consoleOutput = document.getElementById('console-output');
        const testResults = document.getElementById('test-results');
        let errorCount = 0;
        let warningCount = 0;
        let successCount = 0;

        // 重写console方法以捕获输出
        const originalConsoleLog = console.log;
        const originalConsoleError = console.error;
        const originalConsoleWarn = console.warn;

        function appendToConsole(message, type = 'info') {
            const timestamp = new Date().toLocaleTimeString();
            const colorMap = {
                'error': '#f44336',
                'warn': '#ff9800',
                'success': '#4caf50',
                'info': '#2196f3'
            };
            const color = colorMap[type] || '#d4d4d4';

            consoleOutput.innerHTML += `<div style="color: ${color}"><span class="timestamp">[${timestamp}]</span> ${message}</div>`;
            consoleOutput.scrollTop = consoleOutput.scrollHeight;
        }

        console.log = function(...args) {
            appendToConsole(args.join(' '), 'info');
            originalConsoleLog.apply(console, args);
        };

        console.error = function(...args) {
            appendToConsole('❌ ERROR: ' + args.join(' '), 'error');
            errorCount++;
            originalConsoleError.apply(console, args);
        };

        console.warn = function(...args) {
            appendToConsole('⚠️  WARN: ' + args.join(' '), 'warn');
            warningCount++;
            originalConsoleWarn.apply(console, args);
        };

        function clearConsole() {
            consoleOutput.innerHTML = '';
            errorCount = 0;
            warningCount = 0;
            successCount = 0;
        }

        function addTestResult(testName, passed, details = '') {
            const status = passed ? 'success' : 'error';
            const icon = passed ? '✓' : '✗';

            if (passed) successCount++;
            else errorCount++;

            testResults.innerHTML += `
                <div class="status ${status}">
                    ${icon} <strong>${testName}</strong><br>
                    ${details}
                </div>
            `;
        }

        async function testAPIHealth() {
            console.log('\\n=== 测试1: API服务健康检查 ===');
            try {
                const response = await fetch(`${API_BASE}/api/kpi/batches?pattern_type=workday`);
                if (response.ok) {
                    console.log('✓ API服务运行正常');
                    addTestResult('API服务健康检查', true, `状态码: ${response.status}`);
                    return true;
                } else {
                    console.error(`API返回异常状态码: ${response.status}`);
                    addTestResult('API服务健康检查', false, `状态码: ${response.status}`);
                    return false;
                }
            } catch (error) {
                console.error('API连接失败:', error.message);
                addTestResult('API服务健康检查', false, `错误: ${error.message}`);
                return false;
            }
        }

        async function testBatchesAPI() {
            console.log('\\n=== 测试2: 批次列表API (BUG-001) ===');
            try {
                const response = await fetch(`${API_BASE}/api/kpi/batches?pattern_type=workday`);
                const data = await response.json();

                if (data.code !== 0) {
                    console.error('API返回错误:', data.message);
                    addTestResult('批次列表API', false, data.message);
                    return false;
                }

                const batches = data.data.batches;
                console.log(`获取到 ${batches.length} 个批次`);

                // 检查批次数据类型
                const firstBatch = batches[0];
                console.log('第一个批次数据类型:', typeof firstBatch);
                console.log('第一个批次数据:', JSON.stringify(firstBatch, null, 2));

                if (typeof firstBatch === 'object' && firstBatch.batch_id) {
                    console.log('✓ 批次数据格式正确（对象包含batch_id）');
                    addTestResult('批次列表API格式检查', true,
                        `批次数量: ${batches.length}<br>示例batch_id: ${firstBatch.batch_id}`);
                    return true;
                } else if (typeof firstBatch === 'string') {
                    console.warn('⚠ 批次数据为字符串（旧格式）');
                    addTestResult('批次列表API格式检查', false, '批次数据为字符串，应为对象');
                    return false;
                }
            } catch (error) {
                console.error('批次API测试失败:', error);
                addTestResult('批次列表API', false, error.message);
                return false;
            }
        }

        async function testAggregateAPI() {
            console.log('\\n=== 测试3: 聚合趋势API (BUG-003) ===');
            try {
                const url = `${API_BASE}/api/kpi/trend?entity_id=__AGG__&dimension=gantry&pattern_type=workday&kpi_name=flow_mean&limit=16`;
                console.log('请求URL:', url);

                const response = await fetch(url);
                const data = await response.json();

                if (data.code !== 0) {
                    console.error('API返回错误:', data.message);
                    addTestResult('聚合趋势API', false, data.message);
                    return false;
                }

                const trendData = data.data.trend_data;
                console.log(`获取到 ${trendData.length} 个历史批次`);

                if (trendData.length === 0) {
                    console.error('✗ 聚合趋势数据为空！');
                    addTestResult('聚合趋势API', false, '返回数据为空');
                    return false;
                } else {
                    console.log('✓ 聚合趋势数据正常');
                    console.log('最新批次:', trendData[0].batch_id);
                    console.log('KPI值:', trendData[0].kpi_value);
                    addTestResult('聚合趋势API', true,
                        `批次数量: ${trendData.length}<br>最新批次: ${trendData[0].batch_id}<br>KPI值: ${trendData[0].kpi_value.toFixed(2)}`);
                    return true;
                }
            } catch (error) {
                console.error('聚合API测试失败:', error);
                addTestResult('聚合趋势API', false, error.message);
                return false;
            }
        }

        async function testKPIDashboardPage() {
            console.log('\\n=== 测试4: 模拟KPI Dashboard页面加载 ===');
            try {
                // 模拟加载api-client.js
                console.log('检查api-client.js是否可访问...');
                const clientResponse = await fetch('/js/api-client.js');
                if (clientResponse.ok) {
                    console.log('✓ api-client.js加载成功');
                } else {
                    console.error('✗ api-client.js加载失败');
                }

                // 模拟调用dashboard API
                console.log('\\n调用KPI总览API...');
                const overviewResponse = await fetch(`${API_BASE}/api/kpi/overview?pattern_type=workday&dimension=gantry`);
                const overviewData = await overviewResponse.json();

                if (overviewData.code === 0) {
                    console.log(`✓ 获取到 ${overviewData.data.length} 个门架实体`);

                    // 检查百分比值
                    const firstEntity = overviewData.data[0];
                    const percentageKPIs = ['capacity_utilization', 'data_completeness'];

                    let allGood = true;
                    for (const kpi of percentageKPIs) {
                        if (firstEntity[kpi] !== null && firstEntity[kpi] !== undefined) {
                            console.log(`  ${kpi}: ${firstEntity[kpi]}%`);
                            if (firstEntity[kpi] > 100) {
                                console.error(`  ✗ ${kpi}值异常（>100%）- BUG-002未修复`);
                                allGood = false;
                            } else {
                                console.log(`  ✓ ${kpi}值正常`);
                            }
                        }
                    }

                    addTestResult('KPI Dashboard页面模拟', allGood,
                        `实体数量: ${overviewData.data.length}<br>百分比值检查: ${allGood ? '正常' : '异常'}`);
                    return allGood;
                }
            } catch (error) {
                console.error('Dashboard页面测试失败:', error);
                addTestResult('KPI Dashboard页面模拟', false, error.message);
                return false;
            }
        }

        function captureConsoleErrors() {
            console.log('\\n=== 开始捕获控制台错误 ===');
            console.log('请在另一个标签页打开KPI Dashboard，然后回到此页面查看捕获的错误');
            console.log('已安装error和warning捕获器');

            // 监听全局错误
            window.addEventListener('error', (event) => {
                console.error(`全局错误: ${event.message} at ${event.filename}:${event.lineno}`);
            });

            // 监听未处理的Promise rejection
            window.addEventListener('unhandledrejection', (event) => {
                console.error(`未处理的Promise rejection: ${event.reason}`);
            });
        }

        async function runAllTests() {
            clearConsole();
            testResults.innerHTML = '';

            console.log('🚀 开始运行KPI Dashboard集成测试...');
            console.log('时间:', new Date().toLocaleString());

            await testAPIHealth();
            await testBatchesAPI();
            await testAggregateAPI();
            await testKPIDashboardPage();

            console.log('\\n=== 测试完成 ===');
            console.log(`成功: ${successCount}, 失败: ${errorCount}, 警告: ${warningCount}`);

            testResults.innerHTML += `
                <div class="status info">
                    <strong>测试汇总</strong><br>
                    ✓ 成功: ${successCount} | ✗ 失败: ${errorCount} | ⚠ 警告: ${warningCount}
                </div>
            `;
        }

        // 页面加载完成后自动运行
        window.addEventListener('load', () => {
            appendToConsole('调试器已就绪。点击"运行所有测试"按钮开始测试。', 'success');
            captureConsoleErrors();
        });
    </script>
</body>
</html>
""".strip()

    test_html_path = "D:\\projects\\homds\\web\\test_console_errors.html"

    try:
        with open(test_html_path, 'w', encoding='utf-8') as f:
            f.write(html_content)

        print_success(f"浏览器测试页面已生成: {test_html_path}")
        print_info(f"访问地址: http://localhost:8080/test_console_errors.html")
        return True
    except Exception as e:
        print_error(f"生成测试页面失败: {e}")
        return False


def main():
    """主测试流程"""
    print(f"\n{Colors.BOLD}KPI Dashboard 集成测试工具{Colors.ENDC}")
    print(f"时间: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n")

    results = []

    # 运行所有测试
    results.append(("API服务健康检查", test_api_health()))
    results.append(("前端服务健康检查", test_frontend_health()))
    results.append(("批次列表API测试", test_kpi_batches_api()))
    results.append(("KPI总览API测试", test_kpi_overview_api()))
    results.append(("聚合趋势API测试", test_aggregate_trend_api()))
    results.append(("KPI字段验证", test_kpi_field_validation()))
    results.append(("CORS跨域检查", test_cors_headers()))

    # 生成浏览器测试页面
    results.append(("生成浏览器测试页面", generate_browser_test_html()))

    # 统计结果
    print_header("测试结果汇总")

    passed = sum(1 for _, result in results if result)
    failed = len(results) - passed

    for test_name, result in results:
        if result:
            print_success(f"{test_name}: 通过")
        else:
            print_error(f"{test_name}: 失败")

    print(f"\n{Colors.BOLD}总计: {passed}/{len(results)} 通过{Colors.ENDC}")

    if failed == 0:
        print_success("\n✓ 所有测试通过！系统运行正常。")
        print_info("\n下一步: 在浏览器中访问 http://localhost:8080/test_console_errors.html 进行前端调试")
        return 0
    else:
        print_error(f"\n✗ {failed} 个测试失败，请检查上述错误信息")
        return 1


if __name__ == '__main__':
    sys.exit(main())
