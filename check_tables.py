import psycopg2
from api.config import config

try:
    conn = psycopg2.connect(**config['development'].DATABASE_CONFIG)
    cur = conn.cursor()
    
    # 查询highway schema中的表
    cur.execute("SELECT table_name FROM information_schema.tables WHERE table_schema = 'highway' ORDER BY table_name;")
    tables = cur.fetchall()
    
    print('Highway schema tables:')
    for table in tables:
        print(f'  - {table[0]}')
    
    # 查询batch相关的表
    cur.execute("SELECT table_name FROM information_schema.tables WHERE table_schema = 'highway' AND table_name LIKE '%batch%' ORDER BY table_name;")
    batch_tables = cur.fetchall()
    
    print('\nBatch related tables:')
    for table in batch_tables:
        print(f'  - {table[0]}')
    
    cur.close()
    conn.close()
    
except Exception as e:
    print(f'Error: {e}')
