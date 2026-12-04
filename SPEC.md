# SPEC — 最小交互规格与插件准入清单

## 1. 定位

主场景是 **Code Review**：读代码、跳定义、查引用、看 Git 差异、全局搜索、读 Markdown；
编辑是次要场景。因此配置向「低视觉噪音、可预测的键位、按需加载」倾斜，而不是功能大而全。

## 2. 界面规格

| 元素 | 规格 |
| --- | --- |
| Frame | 无 menu-bar / tool-bar / 滚动条；启动最大化；无启动画面/提示音；首帧即深色背景 |
| 主题 | 内建 `modus-vivendi`（零下载），italic/bold 构造开启，prose 用比例字体 |
| 字体 | 等宽优先 Cascadia Code → JetBrains Mono → Consolas；CJK 回退 Microsoft YaHei |
| mode-line | 只有 6 段，顺序固定：`[EVIL状态]` 修改标记(`+`/`-`) 文件名 `行:列` `[git分支]` 主模式 |
| tab-line | `tab-line-mode` 全局开启，按窗口 buffer 列表分组，名称截断，隐藏新建/关闭按钮；排除 dired/comint/eshell |
| 行号 | `prog-mode` 开启（绝对行号）；Markdown / comint / shell / eshell / term 关闭 |
| 侧边文件树 | dired side window，左 28 列，宽度固定；点文件隐藏、详情隐藏；`SPC e` 或 `s-B` 开关；`RET` 在正文窗口打开、`h` 返回上级 |
| 底部终端 | eshell 底部 side window，高 16 行，`SPC t` 开关 |
| Markdown 阅读 | 目标正文宽 100 列、左右 `window-margins` 居中；隐藏标记；标题可缩放（0.6×–2.0×） |
| 大文件 | >2MB 自动 `so-long` 降级，关 font-lock/行号/diff-hl |
| GC | 启动期 `most-positive-fixnum`；启动后 32MB + 10% + 空闲 30s 回收 |
| 启动基准 | `M-x my/benchmark-startup`：冷启动 ms、GC 次数、模块耗时排行；支持 `--batch` |

## 3. 插件准入清单（Allowlist）

### 3.1 允许的第三方包（全部来自 MELPA，全部懒加载）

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

### 3.2 被明确拒绝的重型替代品

| 拒绝 | 理由 / 采用的原生替代 |
| --- | --- |
| `lsp-mode` / `lsp-ui` | 重、副作用多；用内建 **`eglot`**（29+） |
| `projectile` | 用内建 **`project.el`**，VC 探测 + `project-find-file` |
| `treemacs` / `neotree` / `sr-speedbar` | 用 **`dired` + `display-buffer-in-side-window`**，零插件 28 列 |
| `company` / `auto-complete` | 用 **`corfu`**（更轻，仅 prog-mode） |
| `ivy` / `helm` | 用 **`vertico` + `consult` + `marginalia` + `orderless`** |
| `dashboard` / `doom-modeline` / `nerd-icons` | 用原生 scratch + 自定义 `mode-line-format` |
| `treesit-auto` | 用条件 `major-mode-remap-alist`（语法可用才接管） |
| `evil-escape` / `key-chord` | `jk` 用 `post-self-insert-hook` 自实现，零延迟 |
| `olivetti` / `writeroom` | 用内建 **`window-margins`** 居中 |
| `multiple-cursors` | 明确不做（与 evil 冲突、维护成本高） |
| 任何 AI/LLM 插件 | **绝对红线**，见 AGENTS.md |

## 4. 文件与加载顺序

```
early-init.el
init.el → lisp/init-perf.el → lisp/init-base.el → lisp/init-ui.el
       → lisp/init-evil.el → lisp/init-completion.el → lisp/init-code.el
       → lisp/init-markdown.el
emacs-startup-hook → 恢复 handler + GC 32MB + 空闲 GC
```

依赖方向：`ui` 定义侧栏（`evil` 的 Leader 绑定它）；`completion` 定义 `my/search-project`
（`evil` 的 Leader 绑定符号，用到时才解析）；`code` 定义 `my/toggle-terminal`。
新模块只能在这条链上追加，不得让 `early-init.el` 依赖任何第三方包。

## 5. 不做的设计

- 不做按插件拆文件（每个领域一个模块，9 个 elisp 文件封顶）。
- 不引入 `straight.el`/`elpaca` 之类的包管理器（`package.el` + `use-package` 足够）。
- 不在启动时联网刷新包索引（仅缓存缺失时才刷新）。
- 不把 `elpa/`、`var/`、`eln-cache/` 纳入版本控制。
