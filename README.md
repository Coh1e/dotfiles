# Coh1e 的 Emacs 配置（Review 优先 · Vim 模态 · 原生优先）

一套为「读代码 / 查引用 / 看 diff / 读 Markdown」为主、少量精准编辑为辅的 Emacs 配置。
仓库内容**就是** `~/.emacs.d`：本机 `~/.emacs.d` 通过目录联接指向 `D:\Projects\emacs.d`，
所以改这里就是改启动配置，`git commit/push` 就是同步。

设计原则只有三条：能用 Emacs 内建能力就不装包；第三方包必须懒加载且经 SPEC 准入；
零 AI / LLM / Copilot / Agent 插件。

## 环境要求

| 依赖 | 说明 |
| --- | --- |
| Emacs **29.4+**（本机 31.1） | 内置 `eglot`/`project`/`treesit`/`tab-line`/`so-long`/`modus` |
| git | `magit`、`diff-hl`、`project.el` 都用它 |
| **ripgrep** | `SPC s` 全局搜索、`xref` 引用查找；缺了会明确报错 |
| 可选：tree-sitter 语法 + C 编译器 | 装好语法后执行 `M-x my/treesit-refresh-remap` 才接管 |

ripgrep 安装（Windows）：`winget install BurntSushi.ripgrep.MSVC`，装完**重开终端/Emacs**
让 PATH 生效。

## 目录结构（12 个交付文件）

```
early-init.el            启动早期：GC 拉满、清空 file-name-handler-alist、无闪烁 UI
init.el                  版本检查、custom 隔离、package + use-package、计时加载器
lisp/init-perf.el        GC 策略、>2MB 大文件降级、my/benchmark-startup、Profiler
lisp/init-base.el        UTF-8、集中备份、自动重载、平滑滚动
lisp/init-ui.el          modus-vivendi、字体、极简 mode-line、tab-line、行号、dired 侧栏
lisp/init-evil.el        evil + evil-collection、jk、Windows IME、SPC Leader
lisp/init-completion.el  vertico / orderless / marginalia / consult / corfu(仅 prog-mode)
lisp/init-code.el        treesit(条件)、eglot(按需)、xref+rg、flymake、diff-hl、magit、eshell
lisp/init-markdown.el    Markdown 阅读模式：居中边距、隐藏标记、标题缩放、大纲
README.md / SPEC.md / AGENTS.md
```

`.gitignore` 额外存在，用于把 `elpa/`、`var/`、`eln-cache/` 等运行时状态挡在仓库外。

## 第一次启动

1. 用 Start Menu 的 Emacs 或 `runemacs.exe` 启动即可；`init.el` 会自动 `package-initialize`。
2. 缺包时 `use-package :ensure t` 会从清华 MELPA 镜像安装（需要网络）。
3. 需要时手动补装：`M-x package-install RET <包名>`，但请先读 SPEC 的准入清单。

## 快捷键速查（VS Code → 本配置 → Vim）

| 想做的事 | VS Code | 本配置 | Vim/Evil 原生 |
| --- | --- | --- | --- |
| 命令面板 | `Ctrl+Shift+P` | `SPC SPC`（M-x + which-key） | `:` |
| 快速找文件 | `Ctrl+P` | `SPC f` | `:e` |
| 全局搜索 | `Ctrl+Shift+F` | `SPC s`（ripgrep） | `:grep` |
| 文件树 | `Ctrl+B` | `SPC e`（或 `s-B`） | `:Ex` |
| 切换缓冲区 | `Ctrl+Tab` | `SPC b` | `:b` |
| 跳到行 | `Ctrl+G` | `SPC l` | `:N` |
| 大纲/符号 | `Ctrl+Shift+O` | `SPC o` | `:tag` |
| 跳到定义 | `F12` | `SPC j` / `gd` | `gd` |
| 查找引用 | `Shift+F12` | `SPC r` | — |
| Git 面板 | `Ctrl+Shift+G` | `SPC g`（magit） | `:Git` |
| 差异块跳转 | F7/F8 | `]c` / `[c` | — |
| 预览/回滚差异块 | — | `SPC d h` / `SPC d r` | — |
| 底部终端 | ``Ctrl+` `` | `SPC t`（eshell） | `:term` |
| 保存 | `Ctrl+S` | `:w` / `SPC w` | `:w` |
| 关闭缓冲区 | `Ctrl+W` | `SPC k` / `:q` | `dd`/`:q` |
| 注释行 | `Ctrl+/` | `SPC c c` | `gcc` |
| 代码动作 / 重命名 | `Ctrl+.` | `SPC c a` / `SPC c r` | — |
| 诊断列表 | `Ctrl+Shift+M` | `SPC c d` | — |
| 启动/关闭 LSP | — | `SPC c e`（eglot） | — |
| 退出插入模式 | — | `jk`（或 `ESC`） | `ESC` |
| Markdown 阅读/源码 | `Ctrl+Shift+V` | `C-c m t` | — |
| Markdown 大纲 | — | `C-c m o` | — |
| 放大/缩小标题 | — | `C-c m +` / `C-c m -` | — |

## 性能：基线与卡顿排错

```powershell
# 冷启动耗时 + GC 次数 + 各模块耗时排行（无 GUI，最快定位）
cd D:\Projects\emacs.d
Measure-Command {
  & "C:\Program Files\Emacs\emacs-31.1\bin\emacs.exe" --batch `
    -l early-init.el -l init.el -f my/benchmark-startup
}
```

GUI 内随时 `M-x my/benchmark-startup` 看同一份数据（结果在 `*startup-benchmark*`）。

本机基线（Windows + Emacs 31.1，2026-12-05 实测）：

| 指标 | 数值 |
| --- | --- |
| batch 冷启动（`-l early-init.el -l init.el` 到 benchmark） | ≈ 0.48–0.62 s（随磁盘/杀软扫描波动） |
| GUI `emacs-init-time` | ≈ 0.74 s |
| 模块排行 | evil ≈ 0.19–0.28 s、ui ≈ 0.15 s、其余 ≤ 0.03 s |
| 字节编译 | 0 error，3 条 evil 宏展开提示（见 AGENTS.md） |

卡顿时：

1. `M-x my/profiler-toggle` 开始采样 → 复现操作 → 再执行一次；
   报告写到 `var/profiler-<时间>-cpu.txt` / `-mem.txt`，同时在 `*cpu-profile*` 里可 TAB 展开。
2. 怀疑某个文件拖慢：>2MB 会自动走 `so-long` 降级（关 font-lock/行号/diff-hl）。
3. 怀疑启动变慢：看 `my/benchmark-startup` 的模块排行，以及 `M-x emacs-init-time`。

## 已知限制

- `s-B` 依赖 Win 键能被 Emacs 收到；Windows 上优先用 `SPC e`。
- tree-sitter 语法需要本机有 C 编译器（本机当前没有）；没有语法时自动保持传统 major mode。
- 不做多光标（VS Code 的 multi-cursor 没有原生等价物）。
- 这是一份个人配置，键位和视觉按「读代码优先」调过，仅供参考。
