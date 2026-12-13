---
name: new-issue
description: Turn a request or idea into a well-formed GitHub issue that a later Claude Code session can execute with /issue N - goal, tasks, done-when, notes and suggested model/effort. Use when new work comes up.
argument-hint: <what the work is>
---

Write a GitHub issue for: $ARGUMENTS

The issue is the prompt a later session will run, so it must stand alone.

1. Look at the code the work touches (briefly) so tasks name real files and types. Check `gh issue list --search "<keywords>"` for duplicates.
2. Draft:
   - **Title:** imperative, specific, English.
   - **Body:**
     ```
     ## Goal
     One or two sentences: what is better for the user.
     ## Tasks
     - [ ] concrete steps, naming files and types
     ## Done when
     Observable result, including the test (and screenshot) that proves it.
     ## Notes
     Owner decisions, links, open questions (as D1, D2 …).
     Suggested: build <model>/<effort>, review <model>/<effort>.
     ```
   - **Labels:** one `type:*`, one priority `P1`–`P3`; `idea` if not decided.
   - **Milestone:** the matching `N · Name` if one exists.
3. Pick the suggested model from the table in `docs/WORKFLOW.md`.
4. Show the draft. Create it only when asked (or when the session was told to create issues): write the body to a file and `gh issue create --title "…" --body-file <file> --label "…"`.
