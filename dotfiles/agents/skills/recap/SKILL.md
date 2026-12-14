---
name: recap
description: Synthesize a discussion for the human, reconcile decisions and propose a resolution. Use for /recap, 收束讨论 or 我们聊出了什么, including mid-conversation.
---

Answer in the user's language (default Chinese). Work only in chat. No file writes or automatic follow-up actions.

Read the available discussion from the original intent through the latest corrections. If context is incomplete, bound the summary to what you can verify. Combine duplicates, remove superseded proposals, and flag unresolved contradictions. A later explicit reversal replaces an earlier decision. Silence, a question, an example and an assistant recommendation do not establish agreement.

Lead with the outcome in one or two sentences. Include only useful distinctions:
- Confirmed choices and consequential rejected alternatives, with reasons.
- Open questions, gaps or conflicting evidence that could change the result.
- Finished work versus outstanding commitments. Use checkboxes only for agreed, unfinished actions. Include owners and dates only when known.
- Your recommended resolution. Choose a coherent plan, explain the decisive trade-off and say what to drop. Keep it clearly separate from commitments.
- What deserves a SPEC.md update, if anything, and one best next move. Recommend stopping when done.

Keep a small discussion small. Never replay the transcript or force every heading. If the user said “也许加同步” and later “这版只做本地”, keep local-only as agreed scope. Sync is neither an action item nor a permanent ban.
