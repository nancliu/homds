-- ============================================================================
-- TRUNCATE加速技巧说明
-- ============================================================================
-- 文件: TRUNCATE_OPTIMIZATION.md
-- 问题: TRUNCATE baseline.baseflow_pattern_gantry 很慢
-- ============================================================================

## 问题诊断

### 当前情况
- 表大小: 576KB (几乎为空)
- 行数: 0
- 索引: 2个 (主键 + batch_id索引)
- 无外键、无触发器

### TRUNCATE慢的可能原因

1. **表锁等待**: 其他会话持有表锁（最常见）
2. **事务未提交**: 之前的操作未COMMIT
3. **系统资源**: I/O或CPU繁忙

---

## 解决方案

### 方案1: 检查并终止锁定会话（最快）⭐⭐⭐

```sql
-- 1. 查看锁定baseline表的会话
SELECT
    pid,
    usename,
    application_name,
    state,
    query_start,
    state_change,
    wait_event_type,
    wait_event,
    query
FROM pg_stat_activity
WHERE pid IN (
    SELECT pid FROM pg_locks
    WHERE relation = 'baseline.baseflow_pattern_gantry'::regclass
)
AND pid != pg_backend_pid();  -- 排除当前会话

-- 2. 如果发现阻塞会话，终止它
-- 警告：仅在确认安全的情况下执行
SELECT pg_terminate_backend(pid)
FROM pg_stat_activity
WHERE pid IN (
    SELECT pid FROM pg_locks
    WHERE relation = 'baseline.baseflow_pattern_gantry'::regclass
)
AND pid != pg_backend_pid()
AND state = 'idle in transaction'  -- 仅终止空闲事务
LIMIT 1;

-- 3. 然后再执行TRUNCATE
TRUNCATE TABLE baseline.baseflow_pattern_gantry;
```

### 方案2: 使用DELETE替代TRUNCATE（安全）⭐⭐⭐⭐

```sql
-- DELETE不需要ACCESS EXCLUSIVE锁，可以立即执行
DELETE FROM baseline.baseflow_pattern_gantry;

-- 之后可选：VACUUM回收空间
VACUUM FULL baseline.baseflow_pattern_gantry;
```

### 方案3: 使用DROP+CREATE（彻底）⭐⭐⭐⭐⭐

**优势**: 最快，且可以顺便修复表结构

```sql
-- 1. 备份（如需要）
CREATE TABLE baseline.baseflow_pattern_gantry_backup AS
SELECT * FROM baseline.baseflow_pattern_gantry;

-- 2. DROP表（会自动删除索引）
DROP TABLE baseline.baseflow_pattern_gantry CASCADE;

-- 3. 重建表（参见 17c_regenerate_clean_batches_fast.sql）
CREATE TABLE baseline.baseflow_pattern_gantry (
    gantry_id VARCHAR(20) NOT NULL,
    pattern_type VARCHAR(20) NOT NULL,
    hour INT NOT NULL,
    batch_id VARCHAR(20) NOT NULL,
    -- ... 其他字段
    PRIMARY KEY (gantry_id, pattern_type, hour, batch_id)
);

-- 4. 重建索引
CREATE INDEX idx_gantry_batch ON baseline.baseflow_pattern_gantry(batch_id);
```

### 方案4: 设置超时后使用DELETE（自动降级）⭐⭐⭐

```sql
-- 设置5秒超时
SET lock_timeout = '5s';

-- 尝试TRUNCATE
BEGIN;
TRUNCATE TABLE baseline.baseflow_pattern_gantry;
COMMIT;

-- 如果超时，自动使用DELETE
EXCEPTION
    WHEN lock_not_available THEN
        ROLLBACK;
        DELETE FROM baseline.baseflow_pattern_gantry;
END;

-- 重置超时
RESET lock_timeout;
```

---

## 推荐执行顺序

### 快速诊断
```bash
# 1. 检查是否有锁
psql -P pager=off -c "SELECT COUNT(*) as lock_count FROM pg_locks WHERE relation = 'baseline.baseflow_pattern_gantry'::regclass;"

# 2. 如果有锁，查看锁定会话
psql -P pager=off -c "SELECT pid, usename, state, query FROM pg_stat_activity WHERE pid IN (SELECT pid FROM pg_locks WHERE relation = 'baseline.baseflow_pattern_gantry'::regclass) AND pid != pg_backend_pid();"
```

### 快速解决
```bash
# 方案A: 如果表为空或数据不重要，直接用DELETE
psql -P pager=off -c "DELETE FROM baseline.baseflow_pattern_gantry;"

# 方案B: 如果需要最快速度，使用17c_fast脚本
psql -P pager=off -f sql/speed_data_upgrade/01_schema/17c_regenerate_clean_batches_fast.sql
```

---

## 性能对比

| 方法 | 速度 | 是否需要锁 | 空间回收 | 风险 |
|-----|------|----------|---------|------|
| TRUNCATE | ⭐⭐⭐⭐⭐ | ACCESS EXCLUSIVE | 立即 | 可能等锁 |
| DELETE | ⭐⭐⭐ | ROW EXCLUSIVE | 需VACUUM | 安全 |
| DROP+CREATE | ⭐⭐⭐⭐⭐ | ACCESS EXCLUSIVE | 立即 | 需重建结构 |

---

## 已集成解决方案

**17c_regenerate_clean_batches_fast.sql** 已包含优化：

```sql
-- 尝试DROP，如果失败自动降级为DELETE
BEGIN
    DROP TABLE baseline.baseflow_pattern_gantry CASCADE;
    -- 重建表...
EXCEPTION
    WHEN OTHERS THEN
        DELETE FROM baseline.baseflow_pattern_gantry;
END;
```

---

## 临时解决方案（最简单）

如果只想快速继续执行，直接改用DELETE：

```bash
# 1. 手动删除数据
psql -P pager=off -c "DELETE FROM baseline.baseflow_pattern_gantry;"

# 2. 然后继续执行17c脚本的剩余部分
# 或直接用17c_fast.sql（已包含DELETE降级逻辑）
```

---

**建议**: 使用 `17c_regenerate_clean_batches_fast.sql` 替代原版，自动处理锁问题！
