# Windows Emacs 维护手册

[使用手册](README.md) · [安装与恢复](#安装与恢复) · [构建启动器](#构建和恢复-emacs-命令) · [验收](#验收)

## 本机布局

| 位置 | 用途 |
| --- | --- |
| `$XDG_CONFIG_HOME/emacs` | 两个入口和 `lisp/my-*.el`，由仓库同步 |
| `$XDG_DATA_HOME/emacs` | `elpa/` 包、`tree-sitter/` 语法库、`modules/` 原生模块 |
| `$XDG_CACHE_HOME/emacs` | 包快速启动文件和原生编译缓存 |
| `$XDG_STATE_HOME/emacs` | 历史、书签、自动保存、编辑备份和 Customize 输出 |
| `$XDG_STATE_HOME/dotfiles` | 配置同步登记和按批次保存的旧副本 |

安装前先检查以上目录与 `~/.local/bin` 的实际位置。配置同步只处理源码，包、语法库、动态模块和命令入口单独维护。仓库内的使用手册、维护手册和测试无需部署。

## 安装与恢复

安装前核对便携包、签名、哈希和目标路径。
参考 [发行说明](https://ftp.jaist.ac.jp/pub/GNU/windows/emacs/emacs-31/README)。
验证版本为 GNU Emacs 31.1 x64 完整 AOT 包，内置 Lisp 有预编译代码，本机无 libgccjit 时扩展用字节码。
检查新版本的安全修复。未包含 [Flymake](https://www.openwall.com/lists/oss-security/2026/09/14/1)
及 [VHDL](https://www.openwall.com/lists/oss-security/2026/12/12/6) 修复前，仅使用可信项目。

1. 程序放在 `~/.local/opt/emacs`。按[入口取舍](../local/bin/README.md#emacs)仅为 `emacs.exe` 和 `emacsclient.exe` 保留通用 shim。按下文构建日常使用的两个启动器。图形启动器直接调用安装目录中的 `emacsclientw.exe`，无需给它或 `runemacs.exe` 另建 shim。
2. 在独立配置中用 package.el 安装已验签的 GNU 和 NonGNU ELPA 包。目标为 `$XDG_DATA_HOME/emacs/elpa`。
   安装 evil、evil-collection、goto-chg、diff-hl、vlf、zig-mode、lua-mode、powershell 及 zig-mode 的依赖 reformatter。
   在本机批准的包版本上运行 `M-x package-quickstart-refresh`，安装或更新后重新生成。启动时不联网下载。
3. 从 [tree-sitter-langs](https://github.com/emacs-tree-sitter/tree-sitter-langs/releases) 核验 Windows x64 语法包，
   将匹配语言的 DLL 放到 `$XDG_DATA_HOME/emacs/tree-sitter/libtree-sitter-语言.dll`。例如检查 `(treesit-ready-p 'c t)`。

### 构建原生模块

在仓库外空临时目录构建 [输入法模块](../local/src/emacs-ime/emacs-ime.c)。在检出根运行以下命令，临时构建目录不放入仓库。

```powershell
$build = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()))
$out = Join-Path $build emacs-ime.dll
$frameOut = Join-Path $build emacs-frame.dll
gcc -std=c11 -O2 -Wall -Wextra -Werror -shared -s -I "$HOME/.local/opt/emacs/include" dotfiles/local/src/emacs-ime/emacs-ime.c -o $out -limm32 -luser32
if ($LASTEXITCODE) { throw 'IME build failed' }
```

临时加载确认模块接受本进程的前台窗口且拒绝无效窗口后，将成品放在 `$XDG_DATA_HOME/emacs/modules/emacs-ime.dll`。
模块不存在时退回 Windows 内置 IME 开关。它对五笔转换位的判断有限。更新模块前先退出占用它的 Emacs。

可选的[滚动计时模块](../local/src/emacs-frame/emacs-frame.c)也在仓库外构建。用新的临时输出路径 `$frameOut`。

```powershell
gcc -std=c11 -O2 -Wall -Wextra -Werror -shared -s -I "$HOME/.local/opt/emacs/include" dotfiles/local/src/emacs-frame/emacs-frame.c -o $frameOut -ldwmapi -lwinmm
if ($LASTEXITCODE) { throw 'Frame timer build failed' }
```

在隔离的 GUI 中加载测试。确认滚动停止后 `(my-frame-delay)` 返回 nil，再放入 `$XDG_DATA_HOME/emacs/modules/emacs-frame.dll`。
停止 Emacs 服务并移走此文件即可恢复普通定时器。参见微软的[桌面时序](https://learn.microsoft.com/windows/win32/api/dwmapi/nf-dwmapi-dwmgetcompositiontiminginfo)和[计时精度](https://learn.microsoft.com/windows/win32/api/timeapi/nf-timeapi-timebeginperiod)说明。

### 同步与恢复

按 [配置同步规则](../../.agents/skills/win-sync-config/SKILL.md)，用 `$win-sync-config Emacs` 仅同步源文件。配置在 `$XDG_CONFIG_HOME/emacs`，历史和备份在 `$XDG_STATE_HOME/emacs`，缓存放在 `$XDG_CACHE_HOME/emacs`。
不把包、DLL、服务器文件、历史、日志或缓存纳入仓库。旧的个人 .emacs 或 .emacs.d 可能影响配置定位。
需要恢复时按同步批次逐件核对，保留后续改动。首次安装可在退出服务后移走本次新增的入口、程序和未变的配置，保留个人数据。

### 构建和恢复 emacs 命令

在检出根使用 MinGW GCC，从同一份[启动器源码](../local/src/emacs-launch/emacs-launch.c)分别构建控制台和图形程序。
成品只在本机保留。先在仓库外的空目录构建，下面的 `$outDir` 是临时目录。

```powershell
$outDir = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()))
$src = 'dotfiles/local/src/emacs-launch/emacs-launch.c'
$flags = '-std=c11','-Os','-s','-Wall','-Wextra','-Werror','-municode','-Wl,--no-insert-timestamp'
gcc @flags -mconsole $src -o "$outDir/emacs.com"
if ($LASTEXITCODE) { throw 'Console build failed' }
gcc @flags -mwindows -DWS_EXPLORER $src -o "$outDir/emacs-open.exe"
if ($LASTEXITCODE) { throw 'GUI build failed' }
```

先核对现有命令、同名文件和注册项，记录原值并备份、校验。确认目标无占用后按下表安装。
启动器从自身位置找到相邻的 `../opt/emacs/bin`，不要将程序单独移到其他目录。

| 入口 | 本机位置与解析方式 |
| --- | --- |
| CMD 和 PowerShell | `~/.local/bin/emacs.com` 调用 `emacsclient.exe`。已有 PATH 包含此目录，PATHEXT 中 `.COM` 排在 `.EXE` 前面 |
| 资源管理器 | `~/.local/bin/emacs-open.exe` 调用 `emacsclientw.exe`。设置 `HKCU\Software\Microsoft\Windows\CurrentVersion\App Paths\emacs.exe` 默认值为图形入口的绝对路径，类型为 `REG_SZ` |

无需修改系统 PATH、文件关联或终端配置档。回退时先核对当前值和文件哈希，仅恢复本次修改的默认值及两个入口。
原先不存在的项仅在仍为本次版本时移除，注册表键还含其他内容时保留键。配置文件按对应备份批次单独恢复。

### 服务与命令分派

需要重启服务时先保存各缓冲区，再执行 `M-x save-buffers-kill-emacs`。没有开机启动任务。

直接使用 `emacs -Q`、`emacs -nw`、`emacs --batch`、`emacs --version` 或 `emacs --daemon` 时，
启动器将参数交给原生 Emacs。启动器的 `-n` 表示新窗口，完整的客户端选项请用 `emacsclient.exe`。
终端里显式指定 `emacs.exe` 可直接运行原生程序。图形客户端启动时仅清除子进程的 `TERM`，
避免自动化终端传入的 `TERM=dumb` 触发字符界面错误。

## 显示与滚动

默认使用 Cascadia Mono 12 磅，中文和全角标点使用等线，缺少字体时分别回退到 Consolas 和微软雅黑。
在 96 DPI 下，英文宽 9 像素，汉字宽 18 像素，默认行高 24 像素。其他缩放比例下以实际渲染为准。

深蓝灰配色基于内置 Modus Vivendi。底栏用薄荷绿、浅蓝、淡紫和珊瑚色区分 Normal、Insert、Visual 和 Replace。
文件名后的 `*` 表示有未保存的修改，`RO` 表示只读。

- 临时缩放当前缓冲区用 `M-x text-scale-adjust`，按 `+`、`-` 或 `0` 调整或复位。
- 长期调整字体或字号时，改 [early-init.el](early-init.el) 的 `my-font-family` 或 `my-font-size`。
  配色和状态栏在 [my-appearance.el](lisp/my-appearance.el)。同步 Emacs 组后保存工作并重启服务。

- 未折行、等高的代码每整档滚轮滚动三行，精细输入保留原生取整后的像素距离。
  可选的计时模块读取桌面刷新周期，按实际经过时间分配位移。动画期间请求 1 毫秒计时精度，
  按键、切换缓冲区或结束滚动时释放。缺少模块时整档使用普通定时器，精细输入走原生像素滚动。
  滚动时将垃圾回收阈值临时提高到 64 MiB，原设置更大时保留。空闲半秒后恢复，期间其他设置的改动优先。
- Windows 首选 GDI 绘制，保留 HarfBuzz 备选。当前行号与其他行号同色。
  若复杂文字显示异常，可在当前窗口用 `M-: (set-frame-parameter nil 'font-backend '(harfbuzz gdi))` 切回。

## 验收

在新开的 CMD 执行 `where.exe emacs`，在 PowerShell 执行 `Get-Command emacs -All`，首项应为 `emacs.com`。
用 `emacs --version` 核对原生输出。在含空格和中文的本地目录用资源管理器和终端分别打开，确认目录和窗口复用。
在临时项目中分别打开项目根目录和子目录，确认 Dired 可用 `C-x b` 切换且没有自动分屏。
从文件和 Dired 中分别执行 `M-x my-terminal`，核对终端起始目录。在终端新建文件，用 `emacs 文件名` 在原会话中打开。
另验证文件行列、多文件、新窗口及等待退出。资源管理器请用真实磁盘目录，快速访问、搜索结果和压缩包可能不提供工作目录。

| 检查项 | 使用临时样本观察 |
| --- | --- |
| 关闭确认 | 分别用 `C-x C-c`、`:q` 和标题栏关闭。选 `c` 后窗口和修改保留，选 `d` 后重开匹配原文，选 `s` 后磁盘包含修改 |
| 多文件 | 用独立测试服务打开两个修改过的文件，关闭最后的框架。先选 `d` 再选 `c`，两份编辑均应保留 |
| 源码阅读 | 用小型 Rust、Zig、C、C++、Go 文件检查高亮、`C-c i` 和当前函数。`C-c w` 往返两次，内容和修改标记不变 |
| 项目跳转 | 按[工具链说明](../local/bin/README.md#rust-和-go)核对可执行文件。在可信项目启动 `my-language-start`，等待索引后检查定义、返回及引用 |
| 配置来源 | 用 `C-h v my-config` 查看当前入口目录，核对包、缓存和历史没有写入仓库 |

在已装好包的检出根运行测试，使用临时状态和缓存。测试期间不启动服务。

```powershell
$trial = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()))
$oldState = $env:XDG_STATE_HOME
$oldCache = $env:XDG_CACHE_HOME
try {
    $env:XDG_STATE_HOME = "$trial/state"
    $env:XDG_CACHE_HOME = "$trial/cache"
    emacs.exe -Q --batch -l dotfiles/emacs/early-init.el -l dotfiles/emacs/init.el `
        -l tests/emacs/my-config-tests.el -l tests/emacs/my-input-tests.el `
        -f ert-run-tests-batch-and-exit
    if ($LASTEXITCODE) { throw 'Emacs tests failed' }
} finally {
    $env:XDG_STATE_HOME = $oldState
    $env:XDG_CACHE_HOME = $oldCache
}
```

另在 GUI 检查中文路径、五笔候选框、快速 Esc 后移动、再进入 Insert 和 Replace、主动切英文、切换窗口、当前文件搜索、行标记与定义跳转。
做性能回归时用同一临时仓库和相同语言服务器与上一次结果对照，分别报告操作完成与屏幕绘制的时点。
同屏、同窗口尺寸分别测试单步移动、精细滚轮、整档滚轮和冷启动语言服务器就绪后在 Emacs 状态下的首次 `M-.` 跳转。
滚动只统计输入期间的正文变化帧、帧间隔 P95 和最长停顿。验证正反向、首尾、折行及键盘打断。
首次跳转另核对目标行和稳定正文，排除标签切换。桌面合成时间不含键盘硬件、传输和显示器发光时间。
