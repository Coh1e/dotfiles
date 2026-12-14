# clink

终端环境本身：一个纯 CMD 的 clink 会话，没有 TUI、没有常驻进程。

## 入口

Windows Terminal 的 `CMD + Clink` 配置档跑的是：

```cmd
cmd.exe /d /k "%USERPROFILE%\.config\clink\start.cmd"
```

`start.cmd` 是唯一入口，按顺序做四件事：设环境变量 → `doskey` 别名 →
`fastfetch` 欢迎信息 → `clink inject` 加载 `scripts/` 下的 Lua。AI 按[同步规则](../.agents/skills/dotfiles-sync/SKILL.md)部署改动后，重开终端生效。

`start.cmd` 里**只能写英文注释**（原因见根 `AGENTS.md`）。

## start.cmd 设了什么

| 变量                    | 值                                        | 作用 |
| ----------------------- | ----------------------------------------- | ---- |
| `CLINK_PROFILE`         | `%XDG_STATE_HOME%\clink`                  | 历史、profile 的落盘位置 |
| `CLINK_SETTINGS`        | `%XDG_CONFIG_HOME%\clink`                 | 是**目录**，Clink 在里面找 `clink_settings` |
| `CLINK_INPUTRC`         | `%XDG_CONFIG_HOME%\clink`                 | 同上，找 `.inputrc` / `_inputrc` |
| `_ZO_DATA_DIR`          | `%XDG_DATA_HOME%\zoxide`                  | 目录打分库 |
| `FZF_DEFAULT_OPTS`      | 见文件                                     | 统一外观：70% 高、圆角、右侧 55% 预览、`Ctrl+/` 切预览 |
| `FZF_DEFAULT_COMMAND`   | `fd --type f --hidden --exclude .git ...` | 不用 shell 展开，跨盘也快 |
| `FZF_CTRL_T_OPTS` / `FZF_ALT_C_OPTS` | `--preview "preview.cmd {}"` | 让默认键位用同一套预览 |
| `BAT_THEME`             | `ansi`                                    | 用终端的 16 色 |

`chcp 65001` 在文件开头：`fd` / `fzf` / `rg` 输出 UTF-8，不切换的话预览会乱码。

## clink_settings

`clink set` 的结果会被写回 `%XDG_CONFIG_HOME%\clink\clink_settings`。需要保留的更改可让 AI 合入仓库，下一次部署会备份并覆盖本机差异。当前值：

```cmd
clink set prompt.spacing compact        :: 提示符上方不留空行
clink set fzf.default_bindings true     :: 启用 Ctrl+T / Ctrl+R / Alt+C
clink set zoxide.hook pwd               :: 只在 cd 时加目录分
clink set history.max_lines 10000
clink set clink.colorize_input true
```

新机不用重设一遍，仓库里已经有了；想看生效值用 `clink set <name>`（不带参数就是查询）。

## prompt

`scripts/prompt.lua` 二十行不到：灰色当前路径，换行，绿色 `❯`。

```
C:\Users\Neo\Projects
❯
```

## scripts/

| 文件        | 来源 | 说明 |
| ----------- | ---- | ---- |
| `fzf.lua`   | 上游 clink-fzf | 提供 `Ctrl+T` / `Ctrl+R` / `Alt+C` 绑定，本地不改 |
| `zoxide.lua`| 上游 clink-zoxide | 提供 `z` / `zi`，本地不改 |
| `prompt.lua`| 自己写的 | 见上 |

两个上游脚本升级时直接重新下载覆盖即可；要改就把改动记在这里，别指望合并。

## 快捷键与别名

| 操作     | 功能 |
| -------- | ---- |
| `Ctrl+T` | `fd` + `fzf` 搜索文件 |
| `Ctrl+R` | `fzf` 搜索命令历史 |
| `Alt+C`  | `fd` + `fzf` 选择目录 |
| `z foo`  | zoxide 智能跳转 |
| `zi`     | zoxide + fzf 交互式选择 |
| `ls`     | `fd --max-depth 1 --color=always` |
| `cat`    | `type` |

别名只有这两行 `doskey`，写在 `start.cmd` 里。其余一律用显式管道：能写成管道的就不包
alias，免得记「这个简化后的命令到底对应什么参数」。

`ls` / `cat` 不覆盖 `dir` / `type`，原生命令照样可用。

## 常用管道

所有日常操作都是「生成列表 → fzf → 一个动作」，跑完立刻回到提示符。

```cmd
fd -t f | fzf --preview "preview.cmd {}" --bind "enter:execute(code -r {})+abort"
rg -n --column PAT . | fzf --ansi --delimiter=: --nth=4.. --preview "preview.cmd {1} {2}" --bind "enter:execute(code -r -g {1}:{2})+abort"
for /f "delims=" %i in ('fd -t d | fzf --preview "preview.cmd {}"') do @cd /d "%i"
```

第三条是唯一的技巧：fzf 只把结果写到标准输出、界面画在控制台上，所以 `for /f` 能接住
路径而界面照常渲染 —— 不需要 Clink Lua，也不需要临时文件。

预览由 `preview.cmd` 分派，规则见 `../local/bin/README.md`；它已在 `PATH` 上，直接写名字。

文件操作不重造：用 `Ctrl+T` 把路径插进命令行，`ren` / `del` / `move` / `mkdir` 就是原生
命令；要回收站、批量确认再单独装工具。

## 改哪儿

- 终端行为 / 环境变量 / 别名 → `start.cmd`
- prompt → `scripts/prompt.lua`
- 设置的默认值 → `clink_settings`（或在新终端里 `clink set` 让它写回）
