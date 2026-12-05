# Coh1e 的 Emacs 配置（Review 优先 · Vim 模态 · 原生优先）

一套为「读代码 / 查引用 / 看 diff / 读 Markdown」为主、少量精准编辑为辅的 Emacs 配置。
仓库内容**就是** `~/.emacs.d`：作者 `~/.emacs.d` 通过目录联接指向仓库地址，所以改这里就是改启动配置，`git commit/push` 就是同步。

无文件参数启动时，Emacs 从 `%USERPROFILE%`（`~`）开始，首屏是内建 `*scratch*`；
最近文件用 `M-x consult-recent-file`，没有自有首页。

设计原则只有三条：能用 Emacs 内建能力就不装包；第三方包必须懒加载且经 SPEC 准入；零 AI / LLM / Copilot / Agent 插件。

界面与快捷键规格、插件准入和性能要求见 `SPEC.md`；维护与性能验证流程见 `AGENTS.md`。

## 环境与依赖

| 依赖 | 必要性 | 用途 |
| --- | --- | --- |
| Emacs **29.4+** | 必需 | 内置 `eglot`/`project`/`treesit`/`so-long`/`modus` |
| git | 必需 | `diff-hl` 的差异标记、`vc` 的分支显示与 `C-x v d`、`project.el`、tree-sitter 语法安装；不在 Emacs 里做交互式 git 操作 |
| **ripgrep**（`rg`） | 必需 | 全局搜索、`xref` 引用查找；缺了会明确报错 |
| **clangd** | 用 eglot 读 C/C++ 时必需 | C/C++ 语言服务器；eglot 启动时自动查找 |
| C/C++ 编译器（gcc/g++ 或 clang） | 可选 | 安装 tree-sitter 语法时编译 parser |
| 其它语言 LSP（gopls / pylsp / rust-analyzer …） | 可选 | 按语言由 eglot 默认查找 |
| Windows Terminal（`wt`） | 可选 | `M-x my/open-terminal-here` 在项目根开外部终端；缺失时回退 PowerShell |
| tree-sitter 语法 | 可选 | 装好后执行 `M-x my/treesit-refresh-remap` 才接管 |

依赖怎么装由使用者自己决定，本仓库只声明需要什么、不规定安装流程。

## 目录结构（12 个交付文件）

```
early-init.el            启动早期：GC 拉满、清空 file-name-handler-alist、无闪烁 UI
init.el                  版本检查、custom 隔离、package + use-package、计时加载器
lisp/init-perf.el        GC 策略、>2MB 大文件降级、my/benchmark-startup、Profiler
lisp/init-base.el        UTF-8、默认目录（%USERPROFILE%）、集中备份、自动重载、平滑滚动
lisp/init-ui.el          modus-vivendi、字体、极简 mode-line、行号、dired 侧栏
lisp/init-evil.el        evil + evil-collection、jk、Windows IME、SPC Leader
lisp/init-completion.el  vertico / orderless / marginalia / consult / corfu(仅 prog-mode)
lisp/init-code.el        treesit(条件)、eglot(按需)、xref+rg、flymake、diff-hl、外部终端跳板
lisp/init-markdown.el    Markdown 阅读模式：居中边距、隐藏标记、标题缩放、大纲
README.md / SPEC.md / AGENTS.md
```

`.gitignore` 额外存在，用于把 `elpa/`、`var/`、`eln-cache/` 等运行时状态挡在仓库外。

## 第一次启动

1. 用 Start Menu 的 Emacs 或 `runemacs.exe` 启动即可；没有文件参数时首屏是 `*scratch*`，`init.el` 会自动 `package-initialize`。
2. 缺包时 `use-package :ensure t` 会从清华 MELPA 镜像安装（需要网络）。
3. 需要时手动补装：`M-x package-install RET <包名>`，但请先读 SPEC 的准入清单。

## 已知限制

- 没有顶部标签栏、没有按键提示面板：buffer 切换走 `SPC b`，键位一律见 SPEC.md §3。
- tree-sitter 语法需自行安装（需要 git 与 C/C++ 编译器）；没有语法时自动保持传统 major mode。
- 不做多光标（VS Code 的 multi-cursor 没有原生等价物）。
- 命令面板保持在 minibuffer：不引入 `posframe` / `vertico-posframe` / `mini-frame`
  （调研结论与理由见 SPEC §4.2）；代码区浮窗补全仍由 `corfu` 提供。
- 这是一份个人配置，键位和视觉按「读代码优先」调过，仅供参考。
