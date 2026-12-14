# Agents

这里保存跨项目使用的个人技能。[`$win-sync-config agents`](../../.agents/skills/win-sync-config/SKILL.md)
将 `skills/` 下的技能同步到本机 `%USERPROFILE%\.agents\skills`。本页只供阅读。

维护 Windows 环境的技能放在仓库根目录的 [`.agents/skills/`](../../.agents/skills/)，不随个人技能部署。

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
新增技能时将入口和配套资源放在同一技能目录，符合规则的文件自动纳管。
可在上表补充用途，表格不决定同步范围。登录凭据、会话记录和工具缓存留在本机。

同步后在新 Codex 会话输入 `$` 检查技能是否可选。恢复时指明备份批次和技能路径，见[同步与恢复](../../README.md#日常使用)。
