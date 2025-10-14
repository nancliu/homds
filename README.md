# HOMDS - 高速公路运营管理决策支持系统

[![Version](https://img.shields.io/badge/version-v0.7.0-blue.svg)](VERSION)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-15+-green.svg)](https://www.postgresql.org/)
[![PostGIS](https://img.shields.io/badge/PostGIS-3.x-orange.svg)](https://postgis.net/)
[![License](https://img.shields.io/badge/license-Proprietary-red.svg)]()
[![Tests](https://img.shields.io/badge/E2E_tests-11%2F11_passing-success.svg)]()

> **Highway Operations Management Decision Support System**
>
> 基于 PostgreSQL/PostGIS 构建的多维度高速公路评估系统，支持门架/路段/路线/示范段4维度分析、4模式时间分类、批次对比和异常检测。

---

## 🚀 项目状态

**当前版本**: v0.7.0 (Phase 5 全部完成) 🎉

**系统能力**:
- ✅ 多维度并行聚合架构（4维度×4模式×14批次）
- ✅ 门架层基准（228个门架，100%覆盖）
- ✅ 路段层基准（13个路段，5条路线）
- ✅ 路线层基准（8条路线完整覆盖）
- ✅ 示范段基准（8个重点示范段）
- ✅ 批次分析系统（3种分析模式）
- ✅ 前端可视化仪表板（7个页面）
- ✅ E2E自动化测试（11/11通过，100%）

**数据规模**:
- 🗄️ 基准记录数：133,736 条
- 💾 数据库大小：1.42 GB
- 📊 批次覆盖：14批次历史数据
- 🏢 门架覆盖：228个门架（100%完整覆盖）
- 🛣️ 路线覆盖：8条路线（G4202/G5/G76等）

---

## 📋 目录

- [快速开始](#快速开始)
- [系统架构](#系统架构)
- [核心功能](#核心功能)
- [技术栈](#技术栈)
- [目录结构](#目录结构)
- [开发指南](#开发指南)
- [前端可视化](#前端可视化)
- [文档](#文档)
- [版本历史](#版本历史)
- [许可证](#许可证)

---

## 🎯 快速开始

### 前置要求

- **数据库**: PostgreSQL 15+ with PostGIS 3.x
- **Python**: 3.8+ (用于API服务器)
- **Node.js**: 16+ (可选，用于前端开发服务器)
- **操作系统**: Windows 10/11 (开发环境)

### ⚡ 2分钟快速启动

#### 1. 克隆仓库

```bash
git clone <repository-url>
cd homds
```

#### 2. 配置环境变量（必需）

```bash
# 复制配置模板
cp config/.env.example config/.env

# 编辑 config/.env 填入您的数据库凭据（仅需5个值）：
# - DB_HOST: 数据库主机地址
# - DB_PORT: 数据库端口（默认5432）
# - DB_NAME: 数据库名称
# - DB_USER: 数据库用户名
# - PGPASSWORD: 数据库密码
```

**示例 config/.env**：
```ini
DB_HOST=localhost
DB_PORT=5432
DB_NAME=homds
DB_USER=postgres
PGPASSWORD=your_password_here
DATABASE_URL=postgresql+asyncpg://postgres:your_password_here@localhost:5432/homds
OUTPUT_DIR=output
```

#### 3. 数据库初始化（首次运行）

```bash
# 创建highway schema并执行所有脚本（按顺序）
psql -P pager=off -f sql/01_schema/02_create_route_code_mapping.sql
psql -P pager=off -f sql/01_schema/03_create_baseline_edge_node_tables.sql
# ... （更多脚本见 sql/01_schema/README.md）

# 或使用自动化脚本（推荐）
powershell -ExecutionPolicy Bypass -File scripts/powershell/run_all.ps1
```

详细执行顺序说明请参考：[sql/01_schema/README.md](sql/01_schema/README.md)

#### 4. 启动API服务器

```bash
# 方式1：使用Flask开发服务器
python api/app.py

# 方式2：使用Uvicorn（生产环境推荐）
uvicorn api.asgi:app --host 0.0.0.0 --port 5000 --reload
```

API服务将在 http://localhost:5000 启动

#### 5. 启动前端服务器

```bash
# 使用npx启动HTTP服务器
npx http-server web -p 8080 -c-1

# 访问主入口
# 浏览器打开：http://localhost:8080/monitoring/index.html
```

---

### ✅ 验证安装

1. **测试API连接**：访问 http://localhost:5000/api/kpi/batches
2. **测试前端页面**：打开 http://localhost:8080/monitoring/kpi_dashboard.html
3. **检查数据库连接**：
   ```bash
   python test_db_connection.py
   ```

如遇问题，请参考 [常见问题排查](#常见问题排查) 部分。

---

## 🏗️ 系统架构

### 数据库架构

```
┌─────────────────────────────────────────────────────────────┐
│                    PostgreSQL 15 + PostGIS 3.x              │
├─────────────────────────────────────────────────────────────┤
│  ┌───────────────┐  ┌───────────────┐  ┌───────────────┐   │
│  │  zngs schema  │  │  dim schema   │  │highway schema │   │
│  │  (只读保护)    │  │  (只读保护)    │  │  (分析工作区)  │   │
│  ├───────────────┤  ├───────────────┤  ├───────────────┤   │
│  │ 收费站流量数据 │  │ 仿真路网数据   │  │ 基准表 (12表) │   │
│  │ - 入口流量    │  │ - 84门架信息  │  │ 对比表 (3表)  │   │
│  │ - 出口流量    │  │ - 多尺度单元  │  │ 元数据表 (1表)│   │
│  │ (5分钟粒度)   │  │ - 路网拓扑    │  │               │   │
│  └───────────────┘  └───────────────┘  └───────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

### 多尺度分析框架

**空间层级**（4层）:
```
Network层 (全路网)
    ↓
Facility层 (设施单元：服务区/收费站)
    ↓
Node层 (双边门架节点：42对节点)
    ↓
Edge层 (单边门架：84个门架)
```

**时间模式**（4种）:
- `workday` - 工作日
- `weekend` - 周末
- `holiday_free` - 免费节假日
- `holiday_nofree` - 收费节假日

**时间粒度**:
- 小时级（hourly）- 24小时/天，主要分析粒度

---

## ⚡ 核心功能

### Phase 2A - 多尺度基准建立

**功能**: 建立4层级×4模式基准体系

**关键表**:
- `baseline_edge_hourly` - Edge层基准（336k记录）
- `baseline_node_hourly` - Node层基准（168k记录）
- `baseline_facility_hourly` - Facility层基准
- `baseline_network_hourly` - Network层基准（400记录）

**统计指标**:
- P50（中位数）、P85（接近峰值）、P95（极端峰值）
- 流量分位数、速度分位数、V/C比分位数

### Phase 2B - 收费广场基准导入

**功能**: 14批次收费广场出入口流量基准

**关键表**:
- `baseline_tollsquare_entry_hourly` - 入口基准（403k记录）
- `baseline_tollsquare_exit_hourly` - 出口基准（403k记录）

**覆盖范围**:
- 30个收费站
- 14批次历史数据（2024-06-08 至 2025-09-22）

### Phase 2C - OD基准建立

**功能**: Top-500热点OD对基准识别

**关键表**:
- `baseline_od_hourly` - OD基准（2,020k记录）

**关键指标**:
- 覆盖率：20.37%（从4.24%提升）
- Top-500热点OD对
- 14批次完整覆盖

### Phase 3A - 批次对比与异常检测

**功能**: 多批次Z-score标准化对比和4级异常分类

**关键表**:
- `batch_comparison` - 批次对比（550k记录）
- `anomaly_summary` - 异常汇总（23k单元）
- `baseline_metadata` - 批次元数据（14批次）

**核心算法**:
- Z-score标准化（[-10, 10]截断）
- 4级异常分类（Level 0-3）
- 基于异常百分比的单元等级评估

**关键函数**:
```sql
-- 批次对比
SELECT highway.process_batch_comparison(
    reference_batch := '20240608',
    comparison_batch := '20240922'
);

-- 异常汇总
SELECT highway.calculate_anomaly_summary('20240922');
```

---

## 🛠️ 技术栈

### 后端

- **数据库**: PostgreSQL 15 + PostGIS 3.x
- **SQL方言**: PL/pgSQL
- **空间数据**: SRID 4326 (WGS84)

### 前端

- **静态页面**: HTML5 + CSS3 + JavaScript (ES6+)
- **可视化库**: ECharts 5.4
- **架构模式**: 卡片式导航 + 模块化设计

### 开发工具

- **脚本语言**: PowerShell (Windows自动化)
- **Python库**: pandas, geopandas, pyproj, shapely, psycopg2-binary, tomli
- **版本控制**: Git

### 📦 依赖注册表

**宪法要求**：所有新增依赖必须在此注册，说明用途、替代方案、选择理由（见 `.specify/memory/constitution.md` Principle XII）

| 依赖包 | 版本要求 | 用途 | 为何需要 | 替代方案对比 |
|--------|---------|------|----------|-------------|
| **pandas** | Latest | 数据处理与分析 | 高效的DataFrame操作，用于批次数据聚合、统计计算 | ❌ NumPy：缺少DataFrame结构<br>❌ 自实现：需500+行代码 |
| **geopandas** | Latest | 空间数据处理 | 集成Shapely+pandas，处理门架点位、路段几何数据 | ❌ Shapely alone：缺少DataFrame集成<br>❌ PostGIS only：需Python侧空间分析 |
| **pyproj** | Latest | 坐标转换 | WGS84与投影坐标系转换，确保空间数据精度 | ❌ 自实现：椭球体数学复杂，易出错 |
| **shapely** | Latest | 几何对象操作 | 创建Point/LineString/Polygon对象，ST_*操作的Python等价物 | ❌ 自实现：需300+行OGC标准实现 |
| **psycopg2-binary** | Latest | PostgreSQL连接 | Python数据库驱动，执行SQL查询、调用存储过程 | ❌ psycopg3：v0.8.0时不稳定<br>✅ 选择binary：免编译依赖 |
| **tomli** | Latest | TOML配置解析 | 读取config/database.toml配置文件 | ❌ 标准库（Python 3.11+）：项目要求3.8+<br>❌ configparser：不支持TOML格式 |
| **Flask** | 2.x | Web API框架 | 提供RESTful API服务，支持10个前端页面数据查询 | ❌ FastAPI：过于复杂（异步、Pydantic强制）<br>❌ Django：重量级，违反极简原则 |
| **flask-cors** | Latest | CORS跨域支持 | 允许前端(localhost:8080)访问API(localhost:5000) | ❌ 手动设置headers：易出错，Flask-CORS仅20KB |

**前端依赖**（CDN加载，无npm）：
- **Bootstrap 5.3**：UI框架（替代：Tailwind过于冗长，Material-UI太重）
- **Chart.js 3.9.1**：图表库（替代：ECharts/D3.js/Plotly已在v0.6.0弃用，减少75%体积）
- **Font Awesome 6.4**：图标库（替代：Material Icons风格不统一）

**依赖审计记录**（v0.8.0）：
- ✅ **已移除**（v0.7.0清理）：`seaborn`, `bokeh`, `dash`, `streamlit`, `altair`（5个未使用可视化库）
- ✅ **前端统一**（v0.6.0清理）：从4个图表库（ECharts/Chart.js/D3.js/Plotly）整合为Chart.js
- 📊 **当前状态**：6个Python核心依赖 + 2个Web框架 = 8个总依赖（符合极简原则）

**新增依赖流程**：
1. 在此表格添加新行，填写5列信息
2. 在 `requirements.txt` 添加依赖
3. 提交PR时引用此注册表作为justification
4. 代码审查门禁#9自动验证注册表一致性

---

## 📁 目录结构

```
homds/
├── sql/                          # SQL脚本
│   ├── 01_schema/                # Highway Schema创建（02-14编号）
│   │   ├── README.md             # 脚本执行顺序说明
│   │   ├── 02-05_*.sql           # Phase 2A: 多尺度基准
│   │   ├── 06-08_*.sql           # Phase 2B: 收费广场基准
│   │   ├── 09-10_*.sql           # Phase 2C: OD基准
│   │   ├── 11-14_*.sql           # Phase 3A: 批次对比与异常检测
│   │   └── deprecated_v0.5.0/    # 已归档旧版脚本
│   ├── 04_exports/               # 导出工具
│   └── 99_maintenance/           # 维护脚本
│
├── web/                          # 前端页面
│   ├── index.html                # 主入口（v0.6.0卡片式导航）
│   ├── g4202/                    # G4202专项分析（稳定版）
│   ├── monitoring/               # Phase 3A监测系统（最新）
│   ├── baseline/                 # 基准建立历程
│   └── archive/                  # 历史版本归档（v0.5.0）
│
├── docs/                         # 文档
│   ├── 02-数据说明/              # 数据字典和表格说明
│   ├── 03-开发方案/              # 技术方案文档
│   └── 05-执行记录/              # 执行历程和总结
│
├── scripts/                      # 自动化脚本
│   ├── powershell/               # PowerShell脚本
│   └── python/                   # Python工具
│
├── output/                       # 输出目录
│   └── reports/                  # 报告和导出文件
│       ├── archived_v0.5.0/      # 已归档旧版仪表板
│       └── data_desc/            # 数据描述统计CSV
│
├── CLAUDE.md                     # Claude Code项目指南
├── CHANGELOG.md                  # 版本变更日志
├── README.md                     # 本文件
└── VERSION                       # 版本号
```

---

## 💻 开发指南

### 执行完整初始化

详细步骤请参考：[docs/05-执行记录/执行指南.md](docs/05-执行记录/执行指南.md)

### 常用命令

```bash
# 执行SQL脚本
psql -P pager=off -f path/to/script.sql

# 查询基准数据
psql -P pager=off -c "SELECT * FROM highway.baseline_edge_hourly LIMIT 5"

# 导入新批次收费广场基准
psql -P pager=off -c "SELECT highway.import_tollsquare_baseline('20251001', '20251007')"

# 执行批次对比
psql -P pager=off -c "SELECT highway.process_batch_comparison('20240608', '20251001')"

# 计算异常汇总
psql -P pager=off -c "SELECT highway.calculate_anomaly_summary('20251001')"
```

### 数据验证

```sql
-- 检查所有highway表的记录数
SELECT
    table_name,
    (xpath('/row/cnt/text()',
        query_to_xml(format('SELECT COUNT(*) AS cnt FROM highway.%I', table_name),
        false, true, '')))[1]::text::int AS record_count
FROM information_schema.tables
WHERE table_schema = 'highway' AND table_type = 'BASE TABLE'
ORDER BY table_name;

-- 检查批次元数据
SELECT * FROM highway.baseline_metadata ORDER BY batch_id;

-- 检查异常单元（Level 2及以上）
SELECT * FROM highway.anomaly_summary
WHERE anomaly_level >= 2
ORDER BY anomaly_percentage DESC
LIMIT 20;
```

---

## 🎨 前端可视化

### 启动方法

```bash
# 方法1：使用npx（推荐）
npx http-server web -p 8080 -c-1

# 方法2：使用Python
python -m http.server 8080 --directory web

# 访问：http://localhost:8080/index.html
```

### 页面模块

| 模块 | 路径 | 功能 | 状态 |
|------|------|------|------|
| **主入口** | `web/index.html` | 卡片式导航，所有模块入口 | ✅ 稳定 |
| **批次对比与异常检测** | `web/monitoring/phase3_index.html` | 14批次趋势分析，550k+对比记录 | ✅ 最新 |
| **基准建立历程** | `web/baseline/phase2a.html` | Phase 2A多尺度基准成果 | ✅ 稳定 |
| **多尺度评估框架** | `web/baseline/multiscale.html` | 通用多尺度评估框架 | ✅ 稳定 |
| **历史报告归档** | `web/archive/index.html` | v0.5.0历史仪表板（含G4202模拟数据版） | 📦 归档 |

### 可视化特性

- 📊 **ECharts 5.4** 交互式图表
- 🎯 **卡片式导航** 模块化入口
- 📈 **趋势分析** 14批次历史数据对比
- 🔍 **异常检测** 4级异常等级可视化
- 📱 **响应式设计** 自适应各种屏幕尺寸

---

## 📚 文档

### 核心文档

| 文档 | 描述 |
|------|------|
| [CLAUDE.md](CLAUDE.md) | Claude Code项目指南 |
| [sql/01_schema/README.md](sql/01_schema/README.md) | SQL脚本执行顺序说明 |
| [docs/05-执行记录/执行指南.md](docs/05-执行记录/执行指南.md) | 完整执行指南 |

### 开发方案文档

| 文档 | 描述 |
|------|------|
| [Phase2A-多尺度聚合方案.md](docs/03-开发方案/Phase2A-多尺度聚合方案.md) | Phase 2A技术方案 |
| [Phase3-状态监测与异常检测方案.md](docs/03-开发方案/Phase3-状态监测与异常检测方案.md) | Phase 3A技术方案 |

### 执行记录文档

| 文档 | 描述 |
|------|------|
| [Phase2A-执行总结-20251002.md](docs/05-执行记录/Phase2A-执行总结-20251002.md) | Phase 2A执行总结 |
| [Phase3A-Day5-批量处理完成报告.md](docs/05-执行记录/Phase3A-Day5-批量处理完成报告.md) | Phase 3A完成报告 |

### 数据说明文档

| 文档 | 描述 |
|------|------|
| [dim_schema表格总索引.md](docs/02-数据说明/dim_schema表格总索引.md) | dim schema表格说明 |
| [highway_schema数据说明.md](docs/02-数据说明/highway_schema数据说明.md) | highway schema数据字典 |

---

## 📖 版本历史

### v0.6.0 (2025-10-04) - Phase 3A完成

**新增功能**:
- ✅ Phase 2A: 多尺度基准建立（4层级×4模式）
- ✅ Phase 2B: 收费广场基准导入（14批次，806k记录）
- ✅ Phase 2C: OD基准建立（Top-500热点，2M+记录）
- ✅ Phase 3A: 批次对比与异常检测（550k对比记录）
- ✅ 前端重构：卡片式导航，12个页面模块化

**技术改进**:
- 📦 SQL脚本重构：02-14连续编号，清晰执行顺序
- 📦 归档旧版：deprecated_v0.5.0/（8个旧脚本）
- 📦 前端归档：archived_v0.5.0/（5个旧仪表板）
- 📝 文档更新：CLAUDE.md、执行指南.md、README.md

**数据规模**:
- 总记录数：3,508,223 条
- 数据库大小：1.42 GB
- 批次覆盖：14批次（2024-06-08 至 2025-09-22）

### v0.5.0 (2024-10-02) - Stage 5架构

**已归档**: 详见 [v0.5.0发布总结.md](docs/05-执行记录/v0.5.0发布总结.md)

---

## 🔒 数据库安全准则

### ⚠️ 绝对禁止

- 对 `dim` schema 表执行 `TRUNCATE TABLE`（尤其是 `dim.sim_network_edges`, `dim.sim_network_junctions`）
- 对 `dim` schema 表执行 `DROP TABLE`
- 不带 WHERE 子句对生产表执行 `DELETE FROM`

### ✅ 必须遵守

- 数据修改使用事务预览：`BEGIN; ... ROLLBACK;`
- 破坏性操作前先备份
- 在临时表上测试脚本
- 使用只读视图访问 `dim` schema 数据
- 危险脚本使用 `DANGER_` 前缀标记

**警告**: `dim` schema 包含生产仿真路网数据，重新生成成本极高。

---

## 📄 许可证

Proprietary - All Rights Reserved

本项目为专有软件，未经授权不得复制、分发或修改。

---

## 🙋 支持

如需技术支持或报告问题，请联系 HOMDS Development Team。

---

**最后更新**: 2025-10-04
**维护者**: HOMDS Development Team
**版本**: v0.6.0
