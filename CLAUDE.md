# Carnivinion – read this first

Carnivinion is a medieval-fairground randomizer for Dominion kingdoms, for players at the table, as a web app (repo root) and a native Swift iOS app (`ios/`, in progress). It is a sister app of **Court** (TSG Rohrbach team app) and shares its way of working and its design language.

Before changing anything, read:

1. [docs/WORKFLOW.md](docs/WORKFLOW.md) – how work runs with Claude Code: issue → plan → build → CI loop → review → PR, which agent and model for what.
2. [docs/DESIGN.md](docs/DESIGN.md) – how the app looks, feels and speaks, and the check for a new screen.
3. [docs/proposals/ios-app/PROPOSAL.md](docs/proposals/ios-app/PROPOSAL.md) – the plan for the iOS app.
4. `CHANGELOG.md` (once it exists) – the newest entry: what changed last and what still needs a real device.

## Language

Everything is **English**: issues, labels, milestones, commits, code, comments, docs, wiki. Only the texts users see in the app are **German, with an equally complete English version**. The web app keeps its seven languages.

## Working rules

- **Least code that makes the feature work.** No new helper, option, setting or text unless the feature needs it. Report every change with its size.
- **Add, never rename or remove** what installed apps or an old cached page rely on: share-link and QR formats, sync file format, stored data keys.
- **No secret in the repo or in a chat:** no config with keys, tokens, passwords, signing keys, `.p8`/`.p12`/provisioning profiles. If one becomes visible, it is rotated. Signing material lives only in GitHub Actions secrets.
- **The web app is the data source.** Card data and strings are changed in `index.html` and exported to the iOS app with `tools/export_data.js`, never edited in two places. Never hand-edit `ios/Carnivinion/Resources/cards.json` or `Localizable.xcstrings` (a hook blocks it); iOS-only strings go in `ios/AppStrings.json`.
- **The project file is generated.** Edit `ios/project.yml`, never `*.xcodeproj` (gitignored, made by `xcodegen generate`).
- **Engine apart from UI.** `ios/Carnivinion/Engine/` is pure Swift (no SwiftUI, no UIKit) and fully unit-tested; views stay thin.
- **Every bug fix comes with a test** that failed before the fix.
- **Never guess an API.** For any Apple API newer than iOS 17, check availability (`if #available`) or ask the researcher agent.

## Git and pushing

Windows cannot build iOS, so **CI is the compiler**. Claude therefore commits and pushes, but only to its own branch:

- One branch per issue: `issue-<N>-<short-slug>` (or the branch the session was given). **Never push to `main`, never force-push, never rewrite pushed history.**
- Commit small and often; every commit names its issue: `Fixes #N` when it closes it, `(#N)` when it only contributes.
- **Never** `git add -A` / `git add .`; list the files. Look at `git status --short` first.
- Open a **draft PR** early (it shows CI on every push), mark it ready when the done-when of the issue is met and CI is green. **The owner reviews and merges.** Releases and tags are the owner's.

## Work is tracked in GitHub issues

Every piece of work is a GitHub issue. **The issue is the prompt:** a big task is written into the issue body so any new session can start with `/issue N`. New work noticed along the way is **suggested as an issue**, not done quietly.

**Title:** imperative, specific, English ("Show attendance rate per member", not "Attendance").

**Body:**
```
## Goal
One or two sentences: what is better for the user when this is done.
## Tasks
- [ ] concrete steps
## Done when
Observable result, including the test that proves it.
## Notes
Decisions, links, open questions. Suggested model/effort.
```

**Labels:** `type:feature`, `type:bug`, `type:task`, `type:qa`, `type:docs` · priority `P1` (now / blocks users), `P2` (next), `P3` (some day) · `idea` (not decided yet) · `blocked` (waits on someone else).

**Milestones** are themes or sprints, named `N · Name` (e.g. `2 · Randomizer engine`).

**Board (GitHub Projects) columns:** Ideas → Backlog → Ready → In progress → In review → Blocked → Done.

**QA:** every release gets a parent issue `QA x.y.z` (`type:qa`) with one sub-issue per check that only a real device can show.

**gh on Windows cmd:** run `chcp 65001` first; use one-line `--body "…"` or `--body-file file.md` for longer text.

## How work is done (lead + subagents)

The main session is the **lead**: it reads the issue, explores, writes the plan, delegates, and checks everything at the end. Subagents live in `.claude/agents/`; each gets a fresh context and returns only a summary. Details and the model guide: [docs/WORKFLOW.md](docs/WORKFLOW.md).

| Agent | Model | Use for |
|---|---|---|
| `researcher` | sonnet | Apple docs, Swift APIs, "is there a simpler way?" – before building. Read-only |
| `swift-developer` | sonnet | one specified change in the files it is given, with tests |
| `test-writer` | sonnet | tests from the spec, without seeing the implementation first |
| `code-reviewer` | opus | fresh-eyes review of the diff: correctness, concurrency, data compatibility, security. Read-only |
| `design-reviewer` | sonnet | CI screenshots against docs/DESIGN.md. Read-only |

Skills (slash commands in `.claude/skills/`): `/issue N` (the whole loop), `/plan N`, `/ci` (push → watch → fix), `/review`, `/screens`, `/new-issue`.

1. **Explore, then plan.** Read the issue and the code it touches. Anything new: researcher first. Write the plan as a comment on the issue (files, types, functions, tests). Larger features: a proposal in `docs/proposals/<name>/PROPOSAL.md` with the owner's open decisions as D1, D2 …; no code until the owner answers.
2. **Build.** Small changes the lead does directly. Parallel developer agents only on disjoint files.
3. **Verify in the loop** (`/ci`): local checks, push, watch the CI run, read the failing log, fix, repeat – at most 5 rounds, then stop and report.
4. **Review independently** (`/review`): a fresh `code-reviewer` (and `design-reviewer` for UI) attacks the change; findings are fixed or answered.
5. **Lead's final check:** read the whole diff, CI green, screenshots of every changed screen looked at, say plainly what only a real device can show. Mark the PR ready.

## Checks (pass/fail)

- `node tools/export_data.js --check` – app data and strings match `index.html`; must end with "export up to date". Runs on Windows and in the Stop hook.
- `xcodegen generate` then `xcodebuild test -scheme Carnivinion` on an iPhone simulator – only on the macOS runner. Result: the "iOS" workflow run (`gh run list --workflow ios.yml --branch <branch>`).
- SwiftLint (`.swiftlint.yml`) – in CI; a warning is fixed, not silenced, unless the PR says why.
- CI (`.github/workflows/ios.yml`) runs export check, lint, build, unit tests and UI tests with screenshots on every push and pull request.

Show each command and its result line when reporting.

## Decisions by the owner that stand

- 2026-12-13 · No Mac: iOS is built and tested only on GitHub Actions macOS runners; edits happen on Windows.
- 2026-12-13 · Apple and Google developer accounts exist (Android may follow later; not planned yet).
- 2026-12-15 · Look: the playful fairground style stays across the app, made cleaner and built on Court's structure (docs/DESIGN.md). No mascot.
- 2026-12-13 · App languages: German (default) and English only.
- 2026-12-13 · Minimum iOS 17.
- 2026-12-13 · Accent red `#a8322d`; tabs Königreich · Podium · Scannen · Optionen (tabs superseded 2026-12-17, see below).
- 2026-12-17 · Simpler, DominGen-style: tabs Königreich · Podium · round Go button in the centre · Verlauf · Optionen; Scan moves into the More menu; no step bar; one Go action; game options behind "More options".
- 2026-12-18 · History leaves the tab bar: tabs Königreich · Podium · Go · Mehr · Optionen; "Mehr" opens the Kingdom's choice sheet (scan, wheel, boxes, share, history), which replaces the floating "More" tent; History also opens from the Podium.
- 2026-12-13 · First a rough version with all four tabs, then each tab built out step by step.
- 2026-12-13 · Work runs mainly through Claude Code; Claude pushes feature branches and opens PRs, the owner merges.
