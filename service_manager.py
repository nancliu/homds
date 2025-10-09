#!/usr/bin/env python3
"""
HOMDS v0.8.0 前后端服务启停脚本
支持启动、停止、重启、状态检查等功能
"""
import os
import sys
import time
import signal
import subprocess
import psutil
from pathlib import Path

class HOMDSServiceManager:
    def __init__(self):
        self.project_root = Path(__file__).parent.absolute()
        self.api_port = 5000
        self.web_port = 8080
        self.api_process = None
        self.web_process = None
        
    def log(self, message, level="INFO"):
        """日志输出"""
        timestamp = time.strftime("%Y-%m-%d %H:%M:%S")
        print(f"[{timestamp}] [{level}] {message}")
    
    def check_process_on_port(self, port):
        """检查端口是否被占用"""
        for conn in psutil.net_connections():
            if conn.laddr.port == port and conn.status == 'LISTEN':
                return conn.pid
        return None
    
    def kill_process_on_port(self, port):
        """杀死占用端口的进程"""
        pid = self.check_process_on_port(port)
        if pid:
            try:
                process = psutil.Process(pid)
                process.terminate()
                time.sleep(2)
                if process.is_running():
                    process.kill()
                self.log(f"已终止端口 {port} 上的进程 (PID: {pid})")
                return True
            except (psutil.NoSuchProcess, psutil.AccessDenied) as e:
                self.log(f"无法终止进程 {pid}: {e}", "WARNING")
        return False
    
    def start_api_server(self):
        """启动API服务器"""
        self.log("启动API服务器...")
        
        # 检查端口是否被占用
        if self.check_process_on_port(self.api_port):
            self.log(f"端口 {self.api_port} 已被占用，尝试终止现有进程", "WARNING")
            self.kill_process_on_port(self.api_port)
        
        try:
            # 启动API服务器
            cmd = [
                sys.executable, "-c", 
                "from api.app import app; app.run(host='127.0.0.1', port=5000, debug=True)"
            ]
            
            self.api_process = subprocess.Popen(
                cmd,
                cwd=self.project_root,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                creationflags=subprocess.CREATE_NEW_CONSOLE if os.name == 'nt' else 0
            )
            
            # 等待服务启动
            time.sleep(3)
            
            # 检查服务是否正常启动
            if self.check_process_on_port(self.api_port):
                self.log(f"API服务器启动成功 (端口: {self.api_port})")
                return True
            else:
                self.log("API服务器启动失败", "ERROR")
                return False
                
        except Exception as e:
            self.log(f"启动API服务器时出错: {e}", "ERROR")
            return False
    
    def start_web_server(self):
        """启动Web服务器"""
        self.log("启动Web服务器...")
        
        # 检查端口是否被占用
        if self.check_process_on_port(self.web_port):
            self.log(f"端口 {self.web_port} 已被占用，尝试终止现有进程", "WARNING")
            self.kill_process_on_port(self.web_port)
        
        try:
            # 启动Web服务器
            cmd = [sys.executable, "-m", "http.server", str(self.web_port)]
            
            self.web_process = subprocess.Popen(
                cmd,
                cwd=self.project_root / "web",
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                creationflags=subprocess.CREATE_NEW_CONSOLE if os.name == 'nt' else 0
            )
            
            # 等待服务启动
            time.sleep(2)
            
            # 检查服务是否正常启动
            if self.check_process_on_port(self.web_port):
                self.log(f"Web服务器启动成功 (端口: {self.web_port})")
                return True
            else:
                self.log("Web服务器启动失败", "ERROR")
                return False
                
        except Exception as e:
            self.log(f"启动Web服务器时出错: {e}", "ERROR")
            return False
    
    def stop_api_server(self):
        """停止API服务器"""
        self.log("停止API服务器...")
        if self.kill_process_on_port(self.api_port):
            self.log("API服务器已停止")
        else:
            self.log("API服务器未运行")
    
    def stop_web_server(self):
        """停止Web服务器"""
        self.log("停止Web服务器...")
        if self.kill_process_on_port(self.web_port):
            self.log("Web服务器已停止")
        else:
            self.log("Web服务器未运行")
    
    def stop_all(self):
        """停止所有服务"""
        self.log("停止所有服务...")
        self.stop_api_server()
        self.stop_web_server()
    
    def start_all(self):
        """启动所有服务"""
        self.log("启动HOMDS v0.8.0服务...")
        self.log("=" * 50)
        
        # 检查环境
        if not self.check_environment():
            return False
        
        # 启动API服务器
        if not self.start_api_server():
            return False
        
        # 启动Web服务器
        if not self.start_web_server():
            self.stop_api_server()
            return False
        
        # 验证服务
        if self.verify_services():
            self.log("=" * 50)
            self.log("🎉 所有服务启动成功！")
            self.log(f"📊 API服务: http://127.0.0.1:{self.api_port}")
            self.log(f"🌐 Web服务: http://127.0.0.1:{self.web_port}")
            self.log(f"📈 KPI仪表板: http://127.0.0.1:{self.web_port}/monitoring/kpi_dashboard.html")
            self.log(f"📊 KPI趋势: http://127.0.0.1:{self.web_port}/monitoring/kpi_trend.html")
            self.log(f"🔧 API测试: http://127.0.0.1:{self.web_port}/monitoring/api_test.html")
            return True
        else:
            self.log("服务验证失败", "ERROR")
            self.stop_all()
            return False
    
    def check_environment(self):
        """检查运行环境"""
        self.log("检查运行环境...")
        
        # 检查Python环境
        python_path = sys.executable
        if "homds" not in python_path.lower():
            self.log(f"警告: 当前Python环境可能不是homds环境: {python_path}", "WARNING")
        
        # 检查项目文件
        required_files = [
            "api/app.py",
            "api/routes/kpi.py",
            "web/monitoring/kpi_dashboard.html"
        ]
        
        for file_path in required_files:
            if not (self.project_root / file_path).exists():
                self.log(f"缺少必要文件: {file_path}", "ERROR")
                return False
        
        # 检查数据库连接
        try:
            import psycopg2
            import os
            conn = psycopg2.connect(
                host=os.environ.get('PGHOST', '10.149.235.123'),
                port=os.environ.get('PGPORT', '5432'),
                database=os.environ.get('PGDATABASE', 'sdzg'),
                user=os.environ.get('PGUSER', 'ln'),
                password=os.environ.get('PGPASSWORD', '')
            )
            conn.close()
            self.log("数据库连接正常")
        except Exception as e:
            self.log(f"数据库连接失败: {e}", "ERROR")
            return False
        
        self.log("环境检查通过")
        return True
    
    def verify_services(self):
        """验证服务是否正常运行"""
        self.log("验证服务状态...")
        
        try:
            import requests
            
            # 验证API服务
            response = requests.get(f"http://127.0.0.1:{self.api_port}/health", timeout=5)
            if response.status_code == 200:
                self.log("✅ API服务正常")
            else:
                self.log(f"❌ API服务异常: HTTP {response.status_code}", "ERROR")
                return False
            
            # 验证Web服务
            response = requests.get(f"http://127.0.0.1:{self.web_port}/monitoring/kpi_dashboard.html", timeout=5)
            if response.status_code == 200:
                self.log("✅ Web服务正常")
            else:
                self.log(f"❌ Web服务异常: HTTP {response.status_code}", "ERROR")
                return False
            
            return True
            
        except Exception as e:
            self.log(f"服务验证失败: {e}", "ERROR")
            return False
    
    def status(self):
        """显示服务状态"""
        self.log("检查服务状态...")
        self.log("=" * 50)
        
        # API服务状态
        api_pid = self.check_process_on_port(self.api_port)
        if api_pid:
            self.log(f"📊 API服务: 运行中 (PID: {api_pid}, 端口: {self.api_port})")
        else:
            self.log(f"📊 API服务: 未运行 (端口: {self.api_port})")
        
        # Web服务状态
        web_pid = self.check_process_on_port(self.web_port)
        if web_pid:
            self.log(f"🌐 Web服务: 运行中 (PID: {web_pid}, 端口: {self.web_port})")
        else:
            self.log(f"🌐 Web服务: 未运行 (端口: {self.web_port})")
        
        # 服务URL
        if api_pid and web_pid:
            self.log("\n🔗 服务访问地址:")
            self.log(f"   API健康检查: http://127.0.0.1:{self.api_port}/health")
            self.log(f"   KPI仪表板: http://127.0.0.1:{self.web_port}/monitoring/kpi_dashboard.html")
            self.log(f"   KPI趋势: http://127.0.0.1:{self.web_port}/monitoring/kpi_trend.html")
            self.log(f"   API测试: http://127.0.0.1:{self.web_port}/monitoring/api_test.html")
    
    def restart(self):
        """重启所有服务"""
        self.log("重启HOMDS服务...")
        self.stop_all()
        time.sleep(2)
        return self.start_all()

def main():
    """主函数"""
    if len(sys.argv) < 2:
        print("HOMDS v0.8.0 服务管理脚本")
        print("=" * 50)
        print("用法:")
        print("  python service_manager.py start    - 启动所有服务")
        print("  python service_manager.py stop     - 停止所有服务")
        print("  python service_manager.py restart   - 重启所有服务")
        print("  python service_manager.py status    - 查看服务状态")
        print("  python service_manager.py api       - 仅启动API服务")
        print("  python service_manager.py web       - 仅启动Web服务")
        print("  python service_manager.py stop-api  - 仅停止API服务")
        print("  python service_manager.py stop-web  - 仅停止Web服务")
        return
    
    manager = HOMDSServiceManager()
    command = sys.argv[1].lower()
    
    try:
        if command == "start":
            manager.start_all()
        elif command == "stop":
            manager.stop_all()
        elif command == "restart":
            manager.restart()
        elif command == "status":
            manager.status()
        elif command == "api":
            manager.start_api_server()
        elif command == "web":
            manager.start_web_server()
        elif command == "stop-api":
            manager.stop_api_server()
        elif command == "stop-web":
            manager.stop_web_server()
        else:
            print(f"未知命令: {command}")
            print("使用 'python service_manager.py' 查看帮助")
    
    except KeyboardInterrupt:
        print("\n用户中断操作")
        manager.stop_all()
    except Exception as e:
        print(f"执行命令时出错: {e}")

if __name__ == "__main__":
    main()
