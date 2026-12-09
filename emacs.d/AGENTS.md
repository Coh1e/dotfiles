# AGENTS.md

本仓库就是 `~/.emacs.d`，任何改动都会影响使用它的 Emacs。`SPEC.md` 是界面、键位、准入与
结构的唯一权威；本文件只写怎么安全地改，不重复规则。

## 1. 改完必须跑

```powershell
$emacs = "emacs"   # PATH 上找不到时换成绝对路径

# 1) 无头加载：退出码 0，且没有 warning
& $emacs --batch -l early-init.el -l init.el

# 2) 冷启动：改动前后各 3 次，取中位数，写进提交说明
1..3 | ForEach-Object { & $emacs --batch -l early-init.el -l init.el --eval '(princ (emacs-init-time))' }

# 3) GUI 冒烟：runemacs 启动，确认无菜单栏、无白边、首帧不白闪、主题正确、中文不歪后关闭

# 4) 工作区干净（运行时文件都被 .gitignore 挡住）
git status --porcelain
```

纯文档改动跳过 1–3。改了启动路径（任何顶层 `setq`、`load`、`require`）必须重测。

## 2. 结构约定

- frame 可见性只允许出现在两处：`early-init.el` 的 `visibility . nil`，和 `init.el` 末尾
  `my/reveal-frame` 挂到 `window-setup-hook`。Windows 会先给新窗口刷一帧白底，所以只能先不显示。
- 自定义函数统一 `my/` 前缀：`my/elpa-dir`（找 elpa 目录）、`my/rg`（唯一搜索入口）。
- 外部命令依赖 PATH 上的 `rg`。从图形界面启动的 Emacs 继承用户 PATH；在精简过 PATH 的 shell
  里跑 batch 校验时，先补上装 `rg` 的目录。
- 运行时状态（`custom.el`、`var/`、`elpa/`、`*.elc`）由 `.gitignore` 挡住，不要提交。

## 3. 排错

- **首帧白闪**：先查 §2 那两处是否都在。Windows 会先给新窗口刷一帧白底，只设背景色没用。
- **中文变方块**：确认 `Consolas` 与 `Microsoft YaHei` 都在机器上。
- **启动变慢**：先查 `init.el` 顶层有没有新增同步工作，再用 `M-x profiler-start` /
  `M-x profiler-stop` 看 `*cpu-profile*`。

## 4. 提交

- 一次改动一个意图；提交信息用祈使句，例如 `Add rg search entry`。
- 涉及启动路径的改动，提交说明附上改前 → 改后的中位数。
- 不回退、不 force-push。
