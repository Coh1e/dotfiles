# SPEC

## 1. 判据

主场景是 **Code Review**：读 C/C++、定位、搜索、看 diff。编辑是次要场景。

任何配置项必须同时满足三条，否则不加：

1. **可删性**：能回答「原生为什么不够」。删掉它，主场景会损失一项具体能力。
2. **DRY**：一个动作一条路径，同一份知识只写一次，不为同一个动词装两个工具。
3. **不回退**：冷启动不比改动前慢（同机、同口径、前后各 3 次）。

装饰不满足任何一条，所以不做。可读性（字体、对比度、语法分层）算能力，不算装饰。

## 2. 视觉

| 元素 | 规格 |
| --- | --- |
| 形态 | GUI，控件全关：menu-bar / tool-bar / scroll-bar / 系统对话框 / tooltip / 右键菜单 |
| 首帧 | 无白闪：`early-init.el` 让首帧以 `visibility . nil` 建出并预设底色/前景/字体，`init.el` 在 `window-setup-hook` 里显示它。Windows 会先给新窗口刷一帧白底，所以只能「先不显示」 |
| 主题 | 内建 `modus-vivendi`；只允许改 `font-lock` 那组 face 的对比度 |
| 扁平 | `mode-line` / `mode-line-inactive` 去 `:box` 与 `:underline` |
| 光标 | 块状、不闪 |
| 提示音 | `ring-bell-function` 为 ignore |
| 行号 | 关。跳行用 `:N` 或 `M-g g` |
| 字体 | 等宽 `Consolas`，中文回退 `Microsoft YaHei` |
| 首屏 | `*scratch*` + 自定义 message；不建首页、不用 dashboard |
| 侧栏 | 不要。定位用 `C-x p f` / `C-x C-f` / dired |
| mode-line | 内建默认，不自写 `mode-line-format` |

## 3. 键位

没有 Leader，没有自定义全局前缀。只有两类键：

- **evil 原生**：`hjkl`、`:w`、`:q`、`dd`、`u`、`/`、`n`、`gg`/`G`、`:N`。
- **Emacs 原生**：`C-x C-f`、`C-x p f`、`M-g n`、`M-x`、`C-h`。

搜索只有一个入口：`M-x my/rg`（ripgrep），结果进可跳转的 `*compilation*`，用 `M-g n` / `M-g p` 走。
`*compilation*` 里的 ANSI 转义要变成颜色（`ansi-color-compilation-filter`），输出自动跟到底部
（`compilation-scroll-output` 为 t）——这两条来自 Tsoding 的配置，都属于「修缺陷」而不是加功能。

C/C++ 缩进：`c-default-style` 为 `bsd`，`c-basic-offset` 显式设 4（bsd 自带 8），`indent-tabs-mode` 关（缩进只用空格；`makefile-mode` 会自己把 tab 打开）。

## 4. 准入

第三方包只允许一个：

| 包 | 作用 | 加载 | 为什么没有内建替代 |
| --- | --- | --- | --- |
| `evil` | Vim 模态 | 启动 | 内建没有模态编辑等价物 |

新增包的规则：先证明内建做不到（写进上表最后一列）、量出启动成本、过 §1 三条判据。
视觉类需求先问「用内建能不能做出同样的观感」，答案是不能才谈装包。

明确拒绝：默认不起 LSP server（`M-x eglot` 留作手工升级，不写配置）；`dashboard`、
`which-key`、`magit`、`ivy`/`helm`/`company`、`treemacs`、`treesit-auto`、
`evil-collection`、任何 AI 插件。

## 5. 性能

| 项 | 要求 |
| --- | --- |
| 冷启动 | 同机前后各 3 次 `emacs --batch -l init.el` 取中位数，不回退 |
| 启动汇报 | `emacs-startup-hook` 打印一行 `emacs-init-time` |
| 新包 | 必须懒加载；`evil` 是唯一例外，理由写在上表 |
| 诊断 | 卡顿用 `M-x profiler-start` / `profiler-stop` |

## 6. 不做

- 不拆模块：配置就是一个 `init.el` 加一个只放首帧参数的 `early-init.el`，长到 200 行再谈拆分。
- 不建 Leader、不自写 mode-line、不建自有首页。
- 不在 Emacs 里管 git：`C-x v d` 看差异够用。
- 暂不启用 server 模式（`emacsclient`）：daemon 启动 0.42 s、能把每次开机的一次性启动摊掉，
  但单进程全局状态与 client frame 的可见性要额外处理；需要时再上。
- 不默认起 LSP server，暂时不建 TAGS。

## 7. 落地顺序

| Day | 加什么 | 验收 |
| --- | --- | --- |
| 1 | 主题、扁平化、`c++-mode` + bsd、首屏、启动耗时 | 打开 `.cpp` 能读，无菜单、无白边、不闪 |
| 2 | `evil` | `hjkl`、`:w`、`dd`、`u` 是手上的肌肉记忆 |
| 3 | rg 搜索入口 | `M-x rgrep` 出结果，`M-g n` 能跳 |
| 4 | 字体与中文回退 | 中文注释不歪、不变方块 |

之后只在疼的时候加。**TAGS 的触发条件**：同一次 review 连续三次因为「搜出十几处还要自己找定义」而烦。

以上四步已于 2026-12-06 全部落地（实测数字见 `AGENTS.md` §5.2）。
