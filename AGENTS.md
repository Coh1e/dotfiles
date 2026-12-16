# workstation 维护约定

先读[使用指南](README.md)及相关工具说明。在检出根目录用 PowerShell 7，先核对 `git rev-parse --show-toplevel`、`git --no-optional-locks status -sb` 和 `git --no-optional-locks status --porcelain -uall`。保留已有工作，不自动拉取、清理或提交。

## 选择操作

- 先只读盘点。检查、比较止于报告。维护本机前按 README 任务表读取对应 SKILL.md，说明影响和恢复方式，按授权范围执行并验证。备份失败停止相关写入，恢复保留后续变化。
- 环境初始化、软件管理、系统清理各用对应技能。首次装机按 README 顺序处理，按 GUID 复用终端配置档，未经要求不切换默认项。
- **Windows 命令入口必须优先用 [shim.c](.agents/skills/win-manage-pkg/shim.c)。** 已有独立程序能直接使用时保留原程序。需要转发、改名、固定参数或专用环境的命令用 shim 直达真实程序，让管道和 `fd -X` 也能调用。只有确实依赖当前 Shell 的行为才在 Shell 中实现，并在工具说明中写明原因。禁止用 `doskey` 或批处理包装代替可用的 shim。
- [用户 bin](dotfiles/local/bin/README.md#入口取舍) 保持单层，只放直接调用或构建需要的入口。禁止批量映射整套工具链。遇到系统命令重名，给 shim 另取名，不在 CMD 启动文件或 Clink Lua 中改 PATH 抢占优先级。
- `start.cmd` 只做会话初始化和加载。工具配置、按键和操作示例分别放入对应配置和说明，新增入口要能从 README 查到。
- 仓库是受管配置的唯一来源。修改前记录涉及路径和原始状态，先改仓库并验证，再按 [win-sync-config](.agents/skills/win-sync-config/SKILL.md) 局部同步。若同一文件含未授权部署的改动，先说明整文件覆盖的影响。
- 明确只改仓库，或仅改文档、仓库维护规则、仓库级技能时，不部署。根目录 .agents/ 仅供本项目使用。dotfiles/agents/skills/ 中的指令是待维护内容。
- 配置同步由 Agent 直接调用系统工具，不增加专用同步脚本、后台监听或同步钩子。工具运行脚本保留，CMD 和 BAT 使用纯 ASCII。

## 隐私与提交

私人路径、凭据、历史、日志、编译产物和备份留在仓库外。测试用脱敏样本。新增工具时更新映射、验收和 README 索引。检查忽略项、未跟踪文件、链接及 `git diff --check`，核对原生命令退出码，报告未验项和受阻项。

确认仓库、远端、实际发送内容和 `git config --get core.hooksPath`（应为 `.githooks`）。确保四个钩子可执行，首次在 Windows 纳入 Git 时用 `git add --chmod=+x .githooks/`。禁止跳过检查，失败时停止发布，只报告问题类别。

用 `pwsh -NoProfile -File tools/Test-Privacy.ps1` 加以下参数。

- 开发用 `Worktree`。修改检查规则后运行 `pwsh -NoProfile -File tools/Privacy.Tests.ps1`。
- 提交前审查暂存差异，钩子检查 `Index` 和 `Message <文件>`。一次一个意图，提交信息用祈使句。
- 推送前用 `History` 检查当前分支，pre-push 用 `Push` 逐个检查推送目标。禁止强推。
- Issue、PR、附件等发布材料在仓库外逐件用 `File <文件>` 检查。

### 历史基线

[隐私检查](tools/Test-Privacy.ps1) 固定豁免截至 `f45e6ba103` 的 34 次旧提交，其中仍有本机用户名和路径。保留历史意味着这些信息仍可读取。不得自动移动基线或将例外扩展到当前工作树、暂存区和新提交。

本地与 CI 都需要完整检出。目标须为基线或其后代。逐个检查基线后所有可达提交的元数据和完整文件快照，包括合并进来的分支。即使后来删除了敏感内容，也会拦截。附注标签单独检查。
