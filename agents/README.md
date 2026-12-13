# Agents

`%USERPROFILE%\.agents` 是普通目录。AI 按[受管文件清单](../AGENTS.md#受管文件清单)复制 Agents 组的文件。[AGENTS.md](AGENTS.md) 保存用户级协作约定。
本仓库自身的修改规则见 [根 AGENTS.md](../AGENTS.md)。

## 个人技能

在 Codex 输入 `$` 选择技能，也可以直接写技能名和需求，例如 `$grill 我想给编辑器增加多标签页`。

| 入口 | 用途 |
| --- | --- |
| [`$grill`](skills/grill/SKILL.md) | 一次追问一个问题，结束时整理共识并提出 SPEC 修改建议 |
| [`$recap`](skills/recap/SKILL.md) | 区分已决定事项、待决问题、建议和承诺的行动 |
| [`$what-next`](skills/what-next/SKILL.md) | 判断当前阻碍，推荐一个下一步或建议结束 |
| [`$to-spec`](skills/to-spec/SKILL.md) | 综合当前讨论，经授权后增量更新项目根目录的 SPEC.md |
| [`$handoff`](skills/handoff/SKILL.md) | 将接手说明写入系统临时目录，供下一次会话读取 |
| [`$retro`](skills/retro/SKILL.md) | 根据实际协作摩擦提出改进建议 |

技能可独立使用。每个技能一个目录，目录名与 `SKILL.md` 中的 `name` 一致。
新增技能时同步更新根清单和验收说明。登录凭据、会话记录和工具缓存留在本机。

## 迁移与回退

按[根操作指南](../AGENTS.md#旧联接迁移)处理旧入口，保留本机独有文件。
重新部署后在新会话验证技能。恢复单个文件见[备份说明](../AGENTS.md#按差异执行)。
