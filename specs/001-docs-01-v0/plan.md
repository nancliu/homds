# Implementation Plan: KPI趋势分析与驱动因素归因系统

**Branch**: `001-docs-01-v0` | **Date**: 2025-10-14 | **Spec**: [spec.md](./spec.md)
**Status**: 重新规划 - 现有实现有错误，需要按此计划重新实现

## Summary

实现KPI趋势分析页面，支持16批次历史趋势可视化、异常批次识别、驱动因素归因分析、多维度筛选器联动。现有v0.8.0实现存在路线筛选器重复数据、驱动因素API未实现等问题，需要按本计划重新实现。

**核心功能**：
1. 16批次历史趋势折线图（带基线均值和±2σ阈值带）
2. 异常点自动标注（基于z-score: critical/warning/normal）
3. 驱动因素分析（使用Pearson相关系数计算贡献度）
4. 多维度筛选器（维度/模式/KPI/路线/方向/实体六级联动）
5. 批次列表交互（排序/筛选/高亮定位）

## Technical Context

**核心术语说明**（避免概念混淆）:

| 术语 | 英文 | 含义 | 示例 | 数据库表字段 |
|------|------|------|------|-------------|
| **实体ID** | entity_id | 分析对象（门架/OD对/收费广场） | `G000551001000110010` (门架) | `highway.batch_kpi_summary.entity_id` |
| **批次ID** | batch_id | 时间窗口（周批次） | `20250922_20250928` | `highway.batch_kpi_summary.batch_id` |

**关键区别**: `entity_id` 标识"分析什么"，`batch_id` 标识"分析什么时间段"。查询逻辑通常为：`WHERE entity_id = ? AND batch_id = ?`

---

**Language/Version**: Python 3.8+（后端Flask API）, JavaScript ES6+（前端）
**Primary Dependencies**:
- Backend: Flask 2.x, psycopg2-binary, scipy（Pearson相关性计算）
- Frontend: ECharts 5.x（趋势图）, Fetch API（数据加载）
**Storage**: PostgreSQL 15+ with PostGIS 3.x
  - `highway.batch_kpi_summary` - 16批次KPI数据
  - `highway.historical_baseline` - 历史基线统计（μ, σ, thresholds）
  - `highway.truck_impact_analysis` - 货车影响分析
**Testing**: pytest（后端单元测试）, Playwright（前端E2E测试）
**Target Platform**: Windows 10/11开发环境，现代浏览器（Chrome 90+, Firefox 88+, Safari 14+, Edge 90+）
**Project Type**: Web应用（前后端分离架构）
**Performance Goals**:
- 页面首屏加载 <2秒
- 趋势图渲染 <500ms（16批次数据点）
- API响应时间 <1秒
- 批次列表交互 <500ms
**Constraints**:
- 趋势图最多显示16批次（可扩展至32）
- 批次列表默认TOP 20异常批次
- 驱动因素API超时5秒后降级
- 基线计算至少需要6个历史批次
**Scale/Scope**:
- 228个门架，14个收费广场，Top-3000 OD对
- 16批次历史数据（2025-W24至2025-W39）
- 8类KPI指标（流量/速度/时间/拥堵）
- 4种维度 × 4种模式 = 16种筛选组合

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### Applicable Principles

| Principle | Compliance Status | Notes |
|-----------|------------------|-------|
| **I. Data Integrity First** | ✅ PASS | 只读访问`highway.batch_kpi_summary`和`historical_baseline`表，无数据修改操作 |
| **II. Multi-Dimensional Analysis** | ✅ PASS | 支持4维度（gantry/od/tollsquare_on/tollsquare_off）×4模式（workday/weekend/holiday_free/holiday_nofree） |
| **III. SQL-First Development** | ✅ PASS | 趋势数据查询和基线统计均在PostgreSQL执行，前端仅负责展示 |
| **V. API-Driven Frontend** | ✅ PASS | 前端通过Fetch调用Flask API（`/api/kpi/trend`, `/api/trend/driver`），无直接数据库访问 |
| **VI. Test Coverage** | ⚠️ PARTIAL | 当前API测试8/9通过（88.9%），需修复为9/9（100%）。前端测试需补充。 |
| **VII. Documentation as Code** | ✅ PASS | CLAUDE.md已更新，spec.md完整，plan.md（本文件）提供实现指南 |
| **IX. Code Comprehension** | ⚠️ NEEDS ATTENTION | 现有实现中驱动因素贡献度计算逻辑不清晰，需重构为清晰的Pearson相关系数计算 |
| **XI. Simplicity (SOLID/SRP)** | ⚠️ NEEDS REFACTOR | 现有`get_kpi_trend()`函数约180行，超过50行限制。需拆分为：数据查询、基线计算、异常检测三个独立函数 |
| **NFR-011. Observability** | ⚠️ NEW REQUIREMENT | 需添加结构化日志输出（API错误、页面加载时间、数据加载失败事件） |

### Gate Evaluation

**GATE 1 (Pre-Research)**: ⚠️ **CONDITIONAL PASS**
- **Blocker**: 无阻塞性违规
- **Warnings**:
  1. 函数复杂度超标（`get_kpi_trend()` >50行）→ Phase 1需重构
  2. 驱动因素API未实现 → Phase 0需研究Pearson相关系数计算
  3. 可观测性需求未实现 → Phase 1需添加

**Action Required**: 在Phase 0研究驱动因素算法，在Phase 1重构为符合SRP的小函数。

## Project Structure

### Documentation (this feature)

```
specs/001-docs-01-v0/
├── spec.md              # 功能规格（已完成）
├── plan.md              # 本文件 - 实现计划
├── research.md          # Phase 0输出 - 技术研究
├── data-model.md        # Phase 1输出 - 数据模型
├── quickstart.md        # Phase 1输出 - 快速开始指南
├── contracts/           # Phase 1输出 - API合约
│   ├── kpi-trend.openapi.yaml
│   └── driver-analysis.openapi.yaml
└── tasks.md             # Phase 2输出（由/speckit.tasks生成）
```

### Source Code (repository root)

```
api/                     # Flask后端API
├── routes/
│   ├── kpi.py          # 需重构：拆分get_kpi_trend()为多个小函数
│   └── trend.py        # 需新增：实现driver_analysis_api()
├── services/           # 新增目录：业务逻辑层
│   ├── kpi_service.py       # KPI数据查询服务
│   ├── baseline_service.py  # 基线统计服务
│   └── driver_service.py    # 驱动因素分析服务（Pearson相关性计算）
└── tests/
    ├── test_kpi_trend.py    # 单元测试：KPI趋势API
    └── test_driver_analysis.py  # 单元测试：驱动因素API

web/monitoring/          # 前端页面
├── kpi_trend.html      # 需修复：路线筛选器去重逻辑
└── js/
    ├── api-client.js   # 需补充：驱动因素API调用
    ├── chart-utils.js  # 趋势图渲染
    └── shared/
        └── filter-panel.js  # 需修复：维度切换时路线列表重载

tests/                   # E2E测试（Playwright）
├── test_kpi_trend_page.py      # 页面加载、筛选器交互
└── test_driver_analysis_ui.py  # 驱动因素面板显示
```

**Structure Decision**: 采用Web应用结构（前后端分离），后端新增`services/`目录实现业务逻辑层，遵循SRP原则将复杂函数拆分为可测试的小函数。

## Complexity Tracking

*现有实现的宪法违规及修复计划*

| Violation | Why Needed | Simpler Alternative Rejected Because | Fix Plan |
|-----------|------------|-------------------------------------|----------|
| `get_kpi_trend()` >50行（约180行） | 包含参数验证、数据查询、基线计算、异常检测多重职责 | 无法进一步简化功能需求 | Phase 1重构为3个函数：<br>1. `validate_kpi_params()` - 参数验证<br>2. `fetch_trend_data()` - 数据查询<br>3. `calculate_deviations()` - 异常检测 |
| 驱动因素贡献度算法不明确 | 需要统计学算法计算多因素影响 | 简单平均分配无法反映真实因果关系 | Phase 0研究Pearson相关系数，Phase 1实现`driver_service.py` |
| 缺少结构化日志 | NFR-011新增的可观测性需求 | 生产环境需要日志排查问题 | Phase 1添加Python `logging`模块，前端添加`console.error/info`结构化输出 |
| 路线筛选器返回重复数据 | 后端SQL未使用DISTINCT去重 | 前端去重增加计算负担 | Phase 1修复：`SELECT DISTINCT route_code ...` |

## Phase 0: Outline & Research

### Research Tasks

基于Technical Context和Constitution Check识别的知识缺口，需要研究以下技术点：

1. **驱动因素贡献度计算算法** (CRITICAL)
   - **问题**: 当货车比例、流量、速度同时变化时，如何量化各因素对KPI异常的贡献度？
   - **研究目标**:
     - Pearson相关系数计算方法（`scipy.stats.pearsonr`）
     - 显著性检验阈值（p<0.05）
     - 归一化为百分比的算法（绝对值求和归一化）
     - 边界情况处理（相关系数均为0或NaN，所有因素<10%贡献度）
     - 候选驱动因素数据源（truck_impact_analysis表、batch_kpi_summary表）
   - **输出**: research.md中"驱动因素算法"章节，包含示例代码

2. **ECharts异常点标注最佳实践**
   - **问题**: 如何在折线图上根据z-score动态标注不同颜色/大小的异常点？
   - **研究目标**:
     - ECharts `markPoint`配置
     - 动态symbol size根据alert level（critical=12px, warning=10px, normal=6px）
     - Tooltip显示偏离度和z-score
   - **输出**: research.md中"ECharts配置"章节

3. **Flask函数拆分模式（符合SRP）**
   - **问题**: 180行的`get_kpi_trend()`函数如何拆分为≤50行的小函数？
   - **研究目标**:
     - 服务层（services/）设计模式
     - 参数验证装饰器模式
     - 错误处理统一化
   - **输出**: research.md中"后端架构重构"章节

4. **前端路线筛选器去重策略**
   - **问题**: 后端返回重复路线时，前端如何高效去重？应该在后端还是前端处理？
   - **研究目标**:
     - SQL `SELECT DISTINCT` vs JavaScript `Set`
     - 性能对比（假设1000个实体）
     - 最佳实践推荐
   - **输出**: research.md中"数据去重策略"章节

5. **Python结构化日志最佳实践**
   - **问题**: 如何在Flask API中输出符合NFR-011的结构化日志？
   - **研究目标**:
     - `logging`模块配置（时间戳、日志级别、组件名称）
     - JSON格式日志输出
     - 生产环境日志轮转配置
   - **输出**: research.md中"可观测性实现"章节

### Research.md Outline

```markdown
# Research Report: KPI趋势分析系统技术研究

## 1. 驱动因素贡献度计算算法

### Decision
使用Pearson相关系数（r）量化各驱动因素与KPI偏离值的相关性，取绝对值后归一化为百分比。

### Rationale
- Pearson系数（-1到+1）可测量线性相关性强度和方向
- 归一化后贡献度总和=100%，符合用户认知
- scipy.stats.pearsonr提供现成实现，无需重复造轮子

### Implementation
[Python代码示例]

### Alternatives Considered
- 回归系数：需要多元线性回归，计算复杂度高
- 等权重分配：无法反映真实影响，用户体验差

## 2. ECharts异常点标注配置
[详细配置示例]

## 3. Flask服务层重构模式
[架构图和代码示例]

## 4. 数据去重策略
[性能对比表格]

## 5. 可观测性实现
[日志配置示例]
```

**Phase 0 Output**: `research.md`文件，包含所有技术决策和代码示例。

## Phase 1: Design & Contracts

### Data Model (data-model.md)

基于spec.md的Key Entities提取数据模型：

```markdown
# Data Model: KPI趋势分析系统

## Entities

### 1. TrendDataPoint (趋势数据点)
- batch_id: string (格式: YYYYMMDD_YYYYMMDD)
- kpi_value: float
- deviation_pct: float (偏离度百分比)
- z_score: float (标准化偏离)
- alert_level: enum (critical/warning/normal)
- data_completeness: float (数据完整性0-1)
- sample_count: int

**Relationships**:
- Belongs to Baseline (1:1)
- Has many DriverFactors (1:N)

### 2. Baseline (基线统计)
- baseline_mean: float (μ)
- baseline_std: float (σ)
- upper_threshold: float (μ+2σ)
- lower_threshold: float (μ-2σ)
- batch_count: int (基线批次数)

**Validation Rules**:
- batch_count ≥ 6 (否则基线不可靠)
- baseline_std > 0 (否则无法计算z-score)

### 3. DriverFactor (驱动因素)
- factor_name: string (truck_ratio_increase, flow_surge, speed_drop)
- contribution_pct: float (贡献度 0-100%)
- evidence_text: string (证据描述)
- correlation_coefficient: float (Pearson r值)

**Validation Rules**:
- contribution_pct ≥ 10% (低于10%不显示)
- Sum of Top 2 contributions ≈ 100% (归一化结果)

### 4. FilterState (筛选器状态)
- dimension: enum (gantry/od/tollsquare_on/tollsquare_off)
- pattern_type: enum (workday/weekend/holiday_free/holiday_nofree)
- kpi_name: string
- route_code: string (可选)
- direction: string (可选: 上行/下行)
- entity_id: string

**State Transitions**:
dimension变化 → 清空entity_id, 重载route_list, 更新kpi_options
route变化 → 清空entity_id, 重载entity_list
```

### API Contracts (contracts/)

#### contracts/kpi-trend.openapi.yaml

```yaml
openapi: 3.0.3
info:
  title: KPI Trend API
  version: 1.0.0
  description: KPI趋势分析API - 查询历史批次趋势数据和基线统计

paths:
  /api/kpi/trend:
    get:
      summary: 获取KPI历史趋势数据
      parameters:
        - name: entity_id
          in: query
          required: true
          schema:
            type: string
          example: "G000551001000110010"
        - name: dimension
          in: query
          required: true
          schema:
            type: string
            enum: [gantry, od, tollsquare_on, tollsquare_off]
        - name: pattern_type
          in: query
          required: true
          schema:
            type: string
            enum: [workday, weekend, holiday_free, holiday_nofree]
        - name: kpi_name
          in: query
          required: true
          schema:
            type: string
            enum: [speed_mean, flow_p85, mtt_mean, capacity_utilization]
        - name: limit
          in: query
          required: false
          schema:
            type: integer
            default: 16
            maximum: 20
      responses:
        '200':
          description: 成功返回趋势数据
          content:
            application/json:
              schema:
                type: object
                properties:
                  code:
                    type: integer
                    example: 200
                  data:
                    type: object
                    properties:
                      trend_data:
                        type: array
                        items:
                          $ref: '#/components/schemas/TrendDataPoint'
                      baseline:
                        $ref: '#/components/schemas/Baseline'
                      entity_info:
                        type: object
                        properties:
                          entity_id:
                            type: string
                          entity_name:
                            type: string
                          dimension:
                            type: string
        '400':
          description: 参数错误
          content:
            application/json:
              schema:
                $ref: '#/components/schemas/Error'

components:
  schemas:
    TrendDataPoint:
      type: object
      properties:
        batch_id:
          type: string
          example: "20250922_20250928"
        kpi_value:
          type: number
          format: float
        deviation_pct:
          type: number
          format: float
        z_score:
          type: number
          format: float
        alert_level:
          type: string
          enum: [critical, warning, normal]
        data_completeness:
          type: number
          format: float
        sample_count:
          type: integer

    Baseline:
      type: object
      properties:
        baseline_mean:
          type: number
        baseline_std:
          type: number
        upper_threshold:
          type: number
        lower_threshold:
          type: number
        batch_count:
          type: integer

    Error:
      type: object
      properties:
        code:
          type: integer
        message:
          type: string
```

#### contracts/driver-analysis.openapi.yaml

```yaml
openapi: 3.0.3
info:
  title: Driver Analysis API
  version: 1.0.0
  description: 驱动因素分析API - 计算异常批次的归因分析

paths:
  /api/trend/driver:
    post:
      summary: 分析异常批次的驱动因素
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              properties:
                batch_id:
                  type: string
                  example: "20250922_20250928"
                entity_id:
                  type: string
                dimension:
                  type: string
                  enum: [gantry, od, tollsquare_on, tollsquare_off]
                pattern_type:
                  type: string
                  enum: [workday, weekend, holiday_free, holiday_nofree]
                kpi_name:
                  type: string
      responses:
        '200':
          description: 成功返回驱动因素分析
          content:
            application/json:
              schema:
                type: object
                properties:
                  code:
                    type: integer
                  data:
                    type: object
                    properties:
                      batch_id:
                        type: string
                      drivers:
                        type: array
                        items:
                          $ref: '#/components/schemas/DriverFactor'
                        maxItems: 2
                      is_normal:
                        type: boolean
        '400':
          description: 参数错误

components:
  schemas:
    DriverFactor:
      type: object
      properties:
        factor_name:
          type: string
          example: "truck_ratio_increase"
        contribution_pct:
          type: number
          format: float
          example: 45.2
        evidence_text:
          type: string
          example: "货车比例上升至28.5%，高于基线22.3%"
        correlation_coefficient:
          type: number
          format: float
```

### Quickstart.md

```markdown
# Quick Start: KPI趋势分析功能开发与测试

## Prerequisites

- Python 3.8+
- PostgreSQL 15+ with PostGIS
- Node.js 16+（用于http-server）
- highway.batch_kpi_summary表已包含16批次数据
- highway.historical_baseline表已计算基线统计

## Step 1: 后端重构（符合SRP原则）

### 1.1 创建服务层目录结构
```bash
mkdir -p api/services
touch api/services/__init__.py
touch api/services/kpi_service.py
touch api/services/baseline_service.py
touch api/services/driver_service.py
```

### 1.2 实现KPI数据查询服务
编辑`api/services/kpi_service.py`：
```python
from api.database import get_db

def fetch_trend_data(entity_id, dimension, pattern_type, kpi_name, limit=16):
    """
    查询KPI历史趋势数据（单一职责：数据查询）
    """
    db = get_db()
    query = f"""
        SELECT batch_id, {kpi_name} as kpi_value,
               data_completeness, sample_count
        FROM highway.batch_kpi_summary
        WHERE entity_id = %s AND dimension = %s
          AND pattern_type = %s AND {kpi_name} IS NOT NULL
        ORDER BY batch_id DESC LIMIT %s
    """
    return db.execute_query(query, (entity_id, dimension, pattern_type, limit))
```

### 1.3 实现驱动因素分析服务（Pearson相关性）
编辑`api/services/driver_service.py`：
```python
from scipy.stats import pearsonr
import numpy as np

def calculate_driver_contributions(batch_id, entity_id, dimension, pattern_type, kpi_name):
    """
    计算驱动因素贡献度（使用Pearson相关系数）
    返回Top 2驱动因素，贡献度≥10%
    """
    # 1. 获取目标批次的KPI偏离值
    kpi_deviation = get_kpi_deviation(batch_id, entity_id, dimension, pattern_type, kpi_name)

    # 2. 获取候选驱动因素数据
    # 数据源：truck_ratio (highway.truck_impact_analysis表)
    #        flow_p85_change, avg_speed_change (highway.batch_kpi_summary表)
    factors = get_candidate_factors(batch_id, entity_id, dimension, pattern_type)

    # 3. 计算Pearson相关系数，仅保留p<0.05的显著因素
    correlations = {}
    for factor_name, factor_values in factors.items():
        r, p_value = pearsonr(factor_values, kpi_deviation)
        if p_value < 0.05:  # 统计显著性检验
            correlations[factor_name] = abs(r)

    # 4. 归一化为百分比
    total = sum(correlations.values())
    if total == 0:
        return []  # 无显著驱动因素

    contributions = [
        {
            'factor_name': name,
            'contribution_pct': round(abs_r / total * 100, 1),
            'correlation_coefficient': correlations[name],
            'evidence_text': generate_evidence(name, factors[name])
        }
        for name, abs_r in correlations.items()
    ]

    # 5. 按贡献度降序，返回Top 2，过滤<10%
    contributions.sort(key=lambda x: x['contribution_pct'], reverse=True)
    top2 = [c for c in contributions[:2] if c['contribution_pct'] >= 10]

    # 边界情况：如果所有因素<10%，返回空列表，前端显示"无显著驱动因素"
    return top2
```

### 1.4 重构API路由（调用服务层）
编辑`api/routes/kpi.py`，拆分`get_kpi_trend()`：
```python
from api.services.kpi_service import fetch_trend_data
from api.services.baseline_service import fetch_baseline_stats
from api.utils.validators import validate_kpi_params  # 参数验证装饰器

@app.route('/api/kpi/trend')
@validate_kpi_params  # 装饰器处理参数验证
def get_kpi_trend():
    """重构后：仅负责HTTP请求处理，业务逻辑委托给服务层"""
    entity_id = request.args.get('entity_id')
    dimension = request.args.get('dimension')
    pattern_type = request.args.get('pattern_type')
    kpi_name = request.args.get('kpi_name')
    limit = int(request.args.get('limit', 16))

    # 调用服务层（每个函数<50行，符合SRP）
    trend_data = fetch_trend_data(entity_id, dimension, pattern_type, kpi_name, limit)
    baseline = fetch_baseline_stats(entity_id, dimension, pattern_type, kpi_name)

    return jsonify({
        'code': 200,
        'data': {
            'trend_data': trend_data,
            'baseline': baseline
        }
    })
```

## Step 2: 实现驱动因素API

创建`api/routes/trend.py`：
```python
from flask import request, jsonify
from api.services.driver_service import calculate_driver_contributions

@app.route('/api/trend/driver', methods=['POST'])
def driver_analysis_api():
    """
    驱动因素分析API（新增）
    端点标准化为 POST /api/trend/driver
    返回Top 2驱动因素（贡献度≥10%）
    """
    data = request.get_json()
    batch_id = data.get('batch_id')
    entity_id = data.get('entity_id')
    dimension = data.get('dimension')
    pattern_type = data.get('pattern_type')
    kpi_name = data.get('kpi_name')

    drivers = calculate_driver_contributions(
        batch_id, entity_id, dimension, pattern_type, kpi_name
    )

    return jsonify({
        'code': 200,
        'data': {
            'batch_id': batch_id,
            'drivers': drivers,  # 最多返回2个，每个贡献度≥10%
            'is_normal': len(drivers) == 0  # 无显著驱动因素时为True
        }
    })
```

## Step 3: 修复前端路线筛选器重复问题

### 3.1 后端SQL去重（推荐方案）
编辑`api/routes/kpi.py`中的`get_filter_options()`：
```python
@app.route('/api/kpi/filter-options')
def get_filter_options():
    dimension = request.args.get('dimension', 'gantry')

    # 添加DISTINCT去重
    query = """
        SELECT DISTINCT
            SUBSTRING(entity_id FROM 1 FOR 5) as route_code
        FROM highway.batch_kpi_summary
        WHERE dimension = %s
        ORDER BY route_code
    """
    routes = db.execute_query(query, (dimension,))
    return jsonify({'code': 200, 'data': {'routes': routes}})
```

### 3.2 前端防御性去重（可选）
编辑`web/js/shared/filter-panel.js`：
```javascript
function loadRoutes(dimension) {
    fetch(`/api/kpi/filter-options?dimension=${dimension}`)
        .then(res => res.json())
        .then(data => {
            // 防御性去重（即使后端已去重）
            const uniqueRoutes = [...new Set(data.data.routes.map(r => r.route_code))];
            renderRouteOptions(uniqueRoutes);
        });
}
```

## Step 4: 添加可观测性（NFR-011）

### 4.1 后端结构化日志
编辑`api/app.py`：
```python
import logging
import json
from datetime import datetime

# 配置结构化日志
logging.basicConfig(
    level=logging.INFO,
    format='%(message)s'
)

def log_structured(level, component, event, **kwargs):
    log_entry = {
        'timestamp': datetime.utcnow().isoformat(),
        'level': level,
        'component': component,
        'event': event,
        **kwargs
    }
    logging.log(getattr(logging, level), json.dumps(log_entry))

# 使用示例
@app.errorhandler(Exception)
def handle_error(e):
    log_structured('ERROR', 'api', 'unhandled_exception',
                   error=str(e), traceback=traceback.format_exc())
    return jsonify({'code': 500, 'message': 'Internal Server Error'}), 500
```

### 4.2 前端结构化日志
编辑`web/js/api-client.js`：
```javascript
function logStructured(level, component, event, details = {}) {
    const logEntry = {
        timestamp: new Date().toISOString(),
        level: level,
        component: component,
        event: event,
        ...details
    };
    console[level.toLowerCase()](JSON.stringify(logEntry));
}

// 使用示例
async function fetchTrendData(params) {
    const startTime = performance.now();
    try {
        const response = await fetch('/api/kpi/trend?' + new URLSearchParams(params));
        const loadTime = performance.now() - startTime;

        logStructured('INFO', 'api-client', 'trend_data_loaded', {
            entity_id: params.entity_id,
            load_time_ms: Math.round(loadTime)
        });

        return await response.json();
    } catch (error) {
        logStructured('ERROR', 'api-client', 'trend_data_failed', {
            entity_id: params.entity_id,
            error: error.message
        });
        throw error;
    }
}
```

## Step 5: 测试验证

### 5.1 运行后端单元测试
```bash
pytest api/tests/test_kpi_trend.py -v
pytest api/tests/test_driver_analysis.py -v
```

期望结果：所有测试通过（9/9 = 100%）

### 5.2 运行前端E2E测试
```bash
npx playwright test tests/test_kpi_trend_page.py
```

### 5.3 手动验证清单
1. ✅ 打开 http://localhost:8080/monitoring/kpi_trend.html
2. ✅ 切换维度筛选器，验证路线列表无重复
3. ✅ 选择实体后，验证趋势图显示16批次数据
4. ✅ 点击异常点，验证驱动因素面板显示Top 2因素
5. ✅ 打开浏览器控制台，验证结构化日志输出
6. ✅ 切换模式/KPI，验证URL参数同步更新

## Troubleshooting

**问题1**: 驱动因素API返回空数组
- **原因**: Pearson相关性p-value >0.05（不显著）
- **解决**: 降低显著性阈值或检查数据质量

**问题2**: 趋势图加载超过2秒
- **原因**: 数据库查询未使用索引
- **解决**: 在batch_kpi_summary表上创建复合索引：
  ```sql
  CREATE INDEX idx_batch_kpi_entity_dimension
  ON highway.batch_kpi_summary(entity_id, dimension, pattern_type);
  ```

**问题3**: 路线列表仍有重复
- **原因**: 后端SQL未使用DISTINCT
- **解决**: 检查api/routes/kpi.py中的SQL是否包含`SELECT DISTINCT`
```

## Phase 2: Tasks Generation

**Note**: Phase 2 (tasks.md) 由 `/speckit.tasks` 命令生成，不在 `/speckit.plan` 的职责范围内。

预期任务分类（供参考）：
1. **Data Integrity Tasks**: 无（此功能无数据写入操作）
2. **Multi-Dimension Tasks**: 路线筛选器维度联动修复
3. **SQL-First Tasks**: 后端SQL去重优化
4. **API Tasks**: 驱动因素API实现（`/api/trend/driver`）
5. **Frontend Tasks**:
   - 路线筛选器去重逻辑
   - 驱动因素面板集成
   - ECharts异常点标注
6. **Test Tasks**:
   - 单元测试补充（8/9 → 9/9）
   - E2E测试新增
7. **Observability Tasks**: 结构化日志添加

## Next Steps

1. **运行 `/speckit.tasks`** 生成详细任务列表（tasks.md）
2. **按优先级执行任务**:
   - P1: 驱动因素API实现（阻塞User Story 2）
   - P1: 后端函数重构（SRP合规）
   - P2: 路线筛选器去重
   - P2: 可观测性添加
3. **验证宪法合规**:
   - 所有函数≤50行
   - API测试通过率100%（9/9）
   - 结构化日志完整输出

## Summary

本实现计划基于完整的spec.md（含2轮clarification），识别了现有实现的4个主要问题：
1. ❌ 函数复杂度超标（`get_kpi_trend()` >50行）
2. ❌ 驱动因素API未实现（阻塞User Story 2）
3. ❌ 路线筛选器返回重复数据
4. ❌ 缺少结构化日志（NFR-011新增）

通过Phase 0研究技术方案（Pearson相关性、服务层重构、SQL去重、日志配置），Phase 1生成详细设计文档（data-model.md、API contracts、quickstart.md），为后续任务执行提供清晰的实现路径。所有修复均符合HOMDS Constitution 1.4.0的12条核心原则。
