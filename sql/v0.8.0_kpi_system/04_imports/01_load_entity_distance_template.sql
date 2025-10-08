-- 入库模板：将duarouter产出的实体距离CSV导入到highway.entity_distance
-- CSV列：dimension,entity_id,distance_km
-- 使用方式（示例）：
-- \copy highway.entity_distance(dimension,entity_id,distance_km) FROM 'output/entity_distance.csv' WITH CSV HEADER;

-- 可选：先清理某维度旧数据再导入
-- DELETE FROM highway.entity_distance WHERE dimension IN ('section','route','demonstration');


