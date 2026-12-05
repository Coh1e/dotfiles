# SPEC

## 1. 定位

主场景是 **Code Review**：读代码、跳定义、查引用、看未提交差异（`diff-hl` + `vc-diff`）、
全局搜索、读 Markdown；PR 级 review 在 GitHub 上做。编辑是次要场景。因此配置向
「低视觉噪音、可预测的键位、按需加载」倾斜，而不是功能大而全。

## 2. 界面规格

| 元素 | 规格 |
| --- | --- |
| Frame | 无 menu-bar / tool-bar / 滚动条；启动最大化；无启动画面/提示音；首帧建窗后先隐藏，主题与字体就绪再显示（无白窗闪烁） |
| 启动目录 | 无参数启动时 `default-directory` 为 `%USERPROFILE%`（`~`）：`find-file`、`dired` 与「没有项目也没有当前文件」时的侧栏都从主目录开始；带文件参数启动时文件缓冲区仍用文件自己的目录 |
| 起始缓冲 | 无文件/目录参数启动时显示内建 `*scratch*`；不建自有首页，最近文件走 `M-x consult-recent-file` |
| 主题 | 内建 `modus-vivendi`（零下载），italic/bold 构造开启，prose 用比例字体 |
| 字体 | 等宽优先 Cascadia Code → JetBrains Mono → Consolas；CJK 回退 Microsoft YaHei |
| mode-line | 只有 6 段，顺序固定：`[EVIL状态]` 修改标记(`+`/`-`) 文件名 `行:列` `[git分支]` 主模式 |
| 行号 | `prog-mode` 开启（绝对行号）；Markdown / comint / shell / eshell / term 关闭 |
| 侧边文件树 | dired side window，左 28 列，宽度固定；点文件隐藏、详情隐藏；`SPC e` 开关；`RET` 在正文窗口打开、`h` 返回上级 |
| 终端 | 不给 eshell 加配置或键位：需要时 `M-x eshell` 用原生态；不占 side window，也不绑 `SPC t`。外部终端用 `M-x my/open-terminal-here`（不绑键） |
| 命令输出 | `M-&`（异步）的输出进底部 side window（高 12 行）；当前 Emacs 有内建 `shell-command-mode` 时 `q` 关闭。`M-!` 保持内建行为 |
| 命令面板 | `M-x` + vertico 纵向列表 + marginalia 注解；不装 which-key，不做底部/悬浮按键提示面板 |
| Markdown 阅读 | 目标正文宽 100 列、左右 `window-margins` 居中；隐藏标记；标题可缩放（0.6×–2.0×） |
| 大文件 | >2MB 自动 `so-long` 降级，关 font-lock/行号/diff-hl |
| GC | 启动期 `most-positive-fixnum`；启动后 32MB + 10% + 空闲 30s 回收 |
| 启动基准 | `M-x my/benchmark-startup`：冷启动 ms、GC 次数、模块耗时排行；支持 `--batch` |

## 3. 快捷键规格

准入规则：Leader（`SPC`）只放两类键——**内建没有等价能力**，或**明显比内建更快**。
其余一律用内建键位、evil 原生键或 `M-x`。新增键必须先在本节登记，并写清「为什么原生
不够」；没有这条理由的键不加。

### 3.1 Leader（4 个）

| 键 | 做什么 | 为什么不是原生 |
| --- | --- | --- |
| `SPC SPC` | `M-x`（vertico + marginalia） | 1 键换 3 键，且是唯一的发现入口 |
| `SPC s` | 项目内 ripgrep（`my/search-project`） | `C-x p g` 无实时预览；缺 rg 时明确报错 |
| `SPC b` | `consult-buffer` | `C-x b` 无预览与注解 |
| `SPC e` | 开关左侧文件树 | 侧栏是这套配置自造的能力，原生没有 |

### 3.2 原生键位（不重复绑定）

| 想做的事 | 键 | 来源 |
| --- | --- | --- |
| 跳到定义 | `gd` | evil `evil-goto-definition`，xref 优先 |
| 查找引用 | `M-?` | `xref-find-references` |
| 符号 / 大纲 | `M-g i` | `imenu` 槽位，命令为 `consult-imenu` |
| 跳行 | `:N` | evil-ex |
| 保存 / 关闭 | `:w` / `:q` / `:bd` | evil-ex |
| 找文件 | `C-x p f`（项目内）/ `C-x C-f` | project.el |
| 切换项目 | `C-x p p` | project.el |
| 最近文件 | `M-x consult-recent-file` | 无默认键，走 M-x |
| 编译 / 错误跳转 | `C-x p c`，然后 `M-g n` / `M-g p` | project.el + `next-error` |
| 一次性命令 | `M-&`（异步）/ `M-!` | 内建 |
| 注释 | `M-;` | `comment-dwim` |
| 代码动作 / 重命名 / 诊断 | `M-x eglot-code-actions` 等 | eglot 按需加载，命令走 M-x |

### 3.3 模式局部键（不占全局）

- Markdown：`C-c m t` 阅读/源码、`C-c m o` 大纲、`C-c m +` / `-` / `0` 标题缩放。
- 差异块：`]c` / `[c`（`prog-mode-map`，普通态）。

### 3.4 已移除的键位与落点

原始 31 个 Leader 绑定被砍到 4 个。下表是「沉淀账」：每条都能落到一个仍存在的键或命令上，
要加回来时先读这一列，别重复造。

| 移除 | 落到哪 |
| --- | --- |
| `SPC f` 找文件 | `C-x p f`（项目内）/ `C-x C-f` |
| `SPC j` 跳定义 | `gd` |
| `SPC r` 查引用 | `M-?` |
| `SPC o` 大纲 | `M-g i` |
| `SPC l` 跳行 | `:N` |
| `SPC w` 保存 | `:w` |
| `SPC k` 关缓冲区 | `:q` / `:bd` |
| `SPC p` 切项目 | `C-x p p` |
| `SPC .` 最近文件 | `M-x consult-recent-file` |
| `SPC g` Git 面板 | 不在 Emacs 里管 git（见 §7），PR review 在 GitHub |
| `SPC h` 首页 | 首页已取消，首屏是 `*scratch*` |
| `SPC t` 终端 | 外部终端；一次性命令用 `M-&`，`M-x eshell` 仍可用但零配置 |
| `SPC c *` 代码/LSP | `M-x eglot-code-actions` 等；注释用 `M-;` |
| `SPC d *` 差异块 | `]c` / `[c`；预览/回滚用 `M-x diff-hl-*` |
| `s-B` 文件树 | `SPC e` |
| `C-<tab>` / `C-S-<tab>` | 标签栏已取消，切 buffer 用 `SPC b` |

## 4. 插件准入清单（Allowlist）

### 4.1 允许的第三方包（全部来自 MELPA，全部懒加载）

| 包 | 作用 | 加载方式 |
| --- | --- | --- |
| `evil` | Vim 模态 | 启动（核心交互） |
| `evil-collection` | dired/xref/flymake 等键位统一 | 启动（紧随 evil） |
| `vertico` | minibuffer 纵向补全 | 启动（核心交互，很轻） |
| `orderless` | 顺序无关匹配 | 启动（core：必须早于首次补全） |
| `marginalia` | minibuffer 注解 | 启动（core） |
| `consult` | buffer/搜索/行号/大纲/最近文件 | `:defer t`（命令 autoload） |
| `corfu` | 代码区弹窗补全 | `:hook (prog-mode . corfu-mode)` |
| `diff-hl` | 边缘变更标记 | `:hook (prog-mode . diff-hl-mode)` |
| `markdown-mode` | Markdown | `:mode "\\.md\\'"` |

### 4.2 被明确拒绝的重型替代品

| 拒绝 | 理由 / 采用的原生替代 |
| --- | --- |
| `lsp-mode` / `lsp-ui` | 重、副作用多；用内建 **`eglot`**（29+） |
| `projectile` | 用内建 **`project.el`**，VC 探测 + `project-find-file` |
| `treemacs` / `neotree` / `sr-speedbar` | 用 **`dired` + `display-buffer-in-side-window`**，零插件 28 列 |
| `company` / `auto-complete` | 用 **`corfu`**（更轻，仅 prog-mode） |
| `ivy` / `helm` | 用 **`vertico` + `consult` + `marginalia` + `orderless`** |
| `dashboard` / `doom-modeline` / `nerd-icons` | 不装包：也不自建首页，首屏用内建 `*scratch*`（见 §2）；mode-line 用自定义 `mode-line-format` |
| `which-key` | 不装也不用：Leader 只剩 4 个键（§3.1），不需要按键提示面板；查键位用 `M-x` / `C-h` |
| `treesit-auto` | 用条件 `major-mode-remap-alist`（语法可用才接管） |
| `evil-escape` / `key-chord` | `jk` 用 `post-self-insert-hook` 自实现，零延迟 |
| `olivetti` / `writeroom` | 用内建 **`window-margins`** 居中 |
| `multiple-cursors` | 明确不做（与 evil 冲突、维护成本高） |
| `posframe` / `vertico-posframe` / `ivy-posframe` | 只是把补全列表塞进 child frame；焦点/闪烁依赖窗口管理器（见 Emacs 手册 Child Frame Peculiarities），Windows 风险更高；内建 `display-buffer-in-child-frame` 已能显示浮动 buffer，`M-x` + vertico 已够用，不需要悬浮面板 |
| `mini-frame` | advice 包住 `read-from-minibuffer` 搬输入框，与现有 minibuffer/补全/evil 全局交互的冲突风险最大；阅读场景收益小 |
| 任何 AI/LLM 插件 | **绝对红线**，见 AGENTS.md |

## 5. 文件与加载顺序

```
early-init.el
init.el → lisp/init-perf.el → lisp/init-base.el → lisp/init-ui.el
       → lisp/init-evil.el → lisp/init-completion.el → lisp/init-code.el
       → lisp/init-markdown.el
emacs-startup-hook → 恢复 handler + GC 32MB + 空闲 GC
                   → 显示首帧（首屏是内建 *scratch*）
```

依赖方向：`ui` 定义侧栏 `my/sidebar-toggle`（`evil` 的 Leader 绑定该符号，用到时才解析）；
`completion` 定义 `my/search-project`，同理只绑符号；`code` 定义 `my/open-terminal-here`，
只从 `M-x` 进、不占键位。新模块只能在这条链上追加，不得让 `early-init.el` 依赖任何第三方包。

## 6. 性能要求

以 `M-x my/benchmark-startup` 的口径为准（冷启动 ms、GC 次数、模块耗时排行）。

| 项 | 要求 |
| --- | --- |
| 冷启动 | 相对改动前回退 ≤ 20ms；超限必须在提交说明中给出原因与取舍 |
| 启动路径 | 新第三方包必须懒加载（`:defer` / `:commands` / `:hook` / `:mode`）；`early-init.el` 不加载第三方包或 `lisp/` 模块 |
| 启动期网络 | 正常启动不联网刷新包索引；仅缺包时由 `my/ensure-package` 按需安装 |
| 模块耗时 | 除 `evil`（核心交互）与 `ui`（视觉）外，单模块 ≤ 30ms |
| 交互响应 | 编辑、搜索、跳转无可感知卡顿；卡顿用 `M-x my/profiler-toggle` 留证 |
| 字节编译 | 0 error；已知 warning 以 AGENTS.md 为准 |

GC、大文件降级与启动基准入口的规格见 §2；实测流程、本机基线与排错见 `AGENTS.md`。

## 7. 设计上明确不做的

- 不做按插件拆文件（每个领域一个模块）。
- 不在 Emacs 里管 git：不装 `magit`；本地未提交差异靠 `diff-hl` 与 `C-x v d`，PR 级 review 在 GitHub。
- 不做启动首页/仪表盘，也不装 `dashboard` 类包：首屏用内建 `*scratch*`。
- 不引入 `straight.el`/`elpaca` 之类的包管理器（`package.el` + `use-package` 足够）。
- 不在启动时联网刷新包索引（仅缓存缺失时才刷新）。
- 不把 `elpa/`、`var/`、`eln-cache/` 纳入版本控制。
