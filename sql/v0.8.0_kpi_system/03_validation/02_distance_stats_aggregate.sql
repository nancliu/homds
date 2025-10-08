-- 覆盖率与误差聚合统计（只读）
WITH base_dist AS (
  SELECT gantry_id, MAX(distance_km) AS distance_km
  FROM baseline.baseflow_pattern_gantry
  GROUP BY gantry_id
),
dim_dist AS (
  SELECT end_gantryid AS gantry_id, MAX(distance) AS distance_km
  FROM dim.gantry_distance
  GROUP BY end_gantryid
),
joined AS (
  SELECT
    COALESCE(b.gantry_id, d.gantry_id) AS gantry_id,
    b.distance_km AS base_km,
    d.distance_km AS dim_km,
    CASE WHEN b.distance_km IS NOT NULL AND d.distance_km IS NOT NULL
         THEN ABS(b.distance_km - d.distance_km) END AS abs_diff
  FROM base_dist b
  FULL JOIN dim_dist d USING (gantry_id)
)
SELECT
  COUNT(*)                                          AS total_gantries,
  COUNT(base_km)                                    AS base_nonnull,
  COUNT(dim_km)                                     AS dim_nonnull,
  ROUND(AVG(CASE WHEN abs_diff IS NOT NULL THEN abs_diff END)::numeric, 4) AS avg_abs_diff,
  PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY abs_diff)                   AS p50_abs_diff,
  PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY abs_diff)                   AS p95_abs_diff
FROM joined;


