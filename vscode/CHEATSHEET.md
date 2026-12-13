# VS Code  /  Windows 快捷键

**Alt+B**　收起右栏　 ·　 **Alt+P**　找文件　 ·　 **Alt+/**　查这张表　 ·　 **Ctrl+F4**　关闭

**个人** 是本机配置，常用的 Ctrl 键被占用时，换成 Alt，字母照旧。
**Code** 是 VS Code 默认键。**Win** 是 Windows 通用键，VS Code 也原生支持。
个人字母键在代码正文生效，`Alt+B` 和 `Alt+/` 在侧栏也能用。

## 01　工作区　/　先找文件，再看改动

| 操作 | 按键 | 来源 · 记法 |
| --- | --- | --- |
| 开关右侧主栏 | `Alt+B` | 个人 · Ctrl+B 的 B，Bar |
| 打开本表 | `Alt+/` | 个人 · / 与问号同键 |
| 搜文件 | `Alt+P` | 个人 · 沿用 Ctrl+P，也替代 Ctrl+E |
| 打开磁盘文件 / 新建 / 最近项目 | `Alt+O` / `Alt+N` / `Alt+R` | 个人 · Open / New / Recent |
| 上一个 / 下一个文件 | `Alt+[` / `Alt+]` | 个人 · 左右括号，按文件顺序 |
| 切回最近文件 | `Ctrl+Tab` | Code · 按住 Ctrl 连按 Tab |
| 关闭 / 恢复关闭的文件 | `Ctrl+F4` / `Ctrl+Shift+T` | Code · 关文件，不关窗口 |
| 文件树 / 全局搜索 / Git | `Ctrl+Shift+E` / `Ctrl+Shift+F` / `Ctrl+Shift+G` | Code · Explorer / Find / Git |
| 选择视图 / 打开命令面板 | `Alt+Q` / `F1` | 个人 / Code · Quick View / 按名称找命令 |

## 02　审阅　/　追踪代码，再回到 Diff

| 操作 | 按键 | 来源 · 记法 |
| --- | --- | --- |
| 行号 / 工作区符号 | `Alt+G` / `Alt+T` | 个人 · 沿用 Ctrl+G、Ctrl+T |
| 当前文件符号 | `Ctrl+Shift+O` | Code · Outline |
| 跳定义 / 原地预览 / 查引用 / 找实现 | `F12` / `Alt+F12` / `Shift+F12` / `Ctrl+F12` | Code · F12 这一组需要语言支持 |
| 后退 / 前进 | `Alt+←` / `Alt+→` | Code · 像浏览器，沿阅读路径移动 |
| Diff 审阅 / 诊断 | `F7` / `F8` | Code · 加 Shift 反向，差异审阅中按 Enter 定位 |
| 文内查找 / 替换 | `Alt+F` / `Alt+H` | 个人 · 沿用 Ctrl+F、Ctrl+H |
| 下一处 / 上一处匹配 | `F3` / `Shift+F3` | Code · Shift 反向 |
| 拆分 / 聚焦编辑器组 | `Ctrl+\` / `Ctrl+1…8` | Code · 分栏后按组号，6 见下方 |
| 自动换行 / 全屏 | `Alt+Z` / `F11` | Code · 也有原生 Alt 键 |
| 在当前文件目录打开 Windows Terminal | <kbd>Ctrl + &#96;</kbd> 或 `Ctrl+Shift+C` | 个人 · 两个终端键都指向本地文件的父目录 |

## 03　选取与编辑　/　把代码带到外部应用

| 操作 | 按键 | 来源 · 记法 |
| --- | --- | --- |
| 全选 / 选整行 | `Alt+A` / `Alt+L` | 个人 · All / Line |
| 加选下一处 / 撤销上次光标操作 | `Alt+D` / `Alt+U` | 个人 · 沿用 Ctrl+D / Ctrl+U |
| 正文中复制 / 粘贴 / 剪切 | `Ctrl+Insert` / `Shift+Insert` / `Shift+Delete` | Win · Insert 进出剪贴板，剪切用 Delete |
| 保存 / 撤销 / 重做 | `Ctrl+S` / `Ctrl+Z` / `Ctrl+Shift+Z` | Code · 前两个已放行，重做给撤销加 Shift |
| 触发补全 / 参数签名 | `Alt+I` / `Ctrl+Shift+Space` | 个人 / Code · IntelliSense，避免与输入法抢 Ctrl+Space |
| 切换 Tab 是否移动焦点 | `Alt+M` | 个人 · 沿用 Ctrl+M |

## 04　偶尔才用　/　临时恢复原生键位

**个人**　正文中按 `Alt+;` 暂停扩展接管 → 使用下面的 **Code** 原键 → 回正文再按 `Alt+;` 恢复。
这不会重新启用已手动移除的底部面板和调试快捷键。

| 操作 | Code 原键 |
| --- | --- |
| 快捷键设置 / 悬浮文档 | `Ctrl+K Ctrl+S` / `Ctrl+K Ctrl+I`，分两次按 |
| 全部折叠 / 展开 | `Ctrl+K Ctrl+0` / `Ctrl+K Ctrl+J` |
| 按词移动 / 删除左侧单词 | `Ctrl+←/→` / `Ctrl+Backspace` |
| 文首 / 文末 / 逐行滚动 | `Ctrl+Home` / `Ctrl+End` / `Ctrl+↑/↓` |
| 减少 / 增加缩进 | `Ctrl+[` / `Ctrl+]` |
| 向上 / 向下添加光标 | `Ctrl+Alt+↑/↓` |
| 第六组 / 前后文件 | `Ctrl+6` / `Ctrl+PageUp/PageDown` |

[个人键位](User/keybindings.json) · [配置说明](README.md) · [Code 默认键](https://code.visualstudio.com/docs/reference/default-keybindings) · [Windows 键位](https://support.microsoft.com/en-us/accessibility/windows/keyboard-shortcuts-in-windows)
