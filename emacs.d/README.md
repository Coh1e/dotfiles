# Coh1e 的 Emacs 配置

Review 优先 · 单文件 · 内建优先的 Emacs 配置，主场景是 Code Review。仓库内容就是
`~/.emacs.d`，改这里就是改启动配置。

## 怎么启动

需要 Emacs 29.4+（实测 31.1），`runemacs` 启动即可。

首屏是内建 `*scratch*`，上面写着三个入口。没有菜单栏、没有侧栏。

## 依赖

| 依赖 | 必要性 | 用途 |
| --- | --- | --- |
| Emacs 29.4+ | 必需 | `modus` 主题、`project.el` |
| ripgrep（`rg`） | 必需 | `M-x my/rg` 的搜索后端 |
| git | 可选 | `C-x v d` 看未提交差异 |

## 文档

- `SPEC.md`：界面、键位、准入、不做清单与结构的规格，唯一权威。
- `AGENTS.md`：改动流程与验证步骤。
