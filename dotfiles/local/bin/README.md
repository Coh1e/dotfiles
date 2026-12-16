# local/bin

按 [新机准备](../../../README.md#新机准备) 确认 `%USERPROFILE%\.local\bin` 已加入用户 PATH。
[配置同步](../../../.agents/skills/win-sync-config/SKILL.md)的 Preview 组只复制这里的 `*.cmd`。用 `where.exe preview.cmd` 核对命中的入口。
下列程序由[软件管理](../../../.agents/skills/win-manage-pkg/SKILL.md)单独安装和验证，程序、构建产物和备份都留在仓库外。

## 入口取舍

Windows 的用户 PATH 只需收录一次 `~/.local/bin`。这个目录保持单层，CMD、Clink、管道和 `fd -X` 共用同一批入口。`start.cmd` 和 Clink Lua 都不调整 PATH 顺序。

- 独立程序直接使用原文件。需要转发、改名、固定参数或专用环境时，优先用 [shim.c](../../../.agents/skills/win-manage-pkg/shim.c) 直达 `~/.local/opt` 中的真实程序。
- 新增命令先用 `where.exe` 查重名，再确认谁会按名称调用它。只给日常命令和构建工具主动查找的程序建入口。偶尔用到的工具可直接按完整路径运行。
- 更新时核对已有 shim 的目标和实际调用。安装包新增的 exe 默认留在原目录。精简前按目标确认归属并备份原入口，恢复时只补回缺失且无冲突的文件。

原有 37 个 shim 加上 Rust、Go 和 clangd 的 10 个入口，共 **47 个**。真实程序和 DLL 均留在 `~/.local/opt`。独立程序、脚本和自制启动器另计。

| 来源 | 公共入口 | 数量 |
| --- | --- | ---: |
| [GNU coreutils](#gnu-coreutils) | 文件操作和文本处理，见下方清单 | 12 |
| [WinLibs](#winlibs) | 编译、调试、构建和测试，见下方清单 | 13 |
| Git for Windows | `git` `sh` `git-bash` `gpg` | 4 |
| [Emacs](#emacs) | `emacs.exe` `emacsclient.exe` | 2 |
| [Send2Trash](#send2trash-和-trash) | `trash` `send2trash` | 2 |
| [预览](#previewcmd)和[终端启动](../../clink/start.cmd) | `7z` `bat` `fastfetch` | 3 |
| [Zig](../../vscode/README.md) | `zig` | 1 |
| [Rust GNU](#rust-和-go) | `rustc` `rustdoc` `cargo` `rustfmt` `cargo-fmt` `cargo-clippy` `rust-analyzer` | 7 |
| [Go](#rust-和-go) | `go` `gofmt` | 2 |
| LLVM | `clangd` | 1 |

**更新后无需补回的入口**

- Git 的 `bash`、`git-gui`、`gitk`、`scalar`。本机 CMD 先命中 System32 的 `bash.exe`。打开 Git Bash 用 `git-bash`，在当前终端运行 Git 的 Bash 可用 `"%USERPROFILE%\.local\opt\git\bin\bash.exe"`。
- GnuPG 的 `gpg-agent`、`gpg-connect-agent`、`gpgconf`、`pinentry`。实测在测试进程的 PATH 中排除用户 bin 后，Git 子进程仍能在随附的 `usr/bin` 中找到这些程序。签名和口令交互需按实际密钥配置另验。
- Emacs 的 `emacsclientw`、`runemacs`，7-Zip 的 `7zFM`、`7zG`，以及 `flashfetch`。图形启动器直接定位客户端，压缩包预览使用 `7z`，终端欢迎信息使用 `fastfetch`。

外部脚本若直接按名称调用已撤下的程序，可改用完整路径。确有多个项目需要同一命令时，再补回对应 shim 并更新本页。

## GNU coreutils

复用 [Git for Windows](https://gitforwindows.org/) 的 `~/.local/opt/git/usr/bin` 和随附的 MSYS 运行库。
在 `~/.local/bin` 中为以下命令分别编译 shim。

```text
ls cat cp mv touch head tail wc gsort uniq cut du
```

这批命令中只有 `sort` 与 System32 重名。CMD 先找到系统的 `sort.exe`，用户 bin 里的同名 shim 就没有机会运行。旧方案用单独的子目录和 Clink Lua 把 GNU 版排到前面，导致普通 CMD 和 Clink 对同一条命令的解析不同。

现在保留系统的 `sort.exe`，用 `gsort.exe` 调 GNU 版。其余 11 个入口与目标同名。旧入口从子目录移到顶层时，相对目标少一级，必须重新编译。

在[软件管理技能](../../../.agents/skills/win-manage-pkg/SKILL.md#为需要转发或临时环境变量的工具编译入口)目录编译到仓库外的空暂存目录。例如准备 `cp` 和 `gsort` 两个入口。

```powershell
gcc -Os -s '-DADD_PKG_TARGET=L"../opt/git/usr/bin/cp.exe"' ./shim.c -o "$stage/cp.exe"
if ($LASTEXITCODE) { throw 'shim build failed' }
gcc -Os -s '-DADD_PKG_TARGET=L"../opt/git/usr/bin/sort.exe"' ./shim.c -o "$stage/gsort.exe"
if ($LASTEXITCODE) { throw 'shim build failed' }
```

更新 Git 后在普通 CMD 和 CMD + Clink 分别执行 `where sort gsort`、`gsort --version` 和 `fd -tf | gsort`，再按 [Clink 验收步骤](../../clink/README.md#验收)测试文件操作。PowerShell 中的 `cp`、`ls` 等名称可能是别名，可用 `cp.exe`、`ls.exe` 明确调用。

## Rust 和 Go

从 Rust 官方 stable 清单选 `x86_64-pc-windows-gnu`，合并同版 rustc、rust-std、rust-mingw、cargo、rustfmt、clippy、rust-analyzer 和通用 rust-src 到 `~/.local/opt/rust`。无需 rustup 或 MSVC。Go 官方 windows-amd64 ZIP 的 go 目录放在 `~/.local/opt/go`。clangd 的 bin 和 lib 一同放在 `~/.local/opt/clangd`。上表入口指向各自的 `bin/<命令>.exe`。gopls 从官方 Go 模块构建，独立程序放用户 bin。

用 `rustc -vV` 核对 host。在临时目录执行 `cargo new hello`，进入 hello 后运行 `cargo run`、`cargo fmt --check`、`cargo clippy` 和 `cargo test`。Cargo 通过 PATH 找两个子命令，clippy-driver 留在原目录。

用 `go env GOROOT CC CGO_ENABLED` 核对 Go 目录、gcc 和 1。在空目录用 `go mod init example.org/hello`，写入 main.go 后运行 `gofmt -w main.go`、`go run .` 和 `go test ./...`。用含 `import "C"` 的示例检查 MinGW 链接。

## WinLibs

WinLibs 从 92 个 shim 初步缩到 19 个，经过隔离构建验证后保留以下 **13 个**。完整工具链位于 `~/.local/opt/mingw-winlibs/bin`。

| 用途 | 入口 |
| --- | --- |
| 编译和调试 | `gcc` `g++` `gdb` |
| 构建和测试 | `cmake` `ctest` `ninja` `make` `mingw32-make` |
| 静态库和链接时优化 | `ar` `ranlib` `gcc-ar` `gcc-ranlib` |
| Windows 资源编译 | `windres` |

实测 CMake 的 `MinGW Makefiles` 生成器需要按名找到 `mingw32-make`，只保留 `make` 会失败。启用链接时优化（IPO/LTO）的静态库构建还要用 `gcc-ar` 和 `gcc-ranlib`。编译器能自行定位的内部程序留在工具链中。

撤下 `ld`、`dlltool`、`nm`、`objcopy`、`objdump`、`strip`。用 `gcc -print-prog-name=ld` 等命令可核对 GCC 定位到的工具链内部路径。已有 CMake 缓存若指向旧 shim，先在新构建目录重新配置。需要独立运行时可用 `"%USERPROFILE%\.local\opt\mingw-winlibs\bin\objdump.exe" -p app.exe`。

**构建验收**　实测 GCC 16.2.0 与 CMake 4.4.4 通过以下检查。更新工具链后可按同样范围复查。

1. 在测试进程中只保留系统目录和候选入口，确认上面 6 个命令均无法通过 PATH 找到。用 `make` 单独编译 C 源文件。
2. 用 `Ninja` 和 `MinGW Makefiles` 分别生成项目，各在新目录将 `CMAKE_INTERPROCEDURAL_OPTIMIZATION` 设为 `OFF` 和 `ON`。四组都编译 C 静态库、DLL、导入库、Windows 资源和 C++ 程序，运行 CTest，再安装到临时目录并运行。用 GDB 读取生成的程序。
3. 仅用 13 个 WinLibs 入口和系统目录，按 [Emacs 构建说明](../../emacs/MAINTENANCE.md)和 [im-select 构建说明](../src/im-select/README.md)编译两个启动器、两个 Emacs 模块和 `im-select.exe`。

这次 C++ 样本静态链接了运行库。动态链接的程序仍需按项目提供 `libstdc++-6.dll` 等运行库。给编译器建 shim 无法解决生成程序的 DLL 搜索问题。

## F2

用 [F2 官方发行版](https://github.com/ayoisaiah/f2/releases) 的 Windows 单文件程序作为 `~/.local/bin/f2.exe`。用 `f2 --version` 核对，先在练习目录用 `f2 -f "[ ]+" -r "_"` 预演。加 `-x` 执行，再在原目录用 `f2 -u` 预演撤销、`f2 -ux` 执行撤销。只保留最近一批映射。

## Send2Trash 和 trash

[Send2Trash](https://pypi.org/project/Send2Trash/) 使用独立的 [Python 嵌入版](https://www.python.org/downloads/windows/)，程序与已校验 wheel 中的包放在 `~/.local/opt/send2trash`。保留嵌入版的 `._pth` 隔离路径，确认包含当前目录。无需系统 Python。

按[固定参数示例](../../../.agents/skills/win-manage-pkg/SKILL.md#为需要转发或临时环境变量的工具编译入口)编译一次，生成 `~/.local/bin/send2trash.exe` 和 `~/.local/bin/trash.exe`。两者都直接转发到 `../opt/send2trash/python.exe`，固定参数为 `-B -m send2trash`。用 `trash --help` 和 `send2trash --help` 检查，批处理也能调用。

只在可回收的本地卷上用新建空文件测试 `trash -- "临时 样本.txt"`，核对回收站内容。网络盘、移动盘、超大文件及系统设置会影响可恢复性。`del` 的行为不变。

恢复时核对本批新建文件的哈希，只移除仍匹配的入口和安装文件。若更新覆盖了已有文件，按对应备份恢复，保留后续改动。重新打开终端生效。

## emacs

终端的 `emacs.com` 与资源管理器的 `emacs-open.exe` 共用[启动器源码](../src/emacs-launch/emacs-launch.c)。
按 [Emacs 说明](../../emacs/MAINTENANCE.md) 在仓库外编译安装并登记当前用户的 App Paths。
两个入口均位于本机 `~/.local/bin`，不纳入 Preview 同步。它们直接调用 `~/.local/opt/emacs/bin` 里的程序。另保留 `emacs.exe` 和 `emacsclient.exe` 两个 shim，供批量测试及需要原生参数的命令使用。

## im-select.exe

Windows 中文输入法的中英文模式开关。运行 `im-select` 查询，`im-select en` 或
`im-select zh` 指定状态。程序作用于前台窗口，VSCodeVim 调用时附加 `--code`。
只提交[源码与编译说明](../src/im-select/README.md)，exe 在本机 `%USERPROFILE%\.local\bin` 生成。

## preview.cmd

fzf 的预览分派器，用法 `preview.cmd <路径> [行号]`：

| 目标           | 处理 |
| -------------- | ---- |
| 目录           | `fd --max-depth 1 --color=always` 一列，带颜色 |
| 图片（png/jpg/gif/bmp/webp/svg/ico/tif/avif/qoi…） | `chafa` 半块字符，尺寸按 `FZF_PREVIEW_COLUMNS` × `FZF_PREVIEW_LINES` 自适应 |
| 压缩包（zip/7z/rar/tar/gz/tgz/bz2/xz/zst/whl/jar/nupkg） | `7z l -ba` |
| 其余文本       | `bat`：前 400 行；给了行号就取 `行号±12` 并高亮该行 |

设计要点：

- 依赖缺失时**降级不报错**：没有 `chafa` / `7z` 就回落到 `bat` 分支；
- `fd` 给目录加了尾斜杠，脚本先归一化再判断属性（`%%~aa` 首字符 `d` 即目录）；
- fzf 会把预览面板尺寸导出为环境变量，所以图片永远填满面板且不溢出；
- 文件不存在时只打印路径和 `[missing]`，不产生错误输出。

## 加分支

1. 在对应位置加扩展名判断（图片和压缩包各有一行 `for %%e in (...)`）；
2. 分支里先用 `where <程序> >nul 2>nul || goto :text` 做降级；
3. 注释只能用英文（原因见根 `AGENTS.md`）；
4. 在这里的表格里补一行。

## 调试

`preview.cmd <某个文件>` 可以脱离 fzf 直接在终端跑，看到的就是预览面板里的内容。
图片分支要手动给尺寸时：

```cmd
set FZF_PREVIEW_COLUMNS=60
set FZF_PREVIEW_LINES=30
preview.cmd photo.jpg
```
