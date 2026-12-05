# SPEC

## 1. 定位

主场景是 **Code Review**：读代码、跳定义、查引用、看 Git 差异、全局搜索、读 Markdown；
编辑是次要场景。因此配置向「低视觉噪音、可预测的键位、按需加载」倾斜，而不是功能大而全。

## 2. 界面规格

| 元素 | 规格 |
| --- | --- |
| Frame | 无 menu-bar / tool-bar / 滚动条；启动最大化；无启动画面/提示音；首帧建窗后先隐藏，主题与字体就绪再显示（无白窗闪烁） |
| 启动目录 | 无参数启动时 `default-directory` 为 `%USERPROFILE%`（`~`）：`find-file`、`dired`、启动首页与「没有项目也没有当前文件」时的侧栏都从主目录开始；带文件参数启动时文件缓冲区仍用文件自己的目录 |
| 主题 | 内建 `modus-vivendi`（零下载），italic/bold 构造开启，prose 用比例字体 |
| 字体 | 等宽优先 Cascadia Code → JetBrains Mono → Consolas；CJK 回退 Microsoft YaHei |
| mode-line | 只有 6 段，顺序固定：`[EVIL状态]` 修改标记(`+`/`-`) 文件名 `行:列` `[git分支]` 主模式 |
| tab-line | `tab-line-mode` 全局开启，按窗口 buffer 列表分组，名称截断，隐藏新建/关闭按钮；排除 dired/comint/eshell |
| 行号 | `prog-mode` 开启（绝对行号）；Markdown / comint / shell / eshell / term 关闭 |
| 侧边文件树 | dired side window，左 28 列，宽度固定；点文件隐藏、详情隐藏；`SPC e` 或 `s-B` 开关；`RET` 在正文窗口打开、`h` 返回上级 |
| 底部终端 | eshell 底部 side window，高 16 行，`SPC t` 开关 |
| 启动首页 | 无文件/目录参数启动时，首帧显示的就是 `*dashboard*`：启动耗时、GC 次数、模块耗时 Top2，最近文件（recentf，最多 8 条）、最近目录（最多 6 条，主目录固定第一行）；只读，`RET` 打开、`TAB`/`n`/`p` 移动、`g` 刷新、`q` 退出；由内建 `button` + `recentf` 实现，零第三方包 |
| 命令面板 / 按键提示 | `M-x` + vertico 纵向列表 + marginalia 注解；前缀键空闲 0.6s 后 which-key 在底部 side window（slot 1，避开 eshell）显示后续键位；不做 posframe 悬浮面板 |
| Markdown 阅读 | 目标正文宽 100 列、左右 `window-margins` 居中；隐藏标记；标题可缩放（0.6×–2.0×） |
| 大文件 | >2MB 自动 `so-long` 降级，关 font-lock/行号/diff-hl |
| GC | 启动期 `most-positive-fixnum`；启动后 32MB + 10% + 空闲 30s 回收 |
| 启动基准 | `M-x my/benchmark-startup`：冷启动 ms、GC 次数、模块耗时排行；支持 `--batch` |

## 3. 快捷键规格

| 想做的事 | VS Code | 本配置 | Vim/Evil 原生 |
| --- | --- | --- | --- |
| 命令面板 | `Ctrl+Shift+P` | `SPC SPC`（M-x + vertico + which-key 面板） | `:` |
| 回到启动首页 | — | `SPC h`（`M-x my/dashboard-show`） | — |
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

补充键位：`C-<tab>` / `C-S-<tab>` 切换标签页；`M-g i` 当前文件符号（`consult-imenu`）；
`SPC p` 切换项目、`SPC .` 最近文件；`SPC d n` / `SPC d p` 下一个/上一个差异块、
`SPC d s` 暂存差异块；`C-c m 0` 复位 Markdown 标题缩放。`s-B` 只在 GUI 生效，
终端用 `SPC e`。

约束：全局键位只通过 `my/leader-map`（`SPC` 前缀）与 `C-c m` 暴露；`]c` / `[c` 是
`prog-mode-map` 的局部键。新增全局键必须先写入本节。

## 4. 插件准入清单（Allowlist）

### 4.1 允许的第三方包（全部来自 MELPA，全部懒加载）

| 包 | 作用 | 加载方式 |
| --- | --- | --- |
| `evil` | Vim 模态 | 启动（核心交互） |
| `evil-collection` | dired/magit/xref/flymake 等键位统一 | 启动（紧随 evil） |
| `vertico` | minibuffer 纵向补全 | 启动（核心交互，很轻） |
| `orderless` | 顺序无关匹配 | 启动（core：必须早于首次补全） |
| `marginalia` | minibuffer 注解 | 启动（core） |
| `consult` | buffer/搜索/行号/大纲/最近文件 | `:defer t`（命令 autoload） |
| `corfu` | 代码区弹窗补全 | `:hook (prog-mode . corfu-mode)` |
| `diff-hl` | 边缘变更标记 | `:hook (prog-mode . diff-hl-mode)` |
| `magit` | 深度 Git Review | `:commands` |
| `markdown-mode` | Markdown | `:mode "\\.md\\'"` |
| `which-key` | Leader 菜单提示 | 内建（30+）；29 上由 `:ensure t` 装同一包 |

### 4.2 被明确拒绝的重型替代品

| 拒绝 | 理由 / 采用的原生替代 |
| --- | --- |
| `lsp-mode` / `lsp-ui` | 重、副作用多；用内建 **`eglot`**（29+） |
| `projectile` | 用内建 **`project.el`**，VC 探测 + `project-find-file` |
| `treemacs` / `neotree` / `sr-speedbar` | 用 **`dired` + `display-buffer-in-side-window`**，零插件 28 列 |
| `company` / `auto-complete` | 用 **`corfu`**（更轻，仅 prog-mode） |
| `ivy` / `helm` | 用 **`vertico` + `consult` + `marginalia` + `orderless`** |
| `dashboard` / `doom-modeline` / `nerd-icons` | 不装包：启动首页由 `init-ui.el` 用内建 `button` + `recentf` 实现（见 §2），mode-line 用自定义 `mode-line-format` |
| `treesit-auto` | 用条件 `major-mode-remap-alist`（语法可用才接管） |
| `evil-escape` / `key-chord` | `jk` 用 `post-self-insert-hook` 自实现，零延迟 |
| `olivetti` / `writeroom` | 用内建 **`window-margins`** 居中 |
| `multiple-cursors` | 明确不做（与 evil 冲突、维护成本高） |
| `posframe` / `vertico-posframe` / `ivy-posframe` | 只是把补全列表塞进 child frame；焦点/闪烁依赖窗口管理器（见 Emacs 手册 Child Frame Peculiarities），Windows 风险更高；内建 `display-buffer-in-child-frame` 已能显示浮动 buffer，`M-x` + vertico + which-key 已够用 |
| `mini-frame` | advice 包住 `read-from-minibuffer` 搬输入框，与现有 minibuffer/补全/evil 全局交互的冲突风险最大；阅读场景收益小 |
| 任何 AI/LLM 插件 | **绝对红线**，见 AGENTS.md |

## 5. 文件与加载顺序

```
early-init.el
init.el → lisp/init-perf.el → lisp/init-base.el → lisp/init-ui.el
       → lisp/init-evil.el → lisp/init-completion.el → lisp/init-code.el
       → lisp/init-markdown.el
emacs-startup-hook → 启动首页（深度 -100，先于显示首帧）
                   → 恢复 handler + GC 32MB + 空闲 GC
```

依赖方向：`ui` 定义侧栏和启动首页（`evil` 的 Leader 绑定它们）；首页的 `f` 反过来
调用 `evil` 模块的 `my/find-file`，同样是按键时才解析；`completion` 定义
`my/search-project`（`evil` 的 Leader 绑定符号，用到时才解析）；`code` 定义
`my/toggle-terminal`。新模块只能在这条链上追加，不得让 `early-init.el` 依赖任何第三方包。

## 6. 性能要求

以 `M-x my/benchmark-startup` 的口径为准（冷启动 ms、GC 次数、模块耗时排行）。

| 项 | 要求 |
| --- | --- |
| 冷启动 | 相对改动前回退 ≤ 20ms；超限必须在提交说明中给出原因与取舍 |
| 启动路径 | 新第三方包必须懒加载（`:defer` / `:commands` / `:hook` / `:mode`）；`early-init.el` 不加载第三方包或 `lisp/` 模块 |
| 启动期网络 | 正常启动不联网刷新包索引；仅缺包时由 `my/ensure-package` 按需安装 |
| 模块耗时 | 除 `evil`（核心交互）与 `ui`（视觉）外，单模块 ≤ 30ms |
| 启动首页 | 首次生成（加载 `recentf` + 渲染）≤ 20ms，且计入「冷启动回退」预算 |
| 交互响应 | 编辑、搜索、跳转无可感知卡顿；卡顿用 `M-x my/profiler-toggle` 留证 |
| 字节编译 | 0 error；已知 warning 以 AGENTS.md 为准 |

GC、大文件降级与启动基准入口的规格见 §2；实测流程、本机基线与排错见 `AGENTS.md`。

## 7. 设计上明确不做的

- 不做按插件拆文件（每个领域一个模块）。
- 不为启动首页新增文件或依赖：首页属于 `ui` 模块，只用内建 `button` + `recentf`。
- 不引入 `straight.el`/`elpaca` 之类的包管理器（`package.el` + `use-package` 足够）。
- 不在启动时联网刷新包索引（仅缓存缺失时才刷新）。
- 不把 `elpa/`、`var/`、`eln-cache/` 纳入版本控制。
