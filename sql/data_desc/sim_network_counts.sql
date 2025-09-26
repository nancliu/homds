\pset pager off
\pset format unaligned
\pset fieldsep ','
\pset tuples_only on
\o output/reports/data_desc/sim_network_counts.csv
\echo item,table_name,row_count
WITH counts AS (
    SELECT 'junctions' AS item, 'dim.sim_network_junctions' AS table_name, COUNT(*)::bigint AS row_count FROM dim.sim_network_junctions
    UNION ALL
    SELECT 'edges', 'dim.sim_network_edges', COUNT(*) FROM dim.sim_network_edges
    UNION ALL
    SELECT 'lanes', 'dim.sim_network_lanes', COUNT(*) FROM dim.sim_network_lanes
    UNION ALL
    SELECT 'connections', 'dim.sim_network_connections', COUNT(*) FROM dim.sim_network_connections
)
SELECT item, table_name, row_count
FROM counts;
\o

