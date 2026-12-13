# VS Code · 用 Vim 阅读，用 Git 审查

外部 AI 写代码，VS Code 看修改、追调用、偶尔编辑。终端、构建、调试都留给外部 Windows Terminal。
日常操作见 [快捷键速查表](CHEATSHEET.md)。配置见 [settings.json](User/settings.json) 和 [keybindings.json](User/keybindings.json)。
安装 [VSCodeVim](https://github.com/VSCodeVim/Vim) 后使用以下键位，语言扩展自行按需安装。

## 键位按焦点分工

正文由 VSCodeVim 优先处理，Ctrl+S、Ctrl+Z 显式交还编辑器。侧栏、搜索框和系统的全局热键各自独立。
[速查表](CHEATSHEET.md) 按操作标出来源。优先用已有的第二组按键，例如 Ctrl+F4 关文件、
Ctrl+Insert 复制。如需另配，常用操作沿用 Ctrl 的字母换成 Alt，只在正文聚焦时响应，
以便继续在查找框用 Alt+R 切换正则表达式等选项。

- `Alt+B` 在整个 VS Code 窗口切换右侧主栏，`Alt+/` 保留当前预览文件并打开本表。
  速查表使用本机绝对文件 URI，移动仓库后需同步更新 [keybindings.json](User/keybindings.json) 的 `vscode.open` 参数。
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
   Windows Terminal。比如正在读 `D:\repo\src\main.cpp`，起点是 `D:\repo\src`。
   打开的是 wt 的默认配置档。没有保存到磁盘的文件、虚拟文档和远程窗口不触发这两个绑定。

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
   `defaultIM` 设为 `en`。用本机实际绝对路径填写 `obtainIMCmd`（程序路径后加 ` --code`）
   和 `switchIMCmd`（程序路径后加 ` --code {im}`）。JSON 中反斜杠写两次。
   1.33.1 用首个空格前的文件名校验命令，不会替你解析 PATH 或用户变量。
   若用户目录含空格，选用已核实的无空格绝对路径，搬家时一并复查。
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

## 迁移与回退

适用于 Windows 稳定版默认配置。按 [根操作指南](../AGENTS.md#按差异执行) 检查 Code 和 CodeState。
迁移前完全退出 VS Code。下文的 User 和 User.local 都在 `%APPDATA%\Code` 下。

1. 若 User 是非空普通目录，先对照 settings 和 keybindings 合并需要保留的偏好。
   确认 User.local 不存在才在 CMD 执行 `ren "%APPDATA%\Code\User" User.local`。
   两个普通目录同时有数据时先比对，保留两边，禁止覆盖或嵌套移动。
2. 新机或迁移后，按清单先建六个状态目录的反向联接，再接入 User。
   User.local 保存历史、同步、代码片段、其他配置档和两个 Storage 目录，也是迁移时原设置的保留位置。
   如需旧 tasks.json 等本机文件，只复制缺项，勿覆盖已有文件。清理或搬家前备份这些 Git 忽略的文件。
3. 核对速查表 URI 和输入法工具路径。用 `code --list-extensions` 检查，缺少 Vim 才运行
   `code --install-extension vscodevim.vim`。中文环境按[输入法切换](#输入法切换)检查工具和命令。

回退时退出 VS Code，保存新增的本机文件。先确认 User.local 是迁移时的原目录。
按清单核对并解除 User 联接，再逐个核对并解除本次创建的六条反向联接，保留所有实际目录。
确认 User 已空缺后在 CMD 执行 `ren "%APPDATA%\Code\User.local" User`。
重开确认原设置和历史可用。若新机没有原配置，不要把状态目录当作旧配置恢复。

## 取舍参考

- [VS Code 终端文档](https://code.visualstudio.com/docs/terminal/basics) 给出原生外部终端键和 Ctrl+T 示例，[社区示例](https://stackoverflow.com/questions/56218958/how-to-quickly-change-shell-folder-to-match-the-currently-open-file/60142048) 用 Alt+T。这里让 Ctrl+T 留给 Vim，复用原有的两个终端入口。[Windows Terminal 的 -d 参数](https://learn.microsoft.com/windows/terminal/command-line-arguments) 指定起始目录。
- [VS Code 状态栏项目管理讨论](https://github.com/microsoft/vscode/issues/125861) · [VSCodeVim 状态栏实现](https://github.com/VSCodeVim/Vim/blob/master/src/statusBar.ts)

- [Amit Merchant](https://www.amitmerchant.com/making-my-vs-code-setup-minimal-and-distraction-free/) 用键盘打开面板。[Baris Arat](https://mlnotebooks.io/docs/vscode-workflow) 保留标签，适合作为多文件定位困难时的备选。
- [zhondori 的配置](https://gist.github.com/zhondori/1ac7f3be1b6a47b9f047d42d8fe2210c) 启发了右侧栏与无标签布局。这里允许多个文件并存。
- 官方文档：[布局](https://code.visualstudio.com/docs/configure/custom-layout) · [Windows 键位](https://code.visualstudio.com/shortcuts/keyboard-shortcuts-windows.pdf) · [导航](https://code.visualstudio.com/docs/editing/editingevolved) · [Diff](https://code.visualstudio.com/docs/editing/getting-started/tips-and-tricks) · [关闭 AI](https://code.visualstudio.com/docs/agents/agent-troubleshooting/faq)
