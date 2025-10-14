# KPI Dashboard Bug Fixes

## Issue 1: [object Object] in batch_id API call

**Error**: `/kpi/overview?pattern_type=workday&batch_id=%5Bobject+Object%5D`

**Root Cause**: The event listener is working correctly, but there might be an issue with how `comparisonBatchId` is being set or used elsewhere in the code.

**Fix**: Need to ensure `this.value` is properly captured as a string in the event handler.

## Issue 2: Percentage KPI values too high (data_completeness, capacity_utilization)

**Error**: Values showing as ~9500% instead of ~95%

**Root Cause**: The format function multiplies by 100, but the database values are already in decimal form (0.95 = 95%). Need to check if the backend API is returning:
- Decimal values (0.95) → multiply by 100 ✓
- Percentage values (95) → don't multiply ✗

**Current code** (lines 292, 294):
```javascript
'capacity_utilization': { label: '容量利用率', unit: '%', format: (v) => v != null ? (Number(v) * 100).toFixed(1) : null },
'data_completeness': { label: '数据完整性', unit: '%', format: (v) => v != null ? (Number(v) * 100).toFixed(1) : null },
```

**Decision needed**: Check the actual API response to determine if values are:
1. Decimal (0.0-1.0 range) → current code is correct
2. Already percentage (0-100 range) → remove `* 100`

**Quick fix**: Change format to just display the value:
```javascript
'capacity_utilization': { label: '容量利用率', unit: '%', format: (v) => v != null ? Number(v).toFixed(1) : null },
'data_completeness': { label: '数据完整性', unit: '%', format: (v) => v != null ? Number(v).toFixed(1) : null },
```
