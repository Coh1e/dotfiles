# Coh1e 的 Emacs 配置

这是我的 Emacs 31 个人配置。仓库内容**就是** `~/.emacs.d` 目录本身：在本机它位于
`D:\Projects\emacs.d`，通过 Windows 目录联接（junction）映射成 `C:\Users\Neo\.emacs.d`。
因此这里改什么，Emacs 启动时就读到什么，不需要额外的同步脚本。

## 文件

| 文件 | 作用 |
| --- | --- |
| `early-init.el` | 启动早期：GC / 文件名处理器调优、首帧外观、默认字体与中文字体回退 |
| `init.el` | 主体：包管理、编辑器设置、evil 键位、类 VSCode 外观、补全、LSP、dired 等 |
| `custom.el` | Customize 写入的变量（主要是 `package-selected-packages`），一并入库便于换机 |

## 不入库的内容

下面这些是 Emacs 运行时产生的派生数据，已被 `.gitignore` 排除，删掉也能自动重建：

- `elpa/` —— 已安装的第三方包，由 `init.el` 里的 `my/install-packages` 重新安装
- `eln-cache/` —— native-comp 编译缓存
- `var/` —— backup / auto-save / recentf / history / places
- `transient/`、`url/`、`auto-save-list/`、`bookmarks*`、`*.bak-*`、`*~`、`*.elc`

## 在新机器上复原

```powershell
git clone https://github.com/Coh1e/emacs.d.git "$HOME\.emacs.d"
```

Windows 上如果想把仓库放在别的盘（本机的做法），克隆后建联接即可：

```powershell
git clone https://github.com/Coh1e/emacs.d.git D:\Projects\emacs.d
New-Item -ItemType Junction -Path "$HOME\.emacs.d" -Target D:\Projects\emacs.d
```

之后正常启动 Emacs。首次启动会从清华 MELPA 镜像把 `my/packages` 里的包装齐
（需要网络）；没有网络时用 `MY_EMACS_OFFLINE=1 emacs` 跳过安装。

## 日常同步

```powershell
git add -A
git commit -m "Tweak something"
git push
```

## 说明

- 需要 Emacs 29.1+，本机用的是 31.1。
- Nerd 图标字体（Symbols Nerd Font Mono）是可选依赖，没装会自动退回纯文字。
- `custom.el` 是 Customize 界面写出的文件，出现 diff 属正常。
- 这是个人配置，键位和外观按自己习惯调过，仅供参考，不保证合你口味。
