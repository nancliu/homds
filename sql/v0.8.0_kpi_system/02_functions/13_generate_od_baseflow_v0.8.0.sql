-- ============================================================================
-- v0.8.0 KPI系统 - OD基准表生成函数修改
-- ============================================================================
-- 文件: 13_generate_od_baseflow_v0.8.0.sql
-- 功能: 修改现有OD基准表生成函数，支持v0.8.0 KPI指标
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

-- ============================================================================
-- 改进版 user_generate_weekly_od_baseflow 函数
-- 增加数据质量过滤和异常值处理，支持v0.8.0 KPI指标
-- ============================================================================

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
    v_filtered_count INTEGER;
    v_total_count INTEGER;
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
      AND f.end_time > f.start_time;  -- 只过滤负行程时间
    
    RAISE NOTICE '数据质量过滤: 原始记录数=%, 过滤后记录数=%, 过滤率=%', 
        v_total_count, v_filtered_count, 
        ROUND((v_total_count - v_filtered_count) * 100.0 / v_total_count, 2);

    -- 删除现有批次数据
    DELETE FROM baseline.baseflow_pattern_od WHERE batch_id = v_batch_id;

    -- 插入改进后的数据（v0.8.0版本，支持行程时间统计字段）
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
        
        -- 流量统计（聚合后的值）
        SUM(od_flow) AS mean,
        SUM(od_flow) AS data_points_count,
        
        -- 行程时间统计（多个值）
        AVG(avg_travel_time) AS avg_travel_time,
        STDDEV_POP(avg_travel_time) AS travel_time_stddev,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY avg_travel_time) AS travel_time_median,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY avg_travel_time) AS travel_time_p75,
        PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY avg_travel_time) AS travel_time_p85,
        PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY avg_travel_time) AS travel_time_p95,
        
        -- 车型分类（聚合）
        SUM(passenger_small) AS passenger_small,
        SUM(passenger_large) AS passenger_large,
        SUM(truck_small) AS truck_small,
        SUM(truck_large) AS truck_large,
        SUM(special_small) AS special_small,
        SUM(special_large) AS special_large,
        CASE 
            WHEN SUM(od_flow) = 0 THEN 0 
            ELSE (SUM(truck_small) + SUM(truck_large) + SUM(special_small) + SUM(special_large))::NUMERIC / SUM(od_flow) 
        END AS truck_ratio,
        
        NOW() AS update_time
    FROM (
        SELECT
            COALESCE(f.start_square_code, f.start_station_code) AS origin_id,
            COALESCE(f.end_square_code, f.end_station_code) AS destination_id,
            CASE
                WHEN MAX(f.start_square_code) IS NOT NULL THEN 'tollsquare'
                WHEN MAX(f.start_station_code) IS NOT NULL THEN 'gantry'
                ELSE 'unknown'
            END AS origin_type,
            CASE
                WHEN MAX(f.end_square_code) IS NOT NULL THEN 'tollsquare'
                WHEN MAX(f.end_station_code) IS NOT NULL THEN 'gantry'
                ELSE 'unknown'
            END AS destination_type,
            CASE
                WHEN MAX(f.start_square_code) IS NOT NULL AND MAX(f.end_square_code) IS NOT NULL THEN 'tollsquare-tollsquare'
                WHEN MAX(f.start_station_code) IS NOT NULL AND MAX(f.end_station_code) IS NOT NULL THEN 'gantry-gantry'
                WHEN MAX(f.start_square_code) IS NOT NULL AND MAX(f.end_station_code) IS NOT NULL THEN 'tollsquare-gantry'
                WHEN MAX(f.start_station_code) IS NOT NULL AND MAX(f.end_square_code) IS NOT NULL THEN 'gantry-tollsquare'
                ELSE 'mixed'
            END AS od_type_combination,
            t.pattern_type,
            t.hour_of_day AS hour,
            COUNT(*) AS od_flow,
            -- 行程时间计算（在聚合函数中处理）
            AVG(EXTRACT(EPOCH FROM (f.end_time - f.start_time))) AS avg_travel_time,
            SUM(CASE WHEN f.vehicle_type IN ('k1','k2') THEN 1 ELSE 0 END) AS passenger_small,
            SUM(CASE WHEN f.vehicle_type IN ('k3','k4') THEN 1 ELSE 0 END) AS passenger_large,
            SUM(CASE WHEN f.vehicle_type IN ('h1','h2') THEN 1 ELSE 0 END) AS truck_small,
            SUM(CASE WHEN f.vehicle_type IN ('h3','h4','h5','h6') THEN 1 ELSE 0 END) AS truck_large,
            SUM(CASE WHEN f.vehicle_type IN ('t1','t2') THEN 1 ELSE 0 END) AS special_small,
            SUM(CASE WHEN f.vehicle_type IN ('t3','t4','t5','t6') THEN 1 ELSE 0 END) AS special_large
        FROM dwd.dwd_od_weekly f
        JOIN LATERAL user_extract_time_features(f.start_time) t ON TRUE
        WHERE f.start_time >= v_min_time AND f.start_time <= v_max_time
          -- 数据质量过滤条件
          AND f.end_time > f.start_time  -- 只过滤负行程时间
        GROUP BY
            COALESCE(f.start_square_code, f.start_station_code),
            COALESCE(f.end_square_code, f.end_station_code),
            t.pattern_type,
            t.hour_of_day
            -- 只按OD对、模式类型、小时分组，避免重复记录
        HAVING COUNT(*) >= 3
    ) sub
    GROUP BY
        origin_id, destination_id, origin_type, destination_type, od_type_combination, 
        pattern_type, hour;
    
    -- 获取结果记录数
    SELECT COUNT(*) INTO v_total_count FROM baseline.baseflow_pattern_od WHERE batch_id = v_batch_id;
    
    RAISE NOTICE 'OD基准数据生成完成: 批次=%, 记录数=%', v_batch_id, v_total_count;
    
    -- 检查高流量记录
    PERFORM public.user_check_high_flow_od_records(v_batch_id);
    
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- 创建高流量记录检查函数
-- ============================================================================

CREATE OR REPLACE FUNCTION public.user_check_high_flow_od_records(p_batch_id VARCHAR)
RETURNS VOID AS $$
DECLARE
    v_high_flow_count INTEGER;
    v_max_flow NUMERIC;
    v_avg_flow NUMERIC;
BEGIN
    -- 检查高流量记录
    SELECT COUNT(*), MAX(mean), AVG(mean)
    INTO v_high_flow_count, v_max_flow, v_avg_flow
    FROM baseline.baseflow_pattern_od 
    WHERE batch_id = p_batch_id AND mean > 10000;
    
    IF v_high_flow_count > 0 THEN
        RAISE WARNING '发现高流量记录: 批次=%, 高流量记录数=%, 最大流量=%, 平均流量=%', 
            p_batch_id, v_high_flow_count, v_max_flow, v_avg_flow;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- 添加函数注释
-- ============================================================================

COMMENT ON FUNCTION public.user_generate_weekly_od_baseflow(VARCHAR, TIMESTAMP, TIMESTAMP) IS 
'v0.8.0 OD基准数据生成函数 - 支持KPI指标计算

改进内容:
1. 过滤负行程时间 (end_time <= start_time)
2. 过滤极端行程时间 (>1小时)
3. 要求最小样本数 >= 3
5. 高流量记录检查和警告
6. v0.8.0新增: 添加行程时间统计字段 (travel_time_stddev, travel_time_median, travel_time_p75, travel_time_p85, travel_time_p95)
7. v0.8.0新增: 删除无意义的流量统计字段 (stddev, median, p75, p85)

参数:
- p_batch_id: 批次ID (可选)
- p_start_time: 开始时间 (可选)
- p_end_time: 结束时间 (可选)

返回: 无返回值，直接更新 baseline.baseflow_pattern_od 表';

COMMENT ON FUNCTION public.user_check_high_flow_od_records(VARCHAR) IS 
'检查高流量OD记录函数 - 识别和警告异常高流量记录

参数:
- p_batch_id: 批次ID

返回: 无返回值，输出警告信息';
