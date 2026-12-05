# AGENTS.md

本仓库是一套 Emacs 配置（`early-init.el`、`init.el` 与 `lisp/` 模块）。当它被用作
`user-emacs-directory`（通常是 `~/.emacs.d` 或 `$XDG_CONFIG_HOME/emacs`）时，任何改动
都会**影响使用该目录的 Emacs**（重新加载或下次启动生效）。修改前先读 SPEC.md 的界面
规格与准入清单。

## 要求来源（与 SPEC.md 同步）

`SPEC.md` 是界面规格、快捷键、插件准入清单与性能要求的唯一权威来源；本文件只记录执行约束、验证流程、实测基线与排错，不重新定义要求。`README.md` 只面向使用者，写介绍、依赖提示与已知限制，不写快捷键表和性能基线。

修改 `SPEC.md` 后必须同步核对本文件：

- 准入清单 → §2「新增第三方包的审批标准」
- 快捷键规格 → §4「加载顺序与命名」中的键位约束
- 性能要求 → §5「性能验证与排错」的目标、基线与测量口径

提交涉及 `SPEC.md` 的改动时，本文件对应段落未同步视为未完成。

## 1. 红线

1. **零 AI 依赖**：不引入任何 AI / LLM / Copilot / Agent / 对话补全插件，包括「只是补全」
   「只是聊天」的包；不在启动路径里调用外部模型 API。
2. **非必要不增加文件和目录**新增功能必须优先评审是否可合并进现有模块，或删掉等量文件换取空间。
3. **内置优先**：能由 Emacs 29.4+/30+/31 内建解决的（eglot、project.el、treesit、so-long、dired side window、window-margins、profiler、use-package）绝不引入第三方包。
4. `early-init.el` 不得 `require` 任何第三方包，不得加载 `lisp/` 模块。
5. 不把 `elpa/`、`var/`、`eln-cache/`、`tree-sitter/`、`*.elc`、`*.bak-*` 纳入版本控制。

## 2. 新增第三方包的审批标准

必须同时满足，否则拒绝：

1. 能用内建能力替代的，一律不装；
2. 必须能通过 `:defer` / `:commands` / `:hook` / `:mode` / `:bind` 做到不进入启动关键路径；
3. 必须更新 `SPEC.md` 的准入清单（作用 + 加载方式 + 为什么没有内建替代），并注明对应条款；
4. 必须给出 `M-x my/benchmark-startup` 的改动前后对比（冷启动 ms 与模块排行），
   是否可接受按 `SPEC.md` 的性能要求判断（阈值不在本文件重复）；
5. 不得与 evil 的 `normal`/`visual` 键位冲突（冲突时用 mode-local map 或 `SPC` 前缀）。

## 3. 修改后的验证流程（必须全过）

命令中的 `emacs` 指实际使用的 Emacs 可执行文件；先确认 `emacs --version` 为 29.4+，
不可用时替换为本机安装路径。

```text
# 1) 字节编译（只看 error；warning 逐条确认）
#    -Q 下 package-activated-list 为空，第三方宏不在 load-path，会误报大量
#    "not known to be defined"；先 package-activate-all 再编译才有意义。
emacs --batch --eval "(package-activate-all)" -f batch-byte-compile lisp/init-perf.el lisp/init-base.el lisp/init-ui.el lisp/init-evil.el lisp/init-completion.el lisp/init-code.el lisp/init-markdown.el early-init.el init.el
# 若 package-user-dir 不是默认的 ~/.emacs.d/elpa，改用
#   emacs --batch -l early-init.el -l init.el -f batch-byte-compile ...
# （会额外出现 init.el 的 2 条 free variable 警告，同属可忽略）
# 删除本次生成的 lisp/*.elc 与根目录 *.elc，不提交编译产物

# 2) 无头加载 + 基准（应退出码 0 并打印模块排行）
emacs --batch -l early-init.el -l init.el -f my/benchmark-startup

# 3) GUI 冒烟：启动图形界面 Emacs（Windows 用 `runemacs`，其他平台用 `emacs`），
#    确认窗口正常后关闭

# 4) 工作区干净（没有未忽略的运行时文件）
git status --porcelain
```

## 4. 加载顺序与命名

- 顺序固定：`perf → base → ui → evil → completion → code → markdown`（见 `init.el`）。
- 模块内命名统一 `my/` 前缀；全局键位只走 `my/leader-map`（`SPC` 前缀）与 `C-c m`（Markdown）。
- Leader 只放两类键：内建没有等价能力，或明显比内建更快（判据与四个键见 `SPEC.md` §3.1）。
  加键前先问「原生为什么不够」，答案写进 SPEC §3；没有这条理由就不加，别按别的编辑器的
  对照表铺键位。原生键位清单见 SPEC §3.2，不要重复绑定。
- 全局状态目录统一用 `my/var`（`var/`），不要再往仓库根写运行时文件。
- 保持 `evil-mode-buffers` 的 workaround（evil 1.15 + Emacs 31，evil#1983）。
- 已知可忽略的编译警告：`init-evil.el` 中 3 条 `evil-delay` / `evil-define-key*` / `evil-normal-state` 的 "might not be defined at runtime"。它们来自 evil 的宏展开，运行时有 `use-package evil` 保证已加载；不要为了消警告改成 `require 'evil` 提前加载，那会让 `evil-want-keybinding=nil` 失效（evil-collection 会告警）。

## 5. 性能验证与排错

要求来源：`SPEC.md` 的性能要求。本节只记录怎么测、本机基线、出了问题怎么查；SPEC 变更时必须同步本节。

### 5.1 目标

满足 `SPEC.md` 的性能要求：冷启动不超预算、新包不进启动关键路径、正常交互无可感知卡顿。阈值以 SPEC 为准，本节不重复数字。

### 5.2 测量过程

1. 同一台机器、同一 Emacs、空闲状态下，改动前后各跑 3 次：
   `emacs --batch -l early-init.el -l init.el -f my/benchmark-startup`
   记录 `cold start`、`GC` 与模块排行，取中位数/区间（Windows 磁盘与杀软会让单次波动可达 ±100ms）。
2. GUI 内 `M-x my/benchmark-startup` 看同一份数据，并确认首帧显示后无白屏/闪烁。
3. 改动涉及 `early-init.el`、`init.el`、任何 `:init`/`:config`/hook/`package-activate-all` 时必须重测；纯文档改动不跑。
4. 提交说明写「改前 → 改后」冷启动 ms 与模块 Top 3。

### 5.3 本机基线（2026-12-05 实测，Windows + Emacs 31.1）

| 指标 | 数值 |
| --- | --- |
| batch 冷启动（`-l early-init.el -l init.el` 到 benchmark） | 449–454 ms（中位数 450；独立进程间仍可能 ±100 ms 波动） |
| GUI 冷启动 | `emacs-init-time` 0.61–0.70 s（3 次 GUI 冒烟）。与旧记录的 0.54 s 不同源，要比较得同机 A/B |
| 模块排行 | evil ≈ 0.20–0.22 s、ui ≈ 0.12–0.13 s、completion ≈ 0.015–0.02 s、code ≈ 0.012–0.014 s、其余 ≤ 0.01 s |
| 字节编译 | 0 error；3 条已知 evil 宏展开 warning（见 §4） |

基线是参考，不是准入标准；换机、升级 Emacs 或改动启动路径后重测并更新本表，同时确认 `SPEC.md` 的性能要求仍然成立。
绝对值随机器负载漂移：同一天收尾阶段复测得到 630–667 ms，而空载 `emacs -Q --batch` 也从约 100 ms 升到 165–209 ms，evil/ui 按比例同步上涨——这属于整机变慢，不是配置回退。所以判断改动好坏看「同一段时间内前后各 3 次」的相对差，不要跨时段比绝对值。

2026-12-05 简化序列（同机同日、每步跑 3 次取中位数；沙箱内 batch 口径）：

| 提交 | 冷启动 | ui 模块 |
| --- | --- | --- |
| 基线（`4cd1af7`） | 524 ms | 151–157 ms |
| 键位 31 → 4（`6852118`） | 529 ms（噪声范围内） | 153–161 ms |
| 删 which-key / tab-line / 首页（`ba40c3f`） | 498 ms | 126–138 ms |
| 删 magit 链与终端配置 | 450 ms | 118–135 ms |

更早记录的 346–354 ms / 618–691 ms 来自不同的沙箱与磁盘状态，已被上表取代；换机或改启动路径后按 5.2 重测。

### 5.4 排查

1. 运行时卡顿：`M-x my/profiler-toggle` 开始采样 → 复现 → 再执行一次；报告写到 `var/profiler-<时间>-cpu.txt` / `-mem.txt`，`*cpu-profile*` 里可 TAB 展开。`var/` 不提交。
2. 启动变慢：先看模块排行，再查 `early-init.el` / `init.el` 是否新增同步工作；对照 5.3；确认新包没有误用 `:init`/`:config` 或启动 hook。
3. batch 正常但 GUI 慢：查字体探测（`my/apply-fonts`）、主题加载与首帧 hide/reveal，用 `emacs-init-time` 对照。
4. 大文件/长行卡顿：确认 >2MB 已走 `so-long`，font-lock/行号/diff-hl 已关；否则查 `my/large-file-guard`。
5. LSP/补全卡顿：eglot 按需启动，`M-x eglot-shutdown` 排除 server；corfu 只在 `prog-mode`。

## 6. 提交约定

- 一次改动一个意图；提交信息用祈使句，例如 `Add treesit remap guard`。
- 提交前必须跑完第 3 节四步；涉及启动路径的改动附上 `my/benchmark-startup` 前后数字。
- 涉及 `SPEC.md` 的改动，先按「要求来源」同步本文件对应段落。
- 不回退、不 force-push：历史里 `7c64c6a` 是上一代完整配置，保留可查。

## Agent skills

### Issue tracker

Issues live in this repo's GitHub Issues (`Coh1e/emacs.d`), driven by the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Five canonical roles map 1:1 to `needs-triage` / `needs-info` / `ready-for-agent` / `ready-for-human` / `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` at the repo root, decisions in `docs/adr/`. See `docs/agents/domain.md`.
