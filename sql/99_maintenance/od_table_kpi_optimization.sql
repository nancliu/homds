-- OD表KPI指标优化修改脚本
-- 问题：OD表按空间聚合，流量统计字段无意义，需要增加时间统计字段
-- 日期：2025-10-07

-- ====================================================================
-- Step 1: 修改表结构
-- ====================================================================

-- 删除无意义的流量统计字段
ALTER TABLE baseline.baseflow_pattern_od 
DROP COLUMN IF EXISTS stddev,
DROP COLUMN IF EXISTS median,
DROP COLUMN IF EXISTS p75,
DROP COLUMN IF EXISTS p85;

-- 添加时间统计字段
ALTER TABLE baseline.baseflow_pattern_od 
ADD COLUMN IF NOT EXISTS travel_time_stddev NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS travel_time_median NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS travel_time_p75 NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS travel_time_p85 NUMERIC(10,2),
ADD COLUMN IF NOT EXISTS travel_time_p95 NUMERIC(10,2);

-- 添加注释
COMMENT ON COLUMN baseline.baseflow_pattern_od.travel_time_stddev IS '行程时间标准差（秒）';
COMMENT ON COLUMN baseline.baseflow_pattern_od.travel_time_median IS '行程时间中位数（秒）';
COMMENT ON COLUMN baseline.baseflow_pattern_od.travel_time_p75 IS '行程时间75分位数（秒）';
COMMENT ON COLUMN baseline.baseflow_pattern_od.travel_time_p85 IS '行程时间85分位数（秒）';
COMMENT ON COLUMN baseline.baseflow_pattern_od.travel_time_p95 IS '行程时间95分位数（秒）';

-- ====================================================================
-- Step 2: 修改生成函数
-- ====================================================================

CREATE OR REPLACE FUNCTION public.user_generate_weekly_od_baseflow(
    p_batch_id VARCHAR DEFAULT NULL,
    p_start_time TIMESTAMP DEFAULT NULL,
    p_end_time TIMESTAMP DEFAULT NULL
)
RETURNS VOID AS $$
DECLARE
    v_min_time TIMESTAMP;
    v_max_time TIMESTAMP;
    v_batch_id VARCHAR;
    v_total_count INTEGER;
    v_filtered_count INTEGER;
    v_result_count INTEGER;
BEGIN
    -- 参数处理逻辑保持不变
    IF p_start_time IS NULL OR p_end_time IS NULL THEN
        SELECT MIN(start_time), MAX(start_time) INTO v_min_time, v_max_time FROM dwd.dwd_od_weekly;
    ELSE
        v_min_time := p_start_time;
        v_max_time := p_end_time;
    END IF;
    
    IF p_batch_id IS NULL THEN
        v_batch_id := TO_CHAR(v_min_time, 'YYYYMMDD') || '_' || TO_CHAR(v_max_time, 'YYYYMMDD');
    ELSE
        v_batch_id := p_batch_id;
    END IF;

    -- 记录过滤前后的数据量
    SELECT COUNT(*) INTO v_total_count 
    FROM dwd.dwd_od_weekly f
    WHERE f.start_time >= v_min_time AND f.start_time <= v_max_time;
    
    SELECT COUNT(*) INTO v_filtered_count 
    FROM dwd.dwd_od_weekly f
    WHERE f.start_time >= v_min_time AND f.start_time <= v_max_time
      AND f.end_time > f.start_time;
    
    RAISE NOTICE '数据质量过滤: 原始记录数=%, 过滤后记录数=%, 过滤率=%', 
        v_total_count, v_filtered_count, 
        ROUND((v_total_count - v_filtered_count) * 100.0 / v_total_count, 2);

    -- 删除现有批次数据
    DELETE FROM baseline.baseflow_pattern_od WHERE batch_id = v_batch_id;

    -- 插入修改后的数据
    INSERT INTO baseline.baseflow_pattern_od (
        origin_id, destination_id, origin_type, destination_type, od_type_combination,
        pattern_type, hour, batch_id,
        mean, data_points_count,
        avg_travel_time, travel_time_stddev, travel_time_median, 
        travel_time_p75, travel_time_p85, travel_time_p95,
        passenger_small, passenger_large, truck_small, truck_large, 
        special_small, special_large, truck_ratio,
        update_time
    )
    SELECT
        origin_id,
        destination_id,
        origin_type,
        destination_type,
        od_type_combination,
        pattern_type,
        hour,
        v_batch_id AS batch_id,
        
        -- 流量统计（单一值）
        od_flow AS mean,
        od_flow AS data_points_count,
        
        -- 行程时间统计（多个值）
        AVG(travel_time) AS avg_travel_time,
        STDDEV_POP(travel_time) AS travel_time_stddev,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY travel_time) AS travel_time_median,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY travel_time) AS travel_time_p75,
        PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY travel_time) AS travel_time_p85,
        PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY travel_time) AS travel_time_p95,
        
        -- 车型分类
        passenger_small,
        passenger_large,
        truck_small,
        truck_large,
        special_small,
        special_large,
        CASE 
            WHEN od_flow = 0 THEN 0 
            ELSE (truck_small + truck_large + special_small + special_large)::NUMERIC / od_flow 
        END AS truck_ratio,
        
        NOW() AS update_time
    FROM (
        SELECT
            COALESCE(f.start_square_code, f.start_station_code) AS origin_id,
            COALESCE(f.end_square_code, f.end_station_code) AS destination_id,
            CASE
                WHEN f.start_square_code IS NOT NULL THEN 'tollsquare'
                WHEN f.start_station_code IS NOT NULL THEN 'gantry'
                ELSE 'unknown'
            END AS origin_type,
            CASE
                WHEN f.end_square_code IS NOT NULL THEN 'tollsquare'
                WHEN f.end_station_code IS NOT NULL THEN 'gantry'
                ELSE 'unknown'
            END AS destination_type,
            CASE
                WHEN f.start_square_code IS NOT NULL AND f.end_square_code IS NOT NULL THEN 'tollsquare-tollsquare'
                WHEN f.start_station_code IS NOT NULL AND f.end_station_code IS NOT NULL THEN 'gantry-gantry'
                WHEN f.start_square_code IS NOT NULL AND f.end_station_code IS NOT NULL THEN 'tollsquare-gantry'
                WHEN f.start_station_code IS NOT NULL AND f.end_square_code IS NOT NULL THEN 'gantry-tollsquare'
                ELSE 'mixed'
            END AS od_type_combination,
            t.pattern_type,
            t.hour_of_day AS hour,
            COUNT(*) AS od_flow,
            -- 行程时间原始值（不聚合）
            EXTRACT(EPOCH FROM (f.end_time - f.start_time)) AS travel_time,
            SUM(CASE WHEN f.vehicle_type IN ('k1','k2') THEN 1 ELSE 0 END) AS passenger_small,
            SUM(CASE WHEN f.vehicle_type IN ('k3','k4') THEN 1 ELSE 0 END) AS passenger_large,
            SUM(CASE WHEN f.vehicle_type IN ('h1','h2') THEN 1 ELSE 0 END) AS truck_small,
            SUM(CASE WHEN f.vehicle_type IN ('h3','h4','h5','h6') THEN 1 ELSE 0 END) AS truck_large,
            SUM(CASE WHEN f.vehicle_type IN ('t1','t2') THEN 1 ELSE 0 END) AS special_small,
            SUM(CASE WHEN f.vehicle_type IN ('t3','t4','t5','t6') THEN 1 ELSE 0 END) AS special_large
        FROM dwd.dwd_od_weekly f
        JOIN LATERAL user_extract_time_features(f.start_time) t ON TRUE
        WHERE f.start_time >= v_min_time AND f.start_time <= v_max_time
          AND f.end_time > f.start_time
        GROUP BY
            COALESCE(f.start_square_code, f.start_station_code),
            COALESCE(f.end_square_code, f.end_station_code),
            t.pattern_type,
            t.hour_of_day,
            f.start_square_code, f.start_station_code, f.end_square_code, f.end_station_code,
            EXTRACT(EPOCH FROM (f.end_time - f.start_time))  -- 行程时间不聚合
        HAVING COUNT(*) >= 3
    ) sub
    GROUP BY
        origin_id, destination_id, origin_type, destination_type, od_type_combination, 
        pattern_type, hour, od_flow, passenger_small, passenger_large, 
        truck_small, truck_large, special_small, special_large;
    
    -- 获取结果记录数
    SELECT COUNT(*) INTO v_result_count FROM baseline.baseflow_pattern_od WHERE batch_id = v_batch_id;
    
    RAISE NOTICE 'OD基准数据生成完成: 批次=%, 记录数=%', v_batch_id, v_result_count;
    
    -- 检查高流量记录
    PERFORM public.user_check_high_flow_od_records(v_batch_id);
    
END;
$$ LANGUAGE plpgsql;

-- ====================================================================
-- Step 3: 验证修改结果
-- ====================================================================

-- 测试函数
SELECT public.user_generate_weekly_od_baseflow('20250804_20250810_test', '2025-08-04'::timestamp, '2025-08-10'::timestamp);

-- 检查结果
SELECT 
    origin_id, 
    destination_id, 
    pattern_type, 
    hour,
    mean,
    data_points_count,
    avg_travel_time,
    travel_time_stddev,
    travel_time_median,
    travel_time_p75,
    travel_time_p85,
    travel_time_p95
FROM baseline.baseflow_pattern_od 
WHERE batch_id = '20250804_20250810_test'
ORDER BY mean DESC 
LIMIT 10;

-- 清理测试数据
DELETE FROM baseline.baseflow_pattern_od WHERE batch_id = '20250804_20250810_test';

RAISE NOTICE 'OD表KPI指标优化修改完成！';
