# HOMDS（高速公路运营管理决策支持系统）

- 基于前四阶段数据的第五阶段独立项目脚手架
- 使用 PowerShell + psql 执行SQL
- 输出位于 output/

## 版本

- **当前版本：v0.5.0** (2025-10-02)
  - **整合与规范化**: SQL模块统一，消除技术债务
  - **前端统一**: 新增统一仪表板入口 `web/dashboard.html`（集成 G4202 + 多尺度评估 + 文档中心）
  - **SQL重组**: 旧版通用模块迁移至 `sql/legacy/`，G4202模块规范化命名
  - **API完善**: 已连接真实数据库（替代静态JSON）
  - **文档完善**: 新增 v0.5.0 开发规划、Legacy SQL 说明

- v0.4.0 (2025-10-01) - G4202系统开发完成
  - 新增：G4202专项系统（API + 前端 + 测试）
  - 新增：多尺度评估静态页面
  - 新增：数据描述统计脚本
  - 测试：100%通过率（11项测试）

## 快速开始

### 系统初始化（首次部署）

**方式 A: 使用批处理脚本（推荐，无需配置 PowerShell）**

```cmd
# 双击或在命令提示符中运行
init.bat
```

**方式 B: 使用 PowerShell 脚本**

```powershell
# 先允许执行脚本
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

# 然后执行初始化
.\scripts\powershell\init_system.ps1
```

**执行内容**:
1. ✅ 创建 highway schema 和核心表
2. ✅ 定义所有分析函数（基准分析、节点分析、设施路网分析、决策支持）
3. ✅ 执行数据处理（54个门架映射 + 2,688条基准记录生成）

**预计时间**: 15-20 秒

### 访问仪表板

#### 统一入口（推荐）
打开 `web/dashboard.html` - 集成所有仪表板：
- 📊 系统概览：功能介绍、数据规模、技术栈
- 🚗 G4202 专项：交互式数据分析系统（ECharts可视化）
- 📈 多尺度评估：节点/设施/路网三级视图
- 📖 文档中心：所有项目文档导航

#### 独立访问
- G4202 系统：`web/index.html`
- 多尺度评估：`output/reports/multiscale_evaluation_dashboard.html`

### 日常数据更新

```bash
# 重新处理基准数据（无需重新执行 SQL 脚本）
psql -P pager=off -c "SELECT highway.run_baseline_analysis_pipeline();"
```

### 重要说明

**为什么需要两步初始化？**

HOMDS 采用**函数式架构**：
- **Step 1**: SQL 脚本定义函数（`CREATE OR REPLACE FUNCTION`），而非执行数据处理
- **Step 2**: 调用函数执行实际数据处理（`SELECT highway.函数名()`）

详细说明请参考：[系统启动流程说明](docs/05-执行记录/系统启动流程说明-v0.5.0.md)
