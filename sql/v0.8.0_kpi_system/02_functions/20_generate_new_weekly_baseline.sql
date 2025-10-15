-- ============================================================================
-- v0.8.0 KPI系统 - 新批次增量Baseline生成函数（自然周）
-- ============================================================================
-- 文件: 20_generate_new_weekly_baseline.sql
-- 功能:
-- 1) 根据起始日期计算正确的自然周批次号与时间范围（周一~周日）
-- 2) 可选校验 DWD 是否有该周数据
-- 3) 如 baseline 已存在，可按参数决定是否删除并重建
-- 4) 调用四类生成函数：门架/收费广场入口/收费广场出口/OD
-- 5) 更新 baseline 状态表（不计算 KPI）
-- ============================================================================

-- 主函数
CREATE OR REPLACE FUNCTION public.user_generate_new_weekly_baseline(
    p_batch_start_date date,              -- 任意日期（建议周一），将按自然周对齐
    p_force_regenerate boolean DEFAULT false,
    p_validate_dwd_batch boolean DEFAULT true,
    p_update_status boolean DEFAULT true
) RETURNS TABLE (
    batch_id varchar(20),
    dimension varchar(20),
    status varchar(20),
    record_count integer,
    error_message text
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_week_start      date;
    v_week_end        date;
    v_batch_id        varchar(20);
    v_start_ts        timestamp;
    v_end_ts          timestamp;

    v_cnt_gantry_dwd  integer := 0;
    v_cnt_od_dwd      integer := 0;

    v_exist_gantry    integer := 0;
    v_exist_ton       integer := 0;
    v_exist_toff      integer := 0;
    v_exist_od        integer := 0;

    v_rc              integer;
    v_stat_id         integer;
BEGIN
    -- 1) 计算自然周（周一~周日）
    v_week_start := date_trunc('week', p_batch_start_date)::date;  -- 周一
    v_week_end   := v_week_start + interval '6 days';
    v_batch_id   := to_char(v_week_start, 'YYYYMMDD') || '_' || to_char(v_week_end, 'YYYYMMDD');
    v_start_ts   := v_week_start::timestamp;
    v_end_ts     := (v_week_end::timestamp + time '23:59:59');

    RAISE NOTICE 'Baseline 周批次：%（% ~ %）', v_batch_id, v_start_ts, v_end_ts;

    -- 2) 可选校验 DWD 有无该周数据
    IF p_validate_dwd_batch THEN
        SELECT COUNT(*) INTO v_cnt_gantry_dwd
        FROM dwd.dwd_flow_gantry_weekly
        WHERE start_time >= v_start_ts AND start_time <= v_end_ts;

        SELECT COUNT(*) INTO v_cnt_od_dwd
        FROM dwd.dwd_od_weekly
        WHERE start_time >= v_start_ts AND start_time <= v_end_ts;

        IF (v_cnt_gantry_dwd = 0 AND v_cnt_od_dwd = 0) THEN
            RAISE EXCEPTION 'DWD 无该周数据（%）', v_batch_id;
        END IF;
    END IF;

    -- 3) baseline 是否已存在
    SELECT COUNT(*) INTO v_exist_gantry
      FROM baseline.baseflow_pattern_gantry g
      WHERE g.batch_id = v_batch_id;
    SELECT COUNT(*) INTO v_exist_ton
      FROM baseline.baseflow_pattern_tollsquare_on t
      WHERE t.batch_id = v_batch_id;
    SELECT COUNT(*) INTO v_exist_toff
      FROM baseline.baseflow_pattern_tollsquare_off t
      WHERE t.batch_id = v_batch_id;
    SELECT COUNT(*) INTO v_exist_od
      FROM baseline.baseflow_pattern_od o
      WHERE o.batch_id = v_batch_id;

    -- 工具过程：写状态
    PERFORM 1;  -- 占位

    -- ============ 门架 ============
    BEGIN
        IF v_exist_gantry > 0 AND NOT p_force_regenerate THEN
            v_rc := v_exist_gantry;
            IF p_update_status THEN
                -- 检查是否已存在记录
                SELECT bs.id INTO v_stat_id
                FROM baseline.baseflow_batch_stat bs
                WHERE bs.batch_id = v_batch_id AND bs.data_type = 'gantry'
                LIMIT 1;
                
                IF FOUND THEN
                    -- 更新已有记录
                    UPDATE baseline.baseflow_batch_stat
                    SET data_count = v_rc,
                        remark = 'existing',
                        generate_time = NOW()
                    WHERE id = v_stat_id;
                ELSE
                    -- 插入新记录
                    INSERT INTO baseline.baseflow_batch_stat 
                    (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                    VALUES (v_batch_id, 'gantry', v_start_ts, v_end_ts, v_rc, false, 'existing');
                END IF;
            END IF;
            RETURN QUERY SELECT v_batch_id, 'gantry'::varchar(20), 'existing'::varchar(20), v_rc, NULL::text;
        ELSE
            DELETE FROM baseline.baseflow_pattern_gantry g WHERE g.batch_id = v_batch_id;

            PERFORM public.user_generate_weekly_gantry_baseflow(v_batch_id, v_start_ts, v_end_ts);

            SELECT COUNT(*) INTO v_rc FROM baseline.baseflow_pattern_gantry g WHERE g.batch_id = v_batch_id;

            IF p_update_status THEN
                -- 检查是否已存在记录
                SELECT bs.id INTO v_stat_id
                FROM baseline.baseflow_batch_stat bs
                WHERE bs.batch_id = v_batch_id AND bs.data_type = 'gantry'
                LIMIT 1;
                
                IF FOUND THEN
                    -- 更新已有记录
                    UPDATE baseline.baseflow_batch_stat
                    SET data_count = v_rc,
                        remark = 'generated',
                        generate_time = NOW()
                    WHERE id = v_stat_id;
                ELSE
                    -- 插入新记录
                    INSERT INTO baseline.baseflow_batch_stat 
                    (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                    VALUES (v_batch_id, 'gantry', v_start_ts, v_end_ts, v_rc, false, 'generated');
                END IF;
            END IF;
            RETURN QUERY SELECT v_batch_id, 'gantry'::varchar(20), 'generated'::varchar(20), v_rc, NULL::text;
        END IF;
    EXCEPTION WHEN OTHERS THEN
        IF p_update_status THEN
            -- 检查是否已存在记录
            SELECT bs.id INTO v_stat_id
            FROM baseline.baseflow_batch_stat bs
            WHERE bs.batch_id = v_batch_id AND bs.data_type = 'gantry'
            LIMIT 1;
            
            IF FOUND THEN
                -- 更新已有记录
                UPDATE baseline.baseflow_batch_stat
                SET data_count = 0,
                    remark = 'failed: ' || SQLERRM,
                    generate_time = NOW()
                WHERE id = v_stat_id;
            ELSE
                -- 插入新记录
                INSERT INTO baseline.baseflow_batch_stat 
                (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                VALUES (v_batch_id, 'gantry', v_start_ts, v_end_ts, 0, false, 'failed: ' || SQLERRM);
            END IF;
        END IF;
        RETURN QUERY SELECT v_batch_id, 'gantry'::varchar(20), 'failed'::varchar(20), 0, SQLERRM;
    END;

    -- ============ 收费广场入口 ============
    BEGIN
        IF v_exist_ton > 0 AND NOT p_force_regenerate THEN
            v_rc := v_exist_ton;
            IF p_update_status THEN
                -- 检查是否已存在记录
                SELECT bs.id INTO v_stat_id
                FROM baseline.baseflow_batch_stat bs
                WHERE bs.batch_id = v_batch_id AND bs.data_type = 'tollsquare_on'
                LIMIT 1;
                
                IF FOUND THEN
                    -- 更新已有记录
                    UPDATE baseline.baseflow_batch_stat
                    SET data_count = v_rc,
                        remark = 'existing',
                        generate_time = NOW()
                    WHERE id = v_stat_id;
                ELSE
                    -- 插入新记录
                    INSERT INTO baseline.baseflow_batch_stat 
                    (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                    VALUES (v_batch_id, 'tollsquare_on', v_start_ts, v_end_ts, v_rc, false, 'existing');
                END IF;
            END IF;
            RETURN QUERY SELECT v_batch_id, 'tollsquare_on'::varchar(20), 'existing'::varchar(20), v_rc, NULL::text;
        ELSE
            DELETE FROM baseline.baseflow_pattern_tollsquare_on t WHERE t.batch_id = v_batch_id;

            PERFORM public.user_generate_weekly_tollsquare_on_baseflow(v_batch_id, v_start_ts, v_end_ts);

            SELECT COUNT(*) INTO v_rc FROM baseline.baseflow_pattern_tollsquare_on t WHERE t.batch_id = v_batch_id;

            IF p_update_status THEN
                -- 检查是否已存在记录
                SELECT bs.id INTO v_stat_id
                FROM baseline.baseflow_batch_stat bs
                WHERE bs.batch_id = v_batch_id AND bs.data_type = 'tollsquare_on'
                LIMIT 1;
                
                IF FOUND THEN
                    -- 更新已有记录
                    UPDATE baseline.baseflow_batch_stat
                    SET data_count = v_rc,
                        remark = 'generated',
                        generate_time = NOW()
                    WHERE id = v_stat_id;
                ELSE
                    -- 插入新记录
                    INSERT INTO baseline.baseflow_batch_stat 
                    (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                    VALUES (v_batch_id, 'tollsquare_on', v_start_ts, v_end_ts, v_rc, false, 'generated');
                END IF;
            END IF;
            RETURN QUERY SELECT v_batch_id, 'tollsquare_on'::varchar(20), 'generated'::varchar(20), v_rc, NULL::text;
        END IF;
    EXCEPTION WHEN OTHERS THEN
        IF p_update_status THEN
            -- 检查是否已存在记录
            SELECT bs.id INTO v_stat_id
            FROM baseline.baseflow_batch_stat bs
            WHERE bs.batch_id = v_batch_id AND bs.data_type = 'tollsquare_on'
            LIMIT 1;
            
            IF FOUND THEN
                -- 更新已有记录
                UPDATE baseline.baseflow_batch_stat
                SET data_count = 0,
                    remark = 'failed: ' || SQLERRM,
                    generate_time = NOW()
                WHERE id = v_stat_id;
            ELSE
                -- 插入新记录
                INSERT INTO baseline.baseflow_batch_stat 
                (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                VALUES (v_batch_id, 'tollsquare_on', v_start_ts, v_end_ts, 0, false, 'failed: ' || SQLERRM);
            END IF;
        END IF;
        RETURN QUERY SELECT v_batch_id, 'tollsquare_on'::varchar(20), 'failed'::varchar(20), 0, SQLERRM;
    END;

    -- ============ 收费广场出口 ============
    BEGIN
        IF v_exist_toff > 0 AND NOT p_force_regenerate THEN
            v_rc := v_exist_toff;
            IF p_update_status THEN
                -- 检查是否已存在记录
                SELECT bs.id INTO v_stat_id
                FROM baseline.baseflow_batch_stat bs
                WHERE bs.batch_id = v_batch_id AND bs.data_type = 'tollsquare_off'
                LIMIT 1;
                
                IF FOUND THEN
                    -- 更新已有记录
                    UPDATE baseline.baseflow_batch_stat
                    SET data_count = v_rc,
                        remark = 'existing',
                        generate_time = NOW()
                    WHERE id = v_stat_id;
                ELSE
                    -- 插入新记录
                    INSERT INTO baseline.baseflow_batch_stat 
                    (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                    VALUES (v_batch_id, 'tollsquare_off', v_start_ts, v_end_ts, v_rc, false, 'existing');
                END IF;
            END IF;
            RETURN QUERY SELECT v_batch_id, 'tollsquare_off'::varchar(20), 'existing'::varchar(20), v_rc, NULL::text;
        ELSE
            DELETE FROM baseline.baseflow_pattern_tollsquare_off t WHERE t.batch_id = v_batch_id;

            PERFORM public.user_generate_weekly_tollsquare_off_baseflow(v_batch_id, v_start_ts, v_end_ts);

            SELECT COUNT(*) INTO v_rc FROM baseline.baseflow_pattern_tollsquare_off t WHERE t.batch_id = v_batch_id;

            IF p_update_status THEN
                -- 检查是否已存在记录
                SELECT bs.id INTO v_stat_id
                FROM baseline.baseflow_batch_stat bs
                WHERE bs.batch_id = v_batch_id AND bs.data_type = 'tollsquare_off'
                LIMIT 1;
                
                IF FOUND THEN
                    -- 更新已有记录
                    UPDATE baseline.baseflow_batch_stat
                    SET data_count = v_rc,
                        remark = 'generated',
                        generate_time = NOW()
                    WHERE id = v_stat_id;
                ELSE
                    -- 插入新记录
                    INSERT INTO baseline.baseflow_batch_stat 
                    (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                    VALUES (v_batch_id, 'tollsquare_off', v_start_ts, v_end_ts, v_rc, false, 'generated');
                END IF;
            END IF;
            RETURN QUERY SELECT v_batch_id, 'tollsquare_off'::varchar(20), 'generated'::varchar(20), v_rc, NULL::text;
        END IF;
    EXCEPTION WHEN OTHERS THEN
        IF p_update_status THEN
            -- 检查是否已存在记录
            SELECT bs.id INTO v_stat_id
            FROM baseline.baseflow_batch_stat bs
            WHERE bs.batch_id = v_batch_id AND bs.data_type = 'tollsquare_off'
            LIMIT 1;
            
            IF FOUND THEN
                -- 更新已有记录
                UPDATE baseline.baseflow_batch_stat
                SET data_count = 0,
                    remark = 'failed: ' || SQLERRM,
                    generate_time = NOW()
                WHERE id = v_stat_id;
            ELSE
                -- 插入新记录
                INSERT INTO baseline.baseflow_batch_stat 
                (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                VALUES (v_batch_id, 'tollsquare_off', v_start_ts, v_end_ts, 0, false, 'failed: ' || SQLERRM);
            END IF;
        END IF;
        RETURN QUERY SELECT v_batch_id, 'tollsquare_off'::varchar(20), 'failed'::varchar(20), 0, SQLERRM;
    END;

    -- ============ OD ============
    BEGIN
        IF v_exist_od > 0 AND NOT p_force_regenerate THEN
            v_rc := v_exist_od;
            IF p_update_status THEN
                -- 检查是否已存在记录
                SELECT bs.id INTO v_stat_id
                FROM baseline.baseflow_batch_stat bs
                WHERE bs.batch_id = v_batch_id AND bs.data_type = 'od'
                LIMIT 1;
                
                IF FOUND THEN
                    -- 更新已有记录
                    UPDATE baseline.baseflow_batch_stat
                    SET data_count = v_rc,
                        remark = 'existing',
                        generate_time = NOW()
                    WHERE id = v_stat_id;
                ELSE
                    -- 插入新记录
                    INSERT INTO baseline.baseflow_batch_stat 
                    (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                    VALUES (v_batch_id, 'od', v_start_ts, v_end_ts, v_rc, false, 'existing');
                END IF;
            END IF;
            RETURN QUERY SELECT v_batch_id, 'od'::varchar(20), 'existing'::varchar(20), v_rc, NULL::text;
        ELSE
            DELETE FROM baseline.baseflow_pattern_od o WHERE o.batch_id = v_batch_id;

            PERFORM public.user_generate_weekly_od_baseflow(v_batch_id, v_start_ts, v_end_ts);

            SELECT COUNT(*) INTO v_rc FROM baseline.baseflow_pattern_od o WHERE o.batch_id = v_batch_id;

            IF p_update_status THEN
                -- 检查是否已存在记录
                SELECT bs.id INTO v_stat_id
                FROM baseline.baseflow_batch_stat bs
                WHERE bs.batch_id = v_batch_id AND bs.data_type = 'od'
                LIMIT 1;
                
                IF FOUND THEN
                    -- 更新已有记录
                    UPDATE baseline.baseflow_batch_stat
                    SET data_count = v_rc,
                        remark = 'generated',
                        generate_time = NOW()
                    WHERE id = v_stat_id;
                ELSE
                    -- 插入新记录
                    INSERT INTO baseline.baseflow_batch_stat 
                    (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                    VALUES (v_batch_id, 'od', v_start_ts, v_end_ts, v_rc, false, 'generated');
                END IF;
            END IF;
            RETURN QUERY SELECT v_batch_id, 'od'::varchar(20), 'generated'::varchar(20), v_rc, NULL::text;
        END IF;
    EXCEPTION WHEN OTHERS THEN
        IF p_update_status THEN
            -- 检查是否已存在记录
            SELECT bs.id INTO v_stat_id
            FROM baseline.baseflow_batch_stat bs
            WHERE bs.batch_id = v_batch_id AND bs.data_type = 'od'
            LIMIT 1;
            
            IF FOUND THEN
                -- 更新已有记录
                UPDATE baseline.baseflow_batch_stat
                SET data_count = 0,
                    remark = 'failed: ' || SQLERRM,
                    generate_time = NOW()
                WHERE id = v_stat_id;
            ELSE
                -- 插入新记录
                INSERT INTO baseline.baseflow_batch_stat 
                (batch_id, data_type, start_time, end_time, data_count, is_latest, remark)
                VALUES (v_batch_id, 'od', v_start_ts, v_end_ts, 0, false, 'failed: ' || SQLERRM);
            END IF;
        END IF;
        RETURN QUERY SELECT v_batch_id, 'od'::varchar(20), 'failed'::varchar(20), 0, SQLERRM;
    END;
END;
$$;

-- 便捷入口：字符串日期
CREATE OR REPLACE FUNCTION public.user_generate_new_weekly_baseline_by_date(
    p_batch_start_date_str varchar(10),
    p_force_regenerate boolean DEFAULT false,
    p_validate_dwd_batch boolean DEFAULT true,
    p_update_status boolean DEFAULT true
) RETURNS TABLE (
    batch_id varchar(20),
    dimension varchar(20),
    status varchar(20),
    record_count integer,
    error_message text
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT * FROM public.user_generate_new_weekly_baseline(
        p_batch_start_date_str::date,
        p_force_regenerate,
        p_validate_dwd_batch,
        p_update_status
    );
END;
$$;

COMMENT ON FUNCTION public.user_generate_new_weekly_baseline(date, boolean, boolean, boolean)
IS '按自然周生成四类baseline（可选择校验DWD、强制重算、写入状态）。不计算KPI。';

COMMENT ON FUNCTION public.user_generate_new_weekly_baseline_by_date(varchar, boolean, boolean, boolean)
IS '字符串日期入口，等同 user_generate_new_weekly_baseline。';