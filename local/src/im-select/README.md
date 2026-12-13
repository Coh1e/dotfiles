# im-select · Windows

[im-select.c](im-select.c) 用 Win32 和 IMM32 查询、设置前台控件的输入法模式。
命令行参考 [jsfaint/im-select](https://github.com/jsfaint/im-select)，以微软五笔为主要目标。
无需 aardio、模拟按键或常驻进程。它不切换键盘布局，也不更改系统语言列表。

## 从仓库根目录构建

用 `Get-Command gcc.exe` 检查 MinGW GCC。已有编译器直接用；若已安装但 PATH 未刷新，
先修复路径。缺少编译器时用 `scoop install mingw-winlibs`。确认
`%USERPROFILE%\.local\bin` 已联接到仓库的 `local\bin`。在普通用户 PowerShell 7 执行：

```powershell
$src = Get-Item -LiteralPath local/src/im-select/im-select.c
$exe = 'local/bin/im-select.exe'
$build = !(Test-Path -LiteralPath $exe -PathType Leaf) -or
    $src.LastWriteTimeUtc -gt (Get-Item -LiteralPath $exe).LastWriteTimeUtc
if (!$build) {
    & $exe --help
    $build = !$? -or $LASTEXITCODE -ne 0
}
if ($build) {
    gcc.exe -std=c11 -Os -Wall -Wextra -s $src.FullName -o $exe -limm32 -luser32
    if ($LASTEXITCODE) { throw 'im-select build failed' }
}
where.exe im-select.exe
if ($LASTEXITCODE) { throw 'Check the local/bin junction and PATH' }
```

首项应为当前用户的 `.local\bin\im-select.exe`。切换编译器或回退源码时可手动重编。
只提交源码，生成的 exe 由 Git 忽略。[VS Code 接入和验收](../../../vscode/README.md#输入法切换)。

## 接口

| 调用 | 行为 |
| --- | --- |
| `im-select` | 输出 `en` 或 `zh` |
| `im-select en` | 设为英文，已经是英文时不操作 |
| `im-select zh` 或 `im-select cn` | 设为中文，兼容两种参数 |
| `im-select --debug` | 显示进程 ID、输入语言、IME 开关和转换标志，末行是判定结果 |
| `im-select --code [en或zh]` | 仅对前台 Code.exe 有效，省略模式则查询 |

成功返回 0，参数错误返回 1，焦点不匹配、非目标语言或通信失败返回 2，无法确认目标状态
返回 3。设置成功不输出内容。调试时从终端直接运行查到的是终端；要查编辑器，先运行
`Start-Sleep -Seconds 3; im-select --code --debug`，在三秒内切到 VS Code 正文。

## 兼容范围

用 [ImmGetDefaultIMEWnd](https://learn.microsoft.com/windows/win32/api/imm/nf-imm-immgetdefaultimewnd)
取得焦点窗口的 IME，限时发送 `WM_IME_CONTROL`，以开启状态和 `IME_CMODE_NATIVE` 位
判断中文。仅调整原生输入位及开关，回读确认结果。美式键盘直接返回英文，不能靠此工具切入中文。

微软五笔已在本机 VS Code 中验证。微软拼音、搜狗等共用此路径，未逐一实测。
某些仅实现 TSF 的输入法可能不响应或返回固定值；在真实编辑器内手动切换中英文并比较
两次诊断输出。若无差异，不能据此认定兼容。程序和目标窗口应在相同的普通用户权限下运行。
