## 语言与风格（Cursor Rule）

- 沟通与注释：统一使用中文。
- 文档/代码注释：禁止写入创建/修改日期（当前日期信息不可靠）。
- Markdown 使用：
  - 仅在必要处使用代码块；文件/目录/函数/类名用反引号包裹。
  - 避免超长代码块与冗长格式，突出关键信息。
- 引用规范：引用仓库代码片段时使用带行号的代码引用格式；新代码用标准 Markdown code fence。
  - 日志：统一使用 `config/logging.toml` 配置级别与格式；禁止 print（与 `30-python-env-and-tools.md` 保持一致）。
  - 注释/文档：统一中文描述，保持精简高信息密度。

Python（匹配 *.py）：
- 缩进 4 空格；最大行宽 100；编码 utf-8。
- 命名规范：变量 snake_case，函数 snake_case，类 PascalCase，常量 UPPER_CASE。
- 文档：require_docstring=true，docstring_style=google。
- 结构：require_type_hints=true；禁止 print（使用日志）。
- 导入：顺序 stdlib / third_party / local。
- 工具：formatter=black，linter=ruff，import_sorter=isort。


