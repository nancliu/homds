-- =====================================================================
-- Highway Schema: 路线编码映射表
-- =====================================================================
-- 用途：解决 DIM schema 和 Baseline schema 中路线编码格式不一致问题
-- 版本：v0.6.0
-- 创建日期：2025-10-02
-- Phase：2A - 多尺度聚合实现
-- 参考文档：docs/03-开发方案/Phase2A-路线编码映射问题.md
-- =====================================================================

-- 确保 highway schema 存在
CREATE SCHEMA IF NOT EXISTS highway;

-- =====================================================================
-- 1. 创建路线编码映射表
-- =====================================================================

DROP TABLE IF EXISTS highway.route_code_mapping CASCADE;

CREATE TABLE highway.route_code_mapping (
    dim_route_code VARCHAR(20) NOT NULL,         -- DIM schema 中的路线编码（如 G5, G4202, SA2）
    baseline_code_prefix VARCHAR(10) NOT NULL,   -- Baseline schema 中的编码前缀（如 G0005, G4201）
    mapping_type VARCHAR(20),                    -- 映射类型：exact/alias/legacy/unknown
    notes TEXT,                                  -- 备注说明
    verified BOOLEAN DEFAULT FALSE,              -- 是否已验证
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (dim_route_code, baseline_code_prefix)
);

COMMENT ON TABLE highway.route_code_mapping IS
'路线编码映射表：DIM schema 路线编码 → Baseline schema 编码前缀';

COMMENT ON COLUMN highway.route_code_mapping.dim_route_code IS
'DIM schema 中的路线编码（如 G5, G4202, SA2）';

COMMENT ON COLUMN highway.route_code_mapping.baseline_code_prefix IS
'Baseline schema 中的编码前缀（如 G0005, G4201, S4202）';

COMMENT ON COLUMN highway.route_code_mapping.mapping_type IS
'映射类型：exact=完全匹配, alias=别名, legacy=历史编码, unknown=待确认';

COMMENT ON COLUMN highway.route_code_mapping.verified IS
'是否已通过数据验证';

-- 创建索引
CREATE INDEX idx_route_code_mapping_dim ON highway.route_code_mapping(dim_route_code);
CREATE INDEX idx_route_code_mapping_baseline ON highway.route_code_mapping(baseline_code_prefix);

-- =====================================================================
-- 2. 插入初始映射关系（基于已知数据）
-- =====================================================================

INSERT INTO highway.route_code_mapping (dim_route_code, baseline_code_prefix, mapping_type, notes, verified)
VALUES
    -- 已确认映射（基于数据分析）
    ('G5', 'G0005', 'exact', '京昆高速 - 直接映射（零填充）', TRUE),
    ('G76', 'G0076', 'exact', '厦蓉高速 - 直接映射（零填充）', TRUE),
    ('S81', 'S0081', 'exact', '德会高速 - 直接映射（零填充）', TRUE),

    -- 待验证映射（需要进一步确认）
    ('G4202', 'G4201', 'alias', '成都绕城高速 - 可能的主编码', FALSE),
    ('G4202', 'S4202', 'alias', '成都绕城高速 - 可能的省道编码', FALSE),

    -- 缺失映射（标记但无对应数据）
    ('SA2', 'SA002', 'unknown', '成都第二绕城 - 推测编码（未在baseline中找到数据）', FALSE),
    ('G4215', 'G4215', 'unknown', '蓉遵高速 - 推测编码（未在baseline中找到数据）', FALSE),
    ('S4', 'S0004', 'unknown', '省道4 - 推测编码（未在baseline中找到数据）', FALSE),
    ('G5013', 'G5013', 'unknown', 'G5013 - 推测编码（未在baseline中找到数据）', FALSE),
    ('G42', 'G0042', 'unknown', '沪蓉高速 - 推测编码（未在baseline中找到数据）', FALSE)
ON CONFLICT (dim_route_code, baseline_code_prefix) DO NOTHING;

-- =====================================================================
-- 3. 创建辅助查询视图
-- =====================================================================

-- 视图：路线编码映射汇总
CREATE OR REPLACE VIEW highway.v_route_code_mapping_summary AS
SELECT
    rcm.dim_route_code,
    ARRAY_AGG(rcm.baseline_code_prefix ORDER BY rcm.baseline_code_prefix) AS baseline_prefixes,
    COUNT(DISTINCT rcm.baseline_code_prefix) AS prefix_count,
    MAX(rcm.mapping_type) AS mapping_type,
    BOOL_OR(rcm.verified) AS has_verified_mapping,
    STRING_AGG(DISTINCT rcm.notes, '; ' ORDER BY rcm.notes) AS notes
FROM highway.route_code_mapping rcm
GROUP BY rcm.dim_route_code
ORDER BY rcm.dim_route_code;

COMMENT ON VIEW highway.v_route_code_mapping_summary IS
'路线编码映射汇总：每个DIM路线编码对应的所有baseline前缀';

-- =====================================================================
-- 4. 创建映射查询函数
-- =====================================================================

-- 函数：根据 DIM 路线编码获取所有 baseline 前缀
CREATE OR REPLACE FUNCTION highway.get_baseline_prefixes(
    p_dim_route_code VARCHAR
)
RETURNS VARCHAR[] AS $$
DECLARE
    v_prefixes VARCHAR[];
BEGIN
    SELECT ARRAY_AGG(baseline_code_prefix)
    INTO v_prefixes
    FROM highway.route_code_mapping
    WHERE dim_route_code = p_dim_route_code
      AND verified = TRUE;  -- 只返回已验证的映射

    RETURN COALESCE(v_prefixes, ARRAY[]::VARCHAR[]);
END;
$$ LANGUAGE plpgsql IMMUTABLE;

COMMENT ON FUNCTION highway.get_baseline_prefixes(VARCHAR) IS
'根据 DIM 路线编码获取所有已验证的 baseline 编码前缀数组';

-- 函数：根据 baseline 前缀获取 DIM 路线编码
CREATE OR REPLACE FUNCTION highway.get_dim_route_code(
    p_baseline_prefix VARCHAR
)
RETURNS VARCHAR AS $$
DECLARE
    v_route_code VARCHAR;
BEGIN
    SELECT dim_route_code
    INTO v_route_code
    FROM highway.route_code_mapping
    WHERE baseline_code_prefix = p_baseline_prefix
      AND verified = TRUE
    LIMIT 1;

    RETURN v_route_code;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

COMMENT ON FUNCTION highway.get_dim_route_code(VARCHAR) IS
'根据 baseline 编码前缀获取 DIM 路线编码';

-- =====================================================================
-- 5. 验证映射的辅助查询
-- =====================================================================

-- 查询示例：检查哪些路线编码缺少验证
-- SELECT * FROM highway.v_route_code_mapping_summary
-- WHERE has_verified_mapping = FALSE;

-- 查询示例：测试映射函数
-- SELECT 'G4202' AS route, highway.get_baseline_prefixes('G4202') AS prefixes;

-- 查询示例：查看所有映射关系
-- SELECT * FROM highway.route_code_mapping ORDER BY dim_route_code, baseline_code_prefix;

-- =====================================================================
-- 完成提示
-- =====================================================================
DO $$
BEGIN
    RAISE NOTICE '========================================';
    RAISE NOTICE '路线编码映射表创建完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '已创建：';
    RAISE NOTICE '  - 表: highway.route_code_mapping';
    RAISE NOTICE '  - 视图: highway.v_route_code_mapping_summary';
    RAISE NOTICE '  - 函数: highway.get_baseline_prefixes(route_code)';
    RAISE NOTICE '  - 函数: highway.get_dim_route_code(baseline_prefix)';
    RAISE NOTICE '';
    RAISE NOTICE '初始映射数据：';
    RAISE NOTICE '  - 已验证: 3条 (G5, G76, S81)';
    RAISE NOTICE '  - 待验证: 2条 (G4202)';
    RAISE NOTICE '  - 缺失数据: 5条 (SA2, G4215, S4, G5013, G42)';
    RAISE NOTICE '';
    RAISE NOTICE '下一步：';
    RAISE NOTICE '  1. 验证映射关系: 执行 dim.point_gantry 查询';
    RAISE NOTICE '  2. 更新映射表: 根据验证结果更新 verified 字段';
    RAISE NOTICE '  3. 修改聚合函数: 使用 get_baseline_prefixes() 函数';
    RAISE NOTICE '========================================';
END $$;
