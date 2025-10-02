# HOMDS 快速开始指南

**版本**: v0.5.0
**最后更新**: 2025-10-02

---

## ⚡ 5 分钟快速开始

### 前提条件

✅ PostgreSQL 16+ 已安装并配置环境变量
✅ 数据库中已存在 `dim` schema（包含仿真路网数据）

### 步骤 1: 配置数据库连接

**方式 A: 使用环境变量（推荐）**

```powershell
# Windows PowerShell
$env:DB_HOST = "localhost"
$env:DB_PORT = "5432"
$env:DB_NAME = "your_database"
$env:DB_USER = "your_username"
$env:DB_PASSWORD = "your_password"
```

**方式 B: 创建配置文件**

创建 `config/database.toml`:

```toml
host = "localhost"
port = 5432
database = "your_database"
user = "your_username"
password = "your_password"
```

### 步骤 2: 一键初始化系统

**方式 A: 使用批处理脚本（推荐）**

```cmd
# 双击 init.bat 或在命令提示符中运行
init.bat
```

**方式 B: 使用 PowerShell 脚本**

```powershell
# 先允许执行脚本
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

# 然后执行初始化
.\scripts\powershell\init_system.ps1
```

**预期输出**:
```
╔═══════════════════════════════════════════════════════════╗
║                                                           ║
║   🛣️  HOMDS 系统初始化                                    ║
║   高速公路运营管理决策支持系统                            ║
║                                                           ║
╚═══════════════════════════════════════════════════════════╝

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  步骤 1/2 - 执行 SQL 脚本（定义函数和表结构）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  ✅ SQL 脚本执行完成（函数和表已定义）

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  步骤 2/2 - 执行数据处理（调用核心函数）
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  ✅ 数据处理完成（耗时: 12.34 秒）

  处理结果:
  G4202 基准分析流程完成：
    1. G4202 门架映射完成：54/54 成功匹配（100.0%）
    2. 成功聚合 1584 条节点级基准流量记录
    3. 成功聚合 1056 条设施级基准流量记录
    4. 成功聚合 48 条路网级基准流量记录

╔═══════════════════════════════════════════════════════════╗
║                                                           ║
║   ✅ HOMDS 系统初始化完成！                               ║
║                                                           ║
╚═══════════════════════════════════════════════════════════╝
```

### 步骤 3: 访问仪表板

打开浏览器，访问：

```
web/dashboard.html
```

---

## 🔧 故障排查

### 问题 1: `psql_exec.ps1 not recognized`

**原因**: PowerShell 执行策略限制

**解决**:
```powershell
# 临时允许执行脚本（当前会话）
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

# 或者永久允许（需要管理员权限）
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

---

### 问题 2: `psql: command not found`

**原因**: PostgreSQL 未添加到系统 PATH

**解决**:
1. 找到 PostgreSQL 安装目录（如 `C:\Program Files\PostgreSQL\16\bin`）
2. 添加到系统 PATH 环境变量
3. 重启 PowerShell

---

### 问题 3: 数据库连接失败

**原因**: 数据库配置不正确

**解决**:
1. 检查环境变量是否正确设置：
   ```powershell
   Write-Host "Host: $env:DB_HOST"
   Write-Host "Port: $env:DB_PORT"
   Write-Host "Database: $env:DB_NAME"
   Write-Host "User: $env:DB_USER"
   ```

2. 测试数据库连接：
   ```powershell
   psql -h $env:DB_HOST -p $env:DB_PORT -U $env:DB_USER -d $env:DB_NAME -c "SELECT version();"
   ```

---

### 问题 4: `dim schema does not exist`

**原因**: 仿真路网基础数据未导入

**解决**: 确保数据库中存在以下表：
- `dim.sim_network_edges`
- `dim.sim_network_junctions`
- `dim.all_gantry_84`
- `dim.dim_holidays`

检查命令：
```sql
SELECT schemaname, tablename
FROM pg_tables
WHERE schemaname = 'dim'
ORDER BY tablename;
```

---

## 📚 下一步

### 日常数据更新

```powershell
# 重新处理基准数据（无需重新执行 SQL 脚本）
psql -P pager=off -c "SELECT highway.run_baseline_analysis_pipeline();"
```

### 查看系统状态

```sql
-- 检查数据量
SELECT
    '门架映射' as 表名, COUNT(*)::TEXT as 数量
FROM highway.gantry_to_edge_mapping
UNION ALL
SELECT '节点基准', COUNT(*)::TEXT FROM highway.baseline_node_aggregated
UNION ALL
SELECT '设施基准', COUNT(*)::TEXT FROM highway.baseline_facility_aggregated
UNION ALL
SELECT '路网基准', COUNT(*)::TEXT FROM highway.baseline_network_aggregated;
```

**预期结果**:
```
   表名    | 数量
----------+------
 门架映射 | 54
 节点基准 | 1584
 设施基准 | 1056
 路网基准 | 48
```

### 查看更多文档

- [系统启动流程说明](docs/05-执行记录/系统启动流程说明-v0.5.0.md) - 详细架构设计
- [G4202 快速开始指南](docs/05-执行记录/G4202系统快速开始指南.md) - G4202 专项文档
- [v0.5.0 发布总结](docs/05-执行记录/v0.5.0发布总结.md) - 版本变更说明

---

## 🎯 常用命令参考

```powershell
# 完整初始化（首次部署）
.\scripts\powershell\init_system.ps1

# 仅定义函数（跳过数据处理）
.\scripts\powershell\init_system.ps1 -SkipDataProcessing

# 数据更新
psql -P pager=off -c "SELECT highway.run_baseline_analysis_pipeline();"

# 查看函数列表
psql -P pager=off -c "
SELECT proname AS 函数名
FROM pg_proc p
JOIN pg_namespace n ON p.pronamespace = n.oid
WHERE n.nspname = 'highway'
ORDER BY proname;
"

# 完全重置（危险！）
psql -P pager=off -c "DROP SCHEMA IF EXISTS highway CASCADE;"
.\scripts\powershell\init_system.ps1
```

---

**需要帮助？** 请参考 [README.md](README.md) 或查看 [docs/](docs/) 目录中的详细文档。
