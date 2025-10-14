# HOMDS Constitution (高速公路运营管理决策支持系统)

## Core Principles

### I. SQL-First Development (SQL优先开发)
- 所有数据处理逻辑优先在PostgreSQL/PostGIS中实现
- 复杂计算使用SQL函数和存储过程，而非应用层代码
- 充分利用PostgreSQL的性能优化能力（索引、分区、聚合）
- 原则：数据在哪里，计算就在哪里

### II. SOLID Principles (单一职责原则)
- 代码的可读性和可维护性优先于过度优化
- 所有新功能必须遵循单一职责原则（SOLID）
- 每个函数/类/模块只做一件事，并做好
- 避免"上帝类"和"上帝函数"

### III. Test-First (NON-NEGOTIABLE) (测试优先 - 不可协商)
- API测试通过率 = 100%
- 单测覆盖率 ≥ 80%
- 关键路径必须有E2E测试覆盖
- 测试先写，功能后实现 (TDD)

### IV. Version Control & Deprecation (版本控制与废弃管理)
- v0.8.0是当前开发版本
- 之前的版本（v0.5.0, v0.6.0, v0.7.0中间版本）已归档，不影响v0.8.0开发
- 废弃脚本移至 `sql/01_schema/deprecated_*/` 目录
- 归档文档移至 `docs/05-执行记录/archived_*/` 目录

### V. Dependency Minimization (依赖最小化)
- 避免引入更多的第三方依赖
- 引入新的库要明确必要性，在README中说明
- 优先使用Python标准库和PostgreSQL内置功能
- 技术栈：PostgreSQL/PostGIS, Python (pandas/geopandas/psycopg2), Flask, Bootstrap/Chart.js

### VI. Maintainability Contract (可维护性契约)
- **半年后我自己读，能否5分钟读懂逻辑**
- 代码必须有清晰的注释和文档
- 函数名、变量名必须见名知意
- 复杂逻辑必须有详细的注释说明
- SQL脚本必须有完整的header说明（功能、依赖、作者、日期）

### VII. Configuration & Secret Management (配置与密钥管理)
- `.env` 与 `.env.example` 键名 100% 对齐
- 所有配置项必须支持环境变量注入
- **换一台电脑能否2分钟跑起来**
- 数据库连接、API密钥等敏感信息不得硬编码
- 配置文件必须有完整的注释说明

### VIII. Spatial Index Enforcement (空间索引强制)
- 所有空间查询必须使用索引（GiST索引）
- 执行前必须 EXPLAIN 验证查询计划
- **若走 Seq Scan 即违宪**（除非表小于1000行）
- 空间查询必须使用 ST_DWithin, ST_Intersects 等索引友好函数

## Performance Standards (性能基准)

### Database Performance (数据库性能)
- **空间索引强制 EXPLAIN**：所有空间查询必须 EXPLAIN，若走 Seq Scan 即违宪
- 批次分析查询响应时间 < 5秒（highway schema）
- API查询响应时间 < 2秒（单批次查询）
- 前端图表渲染时间 < 1秒（1000数据点以内）

### Data Quality Gates (数据质量门槛)
- 数据质量评分 ≥ 80分（batch_quality_summary）
- 速度数据覆盖率 ≥ 95%（baseline层）
- 批次有效记录率 ≥ 90%

## Security & Data Protection (安全与数据保护)

### Database Safety Protocol (数据库安全协议)
**严重警告**：dim schema 包含生产仿真路网数据，重新生成成本极高。

#### 绝对禁止
- 对 dim schema 表执行 `TRUNCATE TABLE`（尤其是 dim.sim_network_edges, dim.sim_network_junctions）
- 对 dim schema 表执行 `DROP TABLE`
- 不带 WHERE 子句对生产表执行 `DELETE FROM`

#### 必须遵守
- 数据修改使用事务预览：`BEGIN; ... ROLLBACK;`
- 破坏性操作前先备份
- 在临时表上测试脚本
- 使用只读视图访问 dim schema 数据
- 危险脚本使用 `DANGER_` 前缀标记

#### 受保护的核心表
- dim.sim_network_edges
- dim.sim_network_junctions
- dim.sim_network_lanes
- dim.sim_network_connections
- dim.static_to_sim_edges
- dim.network_facilities
- dim.network_multilevel_nodes
- baseline schema 全部表（只读；由数据团队维护）
- zngs schema 全部表（只读；受保护）

## Development Workflow (开发流程)

### SQL Script Execution (SQL脚本执行)
- **重要**：始终使用 `psql -P pager=off` 避免分页问题
- 脚本执行前必须检查依赖表是否存在
- 使用 `CREATE TABLE IF NOT EXISTS` 和 `CREATE INDEX IF NOT EXISTS`
- 脚本必须包含进度提示（RAISE NOTICE）

### API Development (API开发)
- RESTful设计原则
- 统一错误处理和响应格式
- API端点必须有完整的文档注释
- 支持CORS跨域请求

### Frontend Development (前端开发)
- 响应式设计（支持移动端）
- 统一组件化（filter-panel.js, batch-selector.js等）
- 异步数据加载，避免阻塞UI
- 图表必须支持交互（悬停提示、缩放、导出）

## Quality Gates (质量门槛)

### Before Merge (合并前检查)
- [ ] 所有API测试通过（100%）
- [ ] 单元测试覆盖率 ≥ 80%
- [ ] 代码review通过（至少1人）
- [ ] 文档更新（CLAUDE.md, README.md）
- [ ] CHANGELOG.md 更新版本记录

### Before Deploy (部署前检查)
- [ ] 数据库迁移脚本测试通过
- [ ] 性能测试通过（响应时间达标）
- [ ] 安全扫描通过（无SQL注入、XSS等）
- [ ] 配置文件检查（.env.example完整）

## Governance (治理规则)

- 本宪章优先于所有其他开发实践
- 修改宪章需要文档说明、审批和迁移计划
- 所有PR必须验证宪章合规性
- 复杂度必须有充分理由
- 违宪代码不得合并

**Version**: v0.8.0 | **Ratified**: 2025-10-13 | **Last Amended**: 2025-10-14
