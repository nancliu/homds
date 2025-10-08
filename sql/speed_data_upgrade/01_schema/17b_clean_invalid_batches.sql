-- ============================================================================
-- 速度数据提升方案 - 清理脚本: 删除2024年错误批次数据
-- ============================================================================
-- 文件: 17b_clean_invalid_batches.sql
-- 目标: 删除baseline表中2024年的错误批次，仅保留2025年有效数据
-- 优势: 更简洁，避免维护无效数据
-- ============================================================================

\echo '========================================='
\echo 'Clean Invalid Batch Data (2024 batches)'
\echo '========================================='

-- Step 1: 分析当前batch_id分布
\echo ''
\echo 'Step 1: Current batch_id distribution:'
\echo '-------------------------------------'

WITH batch_analysis AS (
    SELECT
        batch_id,
        COUNT(*) as record_count,
        COUNT(avg_speed) as speed_count,
        -- 提取年份
        CASE
            WHEN batch_id ~ '^\d{8}_\d{8}$' THEN
                SUBSTRING(batch_id FROM 1 FOR 4)::INT
            ELSE NULL
        END as start_year,
        CASE
            WHEN batch_id ~ '^\d{8}_\d{8}$' THEN
                SUBSTRING(batch_id FROM 10 FOR 4)::INT
            ELSE NULL
        END as end_year
    FROM baseline.baseflow_pattern_gantry
    GROUP BY batch_id
)
SELECT
    batch_id,
    record_count,
    speed_count,
    start_year,
    end_year,
    CASE
        WHEN start_year = 2024 OR end_year = 2024 THEN '❌ 2024 (INVALID)'
        WHEN start_year = 2025 AND end_year = 2025 THEN '✅ 2025 (VALID)'
        WHEN start_year = 2025 AND end_year = 2024 THEN '⚠️ MIXED (DATE ORDER ERROR)'
        ELSE '⚠️ UNKNOWN'
    END as status
FROM batch_analysis
ORDER BY batch_id;

-- Step 2: 统计将被删除的数据
\echo ''
\echo 'Step 2: Data to be deleted:'
\echo '-------------------------------------'

SELECT
    '2024 batches' as category,
    COUNT(DISTINCT batch_id) as batch_count,
    COUNT(*) as record_count,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM baseline.baseflow_pattern_gantry), 2) as pct_of_total
FROM baseline.baseflow_pattern_gantry
WHERE batch_id ~ '^2024' OR batch_id LIKE '%_2024%'

UNION ALL

SELECT
    '2025 batches (KEEP)' as category,
    COUNT(DISTINCT batch_id),
    COUNT(*),
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM baseline.baseflow_pattern_gantry), 2)
FROM baseline.baseflow_pattern_gantry
WHERE batch_id ~ '^2025' AND batch_id NOT LIKE '%_2024%';

-- Step 3: 删除2024年批次（需确认）
\echo ''
\echo 'Step 3: Deleting 2024 batches...'
\echo '-------------------------------------'
\echo 'WARNING: This will permanently delete data!'
\echo 'Press Ctrl+C to cancel, or wait 5 seconds to continue...'
\echo ''

-- 5秒延迟（给用户取消机会）
SELECT pg_sleep(5);

DO $$
DECLARE
    v_deleted_count INT;
    v_deleted_batches TEXT[];
BEGIN
    -- 记录将被删除的batch_id
    SELECT ARRAY_AGG(DISTINCT batch_id ORDER BY batch_id)
    INTO v_deleted_batches
    FROM baseline.baseflow_pattern_gantry
    WHERE batch_id ~ '^2024'        -- 以2024开头
        OR batch_id LIKE '%_2024%';  -- 包含_2024

    RAISE NOTICE 'Batches to be deleted: %', v_deleted_batches;
    RAISE NOTICE '';

    -- 执行删除
    DELETE FROM baseline.baseflow_pattern_gantry
    WHERE batch_id ~ '^2024'
        OR batch_id LIKE '%_2024%';

    GET DIAGNOSTICS v_deleted_count = ROW_COUNT;

    RAISE NOTICE '✓ Deleted % records from % batches',
        v_deleted_count, ARRAY_LENGTH(v_deleted_batches, 1);
    RAISE NOTICE '';
END $$;

-- Step 4: 验证删除后的数据
\echo ''
\echo 'Step 4: Data after cleanup:'
\echo '-------------------------------------'

SELECT
    COUNT(DISTINCT batch_id) as remaining_batches,
    COUNT(*) as total_records,
    MIN(batch_id) as earliest_batch,
    MAX(batch_id) as latest_batch
FROM baseline.baseflow_pattern_gantry;

\echo ''
\echo 'Remaining batches detail:'
SELECT
    batch_id,
    COUNT(*) as record_count,
    COUNT(avg_speed) as speed_count,
    ROUND(COUNT(avg_speed)*100.0/COUNT(*), 2) as speed_coverage_pct
FROM baseline.baseflow_pattern_gantry
GROUP BY batch_id
ORDER BY batch_id;

-- Step 5: 验证DWD时间范围对齐
\echo ''
\echo 'Step 5: Verify alignment with DWD layer:'
\echo '-------------------------------------'

WITH dwd_range AS (
    SELECT
        MIN(start_time)::date as dwd_start,
        MAX(start_time)::date as dwd_end
    FROM dwd.dwd_flow_gantry_weekly
),
baseline_range AS (
    SELECT
        MIN(TO_DATE(SPLIT_PART(batch_id, '_', 1), 'YYYYMMDD')) as baseline_start,
        MAX(TO_DATE(SPLIT_PART(batch_id, '_', 2), 'YYYYMMDD')) as baseline_end
    FROM baseline.baseflow_pattern_gantry
    WHERE batch_id ~ '^\d{8}_\d{8}$'
)
SELECT
    'DWD Layer' as layer,
    dwd_start::text as start_date,
    dwd_end::text as end_date
FROM dwd_range

UNION ALL

SELECT
    'Baseline Layer' as layer,
    baseline_start::text,
    baseline_end::text
FROM baseline_range;

\echo ''
\echo '========================================='
\echo '✅ Cleanup completed!'
\echo ''
\echo 'Summary:'
\echo '  - Deleted all 2024 batches'
\echo '  - Retained 2025 batches only'
\echo ''
\echo 'Next Steps:'
\echo '  1. Run 17a_fix_batch_id_alignment.sql to update speed data'
\echo '  2. OR Run 17c_regenerate_clean_batches.sql to rebuild from DWD'
\echo '========================================='
