# AGENTS.md — 给后续维护者的仓库约束

本仓库是 `~/.emacs.d` 本体（本机经 junction 指向 `D:\Projects\emacs.d`）。任何改动都会
**立即作用于启动中的 Emacs**。修改前先读 SPEC.md 的界面规格与准入清单。

## 1. 红线

1. **零 AI 依赖**：不引入任何 AI / LLM / Copilot / Agent / 对话补全插件，包括「只是补全」
   「只是聊天」的包；不在启动路径里调用外部模型 API。
2. **文件数 ≤ 12**（9 个 elisp + 3 个 md；`.gitignore` 属仓库卫生，不计入配置）。新增功能
   必须合并进现有模块，或删掉等量文件换取空间。
3. **内置优先**：能由 Emacs 29.4+/30+/31 内建解决的（eglot、project.el、treesit、
   tab-line、so-long、dired side window、window-margins、profiler、use-package、which-key）
   绝不引入第三方包。
4. `early-init.el` 不得 `require` 任何第三方包，不得加载 `lisp/` 模块。
5. 不把 `elpa/`、`var/`、`eln-cache/`、`tree-sitter/`、`*.elc`、`*.bak-*` 纳入版本控制。

## 2. 新增第三方包的审批标准

必须同时满足，否则拒绝：

1. 能用内建能力替代的，一律不装；
2. 必须能通过 `:defer` / `:commands` / `:hook` / `:mode` / `:bind` 做到不进入启动关键路径；
3. 必须更新 `SPEC.md` 的准入清单（作用 + 加载方式 + 为什么没有内建替代）；
4. 必须给出 `M-x my/benchmark-startup` 的改动前后对比（冷启动 ms 与模块排行），
   启动回退超过 20ms 需要说明理由；
5. 不得与 evil 的 `normal`/`visual` 键位冲突（冲突时用 mode-local map 或 `SPC` 前缀）。

## 3. 修改后的验证流程（必须全过）

```powershell
# 1) 字节编译（只看 error；warning 逐条确认）
& "C:\Program Files\Emacs\emacs-31.1\bin\emacs.exe" -Q --batch -L lisp `
  -f batch-byte-compile lisp/init-perf.el lisp/init-base.el lisp/init-ui.el `
     lisp/init-evil.el lisp/init-completion.el lisp/init-code.el lisp/init-markdown.el `
     early-init.el init.el
Remove-Item lisp\*.elc,*.elc -ErrorAction SilentlyContinue   # 不提交编译产物

# 2) 无头加载 + 基准（应退出码 0 并打印模块排行）
& "C:\Program Files\Emacs\emacs-31.1\bin\emacs.exe" --batch `
  -l early-init.el -l init.el -f my/benchmark-startup

# 3) GUI 冒烟：启动 runemacs.exe，确认窗口正常后关闭
& "C:\Program Files\Emacs\emacs-31.1\bin\runemacs.exe"

# 4) 工作区干净（没有未忽略的运行时文件）
git status --porcelain
```

## 4. 加载顺序与命名

- 顺序固定：`perf → base → ui → evil → completion → code → markdown`（见 `init.el`）。
- 模块内命名统一 `my/` 前缀；全局键位只走 `my/leader-map`（`SPC` 前缀）与 `C-c m`（Markdown）。
- 全局状态目录统一用 `my/var`（`var/`），不要再往仓库根写运行时文件。
- 保持 `evil-mode-buffers` 的 workaround（evil 1.15 + Emacs 31，evil#1983）。
- 已知可忽略的编译警告：`init-evil.el` 中 3 条 `evil-delay` / `evil-define-key*` /
  `evil-normal-state` 的 "might not be defined at runtime"。它们来自 evil 的宏展开，
  运行时有 `use-package evil` 保证已加载；不要为了消警告改成 `require 'evil` 提前加载，
  那会让 `evil-want-keybinding=nil` 失效（evil-collection 会告警）。

## 5. 提交约定

- 一次改动一个意图；提交信息用祈使句，例如 `Add treesit remap guard`。
- 提交前必须跑完第 3 节四步；涉及启动路径的改动附上 `my/benchmark-startup` 前后数字。
- 不回退、不 force-push：历史里 `7c64c6a` 是上一代完整配置，保留可查。
