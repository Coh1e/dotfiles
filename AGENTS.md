# AGENTS.md

改这个仓库之前必须知道的约束。用途与装机流程见 `README.md`，单个软件的细节见各目录
下的 `README.md`。

## 1. 三条硬约束

**`.cmd` / `.bat` 必须是纯 ASCII。** `cmd.exe` 用「当时」的控制台代码页解码批处理，
`chcp 65001` 之后再出现非 ASCII 字节（比如中文注释）会让解析器记错行位置，于是它从
行中间开始当命令执行，报 `'?xxx' is not recognized ...`。所以 `clink/start.cmd`、
`scripts/link.cmd`、`local/bin/preview.cmd` 里只写英文注释，中文说明进 `.md`。

**配置只走 junction。** 不要为了省事直接改 `%XDG_CONFIG_HOME%` 下的副本 —— 那是指向
仓库的联接，改它等于改仓库，但容易漏提交。

**敏感 / 机器相关文件不入库**：`%XDG_CONFIG_HOME%\gh\hosts.yml`（含登录态）、
`%XDG_CONFIG_HOME%\scoop\config.json`（`scoop update` 自己改写）。

## 2. 文档放在哪

| 内容                       | 位置                        |
| -------------------------- | --------------------------- |
| 跨工具约定、目录布局、装机 | 根 `README.md`              |
| 单个软件的用法与细节       | `<软件目录>/README.md`      |
| 改动约束与验证步骤         | 根 `AGENTS.md`（本文件）    |

新装一个软件就给它建 `README.md`，不要往根 README 里堆。根 README 的「文档索引」
表里补一行。

## 3. 新增 / 删除受管目录

新增：

1. 把配置放进仓库，目录名与软件同名（`newtool/`）；
2. 在 `scripts/link.cmd` 的 `call :link` 列表里加一行，注意列对齐；
3. 跑一次 `cmd /c scripts\link.cmd`，期望 `[new]`；
4. 更新根 README 的目录树、junction 表、文档索引。

删除：反向操作 —— 先 `rmdir` 掉目标联接（只删联接，不动内容），再从 `link.cmd`
删掉那一行，最后移除仓库目录。

## 4. 改完怎么验

```cmd
cmd /c scripts\link.cmd          :: 期望全部 [ok]，没有 [skip] / [fail]
```

- 新开一个 `CMD + Clink`：prompt 是灰色路径 + 绿色 `❯`，`Ctrl+T` / `Ctrl+R` / `Alt+C`
  各按一次，预览正常、中文不乱码。
- 动过 nvim：`nvim --headless "+lua print('ok')" +q` 无报错，`:checkhealth vim.pack` 无红字。
- 动过 fastfetch：`fastfetch --config "%XDG_CONFIG_HOME%\fastfetch\config.jsonc"`。
- `git status --porcelain` 只应列出你打算提交的文件。

纯文档改动只需最后一条。

## 5. 提交

- 一次改动一个意图；提交信息用祈使句，例如 `Add zoxide hook`。
- 不回退、不 force-push。
