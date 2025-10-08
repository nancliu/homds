-- 距离一致性检查：baseline与dim层门架距离是否一致
-- 用法：仅查询，不写入

WITH base_dist AS (
    SELECT gantry_id, MAX(distance_km) AS distance_km
    FROM baseline.baseflow_pattern_gantry
    GROUP BY gantry_id
),
dim_dist AS (
    -- 假设 dim.gantry_distance 提供门架到下游门架的标准距离或本门架参考距离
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
WHERE b.distance_km IS NULL OR d.distance_km IS NULL OR ABS(b.distance_km - d.distance_km) > 0.05
ORDER BY gantry_id
LIMIT 200;


