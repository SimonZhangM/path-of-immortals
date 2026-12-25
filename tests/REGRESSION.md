# 本地回归入口

在工程根目录用 Windows PowerShell 5.1 运行。若当前策略不允许直接执行脚本，可对单次调用使用 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/run_regression.ps1`。多个名称请在 PowerShell 会话中以数组传参。

```powershell
./tests/run_regression.ps1
./tests/run_regression.ps1 -List -Group Story
./tests/run_regression.ps1 -Group Smoke
./tests/run_regression.ps1 -Only river_shrine_604_tests.gd,qinglan_departure_605_tests.gd
./tests/run_regression.ps1 -Only tudimiao_mutual_aid_tests.gd -LayoutOnly
```

无参只核对[登记表](regression.tsv)。登记表用制表符分隔，避免 Godot 将 CSV 自动导入为翻译资源。`-List` 只列计划。显式选择 `-Only` 或 `-Group` 才按登记顺序串行执行。两者互斥。按本次修改范围选择，特别是输入与图形检查。每项按默认分支运行一次，专项参数、跨版本存档及异机验证另行记录。

| 组名 | 适用范围 |
| --- | --- |
| Smoke | 基础移动、路网、事件、护甲、启动与撤退退出 |
| Core | 战斗、修炼、库存、经济、数据与表现规则 |
| Story | 任务推进、地图、剧情和存档衔接 |
| Input | 交互、快捷键、菜单与混合输入测试，含模拟鼠标操作 |
| Render | 需要 Windows 图形环境的检查。使用 OpenGL 兼容模式，部分含输入操作。土地庙只核对布局时用上面的单项命令 |
| Special | 局部样本、时序、外部资料与工具自测。Python 以普通模式运行，存档重置还可单独执行 `python -B -O tests/test_save_reset.py` |

每次分组选跑生成 `artifacts/regression-<标识>.csv`。文件逐项记录模式、是否启动、结果、原因和 Godot 日志目录。缺本地审定资料时跳过该项并继续。普通断言失败后继续，资源、引擎或脚本错误、锁冲突和超时等中止后续项。存在失败、超时或跳过时，整次运行失败。中途外部中断时未完成的条目保留 Pending，不能当成通过。工具自测结果看控制台。Godot 子进程独立隔离存档，但部分测试会写固定的工程相对路径，严禁把真实存档作为样本。

## 维护与专项

- 在 `tests/` 顶层新增、改名或移除 Godot 入口、`test_*.py`、`*_tests.ps1` 时同步登记。每个文件一行。遗漏、重复、失效路径与未知组会阻止启动。公共辅助类 `legacy_combat_fixture.gd`、`fixtures/` 和[历史归档](legacy/README.md)不单跑。按文件名或继承关系不能断定测试可以删除。
- 单项和历史批量支持 `-GodotPath`、`-TimeoutSeconds`、`-ShowLog`。默认每个 Godot 进程 120 秒，资源导入默认 600 秒，显式时限优先。首次导入会先在独立缓存子目录生成全局主题所需的字体。请串行导入，避免多个编辑器争用端口。
- 单项入口的 `-Import` 与 `-Script`、`-LayoutOnly` 和 `-Special` 互斥。`-Special` 仅配合显式 `-Script`，会使用当前环境中的测试开关并提示变量名。例如设置 `ELEMENT_LAYERS_ONLY=1` 后执行 `./tests/run_t01.ps1 -Script res://tests/t01_integration_tests.gd -Special`，用后移除变量。分组入口始终清除子进程中的这些开关。新开关遵循 `*_ONLY` 命名或在 [Get-GodotTestSelectors](godot_test_session.ps1) 里登记。
- [入口隔离自测](runner_isolation_tests.ps1)使用临时小工程，检查互斥、环境、超时、失败汇总、清单与冷导入。[日志判定自测](godot_log_status_tests.ps1)覆盖退出码、文本和 JSON 摘要。只有日志确认已启用内置证书时才单独处理对应 Windows 证书库错误。图形与脚本错误均保留。
