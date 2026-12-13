---
name: issue
description: Work on one GitHub issue end to end - explore, plan, build, CI loop, independent review, ready PR. Use when asked to work on, do or implement issue N.
argument-hint: <issue number>
---

Work on issue #$ARGUMENTS exactly as it describes. This is the main development loop of the project (see `docs/WORKFLOW.md`).

## 1. Understand (no code yet)
- `gh issue view $ARGUMENTS --comments`. Read Goal, Tasks, Done when, Notes and any plan comment.
- Read `CLAUDE.md` rules again if this session has not. Read every file the issue touches; for UI read `docs/DESIGN.md`.
- If the issue has open owner decisions or the Done-when is not observable, stop and ask instead of guessing.
- Anything new or unsure (an Apple API, a framework): delegate a question to the `researcher` agent.

## 2. Plan
- If the issue has no plan comment yet, follow `/plan $ARGUMENTS` (writes it as an issue comment).
- Split the plan by file ownership. Pieces that touch different files can go to parallel `swift-developer` agents; anything small you do yourself.

## 3. Branch
- `git fetch origin && git switch -c issue-$ARGUMENTS-<slug> origin/main` (or stay on the branch this session was given).

## 4. Build, tests first where it fits
- Engine work and bug fixes: give the spec to the `test-writer` agent first, then implement until those tests pass in CI.
- Brief every subagent fully: the plan section, the exact files it owns, the done-when. It sees nothing of this conversation.
- After each piece: read its diff yourself. Never accept "done" without looking.

## 5. Verify loop
- Run `/ci`. It pushes, opens a draft PR if needed, watches CI and fixes failures (max 5 rounds).

## 6. Independent review
- Run `/review`. Fix every must-fix, then `/ci` again.

## 7. Finish
- Read the full diff `git diff origin/main...HEAD` once more.
- PR body: Goal, what changed (files + size), how it was tested (CI run link, test names), screenshots looked at, **what only a real iPhone can show**, `Fixes #$ARGUMENTS`.
- Mark the PR ready (`gh pr ready`). The owner merges.
- Suggest follow-up work as new issues (`/new-issue`), do not build it quietly.
