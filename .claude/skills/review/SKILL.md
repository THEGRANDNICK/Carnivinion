---
name: review
description: Independent fresh-context review of the current branch before a PR is marked ready - code-reviewer for every change, design-reviewer when views changed. Use after CI is green.
---

Get an independent review of this branch. The reviewers did not write the code and must not see your reasoning, only the change and the issue.

1. `git diff origin/main...HEAD --stat` – list what changed.
2. Start the `code-reviewer` agent with: the issue number, the branch name, and "review `git diff origin/main...HEAD`". Do not tell it what you think is fine.
3. If any file under `ios/Carnivinion/Features/` or `ios/Carnivinion/App/` changed: run `/screens` first, then start the `design-reviewer` agent with the screenshot folder and the list of changed views. Run both reviewers in parallel.
4. For each finding: fix it, or answer why not (a reviewer can be wrong; check the claim against the code before changing anything).
5. If you changed code, run `/ci` again. If the fix was large, review once more.
6. Report: findings, what was fixed, what was answered and why.
