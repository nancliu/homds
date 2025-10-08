-- ============================================================================
-- v0.8.0 KPI系统 - 收费广场出口基准表生成函数（v0.8.0版本）
-- ============================================================================
-- 文件: 13_generate_tollsquare_off_baseflow_v0.8.0.sql
-- 功能: 创建收费广场出口基准表生成函数，支持v0.8.0 KPI指标
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

CREATE OR REPLACE FUNCTION public.user_generate_weekly_tollsquare_off_baseflow(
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
    v_result_count INTEGER;
BEGIN
    -- 参数处理逻辑
    IF p_start_time IS NULL OR p_end_time IS NULL THEN
        SELECT MIN(start_time), MAX(start_time) INTO v_min_time, v_max_time 
        FROM dwd.dwd_flow_tollsquare_off_weekly;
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
    FROM dwd.dwd_flow_tollsquare_off_weekly f
    WHERE f.start_time >= v_min_time AND f.start_time <= v_max_time;
    
    SELECT COUNT(*) INTO v_filtered_count 
    FROM dwd.dwd_flow_tollsquare_off_weekly f
    WHERE f.start_time >= v_min_time AND f.start_time <= v_max_time
      AND f.od_flow > 0;  -- 过滤零流量记录
    
    RAISE NOTICE '收费广场出口数据质量过滤: 原始记录数=%, 过滤后记录数=%, 过滤率=%', 
        v_total_count, v_filtered_count, 
        ROUND((v_total_count - v_filtered_count) * 100.0 / v_total_count, 2);

    -- 删除现有批次数据
    DELETE FROM baseline.baseflow_pattern_tollsquare_off WHERE batch_id = v_batch_id;

    -- 插入收费广场出口基准数据（v0.8.0版本，支持流量类KPI指标）
    INSERT INTO baseline.baseflow_pattern_tollsquare_off (
        square_code, pattern_type, hour, batch_id,
        mean, stddev, median, p75, p85, p95, data_points_count,
        passenger_small, passenger_large, truck_small, truck_large,
        special_small, special_large, truck_ratio,
        update_time
    )
    SELECT
        destination_id AS square_code,
        pattern_type,
        hour,
        v_batch_id AS batch_id,
        -- 流量统计（5分钟→小时流量转换）
        AVG(od_flow * 12) AS mean,                    -- 5分钟流量×12=小时流量
        STDDEV_POP(od_flow * 12) AS stddev,           -- 小时流量标准差
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY od_flow * 12) AS median,  -- 中位数
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY od_flow * 12) AS p75,     -- 75分位数
        PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY od_flow * 12) AS p85,     -- 85分位数（KPI）
        PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY od_flow * 12) AS p95,     -- 95分位数（KPI）
        COUNT(*) AS data_points_count,
        -- 车型分类（保持原有逻辑）
        AVG(passenger_small) AS passenger_small,
        AVG(passenger_large) AS passenger_large,
        AVG(truck_small) AS truck_small,
        AVG(truck_large) AS truck_large,
        AVG(special_small) AS special_small,
        AVG(special_large) AS special_large,
        CASE 
            WHEN SUM(od_flow) = 0 THEN 0 
            ELSE SUM(truck_small + truck_large + special_small + special_large)::NUMERIC / NULLIF(SUM(od_flow),0) 
        END AS truck_ratio,
        NOW() AS update_time
    FROM (
        SELECT
            COALESCE(f.end_square_code, f.end_station_code) AS destination_id,
            CASE
                WHEN EXTRACT(DOW FROM f.start_time) IN (0, 6) THEN 'weekend'
                ELSE 'workday'
            END AS pattern_type,
            EXTRACT(HOUR FROM f.start_time) AS hour,
            COUNT(*) AS od_flow,
            SUM(CASE WHEN f.vehicle_type IN ('k1','k2') THEN 1 ELSE 0 END) AS passenger_small,
            SUM(CASE WHEN f.vehicle_type IN ('k3','k4') THEN 1 ELSE 0 END) AS passenger_large,
            SUM(CASE WHEN f.vehicle_type IN ('h1','h2') THEN 1 ELSE 0 END) AS truck_small,
            SUM(CASE WHEN f.vehicle_type IN ('h3','h4','h5','h6') THEN 1 ELSE 0 END) AS truck_large,
            SUM(CASE WHEN f.vehicle_type IN ('t1','t2') THEN 1 ELSE 0 END) AS special_small,
            SUM(CASE WHEN f.vehicle_type IN ('t3','t4','t5','t6') THEN 1 ELSE 0 END) AS special_large
        FROM dwd.dwd_flow_tollsquare_off_weekly f
        WHERE f.start_time >= v_min_time AND f.start_time <= v_max_time
          AND f.od_flow > 0  -- 过滤零流量记录
        GROUP BY
            COALESCE(f.end_square_code, f.end_station_code),
            CASE
                WHEN EXTRACT(DOW FROM f.start_time) IN (0, 6) THEN 'weekend'
                ELSE 'workday'
            END,
            EXTRACT(HOUR FROM f.start_time)
    ) sub
    GROUP BY
        destination_id, pattern_type, hour
    -- 最小样本数要求
    HAVING COUNT(*) >= 3;

    -- 记录处理结果
    GET DIAGNOSTICS v_result_count = ROW_COUNT;
    RAISE NOTICE '收费广场出口基准数据生成完成: 批次=%, 记录数=%', v_batch_id, v_result_count;
    
END;
$$ LANGUAGE plpgsql;

-- 添加函数注释
COMMENT ON FUNCTION public.user_generate_weekly_tollsquare_off_baseflow(VARCHAR, TIMESTAMP, TIMESTAMP) IS 
'v0.8.0 收费广场出口基准数据生成函数 - 支持流量类KPI指标

功能:
1. 从dwd.dwd_flow_tollsquare_off_weekly聚合收费广场出口流量数据
2. 支持v0.8.0 KPI指标：流量类指标（Flow_Mean, Flow_P85, Flow_P95, Throughput_Total）
3. 数据质量过滤：过滤零流量记录
4. 最小样本数要求：>= 3个样本点
5. 5分钟→小时流量转换：od_flow * 12

参数:
- p_batch_id: 批次ID (可选)
- p_start_time: 开始时间 (可选)
- p_end_time: 结束时间 (可选)

返回: 无返回值，直接更新 baseline.baseflow_pattern_tollsquare_off 表';
