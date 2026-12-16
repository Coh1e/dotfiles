# CMD + Clink 文件管理

在 Windows Terminal 用 CMD 操作。需要挑选路径时再调出 fzf。Linux、macOS 见 [Zsh 配置](../zsh/README.md)。

## 快捷键

| 操作 | 结果 |
| --- | --- |
| `z foo`、`z foo bar` | 按关键词跳到常访目录 |
| `zi`、`zi foo` | 从 zoxide 目录中选一个并进入 |
| `z -`、`z` | 返回上一个目录、回主目录 |
| `Alt+C` | 立即进入所选子目录，会替换当前命令行 |
| `Ctrl+T` | 打开 `file/`，按 `Tab` 多选文件，回车插入命令行 |
| 在 `file/` 按 `Alt+D` | 切到 `dir/`，插入当前目录树下的一个目录 |
| 在选择框按 `Alt+Z` | 切到 `z/`，插入一个常访目录 |
| `Ctrl+/`、`Esc` | 切换预览、取消选择 |
| `Ctrl+R` | 搜索命令历史，回车填入，确认后再执行 |

`fd` 包含隐藏项，排除 `.git` 和 `node_modules`，遵守忽略规则。常访目录来自本机 `zoxide query -l`，初次使用先访问几个目录。
切换到目录时会清空本轮查询和勾选，等待新列表加载完才能回车。已插入命令行的路径保留。重新按 `Ctrl+T` 从文件开始。

## 文件操作

**打开文件**　输入 `emacs `，按 `Ctrl+T` 筛选并预览，选好回车。核对路径，再回车执行。只阅读时换成 `bat `。
[Emacs](../emacs/README.md) 中可用 `M-x my-terminal` 从当前目录再开终端。在已打开的文件被移动前先保存，之后用新路径打开。

**复制到另一个项目**　先选已有的目标目录，再选文件。以复制到常访目录为例。

1. 输入 `cp -iv -t `，末尾留空格。按 `Ctrl+T`，再按 `Alt+Z`，选好目标目录后回车。若目标在当前目录内，可改按 `Alt+D`。
2. 输入 `-- `，再按 `Ctrl+T`，用 `Tab` 多选，回车插入。
3. 核对完整命令后回车。移动时把 `cp` 换成 `mv`。单个文件改名时直接用 `mv -iv -- 旧名 新名`。

```cmd
cp -iv -t "归档 资料" -- "说明 文档.md" notes.txt
```

`-t` 要求目标是目录，`-i` 仅在覆盖前询问，`-v` 显示操作，`--` 结束选项解析。先预览再操作，尤其留意同名文件。

**批量处理**　用 `fd` 生成列表，检查范围后再加 `-X`。第二次命令会重新搜索。在目录内容可能变化时用 `Ctrl+T` 明确选择。

```cmd
fd -d 1 -tf -e pdf
fd -d 1 -tf -e pdf -X mv -iv -t archive --
```

**改名和回收**　[用 F2](../local/bin/README.md#f2) 统一改名，`f2 -f "[ ]+" -r "_"` 先预演，确认后加 `-x`。
用 [`trash -- 文件名`](../local/bin/README.md#send2trash-和-trash) 送入回收站。跨平台的 `fd -X` 操作用完整程序名 `send2trash`。原生 `del` 仍直接删除。

**按内容查找**　用 `rg -n --column "resize" .` 查找行列。也可以让 fzf 预览当前树中匹配的文件，再用 Emacs 打开。

```cmd
rg -l -F "resize" . | fzf -m --preview "preview.cmd {}" --bind "enter:execute(emacs -- {+})+accept"
```

## 配置位置

按 [终端入口](../../README.md#终端入口) 加载 `cmd.exe /d /k "%XDG_CONFIG_HOME%\clink\start.cmd"`。使用 fzf 0.64+。
改动后按 [Clink 同步规则](../../.agents/skills/win-sync-config/SKILL.md) 更新本机并新开终端。

| 文件 | 内容 |
| --- | --- |
| [start.cmd](start.cmd) | 仅 ASCII。切换 UTF-8，指定 Clink 目录，运行 fastfetch，注入 Clink |
| [scripts/files.lua](scripts/files.lua) | zoxide 数据目录、fd 搜索范围、fzf 外观和目录切换、bat 配色 |
| [clink_settings](clink_settings) | 紧凑提示符、默认 fzf 键位、目录变化时记录 zoxide 分数、历史上限 10000 行 |
| [scripts/prompt.lua](scripts/prompt.lua) | 灰色路径，下一行绿色 `❯` |
| [scripts/fzf.lua](scripts/fzf.lua)、[scripts/zoxide.lua](scripts/zoxide.lua) | 上游脚本。本地调整单独放置，便于独立更新 |
| [preview.cmd](../local/bin/README.md#previewcmd) | 目录、图片、压缩包和文本预览 |
| [命令入口](../local/bin/README.md) | GNU 工具、F2、Send2Trash、Emacs |

Clink 在加载 Lua 前需要定位目录。`start.cmd` 将 `CLINK_PROFILE` 指向 `%XDG_STATE_HOME%\clink`，将 `CLINK_SETTINGS` 和 `CLINK_INPUTRC` 指向 `%XDG_CONFIG_HOME%\clink`。
加载时 `files.lua` 将 `_ZO_DATA_DIR` 指向 `%XDG_DATA_HOME%\zoxide`。用 `cmd /d /c set FZF` 查看子进程实际接收的选项。
直接运行 `clink set` 修改设置会写回本机，需保留的改动先合入仓库。

## 验收

1. 新开 CMD + Clink，核对提示符和中文。用 `where cp mv sort gsort ls cat trash f2` 确认 `sort` 来自 System32，`gsort` 和其余命令来自用户 bin。`gsort --version` 应显示 GNU coreutils。用 `fd -tf | gsort` 检查管道。普通 CMD 中也应命中相同入口。
2. 在单独练习目录准备几个中文及带空格的文件、子目录。输入 `echo `，按 `Ctrl+T` 多选，再切到 `Alt+D`，只应插入一个子目录。重复测试 `Alt+Z`，确认没有跳转。用 `Esc` 取消时命令行保持原样。
3. 测试 `Ctrl+R` 取回刚才的命令、`Alt+C` 进入目录、`zi` 返回常访目录。按上例复制样本，用 `ls -la` 核对内容。用 `f2 --version` 和 `trash --help` 验证入口。
