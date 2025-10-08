## Python 环境与工具（Cursor Rule）

- 包管理：优先使用 mamba 安装；缺失再用 pip。禁止在 base 环境安装业务包；禁止在 base 环境执行 pip。
- 依赖：按 `environment.yml` 与 `requirements.txt`；v0.8.0 统计检验建议 scipy/statsmodels（可选）。
- 数据库访问：使用 psycopg2-binary；禁止在代码中硬编码敏感配置，统一从配置文件/环境变量读取。
- 日志：禁止 print，统一使用 logging（级别与格式参考 `config/logging.toml`）。
- 脚本目录：`scripts/python/`；通用数据库配置放在 `scripts/python/common/db_config.py`。


