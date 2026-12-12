# nvim

只读代码用的最小配置：目标是「开得快、看得清、跳得准」。**不做 LSP / 补全 / 格式化 /
lint** —— 这些对读代码只增加启动开销和噪音。编辑是次要场景，原生能力够用。

## 依赖

| 依赖 | 必要性 | 用途 |
| --- | --- | --- |
| Neovim 0.12+ | 必需 | 插件管理用自带的 `vim.pack`，不引入 lazy.nvim |
| `ripgrep`（`rg`） | 必需 | `<leader>s` / `<leader>S` / `:grep` 的后端 |
| `tree-sitter` CLI | 装插件时需要 | `:DotSync` 编译 parser |
| `gcc`（mingw） | 装插件时需要 | 默认找 `cl.exe`(MSVC) 会失败，`plugins.lua` 里设了 `CC=gcc` |
| `fzf-lua` | 可选（插件） | 没装时 `<leader>f` / `<leader>b` / `<leader>g` 静默退化到内置 |

## 装 / 更新插件

首次装完或改了 `plugins.lua` 里的 `M.specs` / `M.parsers`：

```vim
:DotSync      " 安装/更新插件 + 编译 treesitter parser
:DotUpdate    " 只更新已装插件（vim.pack.update）
```

`vim.pack.add` 只在插件已存在于磁盘时才加载，所以**没 sync 过的机器启动也不会报错**。
版本锁在 `nvim-pack-lock.json`，提交它。

插件只有三个：`nvim-treesitter`（高亮 / 折叠）、`nvim-treesitter-context`（顶部 sticky
上下文）、`fzf-lua`（文件 / buffer / live grep，首次调用才 `require`，省 ~18ms 启动）。

## 目录

```
nvim/
├── init.lua                    入口：leader + 5 个 require，仅此
└── lua/config/
    ├── options.lua             选项：围绕「阅读」而非「编辑」
    ├── plugins.lua             vim.pack 清单、:DotSync、fzf-lua 懒加载
    ├── keys.lua                键位
    ├── treesitter.lua          parser、折叠、sticky context、无插件大纲
    ├── ime.lua                 按模式切输入法布局（Windows）
    └── nvim-pack-lock.json     锁版本
```

加载顺序就是 `init.lua` 里那五行的顺序，`ime.lua` 放最后（它要 `require` 完再判断模式）。

## 键位

`<leader>` 是空格。常用（全部带 `desc`，方便 `<leader>` 探索）：

| 键 | 功能 |
| --- | --- |
| `<leader>s` / `<leader>S` | 全项目搜当前词 / 搜任意模式（`rg` → quickfix，用 `:cn` `:cp` 走） |
| `<leader>g` | fzf-lua live grep |
| `<leader>f` / `<leader>b` | 打开文件 / 切换 buffer |
| `<leader>o` | 大纲（treesitter，无插件实现） |
| `<leader>q` / `<leader>Q` | 关当前 buffer / 关其它 buffer |
| `]b` / `[b` | 下一个 / 上一个 buffer |
| `<leader>w` / `<leader>t` / `<leader>n` | 切折行 / 切空白字符 / 切相对行号 |
| `<Esc>` | 清搜索高亮 |
| `gx` | 用系统程序打开光标下的路径 |

`<C-d>` `<C-u>` `n` `N` 都带 `zz`，翻页和跳转后光标保持居中。

没有 LSP，所以「找定义 / 找引用」就是 `rg`：够用，且不会因为 index 卡住。

## 观感

- **不装配色插件**：用 nvim 内置默认高亮，`Normal` 的 fg/bg 交给终端（`plugins.lua`
  里把 `Normal` / `NormalNC` 设成 `NONE`），所以换终端主题时 nvim 跟着走，
  `bat` 也用 `--theme=ansi`/`BAT_THEME=ansi` 对齐同一套 16 色。
- 相对行号 + `scrolloff=8`：`d<N>j` 这类跳转不用心算。
- 不写盘：无 swap / backup / undofile，读代码时不会突然冒出提示。
- 折叠默认全展开（`foldlevel=99`），需要时 `zc` / `zM`。超过 1MB 的文件跳过 treesitter，
  没有 parser 时**静默退回原生 syntax**。

## 输入法切换（`ime.lua`）

进 Normal / Visual 切英文布局，进 Insert / 命令行切回**你进 Normal 之前用的那个**输入法
（不是写死中文）。一次性前置：Windows 设置里给「中文(简体，中国)」添加「英语(美国)」
键盘，否则没有可切的英文布局。

实现走 `WM_INPUTLANGCHANGEREQUEST` 而不是 IMM32（TSF 输入法收不到 IMM32 调用，且
Windows Terminal 下 IME 上下文在 `WindowsTerminal.exe` 里），用 `GetKeyboardLayout` 读回
状态，一致时不发消息，所以不会和手动切换打架。

关掉它：在 `init.lua` 的 `require` 之前加 `vim.g.ime_switch = 0`。
