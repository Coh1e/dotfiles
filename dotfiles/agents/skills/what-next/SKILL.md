---
name: what-next
description: Recommend the single best next move when the user is stuck, unsure where to start, or asks /what-next, 下一步做什么 or 现在怎么办.
---

Use the user's language (default Chinese). Advise only. Do not execute the recommendation, launch another skill, or change files.

Recover the outcome the user wants and the current state from the conversation. Check relevant available facts first, including SPEC.md or implementation evidence when useful. This works outside projects too. Identify the most consequential uncertainty, dependency or cost of delay. If one missing preference would reverse the advice, ask just that question with a provisional recommendation.

Choose one action that advances the outcome or cheaply resolves the uncertainty. Say what it will reveal and how to know when to stop. Give an alternative only if a specific condition would change the choice.

Consider a focused question for unclear intent, evidence for disputed facts, a small experiment for uncertain behavior, a decision recap for scattered discussion, a SPEC.md proposal for durable agreement, or the smallest verifiable implementation step when ready. Name a relevant available skill only if it helps. If the goal is met or further work is low value, recommend stopping.

Usually a few sentences suffice: where we are, the blocker if any, the recommended step and why. Avoid a workflow menu.
