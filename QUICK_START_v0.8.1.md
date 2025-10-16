# HOMDS v0.8.1 快速启动指南

**版本**: v0.8.1 (KPI Baseline Correction)
**更新日期**: 2025-10-16

## 快速启动（推荐方式）

### 方法1: 使用start_api.py脚本（推荐）

```bash
# 1. 激活conda环境
conda activate homds

# 2. 启动API服务器
python start_api.py

# 3. 在另一个终端启动前端服务器
npx http-server web/ -p 8080 -c-1

# 4. 访问系统
# http://localhost:8080/monitoring/index.html
```

### 方法2: 使用Python模块方式

```bash
# 1. 激活conda环境
conda activate homds

# 2. 设置PYTHONPATH并启动API
$env:PYTHONPATH="D:\projects\homds"
python -m api.app

# 3. 在另一个终端启动前端服务器
npx http-server web/ -p 8080 -c-1
```

### 方法3: 使用Flask命令（开发模式）

```bash
# 1. 激活conda环境
conda activate homds

# 2. 设置环境变量
$env:FLASK_APP="start_api.py"
$env:FLASK_ENV="development"

# 3. 启动Flask
flask run --host=0.0.0.0 --port=5000

# 4. 在另一个终端启动前端服务器
npx http-server web/ -p 8080 -c-1
```

## 验证服务状态

### 检查API健康状态

```bash
# PowerShell
curl http://localhost:5000/health

# 或使用浏览器访问
# http://localhost:5000/health

# 预期响应:
# {
#   "status": "healthy",
#   "service": "G4202 HOMDS API",
#   "version": "1.0.0"
# }
```

### 测试KPI基线端点（v0.8.1新增）

```bash
# 测试门架维度flow_mean的基线
curl "http://localhost:5000/api/kpi/trend?dimension=gantry&pattern_type=workday&kpi_name=flow_mean"

# 测试capacity_utilization的理想基线
curl "http://localhost:5000/api/kpi/trend?dimension=gantry&pattern_type=workday&kpi_name=capacity_utilization"

# 预期响应包含新字段:
# {
#   "baseline": {
#     "baseline_mean": 350.5 | null,
#     "baseline_type": "historical_mean" | "ideal_value" | "no_baseline",
#     "data_available": true | false,
#     "batch_count": 16,
#     ...
#   }
# }
```

## 访问前端系统

### 系统导航页面
- **主入口**: http://localhost:8080/monitoring/index.html
- 包含10个专题页面的导航卡片

### 主要功能页面

1. **KPI总览** - http://localhost:8080/monitoring/kpi_dashboard.html
   - 4个维度×4个模式×24小时KPI展示
   - 支持批次对比

2. **KPI趋势分析** (✨ v0.8.1增强)
   - URL: http://localhost:8080/monitoring/kpi_trend.html
   - **新功能**:
     - ✅ 修复零基线bug（不再显示误导性的0值）
     - ✅ 支持三种基线策略（历史均值/理想值/无基线）
     - ✅ KPI-维度兼容性验证
     - ⚠️ 视觉样式增强待完成（绿色理想基线 vs 灰色历史基线）

3. **批次对比分析** - http://localhost:8080/monitoring/kpi_comparison.html
   - 选择两个批次进行对比

4. **周模式分析** - http://localhost:8080/monitoring/weekly_pattern.html
   - 工作日/周末/节假日模式对比

5. **数据质量监测** - http://localhost:8080/monitoring/data_quality.html
   - 批次数据质量评分

6. **风险评估** - http://localhost:8080/monitoring/risk_assessment.html
   - 异常批次识别

## 故障排查

### 问题1: API启动失败 - "ImportError: attempted relative import"

**原因**: PYTHONPATH未设置或Python模块路径问题

**解决方案**:
```bash
# 使用start_api.py脚本（已自动处理路径）
python start_api.py

# 或手动设置PYTHONPATH
$env:PYTHONPATH="D:\projects\homds"
python -m api.app
```

### 问题2: 数据库连接失败

**检查**:
```bash
# 1. 确认PostgreSQL服务运行
# 2. 检查环境变量DATABASE_URL
echo $env:DATABASE_URL

# 3. 手动测试连接
python -c "from api.database import get_db; print(get_db())"
```

**配置**:
- 数据库连接配置在`.env`文件或环境变量`DATABASE_URL`
- 格式: `postgresql://user:password@host:port/database`

### 问题3: 前端页面404错误

**检查**:
1. 确认http-server运行在8080端口
2. 确认访问URL包含`/monitoring/`路径
3. 检查浏览器控制台是否有CORS错误

**解决**:
```bash
# 重新启动http-server
npx http-server web/ -p 8080 -c-1

# 注意: 必须使用http-server，不能直接打开HTML文件（CORS限制）
```

### 问题4: KPI趋势图显示零基线（v0.8.1已修复）

**检查**:
1. 确认API版本包含v0.8.1更新
   ```bash
   curl http://localhost:5000/api/kpi/trend?dimension=gantry&pattern_type=workday&kpi_name=flow_mean | grep baseline_type
   ```

2. 检查响应是否包含新字段:
   - `baseline_type`
   - `data_available`
   - `batch_count`

3. 如果仍显示0：
   - 检查数据库`highway.historical_baseline`表是否有数据
   - 检查`highway.batch_kpi_summary`表作为回退数据源

## 运行测试

### 运行KPI基线测试（v0.8.1）

```bash
# 激活环境
conda activate homds

# 运行基线服务单元测试
python -m pytest tests/test_baseline_service.py -v

# 预期结果: 11/11 tests passing (100%)
```

### 运行所有API测试

```bash
# 运行所有测试
python -m pytest tests/ -v

# 运行测试并查看覆盖率
python -m pytest tests/ --cov=api --cov-report=html

# 查看覆盖率报告
start htmlcov/index.html
```

## 开发模式 vs 生产模式

### 开发模式（当前）

- **API**: `python start_api.py` (debug=True, 热重载)
- **前端**: `npx http-server` (简单HTTP服务)
- **端口**: API:5000, 前端:8080

### 生产模式（推荐配置）

```bash
# 使用Uvicorn启动API (性能更好)
uvicorn api.asgi:app --host 0.0.0.0 --port 5000 --workers 4

# 使用Nginx代理前端（生产环境）
# 配置Nginx反向代理到API和静态文件服务
```

## v0.8.1 新功能验证清单

- [ ] API健康检查通过 (`/health`)
- [ ] KPI趋势端点返回新字段 (`baseline_type`, `data_available`)
- [ ] 无历史数据时返回NULL而非0 (`baseline_mean: null`)
- [ ] capacity_utilization显示85%理想基线
- [ ] 无效KPI-维度组合被拒绝（如gantry+mtt_mean）
- [ ] 11个单元测试全部通过
- [ ] 前端KPI趋势页面加载正常
- [ ] 前端正确处理NULL基线（不显示零线）

## 相关文档

- **实施报告**: [docs/05-执行记录/KPI_Baseline_Correction_Implementation_Report.md](docs/05-执行记录/KPI_Baseline_Correction_Implementation_Report.md)
- **功能规范**: [specs/005-docs-04-kpi/spec.md](specs/005-docs-04-kpi/spec.md)
- **CLAUDE.md更新**: 搜索"KPI基线策略配置"章节
- **API文档**: [docs/API集成完成报告.md](docs/API集成完成报告.md)

## 支持

如遇问题：
1. 查看API日志输出（结构化JSON日志）
2. 检查浏览器控制台（Network标签）
3. 运行测试验证系统状态
4. 查阅相关文档

---

**最后更新**: 2025-10-16
**适用版本**: HOMDS v0.8.1 (KPI Baseline Correction)
