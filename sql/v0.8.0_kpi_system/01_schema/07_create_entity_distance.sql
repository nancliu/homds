-- 距离表：存放section/route/demonstration从SUMO duarouter累计得到的距离
CREATE TABLE IF NOT EXISTS highway.entity_distance (
    dimension VARCHAR(20) NOT NULL,         -- section/route/demonstration
    entity_id VARCHAR(50) NOT NULL,
    distance_km NUMERIC(10,3),
    source VARCHAR(50) DEFAULT 'sumo_duarouter',
    generated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (dimension, entity_id)
);

COMMENT ON TABLE highway.entity_distance IS '各维度实体距离（km），由SUMO duarouter按edge累计得到';
COMMENT ON COLUMN highway.entity_distance.distance_km IS '单位km，保留3位小数';


