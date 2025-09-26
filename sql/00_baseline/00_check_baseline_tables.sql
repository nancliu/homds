-- 元数据与样例数据抽样查询（LIMIT 设定，遵循“查看数据库数据时 limit 行数”）
-- 说明：用于提取 dim 架构下仿真路网四张核心表的字段、类型、索引与样例行

\timing on

-- 1) 表存在性与行数
\echo '== 表存在性与行数（dim 架构） =='
SELECT table_schema, table_name, table_type
FROM information_schema.tables
WHERE table_schema = 'dim'
  AND table_name IN ('sim_network_junctions','sim_network_edges','sim_network_lanes','sim_network_connections')
ORDER BY table_name;

SELECT c.relname AS table_name, reltuples::bigint AS approx_rows
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'dim'
  AND c.relname IN ('sim_network_junctions','sim_network_edges','sim_network_lanes','sim_network_connections')
ORDER BY c.relname;

-- 2) 字段与类型
\echo '== 字段与类型（columns） =='
SELECT table_name, column_name, data_type, udt_name, is_nullable
FROM information_schema.columns
WHERE table_schema = 'dim'
  AND table_name IN ('sim_network_junctions','sim_network_edges','sim_network_lanes','sim_network_connections')
ORDER BY table_name, ordinal_position
LIMIT 200;

-- 3) 索引
\echo '== 索引信息（indexes） =='
SELECT
  t.relname   AS table_name,
  i.relname   AS index_name,
  pg_get_indexdef(ix.indexrelid) AS index_def
FROM pg_class t
JOIN pg_namespace n ON n.oid = t.relnamespace AND n.nspname = 'dim'
JOIN pg_index ix ON t.oid = ix.indrelid
JOIN pg_class i ON ix.indexrelid = i.oid
WHERE t.relname IN ('sim_network_junctions','sim_network_edges','sim_network_lanes','sim_network_connections')
ORDER BY t.relname, i.relname
LIMIT 200;

-- 4) 样例数据（每表取前 20 条）
\echo '== 样例数据：junctions =='
SELECT * FROM dim.sim_network_junctions LIMIT 20;

\echo '== 样例数据：edges =='
SELECT * FROM dim.sim_network_edges LIMIT 20;

\echo '== 样例数据：lanes =='
SELECT * FROM dim.sim_network_lanes LIMIT 20;

\echo '== 样例数据：connections =='
SELECT * FROM dim.sim_network_connections LIMIT 20;

SELECT COUNT(*) FROM dim.multiscale_node_units;
