# local/bin

按 [新机准备](../../../README.md#新机准备) 确认 `%USERPROFILE%\.local\bin` 已加入 PATH，
由 AI 按[同步规则](../../../.agents/skills/win-sync-config/SKILL.md)复制 `preview.cmd`，用 `where.exe preview.cmd` 核对实际命中的入口。`start.cmd` 不改 PATH。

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
