#!/usr/bin/env python3
"""
数据状态检查脚本
检查HOMDS v0.8.0系统中的数据可用性
"""
import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from api.database import get_db

def check_data_status():
    """检查数据状态"""
    print("🔍 检查HOMDS v0.8.0数据状态...")
    print("=" * 50)
    
    try:
        db = get_db()
        
        # 检查KPI汇总表
        print("📊 检查KPI汇总表...")
        kpi_count = db.execute_one("SELECT COUNT(*) as count FROM highway.batch_kpi_summary")
        print(f"   batch_kpi_summary: {kpi_count['count'] if kpi_count else 0} 条记录")
        
        # 检查批次分布
        batch_dist = db.execute_query("""
            SELECT dimension, COUNT(*) as count 
            FROM highway.batch_kpi_summary 
            GROUP BY dimension 
            ORDER BY dimension
        """)
        print("   维度分布:")
        for row in batch_dist:
            print(f"     {row['dimension']}: {row['count']} 条记录")
        
        # 检查批次列表
        batch_list = db.execute_query("""
            SELECT DISTINCT batch_id, COUNT(*) as count
            FROM highway.batch_kpi_summary 
            GROUP BY batch_id 
            ORDER BY batch_id DESC 
            LIMIT 5
        """)
        print("   最近5个批次:")
        for row in batch_list:
            print(f"     {row['batch_id']}: {row['count']} 条记录")
        
        # 检查周模式表
        print("\n📅 检查周模式表...")
        weekly_count = db.execute_one("SELECT COUNT(*) as count FROM highway.weekly_pattern_kpi")
        print(f"   weekly_pattern_kpi: {weekly_count['count'] if weekly_count else 0} 条记录")
        
        # 检查货车影响表
        print("\n🚛 检查货车影响表...")
        truck_count = db.execute_one("SELECT COUNT(*) as count FROM highway.truck_impact_analysis")
        print(f"   truck_impact_analysis: {truck_count['count'] if truck_count else 0} 条记录")
        
        # 检查历史基线表
        print("\n📈 检查历史基线表...")
        baseline_count = db.execute_one("SELECT COUNT(*) as count FROM highway.historical_baseline")
        print(f"   historical_baseline: {baseline_count['count'] if baseline_count else 0} 条记录")
        
        # 检查趋势预警表
        print("\n⚠️  检查趋势预警表...")
        alert_count = db.execute_one("SELECT COUNT(*) as count FROM highway.kpi_trend_alert")
        print(f"   kpi_trend_alert: {alert_count['count'] if alert_count else 0} 条记录")
        
        # 检查baseline表
        print("\n🗄️  检查baseline表...")
        baseline_tables = [
            'baseline.baseflow_pattern_gantry',
            'baseline.baseflow_pattern_tollsquare_on', 
            'baseline.baseflow_pattern_tollsquare_off',
            'baseline.baseflow_pattern_od'
        ]
        
        for table in baseline_tables:
            try:
                count = db.execute_one(f"SELECT COUNT(*) as count FROM {table}")
                print(f"   {table}: {count['count'] if count else 0} 条记录")
            except Exception as e:
                print(f"   {table}: 错误 - {str(e)}")
        
        print("\n✅ 数据状态检查完成")
        return True
        
    except Exception as e:
        print(f"❌ 数据状态检查失败: {str(e)}")
        return False

if __name__ == '__main__':
    check_data_status()

