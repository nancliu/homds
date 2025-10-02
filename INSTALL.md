# HOMDS 安装指南

**版本**: v0.5.0
**适用平台**: Windows

---

## ⚠️ 常见错误：脚本无法执行

如果您看到以下错误：
```
.\scripts\powershell\init_system.ps1 : The term '.\scripts\powershell\init_system.ps1' is not recognized...
```

**原因**: PowerShell 执行策略限制（Windows 安全特性）

---

## 🔧 解决方案（3 种方法）

### 方法 1: 临时允许（推荐，最安全）

```powershell
# 仅当前 PowerShell 会话生效
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

# 然后执行初始化
.\scripts\powershell\init_system.ps1
```

**特点**:
- ✅ 仅影响当前会话，关闭窗口后恢复
- ✅ 无需管理员权限
- ✅ 最安全

---

### 方法 2: 使用 PowerShell 直接执行

```powershell
# 方式 A: 使用 -File 参数
powershell -ExecutionPolicy Bypass -File .\scripts\powershell\init_system.ps1

# 方式 B: 使用点操作符
. .\scripts\powershell\init_system.ps1
```

**特点**:
- ✅ 一次性执行
- ✅ 无需修改系统设置

---

### 方法 3: 永久允许（需管理员权限）

```powershell
# 以管理员身份运行 PowerShell，然后执行：
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned

# 确认提示时输入 Y
```

**特点**:
- ✅ 一次设置，永久生效
- ⚠️ 需要管理员权限
- ⚠️ 会影响所有 PowerShell 脚本执行

---

## 📋 完整安装步骤

### 步骤 1: 配置 PowerShell 执行策略

选择上面 3 种方法之一。

**推荐使用方法 1**（临时允许）：
```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

### 步骤 2: 配置数据库连接

**方式 A: 环境变量（推荐）**

```powershell
$env:DB_HOST = "localhost"
$env:DB_PORT = "5432"
$env:DB_NAME = "your_database_name"
$env:DB_USER = "your_username"
$env:DB_PASSWORD = "your_password"
```

**方式 B: 配置文件**

创建 `config/database.toml`：
```toml
host = "localhost"
port = 5432
database = "your_database_name"
user = "your_username"
password = "your_password"
```

### 步骤 3: 执行初始化

```powershell
.\scripts\powershell\init_system.ps1
```

**预计时间**: 15-20 秒

### 步骤 4: 验证安装

```powershell
# 检查数据是否已初始化
psql -P pager=off -c "
SELECT
    '门架映射' as 表名, COUNT(*)::TEXT as 数量
FROM highway.gantry_to_edge_mapping
UNION ALL
SELECT '节点基准', COUNT(*)::TEXT FROM highway.baseline_node_aggregated
UNION ALL
SELECT '设施基准', COUNT(*)::TEXT FROM highway.baseline_facility_aggregated
UNION ALL
SELECT '路网基准', COUNT(*)::TEXT FROM highway.baseline_network_aggregated;
"
```

**预期输出**:
```
   表名    | 数量
----------+------
 门架映射 | 54
 节点基准 | 1584
 设施基准 | 1056
 路网基准 | 48
```

### 步骤 5: 访问仪表板

浏览器打开：`web/dashboard.html`

---

## 🚀 替代方案：手动执行 SQL

如果 PowerShell 脚本仍然无法执行，可以手动执行 SQL：

```powershell
# Step 1: 定义函数和表（DDL）
psql -P pager=off -f sql/01_schema/01_create_highway_schema_g4202.sql
psql -P pager=off -f sql/03_analysis/03_01_baseline_analysis.sql
psql -P pager=off -f sql/03_analysis/03_02_node_analysis.sql
psql -P pager=off -f sql/03_analysis/03_03_facility_network_analysis.sql
psql -P pager=off -f sql/03_analysis/03_04_decision_support.sql

# Step 2: 执行数据处理（DML）
psql -P pager=off -c "SELECT highway.run_baseline_analysis_pipeline();"
```

---

## 📚 执行策略详解

### PowerShell 执行策略级别

| 策略 | 说明 | 适用场景 |
|-----|------|---------|
| **Bypass** | 完全无限制 | 临时执行可信脚本 |
| **RemoteSigned** | 本地脚本无限制，远程脚本需签名 | 日常开发 |
| **AllSigned** | 所有脚本需签名 | 企业安全环境 |
| **Restricted** | 不允许任何脚本 | Windows 默认设置 |

### 查看当前策略

```powershell
Get-ExecutionPolicy -List
```

---

## 🔍 故障排查

### 问题 1: `psql: command not found`

**解决**: 添加 PostgreSQL 到 PATH

1. 找到 PostgreSQL bin 目录（如 `C:\Program Files\PostgreSQL\16\bin`）
2. 添加到系统 PATH
3. 重启 PowerShell

**测试**:
```powershell
psql --version
```

---

### 问题 2: 数据库连接失败

**检查配置**:
```powershell
# 验证环境变量
Write-Host "Host: $env:DB_HOST"
Write-Host "Database: $env:DB_NAME"
Write-Host "User: $env:DB_USER"

# 测试连接
psql -h $env:DB_HOST -p $env:DB_PORT -U $env:DB_USER -d $env:DB_NAME -c "SELECT version();"
```

---

### 问题 3: `dim schema does not exist`

**原因**: 仿真路网数据未导入

**检查**:
```sql
-- 查看所有 schema
SELECT schema_name FROM information_schema.schemata;

-- 查看 dim schema 中的表
SELECT tablename FROM pg_tables WHERE schemaname = 'dim';
```

**需要的表**:
- `dim.sim_network_edges`
- `dim.sim_network_junctions`
- `dim.all_gantry_84`
- `dim.dim_holidays`

---

## 📞 获取帮助

如果仍然遇到问题：

1. **查看文档**:
   - [QUICKSTART.md](QUICKSTART.md) - 快速开始
   - [系统启动流程说明](docs/05-执行记录/系统启动流程说明-v0.5.0.md) - 架构设计

2. **检查日志**: 查看 PowerShell 输出的详细错误信息

3. **使用手动方式**: 参考上面的"替代方案：手动执行 SQL"

---

## ✅ 安装成功标志

安装成功后，您应该看到：

1. ✅ 初始化脚本成功完成（无错误）
2. ✅ 数据验证查询返回正确数量
3. ✅ 可以访问 `web/dashboard.html`
4. ✅ 仪表板显示 54 个门架、1,584 条节点记录

---

**祝您使用愉快！**
