# dotfiles

个人配置仓库。主力环境是 **Windows + CMD + Clink**。终端工具优先用 XDG
（`%XDG_CONFIG_HOME%` = `%USERPROFILE%\.config`），Agent 配置放在 `%USERPROFILE%\.agents`，
VS Code 使用 Windows 默认用户目录。

## 部署

在本仓库直接告诉 AI 要做什么。AI 按 [操作准则](AGENTS.md) 处理，修改受管配置后默认部署到当前机器并验收。无需运行部署脚本。

| 你可以这样说 | AI 会怎么做 |
| --- | --- |
| 只检查环境，告诉我哪些配置没生效。 | 只读比较并报告差异。 |
| 只改仓库里的 VS Code 字号，先别部署。 | 修改仓库并检查改动，本机保持原样。 |
| 把 VS Code 字号改成 16。 | 修改仓库，部署 settings.json 并验证，保留本机快捷键。 |
| 部署全部 dotfiles。 | 按[受管文件清单](AGENTS.md#受管文件清单)检查五组配置，只复制有差异或缺失的文件。 |
| 把这台新机配好，把 CMD + Clink 设为默认。 | 检查依赖、补齐缺项、配置终端、部署并验收。 |

应用使用本机副本。部署会先备份有差异的本机文件，再用仓库版本整份替换。
要保留应用内的修改，可以先让 AI 比较并把指定改动合入仓库。需要恢复时说明工具和备份批次，
AI 按[备份与恢复规则](AGENTS.md#按差异执行)处理。旧环境见[联接迁移](AGENTS.md#旧联接迁移)。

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

| 文件                 | 内容                                          |
| -------------------- | --------------------------------------------- |
| [agents/README.md](agents/README.md) | 全局约定、技能入口、迁移与回退 |
| `clink/README.md`    | `start.cmd` 设了哪些变量、快捷键、fzf 常用管道 |
| [local/bin](local/bin/README.md) | PATH 工具入口与文件预览 |
| [im-select](local/src/im-select/README.md) | 微软五笔中英文切换、MinGW 编译、状态诊断 |
| [vscode/README.md](vscode/README.md) | 极简界面、审阅路径、快捷键、旧配置迁移与回退 |
| `fastfetch/README.md`| 欢迎信息显示哪些项                             |
| `AGENTS.md`          | 部署、修复、回退与验收                     |

## 新机依赖

- Windows 10/11、PowerShell 7、Git、Windows Terminal 和 [Scoop](https://scoop.sh)。已有检出直接复用。尚未检出时在选定的父目录运行 `git clone https://github.com/Coh1e/dotfiles.git`。
- 终端用 `clink fzf fd zoxide fastfetch git ripgrep`，文本和图片预览用 `bat chafa`，压缩包预览可加 `7zip`。`gh`、`lazygit`、`pi-coding-agent` 按需安装。
- 编辑用 Windows 稳定版 VS Code 和 `vscodevim.vim`。中文环境优先微软五笔。用 Scoop 维护的 MinGW GCC 在本机[编译 im-select](local/src/im-select/README.md)，再接入 [VSCodeVim 输入法切换](vscode/README.md#输入法切换)。无需额外的英文键盘或输入法扩展。

## 终端入口

Windows Terminal 的 `CMD + Clink` 配置档基于“命令提示符”。命令行用
`cmd.exe /d /k "%XDG_CONFIG_HOME%\clink\start.cmd"`，起始目录为 `%USERPROFILE%`。
可选 [Maple Mono](https://github.com/subframe7536/maple-font) 11 号。个人习惯将此配置档设为默认。
更新用户环境变量后，完全退出终端再打开。启动流程见 [Clink](clink/README.md)。
