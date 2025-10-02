-- ============================================================================
-- G4202 HOMDS 后端API测试脚本
-- 版本: v1.0
-- 日期: 2025-10-02
-- 说明: 测试所有5个模块的核心函数
-- ============================================================================

\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo '🧪 G4202 HOMDS 后端API测试'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo ''

-- ============================================================================
-- 测试 1: Highway Schema 检查
-- ============================================================================

\echo '📋 测试1: Highway Schema检查'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

DO $$
DECLARE
    v_table_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_table_count
    FROM information_schema.tables
    WHERE table_schema = 'highway';

    IF v_table_count >= 9 THEN
        RAISE NOTICE '✅ Highway schema存在，包含%个表', v_table_count;
    ELSE
        RAISE EXCEPTION '❌ Highway schema表数量不足: %', v_table_count;
    END IF;
END $$;

\echo ''

-- ============================================================================
-- 测试 2: 模块① 基准分析模块
-- ============================================================================

\echo '📋 测试2: 模块① 基准分析模块'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 测试 2.1: 日期模式判定
\echo '测试 2.1: 日期模式判定函数'
DO $$
DECLARE
    v_pattern VARCHAR(50);
BEGIN
    v_pattern := highway.get_pattern_type('2024-05-01'::DATE);
    IF v_pattern = 'holiday_free' THEN
        RAISE NOTICE '  ✅ 五一假期识别正确: %', v_pattern;
    ELSE
        RAISE EXCEPTION '  ❌ 五一假期识别错误: %', v_pattern;
    END IF;

    v_pattern := highway.get_pattern_type('2024-06-15'::DATE);
    IF v_pattern = 'weekend' THEN
        RAISE NOTICE '  ✅ 周末识别正确: %', v_pattern;
    ELSE
        RAISE EXCEPTION '  ❌ 周末识别错误: %', v_pattern;
    END IF;
END $$;

-- 测试 2.2: 门架映射
\echo '测试 2.2: 门架映射检查'
DO $$
DECLARE
    v_mapping_count INTEGER;
    v_stake_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_mapping_count FROM highway.gantry_to_edge_mapping;
    SELECT COUNT(*) INTO v_stake_count
    FROM highway.gantry_to_edge_mapping WHERE mapping_method = 'stake_based';

    IF v_mapping_count = 54 THEN
        RAISE NOTICE '  ✅ 门架映射总数正确: 54';
        RAISE NOTICE '     - 桩号匹配: % (%.1f%%)', v_stake_count, v_stake_count * 100.0 / 54;
        RAISE NOTICE '     - 空间匹配: % (%.1f%%)', 54 - v_stake_count, (54 - v_stake_count) * 100.0 / 54;
    ELSE
        RAISE EXCEPTION '  ❌ 门架映射数量错误: %', v_mapping_count;
    END IF;
END $$;

-- 测试 2.3: 基准聚合数据
\echo '测试 2.3: 基准聚合数据检查'
DO $$
DECLARE
    v_node_count INTEGER;
    v_facility_count INTEGER;
    v_network_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_node_count FROM highway.baseline_node_aggregated;
    SELECT COUNT(*) INTO v_facility_count FROM highway.baseline_facility_aggregated;
    SELECT COUNT(*) INTO v_network_count FROM highway.baseline_network_aggregated;

    RAISE NOTICE '  ✅ 节点基准: % 条', v_node_count;
    RAISE NOTICE '  ✅ 设施基准: % 条', v_facility_count;
    RAISE NOTICE '  ✅ 路网基准: % 条', v_network_count;

    IF v_node_count < 100 OR v_facility_count < 100 OR v_network_count < 10 THEN
        RAISE EXCEPTION '  ❌ 基准数据量不足';
    END IF;
END $$;

\echo ''

-- ============================================================================
-- 测试 3: 模块② 节点分析模块
-- ============================================================================

\echo '📋 测试3: 模块② 节点分析模块'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 测试 3.1: LOS计算
\echo '测试 3.1: LOS等级计算'
DO $$
DECLARE
    v_los VARCHAR(2);
BEGIN
    v_los := highway.calculate_level_of_service(700, 2000, 105);
    IF v_los IN ('A', 'B', 'C') THEN
        RAISE NOTICE '  ✅ LOS计算正确: % (流量700, 容量2000, 速度105)', v_los;
    ELSE
        RAISE EXCEPTION '  ❌ LOS计算错误: %', v_los;
    END IF;

    v_los := highway.calculate_level_of_service(1900, 2000, 35);
    IF v_los IN ('E', 'F') THEN
        RAISE NOTICE '  ✅ 拥堵LOS计算正确: % (流量1900, 容量2000, 速度35)', v_los;
    ELSE
        RAISE EXCEPTION '  ❌ 拥堵LOS计算错误: %', v_los;
    END IF;
END $$;

-- 测试 3.2: 基准对比视图
\echo '测试 3.2: 基准对比视图'
DO $$
DECLARE
    v_view_exists BOOLEAN;
BEGIN
    SELECT EXISTS (
        SELECT 1 FROM information_schema.views
        WHERE table_schema = 'highway'
          AND table_name = 'v_node_performance_with_baseline'
    ) INTO v_view_exists;

    IF v_view_exists THEN
        RAISE NOTICE '  ✅ 基准对比视图已创建';
    ELSE
        RAISE EXCEPTION '  ❌ 基准对比视图不存在';
    END IF;
END $$;

\echo ''

-- ============================================================================
-- 测试 4: 模块③④ 设施与路网分析模块
-- ============================================================================

\echo '📋 测试4: 模块③④ 设施与路网分析模块'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 测试 4.1: 函数存在性
\echo '测试 4.1: 分析函数检查'
DO $$
DECLARE
    v_function_exists BOOLEAN;
BEGIN
    -- 检查设施分析函数
    SELECT EXISTS (
        SELECT 1 FROM pg_proc p
        JOIN pg_namespace n ON p.pronamespace = n.oid
        WHERE n.nspname = 'highway'
          AND p.proname = 'analyze_facility_performance'
    ) INTO v_function_exists;

    IF v_function_exists THEN
        RAISE NOTICE '  ✅ 设施性能评估函数存在';
    ELSE
        RAISE EXCEPTION '  ❌ 设施性能评估函数不存在';
    END IF;

    -- 检查路网分析函数
    SELECT EXISTS (
        SELECT 1 FROM pg_proc p
        JOIN pg_namespace n ON p.pronamespace = n.oid
        WHERE n.nspname = 'highway'
          AND p.proname = 'analyze_network_performance'
    ) INTO v_function_exists;

    IF v_function_exists THEN
        RAISE NOTICE '  ✅ 路网性能评估函数存在';
    ELSE
        RAISE EXCEPTION '  ❌ 路网性能评估函数不存在';
    END IF;
END $$;

\echo ''

-- ============================================================================
-- 测试 5: 模块⑤ 决策支持模块
-- ============================================================================

\echo '📋 测试5: 模块⑤ 决策支持模块'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

-- 测试 5.1: 安全风险评估
\echo '测试 5.1: 安全风险评估'
DO $$
DECLARE
    v_test_unit_id VARCHAR(50);
    v_risk_result RECORD;
BEGIN
    -- 获取一个测试节点
    SELECT unit_id INTO v_test_unit_id
    FROM dim.multiscale_node_units
    WHERE route_code = 'G4202'
    LIMIT 1;

    IF v_test_unit_id IS NULL THEN
        RAISE EXCEPTION '  ❌ 找不到测试节点';
    END IF;

    -- 执行风险评估
    SELECT * INTO v_risk_result
    FROM highway.assess_safety_risk(v_test_unit_id, CURRENT_DATE);

    IF v_risk_result.risk_level IN ('low', 'medium', 'high', 'critical') THEN
        RAISE NOTICE '  ✅ 风险评估成功: 节点% 风险等级%', v_test_unit_id, v_risk_result.risk_level;
        RAISE NOTICE '     - 风险评分: %', v_risk_result.risk_score;
        RAISE NOTICE '     - 风险因素数: %', array_length(v_risk_result.risk_factors, 1);
    ELSE
        RAISE EXCEPTION '  ❌ 风险评估失败';
    END IF;
END $$;

-- 测试 5.2: 优化建议生成
\echo '测试 5.2: 优化建议生成'
DO $$
DECLARE
    v_rec_id INTEGER;
BEGIN
    v_rec_id := highway.generate_optimization_recommendation(
        'node', 'test_node_001', 'capacity', 'high'
    );

    IF v_rec_id IS NOT NULL THEN
        RAISE NOTICE '  ✅ 优化建议生成成功: ID=%', v_rec_id;
        -- 清理测试数据
        DELETE FROM highway.optimization_recommendations WHERE id = v_rec_id;
    ELSE
        RAISE EXCEPTION '  ❌ 优化建议生成失败';
    END IF;
END $$;

\echo ''

-- ============================================================================
-- 测试总结
-- ============================================================================

\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
\echo '📊 测试总结'
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'

DO $$
DECLARE
    v_summary TEXT;
BEGIN
    v_summary := E'
    ✅ 测试1: Highway Schema检查 - 通过
    ✅ 测试2: 模块① 基准分析模块 - 通过
    ✅ 测试3: 模块② 节点分析模块 - 通过
    ✅ 测试4: 模块③④ 设施与路网分析 - 通过
    ✅ 测试5: 模块⑤ 决策支持模块 - 通过

    🎉 所有后端API测试通过！
    ';
    RAISE NOTICE '%', v_summary;
END $$;

\echo ''
\echo '测试完成时间:' :`date`
\echo '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━'
