# 终端速查 —— 输入 ? 看这张表

`?`                                       打印整张表
`? rg`                                    只显示匹配行（±1 行上下文）

## 快速打开
`start "" .`                              资源管理器打开当前目录
`start "" "D:\path"`                      资源管理器打开指定目录
`explorer /select,"FILE"`                 资源管理器里定位文件
`nvim FILE`                               编辑；nvim +42 FILE 直接到第 42 行
`bat FILE`                                只读预览；bat -r 50:80 FILE 看片段
`chafa FILE.png`                          图片直接画在终端里
`7z l X.zip`                              看压缩包内容
`Ctrl+T`                                  选文件，把路径插到命令行
`Alt+C`                                   选目录并 cd

## 快速管终端
`wt -w 0 nt -d .`                         当前窗口新开标签，落在此目录
`wt -w 0 sp -d .`                         当前窗口分屏，落在此目录
`wt -d .`                                 新窗口，落在此目录
`Ctrl+Shift+T`                            新标签
`Ctrl+Shift+W`                            关分屏
`Alt+Shift+D`                             分屏（复制当前 pane）
`Alt+Shift+- / Alt+Shift++`               向下分屏 / 向右分屏
`Alt+Arrows`                              在分屏间切换
`Ctrl+Tab`                                切标签
`Ctrl+Shift+P`                            命令面板（所有 WT 动作都在这）
`Ctrl+R`                                  搜命令历史
`z foo`                                   zoxide 跳转；z - 回上一个目录
`zi`                                      交互选目录
`pushd X / popd`                          目录栈
`clink info`                              看 Clink 状态
`clink set NAME`                          改设置（写回 clink_settings）

## 快速处理文本
`rg PAT`                                  全文搜索（尊重 .gitignore）
`rg -t py PAT`                            只搜 python
`rg -g "*.md" PAT`                        限定 glob
`rg -l PAT`                               只列文件名
`rg -c PAT`                               每个文件计数
`rg -F PAT`                               字面量，不当正则
`rg -A3 -B3 PAT`                          带上下文
`rg -i PAT / rg -v PAT`                   忽略大小写 / 反向匹配
`rg -o PAT`                               只输出匹配部分
`rg --hidden --no-ignore PAT`             连隐藏和被忽略的文件一起搜
`rg --files`                              列所有文件
`nvim +N FILE`                            跳到第 N 行
`bat -r 50:80 FILE`                       只看 50-80 行

## 快速处理文件
`fd -e md`                                按扩展名
`fd -t d`                                 只列目录
`fd -d 1`                                 只看当前一层
`fd -H -I`                                含隐藏 + 不守 ignore
`fd --changed-within 1d`                  最近一天改过
`fd -x mv {} dest`                        每个结果执行一次
`fd -X 7z a out.zip`                      所有结果作为参数
`ren OLD NEW`                             改名
`del FILE / rd /s DIR`                    删除（永久，没有回收站）
`mkdir DIR`                               建目录
`echo %CD% | clip`                        复制当前目录

## 复制即用

选文件并打开（预览走 preview.cmd：目录 / 图片 / 压缩包 / 文本）：

```cmd
fd -t f | fzf --preview "preview.cmd {}" --bind "enter:execute(nvim {})+abort"
```

搜内容，选中后跳到对应行：

```cmd
rg -n --column PAT . | fzf --ansi --delimiter=: --nth=4.. --preview "preview.cmd {1} {2}" --bind "enter:execute(nvim +{2} {1})+abort"
```

选目录并 cd（fzf 只把结果写到标准输出，界面画在控制台，所以 for /f 能接住）：

```cmd
for /f "delims=" %i in ('fd -t d | fzf --preview "preview.cmd {}"') do @cd /d "%i"
```
