-- 目的：为指定门架补齐相邻门架距离（上下游各一条，如存在则跳过），并进行验证
-- 注意：RAISE 语句必须在 PL/pgSQL 块内；此脚本仅包含 SQL DML 与只读校验

BEGIN;

-- 插入：目标 → 下游（若不存在）
WITH t AS (
  SELECT gantry_id, route_code, gantry_pos, gantry_stake
  FROM dim.point_gantry
  WHERE gantry_id = 'G000551002000110010'
  LIMIT 1
),
next_g AS (
  SELECT pg.gantry_id AS next_id, pg.gantry_stake AS next_stake
  FROM dim.point_gantry pg
  JOIN t ON pg.route_code = t.route_code AND pg.gantry_pos = t.gantry_pos
  WHERE pg.gantry_stake > t.gantry_stake
  ORDER BY pg.gantry_stake ASC
  LIMIT 1
)
INSERT INTO dim.gantry_distance (start_gantryid, end_gantryid, distance)
SELECT
  t.gantry_id AS start_gantryid,
  ng.next_id AS end_gantryid,
  public.user_calculate_gantry_distance(t.gantry_stake, ng.next_stake) AS distance
FROM t
JOIN next_g ng ON TRUE
LEFT JOIN dim.gantry_distance d
  ON d.start_gantryid = t.gantry_id AND d.end_gantryid = ng.next_id
WHERE d.start_gantryid IS NULL;

-- 插入：上游 → 目标（若不存在）
WITH t AS (
  SELECT gantry_id, route_code, gantry_pos, gantry_stake
  FROM dim.point_gantry
  WHERE gantry_id = 'G000551002000110010'
  LIMIT 1
),
prev_g AS (
  SELECT pg.gantry_id AS prev_id, pg.gantry_stake AS prev_stake
  FROM dim.point_gantry pg
  JOIN t ON pg.route_code = t.route_code AND pg.gantry_pos = t.gantry_pos
  WHERE pg.gantry_stake < t.gantry_stake
  ORDER BY pg.gantry_stake DESC
  LIMIT 1
)
INSERT INTO dim.gantry_distance (start_gantryid, end_gantryid, distance)
SELECT
  pg.prev_id AS start_gantryid,
  t.gantry_id AS end_gantryid,
  public.user_calculate_gantry_distance(pg.prev_stake, t.gantry_stake) AS distance
FROM t
JOIN prev_g pg ON TRUE
LEFT JOIN dim.gantry_distance d
  ON d.start_gantryid = pg.prev_id AND d.end_gantryid = t.gantry_id
WHERE d.start_gantryid IS NULL;

COMMIT;

-- 验证：输出简要结果（限制行数）
SELECT
  t.gantry_id,
  d1.end_gantryid   AS next_gantry,
  d1.distance       AS next_distance_km,
  d2.start_gantryid AS prev_gantry,
  d2.distance       AS prev_distance_km
FROM (SELECT gantry_id FROM dim.point_gantry WHERE gantry_id = 'G000551002000110010' LIMIT 1) t
LEFT JOIN dim.gantry_distance d1 ON d1.start_gantryid = t.gantry_id
LEFT JOIN dim.gantry_distance d2 ON d2.end_gantryid   = t.gantry_id
LIMIT 10;

-- 一致性检查（与 baseline 参考数据对比，限制输出）
WITH base_dist AS (
  SELECT gantry_id, MAX(distance_km) AS distance_km
  FROM baseline.baseflow_pattern_gantry
  GROUP BY gantry_id
),
dim_dist AS (
  SELECT end_gantryid AS gantry_id, MAX(distance) AS distance_km
  FROM dim.gantry_distance
  GROUP BY end_gantryid
)
SELECT
  COALESCE(b.gantry_id, d.gantry_id) AS gantry_id,
  b.distance_km AS baseline_distance_km,
  d.distance_km AS dim_distance_km,
  (b.distance_km - d.distance_km) AS diff_km
FROM base_dist b
FULL JOIN dim_dist d USING (gantry_id)
WHERE COALESCE(b.gantry_id, d.gantry_id) = 'G000551002000110010'
   OR ABS(b.distance_km - d.distance_km) > 0.05
ORDER BY gantry_id
LIMIT 20;


