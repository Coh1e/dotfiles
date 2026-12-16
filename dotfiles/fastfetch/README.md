# fastfetch

AI 按[同步规则](../../.agents/skills/win-sync-config/SKILL.md)部署欢迎信息配置。由 `clink/start.cmd` 在 `clink inject` 之前调用：

```cmd
fastfetch --config "%XDG_CONFIG_HOME%\fastfetch\config.jsonc"
```

## 配置要点

- `logo.type: none` —— 不画发行版 logo，纯文本，少占行；
- 只显示五项：`os` / `kernel` / `uptime` / `cpu` / `memory`（机器相关的都在这里，
  主机名、shell、终端之类的心知肚明，省掉）；
- `display.separator: "  "` + `key.width: 9` —— 键名右对齐成一列，值不抖动；
- `$schema` 指向上游 JSON schema，编辑器里改这个文件有补全和校验。

## 改

加 / 删模块就改 `modules` 数组（模块名见 `fastfetch --list-modules`），改完直接跑：

```cmd
fastfetch --config "%XDG_CONFIG_HOME%\fastfetch\config.jsonc"
```

要关闭欢迎信息，在 [start.cmd](../clink/start.cmd) 的 `fastfetch --config` 行首加 `rem `，同步 Clink 后新开终端。
