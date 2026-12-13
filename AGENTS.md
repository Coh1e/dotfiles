# dotfiles 操作指南

在 Windows 上维护当前用户的配置。先读 [README](README.md) 的使用偏好和相关工具文档。
这里管理仓库和部署，[agents/AGENTS.md](agents/AGENTS.md) 是部署给用户的全局约定。

## AI 主导部署与维护

AI 根据用户意图直接完成检查、复制、备份和验收。安装、部署、检查、备份、恢复、迁移都不编写或维护专用脚本，也不把脚本嵌入文档让用户执行。操作时可直接调用系统工具。保留 Clink 启动、Lua 扩展、文件预览等运行所需的脚本。

| 用户意图 | 执行范围 |
| --- | --- |
| 只检查、查询或比较 | 全程只读。报告差异和风险，不建目录、不备份、不修复。 |
| 明确只改仓库 | 仅改仓库并验证，不部署、不安装软件、不改本机环境。 |
| 修改受管配置 | **默认先改仓库，再部署本次涉及的文件并验收。** 例如改 VS Code 字号只复制 settings.json，不覆盖快捷键或其他工具。 |
| 部署指定工具或全部 dotfiles | 按指定范围复制清单文件。全量部署覆盖五组，未受管文件保持原样。 |
| 装机或修复 | 只处理请求范围和必要依赖，完成后验收。 |

仅修改根准则、说明文档不触发部署。`agents/AGENTS.md` 和清单内的技能文件属于受管配置。

- 在实际检出目录用 PowerShell 7，先运行 `git --no-optional-locks -C . status -sb`，记录已有改动和未跟踪文件。保留现场，不自动拉取、清理或提交。
- 先做只读盘点。遇到数据取舍、占用或权限问题，保留原状，说明受阻项和可选方案，继续独立项。原生命令检查 `$LASTEXITCODE`。失败后重新盘点，从差异处续做。

## 新机准备

1. 检查 `Get-Command`、Scoop 已装列表和 [README 的依赖](README.md#新机依赖)。只给 `scoop install` 传缺失的包。先查已有安装路径，区分未安装与 PATH 缺项。
2. 对比 `[Environment]::GetEnvironmentVariable($name,'User')` 和进程值。HOME 默认取 USERPROFILE，XDG_CONFIG_HOME、XDG_DATA_HOME、XDG_STATE_HOME、XDG_CACHE_HOME 默认分别取其下的 `.config`、`.local\share`、`.local\state`、`.cache`。保留已有有效自定义值。值冲突先查来源，避免写入错误用户目录。仅缺失时用 `[Environment]::SetEnvironmentVariable($name,$value,'User')` 补齐，同步当前进程后再部署。
3. 仅创建缺失的配置根、数据根下的 `zoxide`、状态根下的 `clink` 和缓存根。核对用户和系统 PATH，展开变量后按完整路径比较。缺少 `%USERPROFILE%\.local\bin` 时只向用户 PATH 追加一次，保留原有条目和变量引用，勿把进程 PATH 整串写回。
4. 先按清单复制配置，再配置 [终端入口](README.md#终端入口) 和 [VS Code](vscode/README.md)。按现有配置档 GUID 更新，缺失才新增，保留其他配置和用户默认选择，除非任务包含切换默认值。
5. 中文环境使用本机 .local\bin。按 [im-select](local/src/im-select/README.md) 检查源码和产物，缺失、源码较新或产物无效才编译。复用现成 MinGW GCC，缺失才用 Scoop 安装。先确认程序可用，再按 [输入法切换](vscode/README.md#输入法切换) 核对两条命令的本机绝对路径。保留用户的输入法列表，勿额外添加美式键盘。

## 受管文件清单

以本表为唯一清单。源目录相对仓库根，文件相对各行源目录。复制到本机目标目录时保留相同相对路径。

| 组 | 源目录 | 本机目标目录 | 文件 |
| --- | --- | --- | --- |
| Fastfetch | `fastfetch` | `%XDG_CONFIG_HOME%\fastfetch` | `config.jsonc` |
| Clink | `clink` | `%XDG_CONFIG_HOME%\clink` | `start.cmd`、`clink_settings`、`scripts\fzf.lua`、`scripts\prompt.lua`、`scripts\zoxide.lua` |
| Agents | `agents` | `%USERPROFILE%\.agents` | `AGENTS.md`、`skills\grill\SKILL.md`、`skills\handoff\SKILL.md`、`skills\recap\SKILL.md`、`skills\retro\SKILL.md`、`skills\to-spec\SKILL.md`、`skills\what-next\SKILL.md` |
| Preview | `local\bin` | `%USERPROFILE%\.local\bin` | `preview.cmd` |
| Code | `vscode\User` | `%APPDATA%\Code\User` | `settings.json`、`keybindings.json` |

仓库单向复制到本机普通目录。禁止整目录镜像、自动回写、删除未受管文件或创建部署联接。VS Code 历史、扩展状态、Clink 历史和 im-select.exe 等本机数据留在仓库外。

## 按差异执行

1. **只读预检。** 先按组展开路径，XDG 未设置时按新机准备中的默认值解析。确认本机根路径为有效绝对路径。逐级检查源、目标和备份路径，拒绝重解析点、类型冲突、仓库内的目标或备份。确认来源为可读普通文件，旧联接另按迁移流程处理。
2. **逐文件比较 SHA-256。** 内容相同就跳过，不写入、不备份。目标缺失时只创建必要目录和文件。已有差异时以仓库为准，按整份文件替换，即使只修改了一个设置。
3. **先备份再覆盖。** 将不同的本机原件复制到 `%XDG_STATE_HOME%\dotfiles\backups\<唯一批次>\<组>\<相对路径>`，不覆盖旧备份。校验备份与原件哈希一致后才能替换。备份或校验失败保留原件。
4. **写入与复核。** 在目标同目录暂存副本，核对来源哈希。替换前再次核对路径和目标是否仍与预检一致，发生变化则停止并重新盘点。替换后复核目标哈希，清理本次暂存文件。任何一步受阻，停止该组，保留可恢复数据，继续独立组。
5. **按需恢复。** 核实批次、组和原路径，停止相关写入，另存当前版本并校验，再把所选备份恢复到本机原位置。核对恢复结果，报告与仓库的差异，不在同次恢复中重新部署。

## 旧联接迁移

1. 停止相关写入。用 `Get-Item -Force -LiteralPath` 逐项核对 LinkType 和 LinkTarget。
   旧入口为用户目录下的 `.agents`、`.local\bin`，XDG 配置根下的 clink、fastfetch，
   以及 `%APPDATA%\Code\User`。目标必须与部署清单对应的仓库源目录一致。另核实 [VS Code 六条反向联接](vscode/README.md#迁移与回退)。
2. 记录路径和原目标，在仓库外按批次保存源文件、本机独有文件和原配置，逐文件校验哈希。
   不跟随联接递归复制。遇到未知目标、文件占用或未受管文件冲突时保留现场。
3. 依次处理 Fastfetch、Clink、Agents、Preview。先在本机同卷暂存普通目录，保留本机独有文件和工具，
   复制清单文件并核对。仅对刚复核的 Junction 用 `[IO.Directory]::Delete($path, $false)` 解除入口，
   将暂存目录改名到入口，再按组检查。禁止递归删除目标。Code 单独按工具说明迁移。
4. 失败时保留新数据，入口空缺才按记录恢复原目录或旧联接。确认本机文件和备份完整后，
   只移出已核实的仓库残留。重试前重新盘点，跳过已迁移组。

## 验收与交付

1. 从头重跑只读检查。全量部署核对五组 16 个文件，局部部署只核对请求涉及的文件。通过入口实际读取文件，不能只看路径存在。再按相同需求规划一次，环境、软件、目录和配置均应 **零待写入**。若仍有差异，修复后重验。
2. 按涉及范围检查实际行为。环境变量和 PATH 在刷新环境后的新终端复核。无法交互的项目明确标为未验，给出操作和预期。
   - Agents 读取 `AGENTS.md` 和每个 `skills/*/SKILL.md`，新 Codex 会话用 `$` 确认可发现技能。
   - Clink 读取 `start.cmd`、`clink_settings` 和 `scripts/*.lua`。新开 CMD + Clink，应见灰色路径和绿色 `❯`。`where.exe preview.cmd` 首项应为受管入口。试 Ctrl+T、Ctrl+R、Alt+C，检查文件和目录预览、历史搜索和中文显示。
   - fastfetch 在 CMD 运行 `fastfetch --config "%XDG_CONFIG_HOME%\fastfetch\config.jsonc"`，应正常展示且退出码为 0。
   - VS Code 从 User 读取两份 JSON，确认已有状态目录可访问。用 `code --list-extensions` 核对扩展，重开后试 Vim、Alt+/ 速查表和外部终端。中文环境在真实编辑区检查微软五笔 Insert、Replace 退出切英与再次进入恢复，确认 exe 和本机数据未进入 Git。
3. 对比前后 `git status --porcelain -uall`，检查 `git diff --check` 和新增文件。汇报已改、原本符合、受阻、未验及备份位置。纯文档改动检查引用和 Git 差异，改了检查命令还要实跑只读部分。

## 仓库维护

- `.cmd` / `.bat` 保持纯 ASCII，避免切换代码页后 CMD 解析错位。中文说明写在 Markdown。
- 统一复制，禁止部署联接。增删工具同步更新清单、验收和 README 索引。检查实际目录和 Git 忽略项，确保无本机数据、编译产物或指向它们的联接。
- 敏感信息和机器状态不入库，包括 gh 的 `hosts.yml` 和 Scoop 的 `config.json`。新增技能和配套文件时逐项核对并更新清单。
- 提交一次一个意图，使用祈使句。不要回退已有工作或 force-push。
