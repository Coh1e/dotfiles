# dotfiles 操作指南

在 Windows 上维护当前用户的配置。先读 [README](README.md) 的使用偏好和相关工具文档。
这里管理仓库和部署，[agents/AGENTS.md](agents/AGENTS.md) 是部署给用户的全局约定。

## 从需求确定范围

- “检查环境”只读，列出差异和建议。“装机 / 修复”在授权范围内执行到验收，能自行查明的路径和状态直接查。
- 只改某项就检查该项及依赖。只改仓库文件时不顺手安装软件或改用户环境。联接已生效时，编辑仓库文件会直接影响用户。
- 在实际检出目录用 PowerShell 7，先运行 `git --no-optional-locks -C . status -sb`，记录已有改动和未跟踪文件。保留现场，不自动拉取、清理或提交。
- 先做只读盘点。遇到数据取舍、占用或权限问题，保留原状，说明受阻项和可选方案，继续独立项。原生命令检查 `$LASTEXITCODE`。失败后重新盘点，从差异处续做。

## 新机准备

1. 检查 `Get-Command`、Scoop 已装列表和 [README 的依赖](README.md#新机依赖)。只给 `scoop install` 传缺失的包。先查已有安装路径，区分未安装与 PATH 缺项。
2. 对比 `[Environment]::GetEnvironmentVariable($name,'User')` 和进程值。HOME 默认取 USERPROFILE，XDG_CONFIG_HOME、XDG_DATA_HOME、XDG_STATE_HOME、XDG_CACHE_HOME 默认分别取其下的 `.config`、`.local\share`、`.local\state`、`.cache`。保留已有有效自定义值。值冲突先查来源，避免写入错误用户目录。仅缺失时用 `[Environment]::SetEnvironmentVariable($name,$value,'User')` 补齐，同步当前进程后再部署。
3. 仅创建缺失的配置根、数据根下的 `zoxide`、状态根下的 `clink` 和缓存根。核对用户和系统 PATH，展开变量后按完整路径比较。缺少 `%USERPROFILE%\.local\bin` 时只向用户 PATH 追加一次，保留原有条目和变量引用，勿把进程 PATH 整串写回。
4. 先完成下方联接，再配置 [终端入口](README.md#终端入口) 和 [VS Code](vscode/README.md)。按现有配置档 GUID 更新，缺失才新增，保留其他配置和用户默认选择，除非任务包含切换默认值。
5. 中文环境复用 Preview 联接。按 [im-select](local/src/im-select/README.md) 检查源码和产物，缺失、源码较新或产物无效才编译。复用现成 MinGW GCC，缺失才用 Scoop 安装。先确认程序可用，再按 [输入法切换](vscode/README.md#输入法切换) 核对两条命令的本机绝对路径。保留用户的输入法列表，勿额外添加美式键盘。

## 联接清单与只读检查

以下是唯一部署清单。在仓库根运行。`Link` 是程序使用的入口，`Source` 是实际存放数据的目录。
先确认 USERPROFILE、APPDATA、XDG_CONFIG_HOME 为本机绝对路径，检查各父路径无意外重定向、无嵌套循环。
只读检查时若 XDG_CONFIG_HOME 未设，可在检查进程内采用上述默认值并报告缺项。

```powershell
$ErrorActionPreference = 'Stop'
$repo = (Get-Item -LiteralPath .).FullName
$profileDir = $env:USERPROFILE
$xdg = $env:XDG_CONFIG_HOME
$code = Join-Path $env:APPDATA 'Code'
if (!$profileDir -or !$xdg -or !$env:APPDATA) { throw 'Missing environment roots' }

function Get-LinkPlan($group, $link, $source) {
    $entry = try { Get-Item -LiteralPath $link -Force }
             catch [System.Management.Automation.ItemNotFoundException] { $null }
    $dir = try { Get-Item -LiteralPath $source -Force }
           catch [System.Management.Automation.ItemNotFoundException] { $null }
    $state = if (!$dir) { 'missing-source' }
        elseif (!$dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) { 'invalid-source' }
        elseif (!$entry) { 'create' }
        elseif ($entry.LinkType -eq 'Junction' -and $entry.LinkTarget -and
            [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($entry.LinkTarget)) -eq
            [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($source))) { 'ok' }
        else { 'conflict' }
    [pscustomobject]@{ Group=$group; State=$state; Link=$link; Source=$source; Actual=$entry.LinkTarget }
}

$plan = @(
    Get-LinkPlan Agents "$profileDir\.agents" "$repo\agents"
    Get-LinkPlan Clink "$xdg\clink" "$repo\clink"
    Get-LinkPlan Fastfetch "$xdg\fastfetch" "$repo\fastfetch"
    Get-LinkPlan Preview "$profileDir\.local\bin" "$repo\local\bin"
    foreach ($name in 'globalStorage','History','snippets','sync','workspaceStorage','profiles') {
        Get-LinkPlan CodeState "$repo\vscode\User\$name" "$code\User.local\$name"
    }
    Get-LinkPlan Code "$code\User" "$repo\vscode\User"
)
$plan | Format-Table -Wrap
```

## 按差异执行

先核对仓库源文件可读（见验收），再处理对应组。每次写入前重新检查该项，目标变化就重新规划。

| State | 处理 |
| --- | --- |
| `ok` | 不写入，不重建，不追加备份。 |
| `missing-source` | 仓库缺文件或目录时查检出状态，禁止建空配置冒充成功。仅 CodeState 允许在下述迁移检查后补建本机数据目录。 |
| `invalid-source` | 检查文件占位或二次重定向，先解决来源问题。 |
| `conflict` | 用 `Get-Item -Force -LiteralPath` 核实类型和目标。文件、符号链接、未知重解析点均保留。普通目录和错链按下文处理。 |
| `create` | 只补缺失的父目录。对已复核的单行 `$row` 执行 `New-Item -ItemType Junction -Path $row.Link -Target $row.Source -ErrorAction Stop`，马上重查该行，必须为 `ok`。 |

- 普通目录用 `Get-ChildItem -Force -LiteralPath` 查隐藏项。确认是空的普通目录才可用 `[IO.Directory]::Delete($row.Link, $false)` 非递归移除。非空目录先比对并保留数据，按 [Agents](agents/README.md#迁移与回退) 或 [VS Code](vscode/README.md#迁移与回退) 迁移。其他工具在迁移获授权后改名为同级 `<原名>.before-dotfiles`，记录原路径。备份名占用先查是否上次中断，绝不覆盖。
- 错链或断链先记录原目标。明确要修复且确认是受管 Junction 后，在 CMD 用 `rmdir "联接绝对路径"` 只解除该联接，再复查并创建。禁止 `/s`、递归删除、强制覆盖。回退时先核对当前联接仍指向本次目标，解除后恢复原目录或按记录重建原联接。只撤销本次改动。
- **VS Code 整组预检**。先确认 `settings.json`、`keybindings.json` 和 User、User.local、六项 CodeState 的现状。需要改动时先退出 Code。已有普通 User 先处理迁移，切勿提前创建 User.local。确认本机数据位置后只补缺失的普通目录，重新盘点，六条反向联接全部 `ok` 才接入 User。中断后复用已核实的 User.local。若需回退，按工具文档反序处理。

## 验收与交付

1. 从头重跑只读检查。全量部署须 11 条全部 `ok`，局部部署核对对应组。通过入口实际读取文件，不能只看路径存在。再按相同需求规划一次，环境、软件、目录、联接和配置均应 **零待写入**。若仍有差异，修复后重验。
2. 按涉及范围检查实际行为。环境变量和 PATH 在刷新环境后的新终端复核。无法交互的项目明确标为未验，给出操作和预期。
   - Agents 读取 `AGENTS.md` 和每个 `skills/*/SKILL.md`，新 Codex 会话用 `$` 确认可发现技能。
   - Clink 读取 `start.cmd`、`clink_settings` 和 `scripts/*.lua`。新开 CMD + Clink，应见灰色路径和绿色 `❯`。`where.exe preview.cmd` 首项应为受管入口。试 Ctrl+T、Ctrl+R、Alt+C，检查文件和目录预览、历史搜索和中文显示。
   - fastfetch 在 CMD 运行 `fastfetch --config "%XDG_CONFIG_HOME%\fastfetch\config.jsonc"`，应正常展示且退出码为 0。
   - VS Code 从 User 读取两份 JSON，确认六个状态目录可访问。用 `code --list-extensions` 核对扩展，重开后试 Vim、Alt+/ 速查表和外部终端。中文环境在真实编辑区检查微软五笔 Insert、Replace 退出切英与再次进入恢复，确认 exe 和本机数据未进入 Git。
3. 对比前后 `git status --porcelain -uall`，检查 `git diff --check` 和新增文件。汇报已改、原本符合、受阻、未验及备份位置。纯文档改动检查引用和 Git 差异，改了检查命令还要实跑只读部分。

## 仓库维护

- `.cmd` / `.bat` 保持纯 ASCII，避免切换代码页后 CMD 解析错位。中文说明写在 Markdown。
- 受管目录只用 junction。从仓库路径编辑。增删工具同步更新清单、验收和 README 索引。移除时先核对并解除联接，保留本机数据。
- 敏感信息和机器状态不入库，包括 gh 的 `hosts.yml` 和 Scoop 的 `config.json`。新增技能配套文件先核对 `.gitignore`。
- 提交一次一个意图，使用祈使句。不要回退已有工作或 force-push。
