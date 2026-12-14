---
name: to-spec
description: Turn agreed conversation decisions into a reviewable incremental change to the project's root SPEC.md. Use for /to-spec, 沉淀需求, 保存设计共识 or an approved grill proposal.
---

Use the user's language (default Chinese) in chat and match the document's language. Work from the available conversation without restarting an interview. The sole possible write is the target project's root SPEC.md. Respect applicable AGENTS.md gates. Leave README.md, AGENTS.md, code and legacy documents untouched. No separate glossary, ADR, task file, issue or commit.

## Determine the delta
1. Identify one project root from context. If ambiguous, show a draft in chat and ask which project before writing. Read the existing SPEC.md, AGENTS.md and relevant README.md or code/tests. Distinguish intended behavior from implementation status.
2. Reconcile later corrections with earlier statements. Separate explicit decisions, delegated choices, unresolved questions and assistant proposals. Silence is not consent. Preserve discretion the user granted. Never present a suggestion, example or conjecture as a requirement.
3. Extract durable intent, scope and exclusions, observable rules, precise terms, constraints and meaningful trade-offs. Put definitions and short reasons by the rule they clarify. Express acceptance as concrete conditions, actions and observable results. Flag inferred acceptance details for review. Keep only consequential open design questions, explicitly marked pending and subject to approval. Omit transcripts, temporary tasks, debugging state and session progress.
4. Compare by meaning. Update an existing rule in place, reconcile cross-references and keep unaffected scenarios. Give each fact one home. Match local organization and formatting. If missing, propose a minimal new SPEC.md containing only relevant sections. Never impose an empty template.

## Proposal and authorization
Show the affected sections with proposed wording or a concise before/after diff. Explain why. Call out deletions, replacements, conflicting decisions and affected acceptance cases explicitly. Keep unapproved alternatives outside the proposed text. If there is no semantic change, report that and stop without writing.

Invocation alone requests a proposal. Ask once for explicit approval of the concrete changes and wait. Agreement on an idea alone does not authorize writing. A prior approval of this exact proposal (including from grill), or an explicit instruction to directly apply precise edits, suffices within its scope and local rules. Never re-request it. Apply only approved items. Hold conflicting or ambiguous items for resolution. Do not expand approval to adjacent changes.

## Apply and verify
Re-read before writing. Preserve concurrent and unrelated edits, encoding and line endings. Reconfirm only materially changed scope. Make the smallest patch. Inspect the resulting diff or compare with the original, check consistency of terminology, decisions and surviving examples, then recompute the delta. Repeating the same request should produce no edits. Report the actual path, changes, verification and anything still pending. If a write failed, retain the proposal in chat and state what remains.
