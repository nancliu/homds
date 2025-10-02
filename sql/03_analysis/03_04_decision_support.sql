-- ============================================================================
-- 模块 ⑤：决策支持模块 (Decision Support Module)
-- G4202 专项 - 安全风险评估与优化建议
--
-- 版本: v1.0
-- 日期: 2025-10-02
-- 说明: 安全风险评估、优化建议生成、成本效益分析
-- ============================================================================

-- ============================================================================
-- 1. 安全风险评估函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.assess_safety_risk(
    p_unit_id VARCHAR(50),
    p_assessment_date DATE DEFAULT CURRENT_DATE
) RETURNS TABLE (
    unit_id VARCHAR(50),
    assessment_date DATE,
    risk_level VARCHAR(20),
    risk_score NUMERIC,
    geometric_risk NUMERIC,
    traffic_risk NUMERIC,
    incident_risk NUMERIC,
    risk_factors TEXT[],
    recommendations TEXT
) AS $$
DECLARE
    v_geometric_risk NUMERIC;
    v_traffic_risk NUMERIC;
    v_incident_risk NUMERIC;
    v_total_risk NUMERIC;
    v_risk_level VARCHAR(20);
    v_risk_factors TEXT[];
    v_recommendations TEXT;
BEGIN
    -- 几何风险评估（基于节点类型和结构复杂度）
    SELECT
        CASE nu.node_type
            WHEN 'diverging' THEN 35
            WHEN 'merging' THEN 40
            WHEN 'lane_decrease' THEN 45
            WHEN 'lane_increase' THEN 30
            ELSE 20
        END +
        CASE
            WHEN nu.total_in_lanes + nu.total_out_lanes > 8 THEN 15
            WHEN nu.total_in_lanes + nu.total_out_lanes > 6 THEN 10
            ELSE 5
        END
    INTO v_geometric_risk
    FROM dim.multiscale_node_units nu
    WHERE nu.unit_id = p_unit_id;

    -- 交通流风险评估（基于历史V/C比和瓶颈频率）
    SELECT
        CASE
            WHEN AVG(avg_vc_ratio) > 0.90 THEN 50
            WHEN AVG(avg_vc_ratio) > 0.80 THEN 40
            WHEN AVG(avg_vc_ratio) > 0.70 THEN 30
            ELSE 20
        END
    INTO v_traffic_risk
    FROM highway.baseline_node_aggregated bn
    WHERE bn.unit_id = p_unit_id;

    -- 事故风险评估（简化版：基于节点类型历史统计）
    v_incident_risk := CASE
        WHEN v_geometric_risk > 50 AND v_traffic_risk > 40 THEN 40
        WHEN v_geometric_risk > 40 OR v_traffic_risk > 40 THEN 30
        ELSE 20
    END;

    -- 综合风险评分
    v_total_risk := (v_geometric_risk * 0.3 + v_traffic_risk * 0.5 + v_incident_risk * 0.2);

    -- 风险等级判定
    v_risk_level := CASE
        WHEN v_total_risk >= 70 THEN 'critical'
        WHEN v_total_risk >= 50 THEN 'high'
        WHEN v_total_risk >= 30 THEN 'medium'
        ELSE 'low'
    END;

    -- 风险因素识别
    v_risk_factors := ARRAY[]::TEXT[];
    IF v_geometric_risk > 40 THEN
        v_risk_factors := array_append(v_risk_factors, '几何结构复杂');
    END IF;
    IF v_traffic_risk > 40 THEN
        v_risk_factors := array_append(v_risk_factors, '交通流量大，V/C比高');
    END IF;
    IF v_incident_risk > 30 THEN
        v_risk_factors := array_append(v_risk_factors, '事故风险较高');
    END IF;

    -- 建议生成
    v_recommendations := CASE
        WHEN v_risk_level = 'critical' THEN '紧急：建议立即实施交通管制和安全改造'
        WHEN v_risk_level = 'high' THEN '重要：建议3个月内完成安全评估并制定改造方案'
        WHEN v_risk_level = 'medium' THEN '一般：建议6个月内进行重点监控'
        ELSE '低风险：保持常规监控'
    END;

    -- 删除当天旧评估记录（如存在）
    DELETE FROM highway.safety_risk_assessment sra
    WHERE sra.unit_id = p_unit_id AND sra.assessment_date = p_assessment_date;

    -- 插入新评估记录
    INSERT INTO highway.safety_risk_assessment (
        unit_id, assessment_date, risk_level, risk_score,
        geometric_risk, traffic_risk, incident_risk,
        risk_factors, recommendations
    ) VALUES (
        p_unit_id, p_assessment_date, v_risk_level, v_total_risk,
        v_geometric_risk, v_traffic_risk, v_incident_risk,
        v_risk_factors, v_recommendations
    );

    -- 返回结果
    RETURN QUERY
    SELECT
        p_unit_id,
        p_assessment_date,
        v_risk_level,
        ROUND(v_total_risk, 2),
        ROUND(v_geometric_risk, 2),
        ROUND(v_traffic_risk, 2),
        ROUND(v_incident_risk, 2),
        v_risk_factors,
        v_recommendations;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.assess_safety_risk IS 'G4202 安全风险评估：几何+交通+事故综合评分';

-- ============================================================================
-- 2. 优化建议生成函数
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.generate_optimization_recommendation(
    p_target_type VARCHAR(20),
    p_target_id VARCHAR(50),
    p_category VARCHAR(50),
    p_priority_level VARCHAR(20) DEFAULT 'medium'
) RETURNS INTEGER AS $$
DECLARE
    v_rec_id INTEGER;
    v_title VARCHAR(200);
    v_description TEXT;
    v_estimated_cost NUMERIC;
    v_expected_benefit NUMERIC;
BEGIN
    -- 根据类别生成建议标题和描述
    CASE p_category
        WHEN 'capacity' THEN
            v_title := format('%s 容量扩充建议', p_target_id);
            v_description := '建议增加车道或优化交通组织以提升通行能力';
            v_estimated_cost := 5000000;  -- 500万
            v_expected_benefit := 3000000; -- 300万/年
        WHEN 'safety' THEN
            v_title := format('%s 安全改造建议', p_target_id);
            v_description := '建议实施安全设施改造，包括标志标线、护栏等';
            v_estimated_cost := 1000000;  -- 100万
            v_expected_benefit := 800000;  -- 80万/年
        WHEN 'efficiency' THEN
            v_title := format('%s 效率提升建议', p_target_id);
            v_description := '建议优化信号配时或实施智能交通管理';
            v_estimated_cost := 500000;   -- 50万
            v_expected_benefit := 600000;  -- 60万/年
        ELSE
            v_title := format('%s 综合改善建议', p_target_id);
            v_description := '建议进行综合评估和改造';
            v_estimated_cost := 2000000;
            v_expected_benefit := 1500000;
    END CASE;

    -- 插入优化建议
    INSERT INTO highway.optimization_recommendations (
        target_type, target_id, recommendation_date,
        priority_level, category, title, description,
        estimated_cost, expected_benefit,
        cost_benefit_ratio,
        payback_period_months,
        status
    ) VALUES (
        p_target_type, p_target_id, CURRENT_DATE,
        p_priority_level, p_category, v_title, v_description,
        v_estimated_cost, v_expected_benefit,
        v_expected_benefit / NULLIF(v_estimated_cost, 0),
        ROUND(v_estimated_cost / NULLIF(v_expected_benefit / 12, 0))::INTEGER,
        'pending'
    )
    RETURNING id INTO v_rec_id;

    RETURN v_rec_id;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.generate_optimization_recommendation IS 'G4202 优化建议生成：容量/安全/效率类别';

-- ============================================================================
-- 3. 批量安全风险评估
-- ============================================================================

CREATE OR REPLACE FUNCTION highway.batch_assess_safety_risks(
    p_assessment_date DATE DEFAULT CURRENT_DATE,
    p_route_code VARCHAR(20) DEFAULT 'G4202'
) RETURNS TABLE (
    total_assessed INTEGER,
    critical_count INTEGER,
    high_count INTEGER,
    medium_count INTEGER,
    low_count INTEGER
) AS $$
DECLARE
    v_unit_record RECORD;
    v_total INTEGER := 0;
    v_critical INTEGER := 0;
    v_high INTEGER := 0;
    v_medium INTEGER := 0;
    v_low INTEGER := 0;
    v_risk_result RECORD;
BEGIN
    -- 遍历所有节点
    FOR v_unit_record IN
        SELECT unit_id
        FROM dim.multiscale_node_units
        WHERE route_code = p_route_code
    LOOP
        v_total := v_total + 1;

        -- 评估风险
        SELECT * INTO v_risk_result
        FROM highway.assess_safety_risk(v_unit_record.unit_id, p_assessment_date);

        -- 统计风险等级
        CASE v_risk_result.risk_level
            WHEN 'critical' THEN v_critical := v_critical + 1;
            WHEN 'high' THEN v_high := v_high + 1;
            WHEN 'medium' THEN v_medium := v_medium + 1;
            WHEN 'low' THEN v_low := v_low + 1;
        END CASE;
    END LOOP;

    -- 返回统计结果
    RETURN QUERY
    SELECT v_total, v_critical, v_high, v_medium, v_low;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION highway.batch_assess_safety_risks IS 'G4202 批量安全风险评估：评估所有节点';

-- ============================================================================
-- 4. 决策支持汇总视图
-- ============================================================================

CREATE OR REPLACE VIEW highway.v_decision_support_dashboard AS
WITH risk_summary AS (
    SELECT
        COUNT(*) as total_units,
        COUNT(*) FILTER (WHERE risk_level = 'critical') as critical_units,
        COUNT(*) FILTER (WHERE risk_level = 'high') as high_units,
        AVG(risk_score) as avg_risk_score
    FROM highway.safety_risk_assessment
    WHERE assessment_date >= CURRENT_DATE - INTERVAL '30 days'
),
recommendation_summary AS (
    SELECT
        COUNT(*) as total_recommendations,
        COUNT(*) FILTER (WHERE priority_level = 'urgent') as urgent_count,
        COUNT(*) FILTER (WHERE status = 'pending') as pending_count,
        SUM(estimated_cost) as total_estimated_cost,
        SUM(expected_benefit) as total_expected_benefit
    FROM highway.optimization_recommendations
    WHERE recommendation_date >= CURRENT_DATE - INTERVAL '90 days'
)
SELECT
    'risk_summary' as summary_type,
    rs.total_units as metric_value,
    rs.critical_units as critical_items,
    ROUND(rs.avg_risk_score, 2) as avg_score,
    NULL::BIGINT as total_cost,
    NULL::BIGINT as total_benefit
FROM risk_summary rs
UNION ALL
SELECT
    'recommendation_summary',
    recs.total_recommendations,
    recs.urgent_count,
    NULL,
    recs.total_estimated_cost,
    recs.total_expected_benefit
FROM recommendation_summary recs;

COMMENT ON VIEW highway.v_decision_support_dashboard IS 'G4202 决策支持仪表板：风险+建议汇总';

-- ============================================================================
-- 成功消息
-- ============================================================================

DO $$
BEGIN
    RAISE NOTICE '✅ 模块⑤ 决策支持模块函数创建成功！';
    RAISE NOTICE '   - highway.assess_safety_risk(unit, date)  安全风险评估';
    RAISE NOTICE '   - highway.generate_optimization_recommendation(type, id, category, priority)  优化建议生成';
    RAISE NOTICE '   - highway.batch_assess_safety_risks(date, route)  批量风险评估';
    RAISE NOTICE '   - highway.v_decision_support_dashboard  决策支持仪表板视图';
    RAISE NOTICE '';
    RAISE NOTICE '所有5个模块已完成！';
END $$;
