-- ============================================================================
-- v0.8.0 KPI系统 - 门架基准表生成函数（v0.8.0版本）
-- ============================================================================
-- 文件: 10_generate_gantry_baseflow_v0.8.0.sql
-- 功能: 生成门架基准流量模式数据，支持v0.8.0 KPI指标
-- 作者: Claude Code
-- 日期: 2025-10-07
-- ============================================================================

-- 创建或替换门架基准表生成函数
CREATE OR REPLACE FUNCTION public.user_generate_weekly_gantry_baseflow(
    p_batch_id VARCHAR DEFAULT NULL,
    p_start_time TIMESTAMP DEFAULT NULL,
    p_end_time TIMESTAMP DEFAULT NULL
) RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_start_time TIMESTAMP;
    v_end_time TIMESTAMP;
    v_duration NUMERIC;
    v_inserted_count INTEGER := 0;
    v_error_count INTEGER := 0;
    v_error_message TEXT;
BEGIN
    v_start_time := clock_timestamp();
    
    RAISE NOTICE '========================================';
    RAISE NOTICE '开始生成门架基准流量模式数据 (v0.8.0)';
    RAISE NOTICE '========================================';
    RAISE NOTICE '批次ID: %', p_batch_id;
    RAISE NOTICE '开始时间: %', v_start_time;
    RAISE NOTICE '';

    -- 清理该批次的旧数据
    DELETE FROM baseline.baseflow_pattern_gantry WHERE batch_id = p_batch_id;
    RAISE NOTICE '✓ 已清理批次 % 的旧数据', p_batch_id;

    -- 生成门架基准流量模式数据
    BEGIN
        INSERT INTO baseline.baseflow_pattern_gantry (
            gantry_id, pattern_type, hour, batch_id,
            -- 流量统计指标（5分钟→小时流量转换）
            mean, stddev, median, p75, p85, p95, data_points_count,
            -- 速度统计指标（v0.8.0 KPI支持）
            avg_speed, speed_stddev, speed_p50, speed_p85, free_flow_speed,
            avg_duration, distance_km,
            -- 车型分类
            passenger_small, passenger_large, truck_small, truck_large,
            special_small, special_large, truck_ratio,
            update_time
        )
        WITH gantry_flow_data AS (
            -- 从DWD层获取门架流量数据
            SELECT
                gantry_id,
                pattern_type,
                hour,
                od_flow,
                avg_speed,
                avg_duration,
                distance_km,
                passenger_small,
                passenger_large,
                truck_small,
                truck_large,
                special_small,
                special_large
            FROM dwd.dwd_flow_gantry_weekly
            WHERE batch_id = p_batch_id
                AND od_flow > 0  -- 过滤零流量记录
        ),
        gantry_aggregated AS (
            -- 按门架、模式类型、小时聚合
            SELECT
                gantry_id,
                pattern_type,
                hour,
                -- 流量统计（5分钟→小时流量转换）
                AVG(od_flow * 12) AS mean,                    -- 5分钟流量×12=小时流量
                STDDEV_POP(od_flow * 12) AS stddev,           -- 小时流量标准差
                PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY od_flow * 12) AS median,  -- 中位数
                PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY od_flow * 12) AS p75,     -- 75分位数
                PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY od_flow * 12) AS p85,     -- 85分位数（KPI）
                PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY od_flow * 12) AS p95,     -- 95分位数（KPI）
                COUNT(*) AS data_points_count,
                -- 速度统计（v0.8.0 KPI支持）
                AVG(avg_speed) AS avg_speed,
                STDDEV_POP(avg_speed) AS speed_stddev,
                PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY avg_speed) AS speed_p50,
                PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY avg_speed) AS speed_p85,
                -- 自由流速度：低流量时的高分位速度
                PERCENTILE_CONT(0.85) WITHIN GROUP (ORDER BY avg_speed) 
                    FILTER (WHERE od_flow < 10) AS free_flow_speed,
                -- 平均持续时间和距离
                AVG(avg_duration) AS avg_duration,
                AVG(distance_km) AS distance_km,
                -- 车型分类
                AVG(passenger_small) AS passenger_small,
                AVG(passenger_large) AS passenger_large,
                AVG(truck_small) AS truck_small,
                AVG(truck_large) AS truck_large,
                AVG(special_small) AS special_small,
                AVG(special_large) AS special_large,
                -- 货车比例
                CASE 
                    WHEN SUM(od_flow) = 0 THEN 0 
                    ELSE SUM(truck_small + truck_large + special_small + special_large)::NUMERIC / NULLIF(SUM(od_flow), 0) 
                END AS truck_ratio
            FROM gantry_flow_data
            GROUP BY gantry_id, pattern_type, hour
            HAVING COUNT(*) >= 3  -- 确保每个门架至少有3个样本点
        )
        SELECT
            gantry_id,
            pattern_type,
            hour,
            p_batch_id AS batch_id,
            -- 流量统计字段（5分钟→小时流量转换）
            mean,
            stddev,
            median,
            p75,
            p85,
            p95,
            data_points_count,
            -- 速度统计字段
            avg_speed,
            speed_stddev,
            speed_p50,
            speed_p85,
            free_flow_speed,
            avg_duration,
            distance_km,
            -- 车型分类
            passenger_small,
            passenger_large,
            truck_small,
            truck_large,
            special_small,
            special_large,
            truck_ratio,
            NOW() AS update_time
        FROM gantry_aggregated
        ORDER BY gantry_id, pattern_type, hour;

        GET DIAGNOSTICS v_inserted_count = ROW_COUNT;
        RAISE NOTICE '✓ 成功插入 % 条门架基准记录', v_inserted_count;

    EXCEPTION
        WHEN OTHERS THEN
            v_error_count := v_error_count + 1;
            v_error_message := SQLERRM;
            RAISE WARNING '门架数据生成失败: %', v_error_message;
    END;

    v_end_time := clock_timestamp();
    v_duration := EXTRACT(EPOCH FROM (v_end_time - v_start_time));

    -- 生成执行报告
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '门架基准流量模式数据生成完成 (v0.8.0)';
    RAISE NOTICE '========================================';
    RAISE NOTICE '批次ID: %', p_batch_id;
    RAISE NOTICE '插入记录数: %', v_inserted_count;
    RAISE NOTICE '错误数量: %', v_error_count;
    RAISE NOTICE '执行时间: %.2f 秒', v_duration;
    RAISE NOTICE '结束时间: %', v_end_time;
    RAISE NOTICE '========================================';

    RETURN format('门架基准数据生成完成: 批次=%s, 记录数=%s, 耗时=%.2fs', 
                  p_batch_id, v_inserted_count, v_duration);
END;
$$;

-- 添加函数注释
COMMENT ON FUNCTION user_generate_weekly_gantry_baseflow_v0_8_0(VARCHAR) IS
'v0.8.0 门架基准表生成函数：支持速度统计字段，用于KPI计算';

-- 创建批量生成函数
CREATE OR REPLACE FUNCTION user_generate_all_gantry_baseflow_v0_8_0()
RETURNS TEXT
LANGUAGE plpgsql
AS $$
DECLARE
    batch_rec RECORD;
    v_total_batches INTEGER := 0;
    v_success_batches INTEGER := 0;
    v_failed_batches INTEGER := 0;
    v_start_time TIMESTAMP;
    v_end_time TIMESTAMP;
    v_duration NUMERIC;
    v_result TEXT;
BEGIN
    v_start_time := clock_timestamp();
    
    RAISE NOTICE '========================================';
    RAISE NOTICE '开始批量生成所有门架基准数据 (v0.8.0)';
    RAISE NOTICE '========================================';
    RAISE NOTICE '开始时间: %', v_start_time;
    RAISE NOTICE '';

    -- 获取所有批次
    FOR batch_rec IN
        SELECT DISTINCT batch_id
        FROM dwd.dwd_flow_gantry_weekly
        ORDER BY batch_id
    LOOP
        v_total_batches := v_total_batches + 1;
        
        BEGIN
            v_result := user_generate_weekly_gantry_baseflow_v0_8_0(batch_rec.batch_id);
            v_success_batches := v_success_batches + 1;
            RAISE NOTICE '✓ 批次 % 完成', batch_rec.batch_id;
        EXCEPTION
            WHEN OTHERS THEN
                v_failed_batches := v_failed_batches + 1;
                RAISE WARNING '✗ 批次 % 失败: %', batch_rec.batch_id, SQLERRM;
        END;
    END LOOP;

    v_end_time := clock_timestamp();
    v_duration := EXTRACT(EPOCH FROM (v_end_time - v_start_time));

    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '批量生成门架基准数据完成 (v0.8.0)';
    RAISE NOTICE '========================================';
    RAISE NOTICE '总批次数: %', v_total_batches;
    RAISE NOTICE '成功批次数: %', v_success_batches;
    RAISE NOTICE '失败批次数: %', v_failed_batches;
    RAISE NOTICE '总执行时间: %.2f 秒', v_duration;
    RAISE NOTICE '平均每批次: %.2f 秒', v_duration / NULLIF(v_total_batches, 0);
    RAISE NOTICE '结束时间: %', v_end_time;
    RAISE NOTICE '========================================';

    RETURN format('批量生成完成: 总批次=%s, 成功=%s, 失败=%s, 耗时=%.2fs', 
                  v_total_batches, v_success_batches, v_failed_batches, v_duration);
END;
$$;

COMMENT ON FUNCTION user_generate_all_gantry_baseflow_v0_8_0() IS
'v0.8.0 批量生成所有门架基准数据函数';

DO $$
BEGIN
    RAISE NOTICE '✅ v0.8.0 门架基准表生成函数创建完成';
    RAISE NOTICE '   - user_generate_weekly_gantry_baseflow_v0_8_0()';
    RAISE NOTICE '   - user_generate_all_gantry_baseflow_v0_8_0()';
END $$;
