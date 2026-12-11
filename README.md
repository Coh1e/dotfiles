# dotfiles

个人配置仓库。主力环境是 **Windows + 纯 CMD + Clink**，配置全部遵循 XDG 目录规范
（`%XDG_CONFIG_HOME%` = `%USERPROFILE%\.config`），不依赖 PowerShell / WSL。

- 建目录联接（junction）而不是各机各改，配置只存在仓库里一份；
- `clink/start.cmd` 额外加了 `chcp 65001`（fd/fzf/rg 输出 UTF-8，避免预览乱码）
  和 `doskey` 别名（`ls` / `cat`，就写在 `start.cmd` 里）；
- **`.cmd` 必须是纯 ASCII**：`cmd.exe` 用「当时」的控制台代码页解码批处理，
  `chcp 65001` 之后再出现非 ASCII 字节（比如中文注释）会让解析器记错行位置，
  于是它从行中间开始当命令执行，报 `'?xxx' is not recognized ...`。中文说明一律写在
  本 README 里。

## 目录结构

```
dotfiles/
├── clink/                 →  %XDG_CONFIG_HOME%\clink
│   ├── start.cmd          │  环境变量 + doskey + fastfetch + clink inject（唯一入口）
│   ├── clink_settings     │  clink set 的结果（prompt.spacing / zoxide.hook …）
│   └── scripts/
│       ├── fzf.lua        │  clink-fzf 上游脚本
│       ├── zoxide.lua     │  clink-zoxide 上游脚本
│       └── prompt.lua     │  极简 prompt：灰色路径 + 绿色 ❯
├── local/
│   └── bin/               →  %USERPROFILE%\.local\bin（已在 PATH 里）
│       └── preview.cmd    │  fzf 预览分派：目录 / 图片 / 压缩包 / 文本
├── fastfetch/
│   └── config.jsonc       →  %XDG_CONFIG_HOME%\fastfetch
├── nvim/                  →  %XDG_CONFIG_HOME%\nvim
├── emacs.d/               →  %USERPROFILE%\.emacs.d
├── scripts/
│   └── link.cmd              一键重建上面所有 junction
└── README.md
```

运行时数据不进仓库，留在各自的 XDG 目录：`%XDG_DATA_HOME%\zoxide`（目录打分库）、
`%XDG_STATE_HOME%\clink`（Clink profile / 历史）、`%XDG_CACHE_HOME%`、
`%XDG_DATA_HOME%\nvim-data`。

## 管理方式：junction

`~/.config/<name>` 是指向仓库的目录联接，所以程序读写的永远是仓库里的文件，
改完不需要任何同步步骤（`.cmd` / `.lua` 改动重开终端即可生效）。

| 配置      | 仓库内       | 目标位置                      |
| --------- | ------------ | ----------------------------- |
| Clink     | `clink/`     | `%XDG_CONFIG_HOME%\clink`     |
| fastfetch | `fastfetch/` | `%XDG_CONFIG_HOME%\fastfetch` |
| Neovim    | `nvim/`      | `%XDG_CONFIG_HOME%\nvim`      |
| Emacs     | `emacs.d/`   | `%USERPROFILE%\.emacs.d`      |
| 辅助脚本  | `local/bin/` | `%USERPROFILE%\.local\bin`    |

用 junction（`mklink /J`）而不是符号链接，是因为它**不需要管理员权限**、可以跨盘、
对 Git 和绝大多数程序透明。

```cmd
rmdir "C:\Users\Neo\.config\clink"          :: 只删联接，仓库内容不受影响
mklink /J "C:\Users\Neo\.config\clink" "D:\Projects\dotfiles\clink"
```

## 新机配置
按本仓库现状整理的流程，请CMD 中执行。

### 0. 前提

- Windows 10/11 + Windows Terminal
- [Scoop](https://scoop.sh)（`Set-ExecutionPolicy` 那一步用 PowerShell 做一次即可）
- Git（Scoop 装即可；`gh` 可选）
- 字体 [Maple Mono](https://github.com/subframe7536/maple-font)（可选，终端观感相关）

### 1. 装程序

```cmd
scoop install clink fzf fd zoxide fastfetch git ripgrep neovim bat chafa
```

`bat` / `chafa` 只服务于 fzf 预览（文本高亮 / 图片半块字符），`7zip` 可选，
装了才有压缩包预览。

`gh` / `lazygit` / `tree-sitter` / `pi-coding-agent` 按需装。Scoop 的 shim 目录
`%USERPROFILE%\scoop\shims` 已在 `PATH` 里，`fastfetch`、`clink` 等可直接调用。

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

脚本按自己所在位置推算仓库路径，克隆到别的盘也无需修改；重复执行是安全的
（已存在的联接会打印 `[ok]`，普通目录会打印 `[skip]` 让你手动确认）。
手动版等价命令：

```cmd
mklink /J "%XDG_CONFIG_HOME%\clink"     "D:\Projects\dotfiles\clink"
mklink /J "%XDG_CONFIG_HOME%\fastfetch" "D:\Projects\dotfiles\fastfetch"
mklink /J "%XDG_CONFIG_HOME%\nvim"      "D:\Projects\dotfiles\nvim"
mklink /J "%USERPROFILE%\.local\bin"   "D:\Projects\dotfiles\local\bin"
```

`%USERPROFILE%\.local\bin` 本来就在 PATH 里（Windows 用户环境自带），所以仓库接管它
之后，`preview.cmd` 这类辅助脚本可以直接写名字调用，`start.cmd` 完全不用碰 `PATH`。
空目录会被自动替换成联接；目录里已经有东西则打印 `[skip]` 不动它。

### 6. Windows Terminal 加一个配置档

`Ctrl+,` → 添加新配置文件 → 复制「命令提示符」，然后：

- 名称：`CMD + Clink`
- 命令行：`cmd.exe /d /k "%USERPROFILE%\.config\clink\start.cmd"`
- 起始目录：`%USERPROFILE%`
- 字体：`Maple Mono`，字号 `11`（`chcp 65001` 已由 `start.cmd` 处理，不用在 WT 里额外设）
- 保存并**设为默认配置文件**（不必手改 WT 的 JSON）

`start.cmd` 一次性完成：XDG/Clink/zoxide/fzf 环境变量 → doskey 别名 →
fastfetch 欢迎信息 → `clink inject` 加载 `scripts/` 下的 Lua。

### 7. Clink 设置

本仓库的 `clink/clink_settings` 已经包含这些值，正常情况**不需要**再设一遍。
新机若要确认或重设，在新开的 `CMD + Clink` 里执行：

```cmd
clink set prompt.spacing compact
clink set fzf.default_bindings true
clink set zoxide.hook pwd
clink set history.max_lines 10000
clink set clink.colorize_input true
```

`clink set` 会把结果写回 `%XDG_CONFIG_HOME%\clink\clink_settings`（即仓库文件），
所以这类改动会直接出现在 `git diff` 里，想保留就提交。

### 8. 验证

```cmd
clink info
clink set prompt.spacing
clink set fzf.default_bindings
clink set zoxide.hook
zoxide query --list
fastfetch --config "%XDG_CONFIG_HOME%\fastfetch\config.jsonc"
```

预期 prompt：

```
C:\Users\Neo\Projects
❯
```

### 9. 快捷键与别名

| 操作    | 功能                       |
| ------- | -------------------------- |
| `Ctrl+T` | `fd` + `fzf` 搜索文件      |
| `Ctrl+R` | `fzf` 搜索命令历史         |
| `Alt+C`  | `fd` + `fzf` 选择目录      |
| `z foo`  | zoxide 智能跳转            |
| `zi`     | zoxide + fzf 交互式选择    |
| `ls`     | `fd --max-depth 1 --color=always` |
| `cat`    | `type`                     |

除 `ls` / `cat` 外不再包 alias（就两行 `doskey`，写在 `clink/start.cmd` 里）：
选文件、搜内容、选目录都写下表的显式管道命令。

## 终端下日常操作流：不用 TUI，用管道和命令组合

所有日常操作的入口都是「生成列表 → fzf → 一个动作」，跑完立刻回到提示符：没有常驻进程、
没有独立界面，要换目录就再跑一条。下面几条是常用管道，需要时直接抄。

```cmd
fd -t f | fzf --preview "preview.cmd {}" --bind "enter:execute(nvim {})+abort"
rg -n --column PAT . | fzf --ansi --delimiter=: --nth=4.. --preview "preview.cmd {1} {2}" --bind "enter:execute(nvim +{2} {1})+abort"
for /f "delims=" %i in ('fd -t d | fzf --preview "preview.cmd {}"') do @cd /d "%i"
```

`preview.cmd` 在 `~/.local/bin`（= 仓库 `local/bin`）里，已经在 `PATH` 上，所以直接写名字。
预览由它分派：
目录 → `fd` 一列；图片 → `chafa`（半块字符，Windows Terminal 直接显示）；
压缩包 → `7z l`；其余 → `bat`（grep 结果会高亮命中行并带前后 12 行）。
`Ctrl+T` / `Alt+C` 也已通过 `FZF_*_OPTS` 接好同一套预览。

`cd` 那条是唯一的技巧：fzf 只把结果写到标准输出，界面画在控制台上，所以
`for /f` 能接住路径、界面照常渲染——不需要 Clink Lua，也不需要临时文件。

文件操作不重造：用 `Ctrl+T` 把路径插进命令行，`ren` / `del` / `move` / `mkdir`
就是原生命令；要回收站、批量确认之类再单独装工具。

## 日常维护

- 改终端行为 → `clink/start.cmd`；改 prompt → `clink/scripts/prompt.lua`；
  改欢迎信息 → `fastfetch/config.jsonc`。
- 新增 alias → `clink/start.cmd` 里加一行 `doskey`（目前只有 `ls` / `cat`）；
  能写成管道的就别包 alias。预览的新分支 → `local/bin/preview.cmd`。
- 往 `start.cmd` / `link.cmd` / `preview.cmd` 里加东西时**只能用 ASCII 写注释**
  （原因见开头那条），中文留在本 README。
- 配色不管：不装 colorscheme，nvim 用内置默认高亮、画布用终端的 fg/bg（`nvim/lua/config/plugins.lua`），
  `bat` 用 `--theme=ansi`，整个终端始终是同一套 16 色。
- `clink/scripts/fzf.lua`、`zoxide.lua` 来自上游（clink-fzf / clink-zoxide），
  升级时重新下载覆盖即可，本地不做改动。
- 新增一个受管配置目录：放进仓库 → 在 `scripts/link.cmd` 的 `call :link` 列表里加一行 →
  `scripts\link.cmd` → 提交。
- 敏感 / 机器相关文件不入库：`%XDG_CONFIG_HOME%\gh\hosts.yml`（含登录态）、
  `%XDG_CONFIG_HOME%\scoop\config.json`（`scoop update` 自己改写）。
- `emacs.d/` 的历史来自已删除的独立仓库 `Coh1e/emacs.d`，通过 `git subtree` 合并，
  现在这里是唯一来源；其运行时目录（`elpa/`、`eln-cache/`、`var/`）由子目录的
  `.gitignore` 排除。
