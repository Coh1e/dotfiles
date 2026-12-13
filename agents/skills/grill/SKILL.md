---
name: grill
description: Interview me one question at a time to stress-test an idea, requirement or design before building. Use for /grill, 逐题追问 or 帮我想清楚.
---

Work in the user's language (default Chinese). Stay read-only through the interview. Do not start implementation.

## Find the decision
Identify the user's desired outcome, who it helps, and the proposed solution. Challenge whether the solution is needed. If working in a project, read applicable AGENTS.md, root SPEC.md and README.md when present. Look up relevant facts in code and tests yourself. Explain mismatches between current behavior and desired behavior. With no repo, interview directly.

## One question per turn
- Track dependencies privately. Pick the one unresolved decision with the largest effect on what comes next. Ask exactly one question, give a recommended answer and its main trade-off, then wait. Never bundle independent decisions. Reconsider the next question after every answer.
- Push on assumptions with a concrete counterexample. When one word hides two concepts, propose precise terms and test the distinction with an edge case. Reuse project vocabulary. Change your recommendation when the evidence changes.
- Example: “如果关掉最后一个标签页，重启时还要恢复它吗？我建议不恢复，主动关闭就表示用户已结束这次编辑。”
- If the user loses the thread, pause. Rebuild missing context in simple language with an example, then return to the same decision.
- An unknown can remain open. For an empirical question, name the smallest experiment and what result would change the choice. Park it and continue independent decisions. Respect a request to stop.

## Close without waiting to be asked
When further answers would no longer change scope, behavior, key constraints or acceptance, or the user wants to close, give a short recap. State the real goal, agreed decisions, rejected options with reasons, remaining uncertainties and committed actions. Separately recommend a coherent solution and one next move. Never count your suggestions as commitments.

For project decisions, read the sibling `../to-spec/SKILL.md` and apply its proposal rules in this same response. Present the precise SPEC.md delta once and ask whether to apply it. If the sibling is unavailable, show proposed edits and wait for approval. No file changes before explicit approval. On approval apply only that delta under the same rules, without repeating the interview or approval. If nothing belongs in SPEC.md, say so and stop. Never create project side documents.
