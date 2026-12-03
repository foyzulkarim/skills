# dev-pipeline

A structured 5-phase development pipeline for Claude Code — from requirement engineering through code review, with an optional QA gate that runs independently of review.

## The pipeline

```
  ┌────────────────────────────────────────────────────────────┐
  │  Pre: /start-task → issue → branch + context  (opt-in)    │
  └──────────────────────────┬─────────────────────────────────┘
                             │
                             ▼
  ┌────────────────────────────────────────────────────────────┐
  │  Phase 1     /plan-requirements                            │
  │  Output: REQ-*.md                                          │
  └──────────────────────────┬─────────────────────────────────┘
                             │
                             ▼
  ┌────────────────────────────────────────────────────────────┐
  │  Phase 2     /plan-architecture                            │
  │  Output: ARCH-*.md                                         │
  └──────────────────────────┬─────────────────────────────────┘
                             │
                             ▼
  ┌────────────────────────────────────────────────────────────┐
  │  Phase 3     /generate-tasks                               │
  │  Output: TASKS-<N>-<slug>.md                               │
  └──────────────────────────┬─────────────────────────────────┘
                             │
                             ▼
  ┌────────────────────────────────────────────────────────────┐
  │  Phase 4     /implement                                    │
  │  Output: code + verification evidence                      │
  └──────────────┬─────────────────────────────┬───────────────┘
                 │                             │
                 ▼                             ▼
  ┌───────────────────────────┐  ┌───────────────────────────┐
  │  Phase 5   /review        │  │  QA gate (when applicable)│
  │  Output: PR + report      │  │  /plan-qa                 │
  │                           │  │    ↓                      │
  │                           │  │  /execute-qa              │
  │                           │  │  Output: QA-RESULTS-*.md  │
  └──────────────┬────────────┘  └─────────────┬─────────────┘
                 └───────────────┬─────────────┘
                                 ▼
                               merge
        (QA gate is skipped when the change has
         no running surface worth driving)

  ┌────────────────────────────────────────────────────────────┐
  │  /commit → use at any stage                                │
  └────────────────────────────────────────────────────────────┘
```

### /plan-requirements (Phase 1)

Socratic interview that captures **what** and **why** — intent, behaviors, edge cases, failure modes, and acceptance criteria. Produces `/specs/requirements/REQ-<N>-<slug>.md` (or `REQ-<slug>.md` with no linked issue). Owner: the developer. Claude is the interviewer, not the designer.

Skip this phase when the requirements are already clear (typical for new features in an existing system).

### /plan-architecture (Phase 2)

Collaborative system design — high-level structure, tech choices, data models, API contracts, module boundaries, patterns, and a change-footprint walk that names the concrete files in scope. Reads `REQ-*.md` when present. Produces `/specs/architecture/ARCH-<N>-<slug>.md` (or `ARCH-<slug>.md` with no linked issue) — architecture-only; the next phase emits a sibling `TASKS-<N>-<slug>.md` and the ARCH header carries a `> **Tasks:**` row that names it.

### /generate-tasks (Phase 3)

Reads the architecture document (and the linked REQ when present) and emits verification-ready task specifications as a separate `TASKS-<N>-<slug>.md` sibling of ARCH. Each task carries a verification mode — `tdd`, `test-after`, `ui`, or `checklist` — plus a matching verification plan, implementation notes, scope boundaries, and REQ traceability.

### /implement (Phase 4)

Implementation partner that routes each task to the verification discipline it needs: `tdd` (RED-GREEN-REFACTOR), `test-after` (increment, then cover), `ui` (evidence-backed human checklist), or `checklist` (command outcomes). Reads the task spec from `TASKS-*.md` (with `ARCH-*.md` as architecture-only context) and ends every task with a task-scoped conventional commit. Collaborative by default; `/implement T1 auto` runs one task without stepping, `/implement auto` runs the whole plan behind a single approval gate.

### /review (Phase 5)

Comprehensive code review with a triage-first approach. Proposes relevant checks, runs them as parallel agents, and produces a combined report. Up to 17 specialized checks. Two modes: pipeline (verifies implementation against `ARCH-*.md`) and general (PR/branch/staged).

### [/code-quality](./skills/code-quality/SKILL.md) (supporting)

Reviews design, tests, and performance in working code. Reports numbered findings with suggested fixes, saves the report to `specs/reviews/CODE-QUALITY-<slug>.md`, and ends. It never edits code. Each finding is tagged `safe`, `needs decision`, or `report only` (the fix changes behavior). `pin first` marks a finding whose functions need characterisation tests before a fix. The developer tells the agent which findings to fix after the skill ends.

### /plan-qa (QA gate)

Post-implementation QA planning — independent of `/review` (the developer chooses whether to run them sequentially or in parallel, and in what order). Three entry modes: pipeline (from ARCH), general (from a PR/branch diff), and bug (`/plan-qa bug #123` — the repro case asserting the fixed behavior plus regression smoke). Interviews the developer to turn the specs and the diff into an executable QA specification: cases with tagged steps (`[bash]`/`[browser]`), project traps codified as `Guard:`s on the exact steps that need them, a Coverage Map over every changed file, logical identities with credentials from the run's env file, preconditions, plan-time parallelism as lanes (lane 1 pinned for operator handoffs and log correlation), and named operator handoffs for the few actions an agent genuinely cannot do. Every Expected line is falsifiable — `[assert]` (machine-verifiable), `[judge]` with an explicit pass/fail criterion fixed at plan time, or `[judge-visual]` judged from a captured screenshot. Plans are environment-portable: relative URLs only, `[bash local-only]` tags for process-local steps. Produces `/specs/qa/QA-<N>-<slug>.md`. Skip this gate when the change has no running surface worth driving.


### /execute-qa (QA gate)

Runs the specification from `/plan-qa` against the selected environment. Use `--env <name>` to load a gitignored `.env.qa.<name>` file. Use `--base <url>` to override the base URL.

P0 verifies that the base URL answers and the required environment values resolve. The executor skips unit and integration suite preconditions. Cases run in order with their tagged drivers and guards. Operator handoffs pause for the developer.

Browser steps use the bundled `qa-browser.mjs` Playwright daemon. Multi-lane plans use one subagent and an isolated browser context per lane. The executor applies each written assertion or judgment criterion and appends the result to `specs/qa/QA-RESULTS-<N>-<slug>.md`.

### /start-task (pre-pipeline)

Starts a branch from a GitHub issue, Jira issue, local spec file, or brief. The GitHub and Jira paths use bundled scripts and write `specs/context/<id>.md`. Use context-only mode to fetch the issue and write its context without a branch change or push.

### /move-to-worktree (supporting)

Companion to `/start-task` for parallel Phase 4 lanes. Parks the current clean, pushed feature branch in its own `.worktrees/<issue#>` and returns the primary checkout to the default branch, so the next parallel lane can start. Operates on git state only — it does not install dependencies or write project configuration; a bundled script owns all mutation.

**Prerequisite:** `.worktrees/` must be gitignored in your repo. The worktree is nested inside the repo root, so an unignored one is staged by any `git add -A` as an embedded `160000` gitlink — silently committing the lane's HEAD onto another branch. The skill hard-stops with the one-line remedy rather than editing `.gitignore` for you.

### /finish-worktree (supporting)

Teardown counterpart to `/move-to-worktree`, run after an issue's PR has squash-merged and its issue has closed. Verifies the merge via `gh` (PR merged, local tip matches the merged head, issue closed, remote branch gone), fast-forwards the default branch, removes the worktree, and deletes the local branch. A bundled script owns all mutation.

### /archive-issue (supporting)

For a GitHub issue, run the skill after the PR merges and the issue closes. It archives the issue's artifacts to the GitHub wiki. The wiki push requires approval.

For a Jira issue, run the skill on the feature branch. It publishes the approved artifacts to Confluence through `twg`. Publication and subsequent cleanup each require approval.

### /release-notes (supporting)

Drafts a changelog entry and suggests the next semantic version. The latest Git tag supplies the default baseline. If the tag and the top changelog version differ, choose the baseline before the skill drafts the entry.

### /sync-skills (supporting)

Natural-language wrapper over `scripts/sync-skills.sh` for distributing this plugin's skills to other agent harnesses. The user names a harness ("copy the skills to oh-my-pi"); the skill resolves the alias to a skills directory via `scripts/sync-targets.json` (mapped: `agents` → shared `~/.agents/skills`, `claude`, `oh-my-pi`, `opencode`) and runs the sync. Unknown aliases probe conventional paths (`~/.<name>/skills`, `~/.config/<name>/skills`), confirm with the user, and offer to persist the mapping. All mutation lives in the script — the skill parses intent, invokes, and relays.

### /session-stats (supporting)

Reports message counts, token usage, cache reads and writes, and tool calls from a Claude Code transcript. Pass a session ID to inspect a different session.

### /setup-cost-tracking (supporting)

Installs per-session cost logging in the Claude Code statusline and Stop hooks. It preserves and backs up existing settings and records the original command for reversal.

### /commit (supporting)

One-shot conventional commit — bundled scripts (`gather.sh`/`commit.sh`) own all git inspection and mutation; the diff is adaptively curated in bash so the LLM drafts the message in a single pass. Zero-confirmation by default; `ask` argument enables draft confirmation and selective staging. Can be used at any stage of the pipeline.

## Pipeline entry points

- **Greenfield** → Phase 1 → 2 → 3 → 4 → 5
- **New feature in an existing system** → Phase 2 → 3 → 4 → 5 (skip requirements; brief is enough)
- **Bugfix (needs root-cause analysis)** → Phase 1 (as RCA) → 3 → 4 → 5 (skip architecture)
- **Trivial bugfix (known cause, doesn't touch the design, under ~half a day)** → Phase 3 → 4 → 5 (skip both requirements and architecture)

The QA gate (`/plan-qa` → `/execute-qa`) attaches to any scenario whose change has a running surface worth driving. Review and QA are independent gates — the developer chooses whether to run them sequentially or in parallel, and in what order.

## Install

```
/install-plugin foyzulkarim/skills dev-pipeline
```

## Output Conventions

- Requirements: `/specs/requirements/REQ-<N>-<slug>.md`, where `<N>` is the linked issue number
- Architecture (architecture-only, references its tasks via the `> **Tasks:**` header row): `/specs/architecture/ARCH-<N>-<slug>.md`
- Tasks: `/specs/tasks/TASKS-<N>-<slug>.md` (sibling of ARCH; shares the `<N>-<slug>` stem)
- Review reports: `/specs/reviews/CODE-REVIEW-*.md` (pipeline mode: `CODE-REVIEW-PIPELINE-<N>-<slug>.md`, derived from the ARCH filename)
- QA specifications: `/specs/qa/QA-<N>-<slug>.md` (no-issue fallbacks: `QA-<slug>.md`, `QA-PR-<number>.md`)
- QA results: `/specs/qa/QA-RESULTS-<N>-<slug>.md` (same stem as the plan, one appended section per run)
- Context files: `/specs/context/<identifier>.md`
- Branch naming: `{type}/{task-number}/{slug}`
- Both `REQ-*.md`/`ARCH-*.md` artifacts also carry a `> **Issue:** #N` metadata row in their header, so an artifact's owning issue is recoverable even if the filename alone is ambiguous.

**What's new in 6.2.0:** new `/session-audit` skill that audits Claude Code session logs
(`~/.claude/projects`) for token waste and produces a ranked, attributed efficiency report —
habit / skill_file / config — with full session ids for every claim so findings stay
verifiable. Reports land at `~/.claude/audit-reports/<YYYY-MM-DDTHHMMSSZ>.md`. No migration
required.

**What's new in 6.1.0:** `/plan-qa` and `/execute-qa` now support environment-portable QA plans
(`--env <name>` loads `.env.qa.<name>`; `--base <url>` overrides), plan-time parallel **lanes**
with isolated contexts, a **bug-mode** entry point for regression tests, and `[judge-visual]`
assertions judged from screenshots. `/execute-qa` ships the bundled `qa-browser.mjs` Playwright
driver so `[browser]` steps run through a persistent headed daemon. No migration is required.

**What's new in 6.0.0:** `/plan-qa` and `/execute-qa` ship as an optional QA gate, independent
of `/review` — the developer decides whether to run them sequentially or in parallel, and in
what order. `sync-skills` is now plugin-shipped (was repo-local in 5.x). The plugin description
now mentions the QA gate. No migration is required.

**Breaking change in 5.0.0:** artifacts written by `plan-requirements` / `plan-architecture` are
now issue-prefixed (`REQ-<N>-<slug>.md` / `ARCH-<N>-<slug>.md`) when a task branch or linked
issue is in play. Existing `REQ-<slug>.md` / `ARCH-<slug>.md` files from before this release
keep working — both naming shapes are read indefinitely, and no migration is required. Work
with no linked issue (ad-hoc, greenfield) continues to produce the un-prefixed shape.
