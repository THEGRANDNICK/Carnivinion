# How work gets done with Claude Code

This is the development workflow for Carnivinion. It follows Anthropic's published Claude Code practice: **explore → plan → build → verify → review**, one lead session that delegates to focused subagents, and a check Claude can run itself after every change. The owner (Nick) decides and merges; Claude does the work.

Sources: [Claude Code best practices](https://code.claude.com/docs/en/best-practices), [subagents](https://code.claude.com/docs/en/sub-agents), [skills](https://code.claude.com/docs/en/skills), [hooks](https://code.claude.com/docs/en/hooks-guide), [agent teams](https://code.claude.com/docs/en/agent-teams), [model config](https://code.claude.com/docs/en/model-config), [GitHub Actions](https://code.claude.com/docs/en/github-actions).

## The roles

| Who | Does |
|---|---|
| **Nick** (owner) | decides what users see, what costs money and what leaves the device; answers D1, D2 …; merges PRs; tests on the iPhone (TestFlight). |
| **Coordinator** (Claude in the project chat) | turns Nick's wishes into GitHub issues, writes the prompt for each session, picks model and effort, follows the PRs. |
| **Lead** (one Claude Code session per issue) | runs `/issue N`: reads, plans, builds or delegates, runs the CI loop, gets the review, opens the PR. |
| **Subagents** (`.claude/agents/`) | one focused job each, in a fresh context; they return a summary, not their whole work. |
| **CI** (GitHub Actions, macOS runner) | the compiler and the test runner. Windows cannot build iOS, so CI is the verification Claude loops against. |

## The main loop: one issue → one branch → one PR

```
 Nick's wish ──► coordinator writes issue (/new-issue) ──► Nick: OK / answers D1…
                                                     │
                       session prompt: "/issue 12"   ▼
 ┌─────────────────────────────── lead session ───────────────────────────────┐
 │ 1 Understand   read issue + code; researcher for anything new              │
 │ 2 Plan         /plan → plan comment on the issue (files, types, tests)     │
 │ 3 Build        tests first (test-writer) → code (lead or swift-developer)  │
 │ 4 Verify loop  /ci: local checks → push → CI → read errors → fix  (≤5×)    │
 │ 5 Review       /review: code-reviewer (+ design-reviewer with screenshots) │
 │ 6 Finish       PR ready: what changed, how tested, what needs the iPhone   │
 └─────────────────────────────────────────────────────────────────────────────┘
                                                     │
                                Nick reviews + merges ▼  TestFlight on the iPhone
```

Why this shape:
- **The issue is the prompt.** Goal, tasks and "Done when" are written once, in the issue, so any fresh session can pick it up with `/issue N`, and nothing lives only in a chat.
- **Plan before code.** The plan is posted as an issue comment. A wrong plan is cheap to fix; wrong code is not. Bigger features first get a proposal with the owner's decisions (D1, D2 …).
- **Give Claude a way to check its work.** This is Anthropic's single most important recommendation. Here that check is the CI run: compiler errors, unit tests, UI tests and lint, with a short error summary Claude reads by itself.
- **Fresh eyes review.** The reviewer did not write the code and does not see the lead's reasoning, so it is not anchored on it (the writer/reviewer pattern).
- **One session per issue, then `/clear`.** A long session with many topics gets worse; a clean context per issue keeps it sharp.

## The verification loops

There are three nested loops, fastest first:

| Loop | Runs | Catches | Time |
|---|---|---|---|
| **Hooks** (`.claude/settings.json`) | on every edit and at the end of each turn, automatically | edits to generated files (`cards.json`, `Localizable.xcstrings`, `.xcodeproj`), secrets, `git add -A`, push to `main`, force-push, stale export | instant |
| **Local checks** | in `/ci` before each push | `node tools/export_data.js --check`, `git status` | seconds |
| **CI** (`.github/workflows/ios.yml`) | on every push of any branch | compile errors, unit tests (Swift Testing), UI tests, SwiftLint, export check; screenshots of each screen | ~5–15 min |

The `/ci` skill pushes, waits for the run, reads `gh run view --log-failed` and the job summary, fixes the first error and repeats. Its stop rules: same error twice → change approach (ask the researcher instead of trying variations); five rounds red → stop and report; never skip a test or silence a rule to get green.

Rules in `CLAUDE.md` are advice; **hooks are guarantees.** Everything that must never happen is a hook, not a sentence.

On top of that, the device loop: Nick installs the TestFlight build on his iPhone and reports what only a real device shows (haptics, feel, camera, speed). Those become `QA x.y.z` sub-issues.

## Subagents: who does what

| Agent | Model / effort | Tools | When the lead uses it |
|---|---|---|---|
| `researcher` | sonnet / medium | read + web | Before building anything new; any Apple API question; "is there a simpler way?". Several in parallel for independent questions. |
| `swift-developer` | sonnet / medium | edit | A planned piece with its own files. Parallel only on **disjoint files**. Small changes: the lead does them itself. |
| `test-writer` | sonnet / medium | edit (tests only) | Engine features and bug fixes: tests from the spec *before* the code, so they test the promise, not the implementation. |
| `code-reviewer` | opus / high | read-only | Every PR, after CI is green. Always for share codes, stored data, sync, tokens, concurrency. |
| `design-reviewer` | sonnet / medium | read-only | Every PR that changes a view, with the CI screenshots (`/screens`). |

How to use them well (from Anthropic's guidance):
- **Brief like a colleague who knows nothing.** A subagent sees only the prompt: give it the plan section, the files it owns and the done-when.
- **Delegate to keep the lead's context clean**, not by reflex. Reading three files is faster done directly.
- **Never trust "done".** The lead reads every diff a subagent produced.
- **Parallel only when independent** (different files, no shared decisions). Otherwise sequence them.

## Swarms, hives and agent teams – what to use when

"Swarm" and "hive" are community names for many agents working at once. Anthropic's own options, from cheapest to most expensive:

1. **Single session** – the default for most issues here. Cheapest, easiest to follow.
2. **Lead + subagents** (this setup) – subagents for research, parallel pieces and independent review. They report only to the lead.
3. **Several sessions in parallel**, each on its own issue and branch (Claude Code on the web, or `claude -w <name>` worktrees locally). Good when two issues touch different parts of the app, e.g. the Podium tab and the Scan tab.
4. **Agent teams** (experimental, `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`) – teammates with their own sessions, a shared task list and messages between them. Anthropic says this costs significantly more tokens and is for work where the parts must talk to each other; 3–5 teammates; never two on the same file. **Not on by default here.** Worth trying once, for milestone 3 (the four tabs built out in parallel), and only after the engine and design are settled.

For this project, option 2 per issue and option 3 across issues get almost all the benefit at a fraction of the cost.

## Model and effort guide

The coordinator picks these when writing a session prompt. Start a session with `claude --model <m> --effort <e>`, or switch inside with `/model` and `/effort`. Subagents have their own model in their file.

| Task | Model | Effort | Why |
|---|---|---|---|
| Plan a feature, architecture, a proposal | opus | high | decisions that are expensive to undo |
| Hard bugs, concurrency, share-code / data-format parity with the web app | opus | xhigh | needs deep, careful reasoning |
| Standard feature from a clear plan (a screen, an engine rule) | sonnet | medium | the bulk of the work; fast and cheap |
| Plan with opus, build with sonnet in one session | opusplan | medium | good default for a medium feature |
| CI-fix loop, compiler errors | sonnet | medium | escalate to opus/high after 2 failed rounds |
| Tests from a spec | sonnet | medium | |
| Code review before a PR | opus | high | independent and thorough |
| Design review with screenshots | sonnet | medium | |
| Small edits: a string, a colour, a typo, docs | haiku or sonnet | low | |
| Research a question | sonnet | medium | haiku for a plain lookup |

Rules of thumb: raise effort before switching model; switch to opus when sonnet fails the same thing twice; `max` only for one-off hard problems.

## Prompt templates (for the coordinator)

Most prompts are one line because the issue carries the detail:

- **Build an issue:** `/issue 12` (model/effort as the issue's Notes suggest)
- **Only plan:** `/plan 12` – then Nick or the coordinator reads the plan comment.
- **Fix CI on a branch:** `Check out issue-12-wheel, then /ci.`
- **Review an open PR:** `Check out the PR branch of #34, then /review and report; do not change code.`
- **New work:** `/new-issue <what Nick wants, in his words>`

A good issue, as the prompt, has: the goal for the user; tasks naming real files and types; a done-when that a test or a screenshot can prove; owner decisions already answered; suggested model/effort.

## Where Claude Code runs

- **Claude Code on the web / in the Claude app** (recommended for Nick): runs in the cloud on a Linux machine, works on a branch, pushes, opens the PR, and CI does the iOS part. Several issues can run in parallel, and Nick can follow them from the phone.
- **Claude Code on Windows** (CLI or desktop app) in `C:\Users\admin\Documents\carnivinion`: needs Git for Windows (Git Bash runs the hooks), Node.js and the GitHub CLI (`gh auth login`).
- **`@claude` on GitHub** (`.github/workflows/claude.yml`): write `@claude …` in an issue or PR comment. Needs the repository secret `CLAUDE_CODE_OAUTH_TOKEN` once (`claude setup-token`). Only the owner can trigger it.

## TestFlight (getting a build onto the iPhone)

`.github/workflows/testflight.yml` archives the app, signs it with Xcode's cloud-managed signing and uploads it to TestFlight. No Mac and no certificate files: an App Store Connect API key with the **Admin** role lets Xcode create the distribution certificate and profile itself.

- **Start:** GitHub → Actions → TestFlight → Run workflow, or `gh workflow run testflight.yml --ref main`. Only from a branch whose iOS CI is green.
- **Build number** = the workflow's run number (always goes up); the version is `MARKETING_VERSION` in `ios/project.yml`.
- **Secrets** (repository → Settings → Secrets and variables → Actions): `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (the whole .p8 text), `APPLE_TEAM_ID`. Never in the repo or a chat.
- After upload, Apple processes the build (~5–30 min); internal testers get it in the TestFlight app.
- Device checks that only the iPhone can show go into the open `QA x.y.z` issue.
