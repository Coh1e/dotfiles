---
name: win-manage-pkg
description: 在 Windows 上安装、更新、卸载便携软件和命令行工具，维护命令入口和应用专用环境，或迁移 Scoop 软件。
---

# win-manage-pkg

先自动调用同级 [win-setup-env](../win-setup-env/SKILL.md)，批量任务只调用一次。只读请求传递只读限制。同级技能缺失时停止并报告检出不完整。用户拒绝基础环境变更、初始化失败或无法验证时，停止软件写入。

检查命令解析顺序、版本和依赖。只检查时止于报告。写入前说明改动、保留项、风险和恢复办法。已有授权不重复询问，范围外的卸载、覆盖同名命令或更改系统设置另行确认。

## 目录和发现

- 单文件工具直接放 `~/.local/bin`，例如 `rg.exe`。需要 DLL、资源或其他程序时保留完整目录 `~/.local/opt/<软件名>`，只把需要的命令入口放进 `bin`。固定目录，不建版本树。
- 每次批量更新扫描这两处，不维护软件清单。用文件元数据、目录结构和上游发布物识别，只对可信工具运行版本命令。
- 按[入口取舍](../../../dotfiles/local/bin/README.md#入口取舍)保持 bin 单层。只为直接调用或构建需要的程序提供入口，更新不能把软件目录中的每个 exe 都映射出来。WinLibs 按[保留项和构建验收](../../../dotfiles/local/bin/README.md#winlibs)复查。系统重名时改入口名，例如 `gsort.exe` 直达 Git 的 `sort.exe`，不改 Shell PATH。
- 遵循 [shim 优先规则](../../../AGENTS.md#选择操作)。独立程序保留原入口，转发和别名优先编译成可执行文件。需要当前 Shell 状态的目录跳转和交互补全留在 Shell。启动文件仅加载会话所需配置。
- 识别 [shim.c](shim.c) 的 UTF-16LE 标记 `add-pkg:v1:` 和旧标记 `aipkg:v1:`，读取其后以空字符结尾的相对路径。核实真实目标归属后按软件去重。保留可用的旧入口。
- 基础目录和用户 PATH 交给 `win-setup-env`。在对应 XDG 目录下按应用分放数据，保留原有配置。专用变量只在应用进程中设置，不把工具链目录加入持久 PATH。

## 安装与更新

1. 先查 [Scoop Main](https://github.com/ScoopInstaller/Main/tree/master/bucket) 或 [Extras](https://github.com/ScoopInstaller/Extras/tree/master/bucket)，按需补查 [WinGet](https://github.com/microsoft/winget-pkgs/tree/master/manifests)。从清单了解架构、下载地址、哈希、依赖、解压布局和入口。只作参考，不直接执行清单脚本，不依赖包管理器。
2. 始终向上游核对项目身份、发行版本、架构和具体文件。优先官方便携包。在本地临时目录下载，以可信来源对同一文件公布的 SHA256 核验。安全解压到空目录，拒绝越界路径和外部链接。来源、版本或校验无法确认时跳过该项，继续其余更新，最后说明原因。
3. 相同版本且入口正常就跳过。先在仓库外备份原文件、入口、配置和相关环境值，核实可恢复。备份失败、目标被占用或同名文件归属不明时停下该项。先试运行新副本，再在同一卷切换到固定位置。
4. 在新会话检查命令实际指向、版本、常用操作和配置读取，验证后再移除旧程序副本。失败时仅恢复仍匹配本次写入的项目，保留后续变化并报告冲突。最后列出成功、无需变更、跳过、失败和未验证项。
5. 卸载时仅移除确认属于目标的程序和入口，先检查共享依赖。默认保留配置、用户数据和其他工具的环境。

## 为需要转发或临时环境变量的工具编译入口

生成 shim 时优先用本机 MinGW GCC。没有 GCC 时，优先按上面的来源和 SHA256 校验规则下载匹配架构的 [TinyCC](https://bellard.org/tcc/)，完整解压到缓存，保留头文件和库。可复用已核验的同版缓存，无需全局安装。将 `$tccPath` 设为已核验的 `tcc.exe` 绝对路径。两者使用相同的宏，只有 GCC 使用 `-Os -s`。

每个原生 exe 用同一份 [shim.c](shim.c) 编译一次。目标相对 shim 所在目录解析，使用正斜杠。示例在 Skill 目录下用 PowerShell 7.3+ 的标准原生命令参数模式编译到新建的空目录。

```powershell
$PSNativeCommandArgumentPassing = 'Standard'
$gcc = Get-Command gcc.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($gcc) {
    $cc = $gcc.Source
    $ccFlags = @('-Os', '-s')
} else {
    if (-not $tccPath -or -not (Test-Path -LiteralPath $tccPath -PathType Leaf)) { throw 'TinyCC required' }
    $cc = $tccPath
    $ccFlags = @()
}
$stage = New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString()))
& $cc @ccFlags '-DADD_PKG_TARGET=L"../opt/git/cmd/git.exe"' ./shim.c -o "$stage/git.exe"
if ($LASTEXITCODE) { throw 'shim build failed' }
```

需要固定启动参数时，用 `ADD_PKG_ARGS` 传入编译时常量。常量按 Windows 命令行规则自行引用，不包含首尾空格。shim 直接创建进程，按原样保留调用者的引号和空参数。例如 [Send2Trash](../../../dotfiles/local/bin/README.md#send2trash-和-trash) 的两个入口可复用同一个编译结果。

```powershell
& $cc @ccFlags '-DADD_PKG_TARGET=L"../opt/send2trash/python.exe"' '-DADD_PKG_ARGS=L"-B -m send2trash"' ./shim.c -o "$stage/send2trash.exe"
if ($LASTEXITCODE) { throw 'shim build failed' }
Copy-Item -LiteralPath "$stage/send2trash.exe" -Destination "$stage/trash.exe" -ErrorAction Stop
```

单文件工具需要专用配置变量时也可用 shim。例如将 bat 原程序放在 `~/.local/opt/bat/bat.exe`，用下面的入口临时设置 `BAT_CONFIG_DIR`。优先保留调用者显式指定的目录，否则使用 `$XDG_CONFIG_HOME/bat`，未设置时回退到 `~/.config/bat`。更新时替换原程序，保留入口，用 `bat --config-dir` 复查。

```powershell
& $cc @ccFlags '-DADD_PKG_TARGET=L"../opt/bat/bat.exe"' '-DADD_PKG_CONFIG_VAR=L"BAT_CONFIG_DIR"' '-DADD_PKG_CONFIG_DIR=L"bat"' ./shim.c -o "$stage/bat.exe"
if ($LASTEXITCODE) { throw 'bat shim build failed' }
```

Zig 的入口在子进程中设置缓存目录。编译时加 `-DADD_PKG_USE_CACHE`，让同一套参数改用 `$XDG_CACHE_HOME` 和 `~/.cache`，保留调用者已有的 `ZIG_GLOBAL_CACHE_DIR`。

```powershell
& $cc @ccFlags '-DADD_PKG_TARGET=L"../opt/zig/zig.exe"' -DADD_PKG_USE_CACHE '-DADD_PKG_CONFIG_VAR=L"ZIG_GLOBAL_CACHE_DIR"' '-DADD_PKG_CONFIG_DIR=L"zig"' ./shim.c -o "$stage/zig.exe"
if ($LASTEXITCODE) { throw 'zig shim build failed' }
```

部署前确认真实目标位于预期软件目录内，不能指向 shim 自身、另一层 shim 或脚本。批处理入口保留原脚本的启动逻辑。若链接器不支持中文输出路径，先在纯 ASCII 临时路径编译。用同构目录测试参数、工作目录、标准流和退出码，再放入用户 bin。更新后目标相对路径不变就复用入口。

## 从 Scoop 迁移

先盘点全部安装、入口、环境引用、持久数据及遗留目录。保留原安装，优先按原版本在独立目录重建。目标已有同名软件时核对版本、配置和入口，不自动降级或覆盖。复制配置和数据时检查链接的真实目标，归属不明就保留并报告，不追随未知链接。

验证工具链能编译链接、Git 能操作临时仓库，其他应用逐项测试实际用途。检查 Git 凭据助手路径、开始菜单快捷方式、登录脚本和应用专用环境变量是否仍指向旧目录。

在排除 Scoop 路径和变量的会话中确认所有命令、依赖和数据均已独立，检查启动脚本与配置中残余引用。只要一项失败、跳过或未验证，就保留 Scoop、原入口及数据。全部通过且有明确卸载授权后才清除属于 Scoop 的入口和环境、卸载 Scoop，再用新会话复查。
