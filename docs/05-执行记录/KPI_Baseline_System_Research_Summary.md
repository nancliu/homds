# KPI Baseline Correction System - Research Summary

**Quick Reference Guide**
**Date**: 2025-10-15

---

## 5 Key Decisions at a Glance

### 1. Null Handling in REST APIs → **Explicit Null + Status Flag**

**What to do**:
```json
{
  "baseline": {
    "has_baseline": false,
    "baseline_mean": null,
    "reason": "insufficient_data",
    "message": "需要至少6个批次数据"
  }
}
```

**Why**: Consistent API structure + clear programmatic handling + user-friendly messages

**Action**: Update `api/services/baseline_service.py` to return this structure

---

### 2. Baseline Calculation Strategy → **Dictionary-Based Functions**

**What to do**:
```python
BASELINE_STRATEGIES = {
    'historical_average': calculate_historical_average,
    'ideal_value': calculate_ideal_value,
    'none': no_baseline
}

baseline = BASELINE_STRATEGIES[strategy_name](entity_id, dimension, ...)
```

**Why**: 1000x faster than classes, simpler to test, Python-idiomatic

**Action**: Refactor `fetch_baseline_stats()` to use strategy registry

---

### 3. Chart.js Null Handling → **Conditional Series Rendering**

**What to do**:
```javascript
// Omit baseline datasets when has_baseline: false
if (baseline.has_baseline) {
    datasets.push(baselineMeanLine);
    datasets.push(thresholdLines);
}
showWarning(baseline.message);
```

**Why**: Clean UX, no confusing empty legends, shows warning message

**Action**: Update `web/js/chart-utils.js` baseline rendering logic

---

### 4. KPI Matrix Storage → **Keep in Code (No Change)**

**What to do**:
```python
# api/utils/kpi_matrix.py (KEEP AS-IS)
KPI_DIMENSION_MATRIX = {
    'gantry': ['speed_mean', 'flow_p85', ...],
    'od': ['mtt_mean', 'flow_mean', ...]
}
```

**Why**: 10ms+ faster than database, atomic deployment, Git-tracked changes

**Action**: None (current implementation is optimal)

---

### 5. Data Validation → **Hybrid (Database + Application)**

**What to do**:
```sql
-- Database layer (data integrity)
ALTER TABLE highway.batch_kpi_summary
    ADD CONSTRAINT chk_speed_range
        CHECK (speed_mean IS NULL OR (speed_mean >= 10 AND speed_mean <= 150));
```

```python
# Application layer (user feedback)
class KPIValidator:
    RULES = {
        'speed_mean': {'min': 10.0, 'max': 150.0, 'message': '速度必须在10-150 km/h之间'}
    }
```

**Why**: Defense in depth - DB prevents bad data, app provides friendly errors

**Action**:
1. Add CHECK constraints to `highway.batch_kpi_summary`
2. Create `api/utils/validators.py` module

---

## Priority Implementation Order

### 🔴 High Priority (This Sprint)
1. **Null Handling** - Affects all API endpoints, breaks frontend contracts
2. **Data Validation** - Protects data integrity, prevents bad inserts

### 🟡 Medium Priority (Next Sprint)
3. **Strategy Pattern** - Improves maintainability, enables future baseline methods

### 🟢 Low Priority (Future)
4. **Chart.js Updates** - Frontend polish, better UX for edge cases

### ⚪ No Action Needed
5. **Matrix Storage** - Already optimal

---

## Quick Start Code Snippets

### Update Baseline Service (High Priority)

```python
# api/services/baseline_service.py

def fetch_baseline_stats(entity_id, dimension, pattern_type, kpi_name):
    """Calculate baseline with explicit null handling."""

    results = db.execute_query(baseline_query, params)
    batch_count = results[0]['batch_count'] if results else 0

    # Check minimum batch requirement
    if batch_count < 6:
        return {
            'has_baseline': False,
            'baseline_mean': None,
            'baseline_std': None,
            'upper_threshold': None,
            'lower_threshold': None,
            'batch_count': batch_count,
            'reason': 'insufficient_data',
            'message': f'需要至少6个批次数据，当前仅有{batch_count}个批次'
        }

    # Valid baseline
    mean = float(results[0]['baseline_mean'])
    std = float(results[0]['baseline_std'])

    return {
        'has_baseline': True,
        'baseline_mean': round(mean, 3),
        'baseline_std': round(std, 3),
        'upper_threshold': round(mean + 2 * std, 3),
        'lower_threshold': round(mean - 2 * std, 3),
        'batch_count': batch_count,
        'reason': None,
        'message': None
    }
```

### Add Database Constraints (High Priority)

```sql
-- sql/batch_analysis/add_validation_constraints.sql

-- Add CHECK constraints (use NOT VALID for existing tables)
ALTER TABLE highway.batch_kpi_summary
    ADD CONSTRAINT chk_speed_range
        CHECK (speed_mean IS NULL OR (speed_mean >= 10 AND speed_mean <= 150))
        NOT VALID;

ALTER TABLE highway.batch_kpi_summary
    ADD CONSTRAINT chk_flow_nonnegative
        CHECK (flow_mean IS NULL OR flow_mean >= 0)
        NOT VALID;

-- Validate existing data (can run later, allows concurrent updates)
ALTER TABLE highway.batch_kpi_summary VALIDATE CONSTRAINT chk_speed_range;
ALTER TABLE highway.batch_kpi_summary VALIDATE CONSTRAINT chk_flow_nonnegative;
```

### Create Validator Module (High Priority)

```python
# api/utils/validators.py

class ValidationError(Exception):
    def __init__(self, field, message, code):
        self.field = field
        self.message = message
        self.code = code

class KPIValidator:
    RULES = {
        'speed_mean': {'min': 10.0, 'max': 150.0, 'message': '速度必须在10-150 km/h之间'},
        'flow_mean': {'min': 0.0, 'max': 10000.0, 'message': '流量必须为非负数'},
        'mtt_mean': {'min': 0.01, 'max': 300.0, 'message': '行程时间必须为正数'}
    }

    @classmethod
    def validate_kpi_value(cls, kpi_name, value):
        if kpi_name not in cls.RULES or value is None:
            return

        rule = cls.RULES[kpi_name]
        value = float(value)

        if value < rule['min'] or value > rule['max']:
            raise ValidationError(kpi_name, rule['message'], 'out_of_range')
```

### Update Chart Rendering (Low Priority)

```javascript
// web/js/chart-utils.js

function renderTrendChart(data) {
    const datasets = [
        { label: 'KPI实际值', data: data.trend_data.map(d => d.kpi_value) }
    ];

    // Conditionally add baseline series
    if (data.baseline.has_baseline) {
        datasets.push({
            label: '基线均值',
            data: Array(data.trend_data.length).fill(data.baseline.baseline_mean),
            borderDash: [5, 5]
        });
    } else {
        // Show warning message
        showWarning(data.baseline.message || '暂无基线数据');
    }

    return new Chart(ctx, { data: { datasets } });
}
```

---

## Testing Checklist

- [ ] Baseline with <6 batches returns `has_baseline: false`
- [ ] Baseline calculation uses correct strategy
- [ ] Database rejects speed >150 km/h
- [ ] Application validator returns friendly error messages
- [ ] Chart displays warning when baseline unavailable
- [ ] API response includes `reason` and `message` fields

---

## Full Documentation

See detailed analysis: `docs/05-执行记录/KPI_Baseline_System_Research_Report.md`

**Sections**:
- Industry standards research
- Performance benchmarks
- Code examples with rationale
- Alternative approaches (and why rejected)
- Implementation roadmap

---

**Next Steps**: Review this summary with team → Prioritize implementation → Create GitHub issues for high-priority items
