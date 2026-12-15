# Windows Emacs

Windows 主编辑器。使用原生 GUI 和 Evil，在 Windows Terminal 构建和调试。按键见[速查表](CHEATSHEET.html)。

## 启动

**资源管理器**里进入本地文件夹，按 `Ctrl+L`，输入 `emacs` 后回车。Emacs 会打开当前文件夹。
用实际磁盘目录测试，快速访问、搜索结果和压缩包等虚拟位置可能没有对应的工作目录。

**Windows Terminal** 里在 CMD + Clink 或 PowerShell 输入同一条命令。路径相对于当前终端目录解析。

| 命令 | 效果 |
| --- | --- |
| `emacs` 或 `emacs .` | 打开当前目录 |
| `emacs ..` 或 `emacs src` | 打开上级或指定目录 |
| `emacs README.md src\main.zig` | 一次打开多个文件 |
| `emacs src\main.zig:128` | 跳到第 128 行 |
| `emacs "中文 目录\说明.txt:12:3"` | 跳到第 12 行第 3 列，行列从 1 开始 |
| `emacs -n .` 或 `emacs --new-window .` | 在同一服务中新建图形窗口 |
| `emacs -w README.md` 或 `emacs --wait README.md` | 新建窗口并等待编辑完成，适合要求编辑器阻塞的工具 |
| `emacs -- -notes.txt` | 将以短横线开头的名称当作文件 |

普通目录显示 Dired 文件列表。打开 Git 工作区或其子目录时，右侧项目树从指定目录开始。
按回车展开子目录或在主窗口打开文件，`Ctrl+Alt+U` 回到上级列表，`Alt+B` 切换侧栏，`Alt+P` 搜索项目文件。
已有其他用途的右侧窗口时保留布局。同目录已打开的文件可留在主窗口，否则显示项目起始页。

在紧凑的 Dired 列表中，跨行选区的底色按 `m` 的文件标记范围显示，复制仍按实际选中的文字。
起始行计入范围。末行的文件名至少选中一个字符才计入，停在首字母前不会标记该文件。
按 `m` 标记文件，文件名前出现 `*`。按 `u` 取消标记，按 `Ctrl+G` 取消文本选区。
如果正在搜索，先退出搜索再取消选区。通过 `emacs` 重开已关闭的目录时，保留文件标记，清除旧文本选区。
其他窗口仍在显示该目录时保留选区。

首次访问自动启动服务，之后默认复用窗口，终端随即返回。关掉图形窗口后服务仍可复用。
等待模式下保存后执行 `M-x server-edit`（默认键 `C-x #`），多个文件依次完成。单独保存不会解除等待。
需要重启服务时先保存各缓冲区，再执行 `M-x save-buffers-kill-emacs`。没有开机启动任务。

直接使用 `emacs -Q`、`emacs -nw`、`emacs --batch`、`emacs --version` 或 `emacs --daemon` 时，
启动器将参数交给原生 Emacs。启动器的 `-n` 表示新窗口，完整的客户端选项请用 `emacsclient.exe`。
终端里显式指定 `emacs.exe` 可直接运行原生程序。图形客户端启动时仅清除子进程的 `TERM`，
避免自动化终端传入的 `TERM=dumb` 触发字符界面错误。

## 字体与配色

默认使用 Cascadia Mono 12 磅，中文和全角标点使用等线，缺少字体时分别回退到 Consolas 和微软雅黑。
在 96 DPI 下，英文宽 9 像素，汉字宽 18 像素，默认行高 24 像素。其他缩放比例下以实际渲染为准。

深蓝灰配色基于内置 Modus Vivendi。底栏用薄荷绿、浅蓝、淡紫和珊瑚色区分 Normal、Insert、Visual 和 Replace。
文件名后的 `*` 表示有未保存的修改，`RO` 表示只读。

- 临时缩放当前缓冲区用 `M-x text-scale-adjust`，按 `+`、`-` 或 `0` 调整或复位。
- 长期调整字体或字号时，改 [early-init.el](early-init.el) 的 `ws-font-family` 或 `ws-font-size`。
  配色和状态栏在 [ws-appearance.el](lisp/ws-appearance.el)。同步 Emacs 组后保存工作并重启服务。

## 日常使用

- `Alt+P` 打开项目文件。首次访问在空闲时用 fd 建清单，约十秒后再次查询时异步刷新。
  缓存最多六个项目。若外部新建了文件，用 `Ctrl+U` 在 Emacs 状态下传入前缀参数，或直接执行 `M-x consult-fd`。
- `Ctrl+Shift+F` 用 Consult 搜索，输入 `#double#src zig`。第一段交给 rg，后半段在结果中筛选。
  `Ctrl+C F` 固定一份字面量搜索结果，回车访问。默认跳过 Git 内部文件，超过一千列的行会被省略展示。
  需要查看完整长行时，先用 `Alt+;` 切换到 Emacs 状态，再用前缀参数执行 `ws-search`。
- `Ctrl+Shift+G` 打开 Git 变更清单。工作区、暂存区和新增文件分开列出。回车看当前文件，F7 定位变更，
  回车跳到工作文件，Alt+左箭头返回，m 标记已审，g 刷新，q 返回。标记只存于本次会话，按文件及暂存阶段区分。
  再次打开同一份工作区差异前核对内容和 Git 索引，刷新后重读。超过 4 MiB 的文件按大小及修改时间判断变化。
  单次输出超过四百万字符会提示。删除项没有工作文件。暂存后的工作区行号可能已变化，跳转会在附近比对文本。
- `Ctrl+C L` 复制项目相对路径与行号，`Ctrl+C Y` 同时复制选区或当前行。只写剪贴板，不发送数据。
  普通 Vim 复制删除与 Windows 剪贴板分开。外部工具改写文件后，未编辑的本地缓冲区自动重载，有未保存内容时先手动比对。
  Windows 上外部工具原子替换文件可能使原监听停止。当前可见且小于 2 MiB 的普通本地文件会短暂等候后重试，仍通过 Emacs 的自动重载检查。
- `Ctrl+F` 和 `Ctrl+B` 按实际行距翻页。未折行、等高的代码每整档滚动三行，精细输入保留原生取整后的像素距离。
  可选的计时模块读取 Windows 桌面刷新周期，按实际经过时间分配位移。动画期间请求 1 毫秒计时精度，
  按键、切换缓冲区或结束滚动时释放。缺少模块时整档使用普通定时器，精细输入走原生像素滚动。
  滚动时将垃圾回收阈值临时提高到 64 MiB，原设置更大时保留。空闲半秒后恢复，期间其他设置的改动优先。
- Windows 首选 GDI 绘制，保留 HarfBuzz 备选。当前行号与其他行号同色，让上下移动复用正文。
  若复杂文字显示异常，可在当前窗口用 `M-: (set-frame-parameter nil 'font-backend '(harfbuzz gdi))` 切回。
- 可信项目内用 `Ctrl+C S` 启动或重连 Eglot，后续同项目同语言可复用。Zig 需要同发布系列的 Zig 和 ZLS，
  使用 `zig-mode`，关闭保存时格式化、自动构建。手动补全用 `Alt+I`。诊断过期时重连并用终端验证。
  Windows 上仅在创建 ZLS 时将管道缓冲区提高到至少 1 MiB。F12 唯一命中直接跳转并居中，省去闪烁动画。
  本地 Zig 定义查询与打开文件时，在同一次跳转内复用当前目录的真实路径。目标文件仍单独解析。
  多个命中使用 Consult 选择，显示选择框前释放目录缓存。用 `Alt+左箭头` 返回。
  C/C++ 按需另装 clangd 并提供正确的编译数据库。其他语言也要有对应服务器，语法库只负责解析。
  对本地无版本控制的临时项目，Windows 下优先用 fd 枚举文件，供 Eglot 建立目录监听。Git 项目沿用原生后端。
- `Ctrl+C G` 为当前文件启用或关闭 Git 行标记，`Ctrl+C M` 打开 Magit。复杂操作前核对当前仓库。
  普通文件保留绝对行号。大文件降低显示及语言服务开销，超过 50 MiB 可选择 VLF 分块查看。
- 微软五笔在 Insert 和 Replace 之间保持输入选择，回 Normal 时请求切英。输入框单独处理。
  `M-x ws-input-current` 查看当前后端，失焦或不支持的布局会返回 unavailable。临时停用用 `M-x ws-input-mode`。

## 安装与恢复

按 [win-manage-pkg](../../.agents/skills/win-manage-pkg/SKILL.md) 核对便携包、签名、哈希和路径。
参考 [发行说明](https://ftp.jaist.ac.jp/pub/GNU/windows/emacs/emacs-31/README)。
验证版本为 GNU Emacs 31.1 x64 完整 AOT 包，内置 Lisp 有预编译代码，本机无 libgccjit 时扩展用字节码。
检查新版本的安全修复。未包含 [Flymake](https://www.openwall.com/lists/oss-security/2026/09/14/1)
及 [VHDL](https://www.openwall.com/lists/oss-security/2026/12/12/6) 修复前，仅使用可信项目。

1. 程序放在 `~/.local/opt/emacs`。保留仓库 shim 转发的 `emacs.exe`、`emacsclient.exe`、`emacsclientw.exe`、`runemacs.exe`，后两个用 GCC 的 `-mwindows`。按下文构建日常使用的两个入口。
2. 在独立配置中用 package.el 安装已验签的 GNU 和 NonGNU ELPA 包。目标为 `$XDG_DATA_HOME/emacs/elpa`。
   直接依赖为 evil、goto-chg、vertico、orderless、consult、marginalia、embark、corfu、diff-hl、magit、vlf、zig-mode、lua-mode、powershell。
   同时安装依赖 compat、cond-let、llama、with-editor、magit-section、reformatter。程序内置 seq 与 transient。
   在本机批准的包版本上运行 `M-x package-quickstart-refresh`，安装或更新后重新生成。启动时不联网下载。
3. 从 [tree-sitter-langs](https://github.com/emacs-tree-sitter/tree-sitter-langs/releases) 核验 Windows x64 语法包，
   将匹配语言的 DLL 放到 `$XDG_DATA_HOME/emacs/tree-sitter/libtree-sitter-语言.dll`。例如检查 `(treesit-ready-p 'c t)`。
4. 在仓库外空临时目录构建 [输入法模块](../local/src/emacs-ime/emacs-ime.c)。在检出根运行以下命令，先指定临时输出变量 `$out`。

```powershell
gcc -std=c11 -O2 -Wall -Wextra -Werror -shared -s -I "$HOME/.local/opt/emacs/include" dotfiles/local/src/emacs-ime/emacs-ime.c -o $out -limm32 -luser32
if ($LASTEXITCODE) { throw 'IME build failed' }
```

   临时加载确认模块接受本进程的前台窗口且拒绝无效窗口后，将成品放在 `$XDG_DATA_HOME/emacs/modules/emacs-ime.dll`。
   模块不存在时退回 Windows 内置 IME 开关。它对五笔转换位的判断有限。更新模块前先退出占用它的 Emacs。
5. 可选的[滚动计时模块](../local/src/emacs-frame/emacs-frame.c)也在仓库外构建。用新的临时输出路径 `$frameOut`。

```powershell
gcc -std=c11 -O2 -Wall -Wextra -Werror -shared -s -I "$HOME/.local/opt/emacs/include" dotfiles/local/src/emacs-frame/emacs-frame.c -o $frameOut -ldwmapi -lwinmm
if ($LASTEXITCODE) { throw 'Frame timer build failed' }
```

   在隔离的 GUI 中加载测试。确认滚动停止后 `(ws-frame-delay)` 返回 nil，再放入 `$XDG_DATA_HOME/emacs/modules/emacs-frame.dll`。
   停止 Emacs 服务并移走此文件即可恢复普通定时器。参见微软的[桌面时序](https://learn.microsoft.com/windows/win32/api/dwmapi/nf-dwmapi-dwmgetcompositiontiminginfo)和[计时精度](https://learn.microsoft.com/windows/win32/api/timeapi/nf-timeapi-timebeginperiod)说明。
6. 用 `$win-sync-config Emacs` 仅同步源文件。配置在 `$XDG_CONFIG_HOME/emacs`，历史和备份在 `$XDG_STATE_HOME/emacs`，缓存放在 `$XDG_CACHE_HOME/emacs`。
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

## 验收

在新开的 CMD 执行 `where.exe emacs`，在 PowerShell 执行 `Get-Command emacs -All`，首项应为 `emacs.com`。
用 `emacs --version` 核对原生输出。在含空格和中文的本地目录用资源管理器和终端分别打开，确认目录和窗口复用。
在临时 Git 项目中验证项目树、文件行列、多文件、新窗口及等待退出。

在已装好包的检出根运行测试，使用临时状态和缓存。测试期间不启动服务。

```powershell
$trial = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()))
$oldState = $env:XDG_STATE_HOME
$oldCache = $env:XDG_CACHE_HOME
try {
    $env:XDG_STATE_HOME = "$trial/state"
    $env:XDG_CACHE_HOME = "$trial/cache"
    emacs.exe -Q --batch -l dotfiles/emacs/early-init.el -l dotfiles/emacs/init.el `
        -l tests/emacs/ws-config-tests.el -l tests/emacs/ws-input-tests.el `
        -l tests/emacs/ws-review-tests.el -f ert-run-tests-batch-and-exit
    if ($LASTEXITCODE) { throw 'Emacs tests failed' }
} finally {
    $env:XDG_STATE_HOME = $oldState
    $env:XDG_CACHE_HOME = $oldCache
}
```

另在 GUI 检查中文路径、五笔候选框、快速 Esc 后移动、再进入 Insert 和 Replace、主动切英文、切换窗口、搜索、剪贴板、终端起点与定义跳转。
做性能回归时用同一临时仓库和相同语言服务器与上一次结果对照，分别报告操作完成与屏幕绘制的时点。
同屏、同窗口尺寸分别测试单步移动、精细滚轮、整档滚轮和冷启动语言服务器就绪后的首次 F12。
滚动只统计输入期间的正文变化帧、帧间隔 P95 和最长停顿。验证正反向、首尾、折行及键盘打断。
首次跳转另核对目标行和稳定正文，排除标签切换。桌面合成时间不含键盘硬件、传输和显示器发光时间。
