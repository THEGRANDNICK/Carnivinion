---
name: plan
description: Explore the code and write a binding implementation plan for an issue as a comment on that issue, without writing code. Use before building anything bigger than a one-file change.
argument-hint: <issue number>
---

Write the plan for issue #$ARGUMENTS. Do not edit any code in this step.

1. `gh issue view $ARGUMENTS --comments`. Read `CLAUDE.md`, `docs/DESIGN.md` (UI work), and the code involved. Use the `researcher` agent for open technical questions; run several in parallel if questions are independent.
2. Think through at least two approaches; pick the one with the least code that meets "Done when".
3. Write the plan in this shape:

```
## Plan
**Approach:** two or three sentences, and why not the alternative.
**Files** (owner in brackets when work is split):
- `path` – what changes [lead | swift-developer A | test-writer]
**Types / functions:** signatures of anything new or changed.
**Data compatibility:** share codes, stored keys, sync format – unchanged / how kept readable.
**Tests:** test names and what each proves; UI screenshots to attach.
**Strings:** new keys with German and English text.
**Risks / open questions:** anything the owner must decide (as D1, D2 …).
**Suggested model:** e.g. sonnet/medium to build, opus/high to review.
```
4. Post it: write it to a temp file and `gh issue comment $ARGUMENTS --body-file <file>`.
5. If there are owner decisions, stop and list them. Otherwise report the plan in five lines.
