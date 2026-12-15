# VS Code · 用 Vim 阅读，用 Git 审查

外部 AI 写代码，VS Code 看修改、追调用、偶尔编辑。终端、构建、调试都留给外部 Windows Terminal。
日常操作见 [快捷键速查表](CHEATSHEET.html)。配置见 [settings.json](User/settings.json) 和 [keybindings.json](User/keybindings.json)。
安装 [VSCodeVim](https://github.com/VSCodeVim/Vim) 后使用以下键位，语言扩展自行按需安装。

## 键位按焦点分工

正文由 VSCodeVim 优先处理，Ctrl+S、Ctrl+Z 显式交还编辑器。侧栏、搜索框和系统的全局热键各自独立。
[速查表](CHEATSHEET.html) 按操作标出来源。优先用已有的第二组按键，例如 Ctrl+F4 关文件、
Ctrl+Insert 复制。如需另配，常用操作沿用 Ctrl 的字母换成 Alt，只在正文聚焦时响应，
以便继续在查找框用 Alt+R 切换正则表达式等选项。

- `Alt+B` 在整个 VS Code 窗口切换右侧主栏。需要查键位时，用浏览器打开仓库中的 HTML。
- `Alt+;` 调用 VSCodeVim 的 `toggleVim`，暂时恢复默认 Ctrl 键及 Ctrl+K 组合命令。
  这是持续开关，使用后回到正文再次按下。手动移除的面板和调试键仍保持关闭。
- `Alt+[` / `Alt+]` 按编辑器顺序切换，不占用原本用于滚动的 Alt+PageUp / PageDown。
  内联建议可见时让给原生建议切换。编辑器中只给可编辑文件绑定替换和补全。

普通复制和删除使用独立寄存器。向外部应用复制用 Windows 剪贴板快捷键。
若按键行为与预期不一致，用 F1 打开 Developer: Toggle Keyboard Shortcuts Troubleshooting 查看实际命中的命令。

## 一次审阅

1. `Ctrl+Shift+G` 选文件。用 `Alt+B` 收起右侧栏。宽屏左右比较，窄屏自动行内显示。
   保留空白差异，关闭保存时格式化。用 `F7` / `Shift+F7` 浏览差异，`Enter` 回到原行。
2. `Ctrl+Shift+F` 搜调用点，`Ctrl+Shift+E` 回文件树。语言服务可用时，`Alt+F12` 预览，
   `F12` 跳定义，`Shift+F12` 查引用，`Alt+←` 回 Diff。用 `F8` / `Shift+F8` 看诊断。
3. 正文聚焦时按 <kbd>Ctrl + &#96;</kbd> 或 `Ctrl+Shift+C`，用当前本地文件的父目录打开
   Windows Terminal。比如正在读 `repo\src\main.cpp`，起点是 `repo\src`。
   打开的是 wt 的默认配置档。没有保存到磁盘的文件、虚拟文档和远程窗口不触发这两个绑定。

## Zig

用 `$win-manage-pkg` 安装同一发布系列的 [Zig](https://ziglang.org/download/) 和 [ZLS](https://zigtools.org/zls/install/)。
Windows 下将 Zig 完整解压到 `~/.local/opt/zig`，在 `~/.local/bin` 放入转发到该目录的 [Zig 入口](../../.agents/skills/win-manage-pkg/SKILL.md)和独立的 `zls.exe`。
入口默认使用 `$XDG_CACHE_HOME/zig` 作为全局缓存，调用者可通过 `ZIG_GLOBAL_CACHE_DIR` 覆盖。
同步 Code 组的 `settings.json` 后，安装 [Zig Language](https://marketplace.visualstudio.com/items?itemName=ziglang.vscode-zig)。
扩展通过 PATH 查找 `zig` 和 `zls`。保存时不自动格式化或构建，手动补全用 `Ctrl+Space`。

在新终端用 `zig version`、`zig env` 和 `zls --version` 核对版本、编译器和标准库路径。
在仓库外的空目录运行 `zig init`、`zig build run`、`zig build test` 和 `zig fmt --check src`。
用 VS Code 打开该目录，检查 `F12` 跳转、`Shift+F12` 查引用和错误诊断。
外部工具改动文件后，若诊断未刷新，可重启 ZLS，再以终端构建结果为准。

在 Windows 上用 GDB 调试独立的 Zig 文件时，需要把源码位置写成 GDB 能读取的 DWARF 格式。
例如在 PowerShell 里运行 `zig build-exe main.zig -O Debug -fllvm -gdwarf32 -fno-strip`，再运行 `gdb ./main.exe`。
在可执行的源码行设断点，用 `run`、`next`、`print` 验证断点、单步和局部变量。

## 为什么保留一行状态栏

Vim 的模式、`/` 搜索和 `:` 命令需要即时反馈，专注模式也显示状态栏。
目标是左侧 Vim、右侧行列号。右键状态栏可以逐项隐藏分支、同步、问题计数、编码、
缩进、换行符、语言和通知等。这些选择由 VS Code 本机状态保存，不跟随 settings.json 迁移。

状态栏用深青底（`#164E63`）和白字。打开单个文件和项目时配色一致。
开启 `vim.showmodename` 和 `vim.showcmd`，显示当前模式和未完成的按键序列。
普通模式用实心方块，插入用 2 px 竖线，选择用实心方块加选区，替换用下划线。
VSCodeVim 1.33.1 的动态配色会在切换模式时写入用户级 `workbench.colorCustomizations`。
该文件由 Git 管理，因此关闭 `vim.statusBarColorControl`，避免切换模式产生配置差异。

VS Code 缺少单独调整状态栏字号和高度的原生设置。用 `window.zoomLevel: 1.5` 将整个界面
放大约 31%，状态栏基础高度和字号由约 22 / 12 px 增至约 29 / 16 px，文件树和搜索框也随之变大。
正文设为 11.5 px、行高 18 px、顶部留白 9 px，缩放后视觉上接近原来的 15 / 24 / 12 px。
若恢复原始比例，需将缩放设回 0，同时恢复这三项。参考[官方缩放说明](https://code.visualstudio.com/docs/configure/accessibility/accessibility)
和 [Vim 用户的状态栏调整方法](https://stackoverflow.com/questions/73283646/how-do-i-increase-the-size-of-the-status-bar-on-visual-studio-code)。

隐藏标签、活动栏、面包屑、小地图。保留文件名和项目名，侧栏靠右便于在开关时稳定代码左边缘。
保留绝对行号便于和 AI 对齐位置。
不用连字和自动折行，`Alt+Z` 临时折行。关闭 AI、自动建议、CodeLens 和行内提示，保留悬浮文档。
遇到重复的阅读中断再考虑加回控件。

## 输入法切换

使用 [VSCodeVim 自带切换](https://github.com/VSCodeVim/Vim#input-method) 和
[im-select](../local/src/im-select/README.md)。在微软五笔内部切中英文，保留当前输入法。
不需要额外的英文布局、光标监听扩展或常驻程序。

1. 先按工具文档编译，检查 `%USERPROFILE%\.local\bin\im-select.exe` 可用。
2. 在仓库的 [settings.json](User/settings.json) 中启用 `vim.autoSwitchInputMethod.enable`，
   `defaultIM` 设为 `en`。两条命令保留 `{{IM_SELECT}}`，同步时填入本机路径。VSCodeVim 1.33.1 按首个空格切分命令。
3. 重载窗口后，在空白文件按 `i`，手动把五笔切中文，按 `Esc` 应回英文，再按 `i` 应恢复中文。
   用 `Shift+R` 再做一次。若输入时主动选择英文，下次进入也应保持英文。

1.33.1 将 Insert、Replace、Surround Input 视作同一组。离开该组时查询并记住模式，
按需切为英文，重新进入该组时恢复。搜索、命令行、窗口重新聚焦或在普通模式手动切中文
不会单独触发纠正。遇到问题先用 `im-select --debug` 核对当前前台窗口，临时停用只需把
`vim.autoSwitchInputMethod.enable` 设为 `false`。

## 外部终端和面板边界

原生外部命令优先项目根目录。这里绑定 `openInTerminal`，让 VS Code 从活动文件取目录，
再用 `wt.exe -d .` 启动。文件树和源代码管理的终端入口也设为外部，按各自选中资源定位。
不需要另装终端插件或修改 Windows Terminal 默认起始目录。

关闭集成终端会话恢复、启动显示和自动任务，解除内置终端、切换面板、问题、输出、
调试控制台、构建和启动调试的常用快捷键。VS Code 仍提供这些内置命令，菜单、命令面板、
扩展或工作区配置仍可打开面板。若旧工作区保留了面板，用 F1 找 View: Close Panel。

## 同步与恢复

用 [`$win-sync-config code`](../../.agents/skills/win-sync-config/SKILL.md) 同步编辑器设置和快捷键。
历史、配置档、任务、代码片段和扩展状态保留在本机。
核对输入法命令。运行 `code --list-extensions` 确认 vscodevim.vim 已安装。
如需[恢复](../../README.md#日常使用)，指定备份批次和文件。

## 取舍参考

- [VS Code 终端文档](https://code.visualstudio.com/docs/terminal/basics) 给出原生外部终端键和 Ctrl+T 示例，[社区示例](https://stackoverflow.com/questions/56218958/how-to-quickly-change-shell-folder-to-match-the-currently-open-file/60142048) 用 Alt+T。这里让 Ctrl+T 留给 Vim，复用原有的两个终端入口。[Windows Terminal 的 -d 参数](https://learn.microsoft.com/windows/terminal/command-line-arguments) 指定起始目录。
- [VS Code 状态栏项目管理讨论](https://github.com/microsoft/vscode/issues/125861) · [VSCodeVim 状态栏实现](https://github.com/VSCodeVim/Vim/blob/master/src/statusBar.ts)

- [Amit Merchant](https://www.amitmerchant.com/making-my-vs-code-setup-minimal-and-distraction-free/) 用键盘打开面板。[Baris Arat](https://mlnotebooks.io/docs/vscode-workflow) 保留标签，适合作为多文件定位困难时的备选。
- [zhondori 的配置](https://gist.github.com/zhondori/1ac7f3be1b6a47b9f047d42d8fe2210c) 启发了右侧栏与无标签布局。这里允许多个文件并存。
- 官方文档：[布局](https://code.visualstudio.com/docs/configure/custom-layout) · [Windows 键位](https://code.visualstudio.com/shortcuts/keyboard-shortcuts-windows.pdf) · [导航](https://code.visualstudio.com/docs/editing/editingevolved) · [Diff](https://code.visualstudio.com/docs/editing/getting-started/tips-and-tricks) · [关闭 AI](https://code.visualstudio.com/docs/agents/agent-troubleshooting/faq)
