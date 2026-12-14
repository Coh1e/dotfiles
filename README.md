# dotfiles

我的 Windows 工作环境，主力是 **CMD + Clink**，用 VS Code 阅读和审查代码。
仓库保存可复用的配置。工具读取本机副本，我通过 AI 把仓库的改动同步到本机。

## 日常使用

在仓库里告诉 AI 要做什么。手动编辑仓库文件后，也可以直接调用
[`$dotfiles-sync`](.agents/skills/dotfiles-sync/SKILL.md)。

| 你可以这样说 | 结果 |
| --- | --- |
| 只检查本机和仓库有什么差异 | 列出差异，不写入 |
| 把 VS Code 字号改成 16 | 修改并同步 settings.json，提示其他待同步项 |
| 只改仓库里的字号，先别同步 | 仅修改仓库 |
| `$dotfiles-sync` | 对齐全部受管配置 |
| `$dotfiles-sync clink` | 仅同步 Clink |
| 恢复指定备份批次里的 Clink 配置 | 先保存当前版本，再恢复并报告差异 |

同步会按仓库版本整份覆盖有差异的文件，并清理仓库已删除的已登记文件。
如需保留在应用中手调的设置，先让 AI 比较并把指定改动合入仓库。
部署记录和备份保存在本机 `%XDG_STATE_HOME%\dotfiles` 下。

## 为什么这样配

日常工作以阅读和审查外部 AI 生成的代码为主，偶尔手改。按任务选工具，避免在每个
编辑器里重复搭建一套开发环境。

- **找代码**。在 CMD 里用 Clink、zoxide 和 fzf 找项目、文件或历史命令，先预览再打开。
- **快速读**。在 VS Code 用 Vim 移动、选区和搜索读源码。终端、构建和调试留给外部 Windows Terminal。
- **审查改动**。在 VS Code 里从 Git Diff 进入代码，追踪定义和引用，再回到修改处。
  保留行号方便和外部 AI 对齐位置，关掉保存时格式化，避免引入额外差异。
- **按需加回**。先用原生快捷键调出临时界面。同一个操作反复打断阅读时，再加一个控件、
  快捷键或语言工具。可复用的偏好进 Git，机器状态和历史留在本机。

## 文档索引

- [设计规范](SPEC.md) · [AI 维护约定](AGENTS.md) · [同步与恢复](.agents/skills/dotfiles-sync/SKILL.md)
- [个人技能](agents/README.md) · [Clink 启动和快捷键](clink/README.md) · [Fastfetch 欢迎信息](fastfetch/README.md)
- [文件预览](local/bin/README.md) · [VS Code 审阅路径](vscode/README.md) · [im-select 输入法切换](local/src/im-select/README.md)

## 新机依赖

- Windows 10/11、PowerShell 7、Git、Windows Terminal 和 [Scoop](https://scoop.sh)。已有检出直接复用。尚未检出时在选定的父目录运行 `git clone https://github.com/Coh1e/dotfiles.git`。
- 终端用 `clink fzf fd zoxide fastfetch git ripgrep`，文本和图片预览用 `bat chafa`，压缩包预览可加 `7zip`。`gh`、`lazygit`、`pi-coding-agent` 按需安装。
- 编辑用 Windows 稳定版 VS Code 和 `vscodevim.vim`。中文环境优先微软五笔。用 Scoop 维护的 MinGW GCC 在本机[编译 im-select](local/src/im-select/README.md)，再接入 [VSCodeVim 输入法切换](vscode/README.md#输入法切换)。无需额外的英文键盘或输入法扩展。

## 新机准备

可以直接告诉 AI「把这台新机配好，把 CMD + Clink 设为默认」。首次装机由 AI 按以下顺序处理。

1. 用 `Get-Command`、Scoop 已装列表和已有安装路径核对[依赖](#新机依赖)。区分缺包和 PATH 缺项，只安装缺失的必要包。
2. 比较用户级与进程环境变量，保留有效的自定义值，冲突先查来源。HOME 默认取 USERPROFILE。
   XDG_CONFIG_HOME、XDG_DATA_HOME、XDG_STATE_HOME、XDG_CACHE_HOME 默认分别取 HOME 下的
   `.config`、`.local\share`、`.local\state`、`.cache`。仅补齐缺失的用户变量并刷新当前进程。
3. 核对普通目录，只补建配置根、数据根下的 zoxide、状态根下的 clink 和缓存根。
   展开变量后按完整路径比较用户与系统 PATH。缺少 `%USERPROFILE%\.local\bin` 时仅向用户 PATH 追加一次，
   保留已有条目和变量引用，勿把进程 PATH 写回。
4. 用 `$dotfiles-sync` 同步配置，再配置[终端入口](#终端入口)和 [VS Code](vscode/README.md)。
   按已有配置档 GUID 更新，缺失才新增。保留其他配置和默认选择，除非用户要求切换。
5. 中文环境按 [im-select](local/src/im-select/README.md) 检查本机产物，缺失、失效或源码较新时才编译。
   优先复用 MinGW GCC。核对[两条输入法命令](vscode/README.md#输入法切换)的本机绝对路径。
   保留输入法列表，无需新增美式键盘。
6. 刷新环境后在新终端复核变量与 PATH，按[同步验收](.agents/skills/dotfiles-sync/SKILL.md#验收)检查各工具。
   再检查一次依赖、环境、目录与配置，应无待写入项。

## 终端入口

Windows Terminal 的 `CMD + Clink` 配置档基于“命令提示符”。命令行用
`cmd.exe /d /k "%XDG_CONFIG_HOME%\clink\start.cmd"`，起始目录为 `%USERPROFILE%`。
可选 [Maple Mono](https://github.com/subframe7536/maple-font) 11 号。个人习惯将此配置档设为默认。
更新用户环境变量后，完全退出终端再打开。启动流程见 [Clink](clink/README.md)。
