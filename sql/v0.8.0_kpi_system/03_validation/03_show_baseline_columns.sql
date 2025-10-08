SELECT table_schema, table_name, column_name, data_type
FROM information_schema.columns
WHERE table_schema='baseline' AND table_name='baseflow_pattern_gantry'
ORDER BY ordinal_position;


