# KPI指标适配关系矩阵（基于数据库实际数据）

**数据源**: `highway.batch_kpi_summary`
**验证批次**: 20250922_20250928（最新批次）
**验证日期**: 2025-10-12

---

## 维度与实体统计

| 维度 | 中文名称 | 实体数量 | 记录数 |
|------|----------|----------|--------|
| `gantry` | 门架 | 242 | 477 |
| `tollsquare_on` | 收费广场入口 | 155 | 304 |
| `tollsquare_off` | 收费广场出口 | 151 | 298 |
| `od` | OD对 | 6,120 | 9,844 |

---

## KPI字段数据覆盖率（实际有数据的字段）

### 1. 门架维度 (gantry) - 9个KPI

| KPI字段 | 中文名称 | 数据量 | 覆盖率 | 单位 |
|---------|----------|--------|--------|------|
| `speed_mean` | 平均速度 | 439 | 92.0% | km/h |
| `speed_std` | 速度标准差 | 439 | 92.0% | km/h |
| `free_flow_speed` | 自由流速度 | 433 | 90.8% | km/h |
| `speed_volatility_index` | 速度波动指数 | 439 | 92.0% | - |
| `flow_mean` | 平均流量 | 477 | 100% | veh/h |
| `flow_p85` | 流量P85 | 477 | 100% | veh/h |
| `flow_p95` | 流量P95 | 477 | 100% | veh/h |
| `capacity_utilization` | 容量利用率 | 477 | 100% | % |
| `congestion_hours` | 拥堵时长 | 477 | 100% | h |

**无数据字段**:
- ❌ `speed_p85` - 0条记录
- ❌ `flow_p50` - 0条记录
- ❌ `vc_ratio` - 0条记录
- ❌ `throughput_capacity` - 0条记录
- ❌ `mtt_mean` - 0条记录（OD专属）

---

### 2. OD维度 (od) - 8个KPI

| KPI字段 | 中文名称 | 数据量 | 覆盖率 | 单位 |
|---------|----------|--------|--------|------|
| `mtt_mean` | 平均行程时间 | 9,844 | 100% | 分钟 |
| `mtt_std` | 行程时间标准差 | 9,844 | 100% | 分钟 |
| `tt50` | TT50 | 9,844 | 100% | 分钟 |
| `tt85` | TT85 | 9,844 | 100% | 分钟 |
| `tt95` | TT95 | 9,844 | 100% | 分钟 |
| `flow_mean` | 平均流量 | 9,844 | 100% | veh/h |
| `flow_p85` | 流量P85 | 9,844 | 100% | veh/h |
| `flow_p95` | 流量P95 | 9,844 | 100% | veh/h |
| `capacity_utilization` | 容量利用率 | 9,844 | 100% | % |

**无数据字段**:
- ❌ `mtt_p85` - 0条记录
- ❌ `flow_p50` - 0条记录
- ❌ `speed_mean` - 0条记录（门架专属）

---

### 3. 收费广场入口 (tollsquare_on) - 4个KPI

| KPI字段 | 中文名称 | 数据量 | 覆盖率 | 单位 |
|---------|----------|--------|--------|------|
| `flow_mean` | 平均流量 | 304 | 100% | veh/h |
| `flow_p85` | 流量P85 | 304 | 100% | veh/h |
| `flow_p95` | 流量P95 | 304 | 100% | veh/h |
| `capacity_utilization` | 容量利用率 | 304 | 100% | % |

**无数据字段**:
- ❌ `flow_p50` - 0条记录
- ❌ `speed_mean` - 0条记录
- ❌ `mtt_mean` - 0条记录

---

### 4. 收费广场出口 (tollsquare_off) - 4个KPI

| KPI字段 | 中文名称 | 数据量 | 覆盖率 | 单位 |
|---------|----------|--------|--------|------|
| `flow_mean` | 平均流量 | 298 | 100% | veh/h |
| `flow_p85` | 流量P85 | 298 | 100% | veh/h |
| `flow_p95` | 流量P95 | 298 | 100% | veh/h |
| `capacity_utilization` | 容量利用率 | 298 | 100% | % |

**无数据字段**:
- ❌ `flow_p50` - 0条记录

---

## KPI分类汇总

### 速度类KPI（仅门架）
1. `speed_mean` - 平均速度
2. `speed_std` - 速度标准差
3. `free_flow_speed` - 自由流速度
4. `speed_volatility_index` - 速度波动指数

### 时间类KPI（仅OD）
1. `mtt_mean` - 平均行程时间
2. `mtt_std` - 行程时间标准差
3. `tt50` - TT50
4. `tt85` - TT85
5. `tt95` - TT95

### 流量类KPI（所有维度）
1. `flow_mean` - 平均流量 ✅ 通用
2. `flow_p85` - 流量P85 ✅ 通用
3. `flow_p95` - 流量P95 ✅ 通用

### 容量类KPI（所有维度）
1. `capacity_utilization` - 容量利用率 ✅ 通用
2. `congestion_hours` - 拥堵时长（仅门架）

---

## 前端开发指导

### JavaScript配置对象

```javascript
const KPI_APPLICABILITY = {
    'gantry': [
        // 速度类（4个）
        { value: 'speed_mean', label: '平均速度', unit: 'km/h', category: 'speed' },
        { value: 'speed_std', label: '速度标准差', unit: 'km/h', category: 'speed' },
        { value: 'free_flow_speed', label: '自由流速度', unit: 'km/h', category: 'speed' },
        { value: 'speed_volatility_index', label: '速度波动指数', unit: '-', category: 'speed' },
        // 流量类（3个）
        { value: 'flow_mean', label: '平均流量', unit: 'veh/h', category: 'flow' },
        { value: 'flow_p85', label: '流量P85', unit: 'veh/h', category: 'flow' },
        { value: 'flow_p95', label: '流量P95', unit: 'veh/h', category: 'flow' },
        // 容量类（2个）
        { value: 'capacity_utilization', label: '容量利用率', unit: '%', category: 'capacity' },
        { value: 'congestion_hours', label: '拥堵时长', unit: 'h', category: 'capacity' }
    ],
    'tollsquare_on': [
        // 流量类（3个）
        { value: 'flow_mean', label: '平均流量', unit: 'veh/h', category: 'flow' },
        { value: 'flow_p85', label: '流量P85', unit: 'veh/h', category: 'flow' },
        { value: 'flow_p95', label: '流量P95', unit: 'veh/h', category: 'flow' },
        // 容量类（1个）
        { value: 'capacity_utilization', label: '容量利用率', unit: '%', category: 'capacity' }
    ],
    'tollsquare_off': [
        // 流量类（3个）
        { value: 'flow_mean', label: '平均流量', unit: 'veh/h', category: 'flow' },
        { value: 'flow_p85', label: '流量P85', unit: 'veh/h', category: 'flow' },
        { value: 'flow_p95', label: '流量P95', unit: 'veh/h', category: 'flow' },
        // 容量类（1个）
        { value: 'capacity_utilization', label: '容量利用率', unit: '%', category: 'capacity' }
    ],
    'od': [
        // 时间类（5个）
        { value: 'mtt_mean', label: '平均行程时间', unit: 'min', category: 'time' },
        { value: 'mtt_std', label: '行程时间标准差', unit: 'min', category: 'time' },
        { value: 'tt50', label: 'TT50', unit: 'min', category: 'time' },
        { value: 'tt85', label: 'TT85', unit: 'min', category: 'time' },
        { value: 'tt95', label: 'TT95', unit: 'min', category: 'time' },
        // 流量类（3个）
        { value: 'flow_mean', label: '平均流量', unit: 'veh/h', category: 'flow' },
        { value: 'flow_p85', label: '流量P85', unit: 'veh/h', category: 'flow' },
        { value: 'flow_p95', label: '流量P95', unit: 'veh/h', category: 'flow' },
        // 容量类（1个）
        { value: 'capacity_utilization', label: '容量利用率', unit: '%', category: 'capacity' }
    ]
};
```

---

## 关键发现与注意事项

### ✅ 确认有数据的字段
- 门架：9个KPI（速度×4、流量×3、容量×2）
- OD对：9个KPI（时间×5、流量×3、容量×1）
- 收费广场入口/出口：各4个KPI（流量×3、容量×1）

### ❌ 确认无数据的字段（不应在前端显示）
- `flow_p50` - 所有维度都无数据
- `speed_p85` - 门架维度无数据
- `mtt_p85` - OD维度无数据
- `vc_ratio` - 门架维度无数据
- `throughput_capacity` - 门架维度无数据

### 🔄 通用KPI（跨维度）
以下3个流量KPI和1个容量KPI在所有4个维度都有数据：
1. `flow_mean` - 平均流量
2. `flow_p85` - 流量P85
3. `flow_p95` - 流量P95
4. `capacity_utilization` - 容量利用率

### ⚠️ 维度专属KPI
- **门架专属**：速度类全部4个KPI + `congestion_hours`
- **OD专属**：时间类全部5个KPI

---

## 更新历史

| 版本 | 日期 | 说明 |
|------|------|------|
| v1.0 | 2025-10-12 | 基于数据库实际数据创建，验证批次20250922_20250928 |

---

**验证SQL**:
```sql
-- 查看各维度KPI数据覆盖率
SELECT dimension,
       COUNT(*) as total_records,
       COUNT(speed_mean) as speed_mean_cnt,
       COUNT(mtt_mean) as mtt_mean_cnt,
       COUNT(flow_mean) as flow_mean_cnt
FROM highway.batch_kpi_summary
WHERE batch_id = (SELECT MAX(batch_id) FROM highway.batch_kpi_summary)
GROUP BY dimension;
```
