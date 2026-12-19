# workstation

这里存放我的工作环境配置和工具。终端文件操作和个人 Agent 技能可以跨平台复用，装机和日常维护流程目前面向 Windows。

在 Windows 上，我用 CMD + Clink + Terminal 作为主要操作界面，主编辑器是 [Emacs](dotfiles/emacs/README.md)，在 Windows Terminal 里构建和调试。资源管理器里按 `Ctrl+L` 输入 `emacs`，或直接在终端输入 `emacs`，都能打开当前目录。

## 终端文件管理

[Windows 的 CMD + Clink](dotfiles/clink/README.md) 和 [Linux、macOS 的 Zsh](dotfiles/zsh/README.md) 共用按键。用 `z`、`zi` 跳常访目录，`Alt+C` 进入子目录。输入命令后按 `Ctrl+T` 插入路径，`Tab` 多选。在选择框里按 `Alt+D` 切到子目录，`Alt+Z` 切到常访目录。

用 [GNU coreutils](dotfiles/local/bin/README.md#gnu-coreutils) 复制和移动，用 [F2](dotfiles/local/bin/README.md#f2) 预演批量改名，用 [trash](dotfiles/local/bin/README.md#send2trash-和-trash) 送入回收站。见 [操作示例和验收](dotfiles/clink/README.md#文件操作)。

Windows 的 `~/.local/bin` 只放一层入口。CMD 中用 `gsort` 做 GNU 排序，`sort` 保留系统行为。装机或更新工具链前先看[入口取舍](dotfiles/local/bin/README.md#入口取舍)和 [WinLibs 保留项](dotfiles/local/bin/README.md#winlibs)。

## 日常使用

[Rust GNU、Go 和 MinGW](dotfiles/local/bin/README.md#rust-和-go) · [Emacs 源码阅读](dotfiles/emacs/README.md#阅读与跳转)

在本仓库打开 Agent，直接说明要做什么。四个维护技能只在这里使用。

| 任务 | 示例 |
| --- | --- |
| [基础环境](.agents/skills/win-setup-env/SKILL.md) | `$win-setup-env` 只检查 XDG 和 PATH |
| [软件管理](.agents/skills/win-manage-pkg/SKILL.md) | `$win-manage-pkg` 更新命令行工具，列出跳过项 |
| [系统清理](.agents/skills/win-cleanup/SKILL.md) | `$win-cleanup` 只隐藏 ChatGPT 右键菜单，保留文件关联 |
| [配置同步](.agents/skills/win-sync-config/SKILL.md) | `$win-sync-config Emacs` 只比较 Emacs 配置 |

Windows x64 上已用 MinGW GCC 16.2.0 和 TinyCC 0.9.27 分别编译并运行 [shim.c](.agents/skills/win-manage-pkg/shim.c)，验证了参数转发、管道、退出码和环境变量覆盖。生成入口时优先用 GCC。没有 GCC 时，按[编译说明](.agents/skills/win-manage-pkg/SKILL.md#为需要转发或临时环境变量的工具编译入口)下载并校验 TinyCC，无需全局安装。

从 Scoop 迁移的命令行工具已通过实机验证。ChatGPT 系统集成清理尚未实机验证。

[dotfiles/](dotfiles/) 保存配置源和个人工具。本机使用独立副本。手改仓库后用 `$win-sync-config` 同步全部配置，或加组名限定范围。
同步会整份覆盖有差异的文件，也会清理已登记且仓库已删除的文件。如需保留本机改动，先比较并指定要合入仓库的部分。
备份和记录留在 `%XDG_STATE_HOME%\dotfiles`，可指定批次和文件恢复。

## 新机准备

准备 Windows 10/11、PowerShell 7.3+、Git 和 Windows Terminal。在检出目录执行一次 `git config --local core.hooksPath .githooks` 启用[隐私检查](AGENTS.md#隐私与提交)。

1. 请 Agent 检查基础环境，确认目录和命令优先级后初始化。再检查已装软件和 PATH，只补缺失项。
2. 终端使用 `clink fzf fd zoxide fastfetch ripgrep`，fzf 需 0.64+。按[命令入口说明](dotfiles/local/bin/README.md)配置 Git 的 GNU 工具、F2 和 Send2Trash。[文件预览](dotfiles/local/bin/README.md#previewcmd)使用 `bat chafa`，压缩包可加 `7zip`。按需安装 `gh lazygit pi-coding-agent`。
3. 按 [Windows Emacs 维护手册](dotfiles/emacs/MAINTENANCE.md) 安装编辑器和依赖，用 MinGW GCC 构建[启动器](dotfiles/local/src/emacs-launch/emacs-launch.c)、[输入法模块](dotfiles/local/src/emacs-ime/emacs-ime.c)和可选的[滚动计时模块](dotfiles/local/src/emacs-frame/emacs-frame.c)。Zig 开发按需安装匹配的 Zig 和 ZLS。
4. 同步配置，设置[终端入口](#终端入口)，重开终端并按[同步验收](.agents/skills/win-sync-config/SKILL.md#验收)复查。

日常参考 [Emacs 快捷键速查](dotfiles/emacs/README.md#快捷键速查)。

[Clink](dotfiles/clink/README.md) · [Fastfetch](dotfiles/fastfetch/README.md) · [个人技能](dotfiles/agents/README.md)

## 终端入口

Windows Terminal 的 `CMD + Clink` 配置档基于“命令提示符”。命令行用
`cmd.exe /d /k "%XDG_CONFIG_HOME%\clink\start.cmd"`，起始目录为 `%USERPROFILE%`。
可选 [Maple Mono](https://github.com/subframe7536/maple-font) 11 号。个人习惯将此配置档设为默认。
更新用户环境变量后，完全退出终端再打开。启动流程见 [Clink](dotfiles/clink/README.md)。
