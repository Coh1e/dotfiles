# Coh1e 的 Emacs 配置（Review 优先 · 单文件 · 内建优先）

一套为「读 C/C++ / 定位 / 搜索 / 看 diff」服务的 Emacs 配置。仓库内容**就是**
`~/.emacs.d`：`%USERPROFILE%\.emacs.d` 通过目录联接指向这里，改这里就是改启动配置。

主场景是 Code Review，编辑是次要场景。配置只有一个 `init.el`，第三方包只有 `evil`。

## 怎么启动

用 scoop 装的 Emacs 31.1：Start Menu 选 Emacs，或直接跑 `runemacs.exe`。

首屏是内建 `*scratch*`，上面写着三个入口。没有菜单栏、没有侧栏、没有 dashboard。

## 依赖

| 依赖 | 必要性 | 用途 |
| --- | --- | --- |
| Emacs 29.4+ | 必需 | `modus` 主题、`project.el`、`rgrep` |
| ripgrep（`rg`） | 必需 | 全局搜索；Day 3 起作为 `M-x rgrep` 的后端 |
| git | 可选 | `C-x v d` 看未提交差异 |

## 明确不做

不做常驻 LSP、不做 dashboard、不做标签栏、不做多光标、不在 Emacs 里管 git、
不接任何 AI 插件。理由见 `SPEC.md` §4 与 §6。

## 进度

Day 1 已完成：主题、扁平化、`c++-mode`、首屏、启动耗时。Day 2–4 见 `SPEC.md` §7。

界面规格、键位与准入见 `SPEC.md`；维护与验证流程见 `AGENTS.md`。
