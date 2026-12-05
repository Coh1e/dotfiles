# AGENTS.md

本仓库就是 `~/.emacs.d`（`%USERPROFILE%\.emacs.d` 通过目录联接指向这里），任何改动都会
影响使用该目录的 Emacs。`SPEC.md` 是界面、键位、准入与性能的唯一权威来源；本文件只写
执行约束、验证流程、本机基线与排错，不重复规格。

## 1. 红线

1. **零 AI 依赖**：不引入任何 AI / LLM / Copilot / Agent 插件，不在启动路径里调用外部模型 API。
2. **单文件**：配置就是 `init.el`。新增文件前先用「可删性」判据过关并写进 SPEC；不建
   `early-init.el`，不拆模块。
3. **内置优先**：内建能做的绝不装包；唯一第三方包是 `evil`（见 SPEC §4）。
4. 不把 `elpa/`、`var/`、`eln-cache/`、`tree-sitter/`、`*.elc` 纳入版本控制。

## 2. 新增第三方包的审批标准

必须同时满足：

1. SPEC §4 的「为什么没有内建替代」写得出来；
2. 能懒加载（`:defer` / `:hook` / `:commands` / `:bind`），`evil` 除外；
3. 给出同机、同口径、前后各 3 次的冷启动对比；
4. 不与 evil 的 `normal`/`visual` 键位冲突；冲突改 mode-local map，不加全局前缀。

## 3. 改完必须跑

先确认 `emacs --version` 为 29.4+。下面的路径是本机实测值：

```powershell
$emacs = "$env:USERPROFILE\scoop\shims\emacs.exe"

# 1) 无头加载：退出码 0，且没有 warning
& $emacs --batch -l init.el

# 2) 冷启动：前后各 3 次，取中位数，写进提交说明
1..3 | ForEach-Object { & $emacs --batch -l init.el --eval '(princ (emacs-init-time))' }

# 3) GUI 冒烟：runemacs 启动，确认无菜单栏、无白边、主题正确、中文不歪后关闭

# 4) 工作区干净（运行时文件都被 .gitignore 挡住）
git status --porcelain
```

## 4. 结构约定

- 只有 `init.el`：不建模块、不建 `early-init.el`、不建 Leader、不自写 `mode-line-format`。
- 自定义函数统一 `my/` 前缀：`my/elpa-dir`（找 elpa 目录）、`my/rg`（唯一搜索入口）。
- 外部命令依赖 PATH 上的 `rg`；从 Start Menu 启动的 Emacs 继承用户 PATH（含 scoop shims），
  在精简过 PATH 的 shell 里跑 batch 校验时要手动把 `~/scoop/shims` 加进去。
- 运行时状态落在仓库内的 `custom.el` 与 `var/`，两者都已 gitignore。

## 5. 性能

要求见 SPEC §5。本节只记录怎么测与本机基线。

### 5.1 测量

1. 同一台机器、同一 Emacs、空闲时，改动前后各跑 3 次
   `emacs --batch -l init.el --eval '(princ (emacs-init-time))'`，取中位数。
2. GUI 内看 `*Messages*` 里 `emacs-startup-hook` 打印的那行 `init: …`。
3. 改了启动路径（任何顶层 `setq`、`load`、`require`）必须重测；纯文档改动不跑。
4. 提交说明写「改前 → 改后」的中位数。

### 5.2 本机基线

2026-12-06 实测：Windows + Emacs 31.1（scoop），Day 1–4 全部落地后。

| 指标 | 数值 |
| --- | --- |
| GUI `emacs-init-time` | 0.71–0.74 s（3 次：0.737 / 0.713 / 0.727） |
| 其中 `modus-vivendi` | ≈ 0.26 s |
| 其中 `evil` | ≈ 0.13 s |
| 其中字体（Consolas + YaHei） | ≈ 0.02 s |
| 同窗口 `emacs -Q` | 0.19–0.21 s |
| batch `--batch -l init.el` | init 6.8–11.3 ms；整进程 528–553 ms（含约 230 ms 的进程启动） |

主题是唯一的大头，而且必须留在启动路径上（挪到首帧之后会先亮后暗）。想省这 0.26 s 只有
两条路：换内建轻主题（`wombat` 约 0.02 s），或接受首帧闪烁。

`init.el` 故意不在启动时加载 `package.el`：只 `(require 'package)` 就要 0.21 s，再激活
elpa 里的 autoloads 又约 0.2 s。evil 直接从 `elpa/evil-*/` 挂到 `load-path`，只有缺包那
一次才走 `package-install`。

旧配置（tag `pre-minimal`）的 GUI 记录是 0.61–0.70 s，所以现在大致持平：配置小了十倍，
但 theme 与 evil 两项本来就在旧配置里。判断改动好坏只看同一段时间内的前后相对差，
不要跨时段比较绝对值——本机实测波动可达 ±0.2 s。

### 5.3 排查

1. 卡顿：`M-x profiler-start` → 复现 → `M-x profiler-stop`，看 `*cpu-profile*`。
2. 启动变慢：先看 `init.el` 顶层有没有新增同步工作，再对照 5.2。
3. GUI 白屏或闪烁：检查主题是否在首帧前加载完；`init.el` 里 `load-theme` 必须在设置 face 之前。
4. 中文变方块：检查 `Consolas` 与 `Microsoft YaHei` 是否都在机器上。

## 6. 提交约定

- 一次改动一个意图；提交信息用祈使句，例如 `Add evil on day 2`。
- 提交前跑完 §3 四步；涉及启动路径的改动附上前后冷启动数字。
- 不回退、不 force-push；`pre-minimal` tag 指向这次重写之前的完整配置。
