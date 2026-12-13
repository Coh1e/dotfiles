# Agents

`%USERPROFILE%\.agents` 整体联接到本目录。[AGENTS.md](AGENTS.md) 保存用户级协作约定。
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
Git 默认只收录本说明、全局约定和各技能的 `SKILL.md`。登录凭据、会话记录和工具缓存留在本机。

## 迁移与回退

按 [根操作指南](../AGENTS.md#按差异执行) 检查 Agents。入口缺失时直接按清单创建。
已有非空普通目录时，先停止相关写入，对比全局约定和技能，合并需要保留的差异，勿复制凭据和缓存。
确认 `.agents.before-dotfiles` 未占用后在 CMD 执行 `ren "%USERPROFILE%\.agents" ".agents.before-dotfiles"`。
成功后重新检查、创建联接并在新会话验证技能。若创建失败，入口仍缺失时可直接改回原名。

回退前确认备份存在，并用 `dir /al` 核实当前 `.agents` 是指向本仓库的目录联接。
在 CMD 中执行以下命令，仓库中的修改仍保留，原目录恢复到迁移前状态。

```cmd
rmdir "%USERPROFILE%\.agents" && ren "%USERPROFILE%\.agents.before-dotfiles" ".agents"
```
