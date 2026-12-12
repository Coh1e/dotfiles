# dotfiles

个人配置仓库。主力环境是 **Windows + 纯 CMD + Clink**，配置全部遵循 XDG 目录规范
（`%XDG_CONFIG_HOME%` = `%USERPROFILE%\.config`），不依赖 PowerShell / WSL。

本文件只讲**跨工具**的东西：目录布局、junction 机制、新机装机流程。
单个软件的细节在各自的 README 里（见下方索引），改动约定在 `AGENTS.md`。

## 目录结构

```
dotfiles/
├── clink/           →  %XDG_CONFIG_HOME%\clink      终端环境、prompt、fzf 集成
├── local/bin/       →  %USERPROFILE%\.local\bin     PATH 上的辅助脚本（preview.cmd）
├── fastfetch/       →  %XDG_CONFIG_HOME%\fastfetch  启动欢迎信息
├── nvim/            →  %XDG_CONFIG_HOME%\nvim       只读代码用的 Neovim
├── scripts/                                          link.cmd：重建全部 junction
├── README.md
└── AGENTS.md
```

运行时数据不进仓库，留在各自的 XDG 目录：`%XDG_DATA_HOME%\zoxide`（目录打分库）、
`%XDG_STATE_HOME%\clink`（Clink profile / 历史）、`%XDG_CACHE_HOME%`、
`%XDG_DATA_HOME%\nvim-data`（插件与 parser）。

## 文档索引

| 文件                 | 内容                                          |
| -------------------- | --------------------------------------------- |
| `clink/README.md`    | `start.cmd` 设了哪些变量、快捷键、fzf 常用管道 |
| `local/bin/README.md`| `preview.cmd` 的预览分派规则                   |
| `nvim/README.md`     | 插件安装 / 更新、键位、输入法切换              |
| `fastfetch/README.md`| 欢迎信息显示哪些项                             |
| `AGENTS.md`          | 改这个仓库前必须知道的约束                     |

## 管理方式：junction

`~/.config/<name>` 是指向仓库的目录联接，程序读写的永远是仓库里的文件，改完不需要
任何同步步骤（`.cmd` / `.lua` 改动重开终端即可生效）。

| 配置      | 仓库内       | 目标位置                      |
| --------- | ------------ | ----------------------------- |
| Clink     | `clink/`     | `%XDG_CONFIG_HOME%\clink`     |
| fastfetch | `fastfetch/` | `%XDG_CONFIG_HOME%\fastfetch` |
| Neovim    | `nvim/`      | `%XDG_CONFIG_HOME%\nvim`      |
| 辅助脚本  | `local/bin/` | `%USERPROFILE%\.local\bin`    |

用 junction（`mklink /J`）而不是符号链接，是因为它**不需要管理员权限**、可以跨盘、
对 Git 和绝大多数程序透明。

```cmd
rmdir "C:\Users\Neo\.config\clink"          :: 只删联接，仓库内容不受影响
mklink /J "C:\Users\Neo\.config\clink" "D:\Projects\dotfiles\clink"
```

## 新机配置

按本仓库现状整理，全部在 CMD 中执行。

### 0. 前提

- Windows 10/11 + Windows Terminal
- [Scoop](https://scoop.sh)
- Git（`gh` 可选）
- 字体 [Maple Mono](https://github.com/subframe7536/maple-font)（可选，终端观感相关）

### 1. 装程序

```cmd
scoop install clink fzf fd zoxide fastfetch git ripgrep neovim bat chafa
```

`bat` / `chafa` 只服务于 fzf 预览（文本高亮 / 图片半块字符），`7zip` 可选，
装了才有压缩包预览。`gh` / `lazygit` / `tree-sitter` / `pi-coding-agent` 按需装
（`tree-sitter` 是 nvim 编译 parser 的前提，见 `nvim/README.md`）。
Scoop 的 shim 目录 `%USERPROFILE%\scoop\shims` 已在 `PATH` 里。

### 2. 设 XDG 环境变量

```cmd
setx HOME "%USERPROFILE%"
setx XDG_CONFIG_HOME "%USERPROFILE%\.config"
setx XDG_DATA_HOME   "%USERPROFILE%\.local\share"
setx XDG_STATE_HOME  "%USERPROFILE%\.local\state"
setx XDG_CACHE_HOME  "%USERPROFILE%\.cache"
```

`setx` 写的是注册表 `HKCU\Environment`，**不会影响已经开着的窗口**，关掉所有终端重开。
（`CLINK_DIR`、`GIT_INSTALL_ROOT` 由 Scoop 自己设置，不用管。）

### 3. 建运行时目录

```cmd
mkdir "%XDG_CONFIG_HOME%" "%XDG_DATA_HOME%\zoxide" "%XDG_STATE_HOME%\clink" "%XDG_CACHE_HOME%"
```

### 4. 拉仓库

```cmd
mkdir "D:\Projects"
git clone https://github.com/Coh1e/dotfiles.git "D:\Projects\dotfiles"
```

### 5. 建联接

```cmd
D:\Projects\dotfiles\scripts\link.cmd
```

脚本按自己所在位置推算仓库路径，克隆到别的盘也无需修改；重复执行是安全的。

| 输出    | 含义                                                     |
| ------- | -------------------------------------------------------- |
| `[new]` | 新建了联接（空目录会被自动替换）                          |
| `[ok]`  | 已经是联接                                               |
| `[skip]`| 目标存在、不是联接且非空 —— 自己确认要不要删掉再重跑       |
| `[fail]`| `mklink` 失败，通常是权限或路径问题                        |

`%USERPROFILE%\.local\bin` 本来就在 PATH 里（Windows 用户环境自带），仓库接管它之后，
`preview.cmd` 这类辅助脚本可以直接写名字调用，`start.cmd` 完全不用碰 `PATH`。

### 6. Windows Terminal 加一个配置档

`Ctrl+,` → 添加新配置文件 → 复制「命令提示符」，然后：

- 名称：`CMD + Clink`
- 命令行：`cmd.exe /d /k "%USERPROFILE%\.config\clink\start.cmd"`
- 起始目录：`%USERPROFILE%`
- 字体 `Maple Mono`、字号 `11`（`chcp 65001` 由 `start.cmd` 处理，WT 里不用设）
- 设为默认配置文件

之后所有终端行为都在这个入口里，细节见 `clink/README.md`。
