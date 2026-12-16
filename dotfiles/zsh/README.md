# Linux 和 macOS 的 Zsh 文件管理

沿用 [Windows 的 Clink 操作](../clink/README.md)。在提示符跳目录，在命令中间插入路径。两个脚本放在同一目录，Windows 的配置同步不部署它们。

## 接入

准备 Zsh、[fzf 0.64+](https://github.com/junegunn/fzf/blob/master/CHANGELOG.md#0640)、fd、zoxide、ripgrep、bat、GNU coreutils、[Send2Trash](https://github.com/arsenetar/send2trash) 和 [F2](https://github.com/ayoisaiah/f2)。用 Emacs 打开文件和目录。图片预览可加 chafa，压缩包预览可加 7zz 或 7z。

- Linux 若命令名为 `fdfind`、`batcat`，请在 PATH 中提供名为 `fd`、`bat` 的可执行入口。只设置交互式别名无法供 fzf 和预览子进程调用。
- macOS 先加载 Homebrew 环境。[init.sh](init.sh) 依照 [Homebrew 说明](https://formulae.brew.sh/formula/coreutils) 将 GNU coreutils 的 `libexec/gnubin` 放在当前会话 PATH 前面。将终端的左 Option 设为 Alt 或 Esc 前缀，便于使用组合键。

三端统一用 `fd -tf | gsort` 做 GNU 排序。[Windows 入口](../local/bin/README.md#gnu-coreutils) 以此避开系统同名命令。若 `whence -p gsort` 找不到程序，先确认 `sort --version` 显示 GNU coreutils，且 `~/.local/bin` 已在 PATH 中，再用 `ln -s "$(whence -p sort)" ~/.local/bin/gsort` 建立入口。已有 `gsort` 时直接使用。

在检出根用 `source ./dotfiles/zsh/init.sh` 试用。长期使用时在 `.zshrc` 末尾用绝对路径加载一次，避免其他插件重复初始化 fzf、zoxide 或覆盖按键。例如两个文件位于 `~/.config/zsh/` 时写入以下内容。

```zsh
source "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/init.sh"
```

尽管扩展名是 `.sh`，入口仅适用于 Zsh。[preview.sh](preview.sh) 由 `sh` 调用，不依赖执行位。加载时记录它的绝对路径，切换目录后仍可用。撤销时移除这行并从终端新开会话。

## 操作

| 场景 | 按键或命令 |
| --- | --- |
| 去常访目录 | `z 关键词`，或 `zi` 交互选择 |
| 去当前树内的目录 | `Alt+C` 选目录并进入 |
| 插入源文件 | `Ctrl+T` 打开 `file/`，用 `Tab` 多选，回车插入 |
| 插入一个目录 | 在 `Ctrl+T` 选择框内按 `Alt+D` 进入 `dir/` 搜当前树，或按 `Alt+Z` 进入 `z/` 搜常访目录 |
| 预览、取消、历史 | `Ctrl+/` 切预览，`Esc` 取消，回到提示符用 `Ctrl+R` 搜历史 |

复制和移动时先选目标目录，再选源文件。以复制为例。

1. 输入 `cp -iv -t `，按 `Ctrl+T`，再按 `Alt+Z` 或 `Alt+D`。等目录列表加载完成，回车插入目标。加载期间回车和双击暂时禁用，避免选中上一轮的文件。
2. 在目标后加上 ` -- `，再按 `Ctrl+T`，用 `Tab` 多选源文件，回车插入。切换为目录模式会清空本轮查询和多选，已插入命令行的路径会保留。
3. 核对完整命令再回车执行。移动时换成 `mv -iv -t `。下面的示例假设目标目录已存在。

```zsh
cp -iv -t "归档 资料" -- "说明 文档.md" notes.txt
mv -iv -t "待处理" -- draft.txt
```

- [批量改名](https://f2.freshman.tech/guide/tutorial)时用 `f2 -f "[ ]+" -r "_"` 预览将当前目录文件名中的连续空格替换为下划线。核对后加 `-x` 执行。
- 文件和本地目录包含隐藏项，遵守 fd 的忽略规则，并排除 `.git` 和 `node_modules`。常访目录取自本机的 `zoxide query -l`。含换行的文件名不适用于按行选择。
- `trash -- 文件…` 使用 `send2trash`，缺少该程序时命令失败。给 `fd -X` 等程序传入实际命令名 `send2trash`。普通 `rm` 不走回收站。
- `emacs` 默认打开当前目录，`emacs 文件…` 和 `emacs 目录` 直接交给原生 Emacs。[Windows 启动器](../emacs/README.md) 的窗口复用、等待参数和 `文件:行:列` 语法仅适用于 Windows。

## 验收

1. 用 `whence -a fd bat fzf zoxide rg send2trash f2 emacs cp mv ls cat gsort` 核对入口，用 `cp --version` 和 `gsort --version` 确认 GNU coreutils。若有优先级更高的用户别名或函数，先核对其行为。
2. 在练习目录输入 `echo `，用上述两次选取测试带空格和中文的文件、目录。确认目录只插入一个、工作目录未变。另试先多选再按 `Alt+D`，确认之前勾选的文件没有被带入。
3. 用 `Alt+C` 进入子目录，检查目录和文本预览，再试 `z` 和 `zi`。可用 `sh "$WORKSTATION_PREVIEW" README.md 20` 单独检查文件第 20 行及上下 12 行，省略行号时默认显示前 400 行。
