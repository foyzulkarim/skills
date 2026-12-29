# Changelog

## v8.0.0 — 2026-12-23

### Breaking

- **Seven phases (`#57`).** The pipeline has five interactive phases: requirements,
  architecture, tasks, task checks and plan challenge. `implement` is Phase 6 (it was
  Phase 4), and `review` is Phase 7 (it was Phase 5). A manual run does not need Phases 4
  and 5.
- **One criterion format (`#57`).** A REQ has a Criteria table with IDs (`R1.1`) in place of
  the "Acceptance Criterion" column. A task names its criteria in `Satisfies`, and each
  case has an ID (`T3.1`), a `_(verifies R1.1)_` tag and an `Input:` line.
  `docs/criterion-format.md` has the format. `check-criteria.sh` checks the links.
- **`run-task-checks` replaces `plan-qa` and `execute-qa` (`#57`).** An old QA plan still
  runs: `/run-task-checks specs/qa/QA-<N>-<slug>.md`. Remove an installed copy of the old
  skills with `scripts/sync-skills.sh nuke --force plan-qa execute-qa`.
- **Each review report name ends with a timestamp (`#50`).** `CODE-REVIEW-PR-21.md` is now
  `CODE-REVIEW-PR-21-2026-11-06-0942.md`. A second review does not replace the first.

### Features

- **`/build-feature` (`#57`)** — runs an approved plan with no developer at the screen, in
  Claude Code only. It implements each task, runs the gate with each task check, reviews,
  fixes the blocking findings, and writes one report with the verdict
  `PASS`, `FAIL` or `INCOMPLETE`. `chain.sh` keeps the state record and decides each next
  station. A run uses one repository. It never pushes and never opens a pull request.
- **`/generate-task-checks` and `/challenge-plan` (`#57`)** — Phases 4 and 5. The first
  writes how an independent agent proves each task. The second follows each requirement
  to its checks, and records the developer's approval and the plan hash.
- **Bindings in `run-task-checks` (`#57`)** — the first verifier of a check binds it one
  time to exact commands, and each later run replays it on a commit. A fresh agent reports
  the weak bindings. Its audit is advisory.
- **`implement` has an `unattended` setting (`#57`)** — for the implementer agents of
  `/build-feature`: a candidate commit, a recorded decision in place of a question, and
  `blocked` in place of "stop and discuss". The collaborative setting and `auto` do not
  change.
- **`review auto` (`#57`)** — the review of an unattended run. It has no triage question,
  runs each check that the diff does not skip, gives each finding an ID, and has its own
  verdict table. The report has a "Resolution" section for the review fix.
- **QA browser driver (`#57`)** — new commands `get-text`, `assert-visible` and
  `viewport`. `console-errors` gives the errors of the current case.

### Fixes

- `review` writes its report with the bundled `save-report.sh`. The script builds the
  name, never overwrites a file, writes no empty report, and prints the path (`#51`).
- `scripts/sync-skills.sh pull` with no name skips a target copy whose skill is not in the
  checkout, and prints the `nuke --force` command for it (`#57`).

### Maintenance

- New test suites: `tests/check-criteria.test.sh`, `tests/chain.test.sh` and
  `tests/save-report.test.sh` (`#57`).
- `archive-issue` archives each timestamped review report and the report of an unattended
  run (`#57`).
- Corrections from the first real run of `/build-feature` (`#57`): the controller ends its
  turn while a subagent works, and the Stop hook permits that stop. The controller keeps
  its run notes in a file. The preflight checks the browser setup. The record of the settings change is in the git
  directory, not in the working tree.
- Corrections from the time measurement of the two real runs (`#57`): the task checks
  took about 75% of each run, and they found no product defect in 11 tasks. Station A now
  ends after the implementer's commit. The gate binds and runs each task check. The audit
  of a binding is advisory, and the negative controls and the limit of 2 repair rounds
  for each task are removed.

## v7.0.0 — 2026-12-04

### Breaking

- **`code-quality` is report-only (`#55`).** The skill reports numbered findings with
  suggested fixes, saves the report, and ends. It no longer applies approved fixes, and it
  runs no lint, type-check, or test commands. To fix findings, tell the agent which numbers
  to fix after the skill ends. (71c04c3)

### Features

- **`code-quality` saves its report (`#55`)** — to `specs/reviews/CODE-QUALITY-<slug>.md`.
  A later run on the same branch adds `-2`, `-3`. (71c04c3)
- **`code-quality` scope handling (`#55`)** — lists deleted and excluded paths separately,
  asks to narrow a scope of more than 20 files or 3,000 lines, and falls back to the
  branch diff against the default branch. (71c04c3)
- **`code-quality` finding tags (`#55`)** — each finding is `safe`, `needs decision`, or
  `report only`, and all findings share one number sequence. `pin first` marks a finding
  whose functions need characterisation tests before a fix. (71c04c3)

### Fixes

- `code-quality` performance suggestions keep the same output: duplicates, order, the first
  match, and clone value types (`#55`, 71c04c3).
- `code-quality` searches the repository for callers before it reports dead code, unused
  exports, duplicate helpers, or naming drift (`#55`, 71c04c3).

### Maintenance

- `code-quality` rules have one home each: procedure in `SKILL.md`, rule content in the
  references (`#55`, 71c04c3).
- READMEs and `CLAUDE.md` describe the report-only contract (`#55`, 71c04c3).

## v6.3.0 — 2026-11-28

### Features

- **Jira and Confluence tracker support (`#54`)** — `/start-task` accepts Jira keys
  (`PROJ-42`) as a task source. `/archive-issue` archives approved Jira artifacts to
  Confluence. (4d89aa3)
- **Bugfix planning and verification evidence (`#54`)** — the pipeline plans bugfixes, and
  tasks record verification evidence for review. (4d89aa3)
- **QA browser assertions and case clips (`#54`)** — `/execute-qa` supports more browser
  assertions and records a clip for each case. (4d89aa3)
- **Session auditing and stats (`#54`)** — `session-audit` covers more cases, and the
  `session-stats` dashboard is simpler. (4d89aa3)
- **`code-quality` skill (`#54`)** — reviews design, tests, and performance, then applies
  behavior-preserving fixes after the developer approves the findings. (4d89aa3)
- **Shared `agents` sync target** — `scripts/sync-skills.sh --to agents` pushes skills to
  `~/.agents/skills`, the shared Agent Skills directory that Codex and OpenCode read.
  Claude Code does not read it. (4dceca4)

### Fixes

- `commit` and the worktree skills have stronger safeguards, including the worktree
  ignore check and the symlink preview (`#54`, 4d89aa3).
- `release-notes` handles a mismatch between the latest tag and the latest changelog
  version (`#54`, 4d89aa3).
- `start-task` keeps notes and fails on Jira read errors (`#54`, 4d89aa3).
- `implement` lets approved H-risk steps resume (`#54`, 4d89aa3).
- `execute-qa` shares shutdown, saves the manifest, and accepts SKIPPED clips
  (`#54`, 4d89aa3).
- `session-audit` repairs its index and uses safe dictionaries (`#54`, 4d89aa3).
- `archive-issue` uploads only approved repo images (`#54`, 4d89aa3).

### Maintenance

- Regression tests for the scripts, QA driver, and session audit (`#54`, 4d89aa3).
- READMEs, `CLAUDE.md`, and the ideas and cleanup backlog updated (`#54`, 4d89aa3).

## v6.2.1 — 2026-09-04

### Maintenance

- `session-audit` SKILL.md H1 renamed `# Session Efficiency Audit` → `# Session-Audit` to
  match the directory-name convention used by other skills (`Session-Stats`, `Sync-Skills`,
  `Finish-Worktree`, …).

## v6.2.0 — 2026-09-04

### Features

- **QA lane/coverage upgrades (`#40`)** — `/plan-qa` and `/execute-qa` now support
  environment-portable QA plans (`--env <name>` loads `.env.qa.<name>`; `--base <url>`
  overrides), plan-time parallel **lanes** with isolated contexts, a **bug-mode** entry
  point for regression tests, and `[judge-visual]` assertions judged from screenshots.
  `/execute-qa` ships the bundled `qa-browser.mjs` Playwright driver so `[browser]` steps
  run through a persistent headed daemon.
- **`session-audit`** — token-waste audit for Claude Code session logs. A 4-phase pipeline
  (digest → landscape → hypothesis → attribution) over `~/.claude/projects/**`, with
  intermediates in an ephemeral workdir and the dated report archived to
  `~/.claude/audit-reports/`. Layered: bundled `bin/audit.js` owns the L0/L1 deterministic
  pass; the LLM reasons over aggregates and escalates to content only through a budget-
  capped `fetch` (~10 calls per audit, ≤2KB each). Reports rank findings by `habit` /
  `skill_file` / `config` attribution, with concrete fixes and target metrics so the next
  run is falsifiable. Requires Node.js for the bundled scripts.

### Maintenance

- Issue #39 specs artifacts retired to the GitHub wiki (`/archive-issue`).
- README `Contribute` section renamed to a `test-locally` framing; external-contribution
  steps dropped.

## v6.0.0 — 2026-08-23

### Features

- **`/plan-qa`** — post-implementation QA planning. Independent of `/review` (the developer
  chooses whether to run them sequentially or in parallel, and in what order). Interviews the
  developer to turn the specs and the diff into an executable QA specification: cases with
  `[bash]` / `[browser]` tagged steps, project traps codified as `Guard:`s on the exact steps
  that need them, a Coverage Map over every changed file, identities, preconditions, and
  named operator handoffs for the few actions an agent genuinely cannot do. Every Expected
  line is falsifiable — `[assert]` (machine-verifiable) or `[judge]` with an explicit pass/fail
  criterion fixed at plan time. Produces `/specs/qa/QA-<N>-<slug>.md`. Skip when the change
  has no running surface worth driving (a docs change, a script refactor).
- **`/execute-qa`** — runs a `/plan-qa` specification as written: preconditions first (a red
  automated suite means the run does not begin), cases in order with their tagged drivers
  and guards, verbatim operator handoffs. `[assert]` lines verify mechanically; `[judge]`
  lines are judged only against the plan's written criterion, with the observed evidence
  quoted next to the verdict and ambiguity escalating to PARTIAL — never a guessed pass.
  Appends one run section of verdicts and findings to `/specs/qa/QA-RESULTS-<N>-<slug>.md`;
  never modifies the plan.
- **`sync-skills`** — promoted from repo-local (`/Users/foyzul/.claude/skills/sync-skills/`)
  to plugin-shipped (`dev-pipeline/skills/sync-skills/`). Other-harness distribution (oh-my-pi,
  opencode, kimi, codex) is now a default part of the plugin, not a one-off on the host.
- **`requirement-coverage` review check** — new 17th sub-skill under `review/sub-skills/`.
  Static-only audit of test assertions against REQ acceptance criteria and ARCH edge-case
  rows: every criterion traced to a test that asserts it, every test traced back to a
  criterion. Distinguishes Covered / Weak / Uncovered / Manual and groups orphan tests.
- **QA gate wired into the pipeline.** `plan-architecture`, `generate-tasks`, `implement`,
  and `review` now know the QA gate exists; the last task of `/implement` points the developer
  at both review and `/plan-qa` (when applicable) and notes that the two are independent.
  `archive-issue` and `release-notes` recognise the new `specs/qa/QA-*.md` and
  `specs/qa/QA-RESULTS-*.md` artifact paths.

### Maintenance

- Plugin description now mentions the QA gate; `plugin.json` and `marketplace.json` are
  byte-identical on the field.
- Updated the pipeline diagram in `CLAUDE.md`, `README.md`, and `dev-pipeline/README.md`
  to show review and QA as independent gates.
- `task-completion` review sub-skill switched its regression-guard wording from "passes" to
  "exists and asserts" with a `🛑 static only` marker — consistent with the new
  `requirement-coverage` discipline.

## v5.0.0 — 2026-07-24

### Breaking

- **Artifact naming is now issue-prefixed.** `plan-requirements` and `plan-architecture`
  emit `REQ-<N>-<slug>.md` / `ARCH-<N>-<slug>.md` with a `> **Issue:** #N` header row, and
  `review` saves pipeline reports as `CODE-REVIEW-PIPELINE-<N>-<slug>.md`. With no linked
  issue the un-prefixed shape is still produced and the `Issue:` row is omitted. Existing
  `REQ-<slug>.md` / `ARCH-<slug>.md` files keep working — the read-side skills take an
  explicit path, so no migration is required.
- **`disable-model-invocation` removed from all 13 skills.** Invocation discipline now lives
  entirely in each skill's `description`, which carries an explicit "use only when the user
  asks…" clause.

### Features

- **`move-to-worktree`** — parks a clean, pushed feature branch in `.worktrees/<issue#>` and
  returns the primary checkout to the default branch, for parallel Phase 4 lanes. Git only;
  hard-stops unless `.worktrees/` is gitignored.
- **`finish-worktree`** — teardown counterpart; verifies the PR merged and the issue closed
  via `gh` before removing the worktree and deleting the local branch.
- **`archive-issue`** — retires a closed issue's `specs/` artifacts into the GitHub wiki,
  correlating files to the issue number through the new naming contract.
- **`release-notes`** — drafts a `CHANGELOG.md` entry from commits since the last git tag and
  suggests the next semver version from that tag, never from a project manifest.

### Maintenance

- Doc-hygiene CI removed entirely (workflow + reporter script + self-test). It only ever
  posted an advisory reminder to archive `specs/`/`CODE-REVIEW-*.md` artifacts after merge;
  that reminder is now a manual `/archive-issue` step, so the whole `.github/` machinery is gone.
- `commit.sh` unstages embedded git repositories (a nested `.worktrees/<N>` or stray clone
  that `git add -A` would commit as a `160000` gitlink) while preserving registered submodules.
- `AGENTS.md` and `CLAUDE.md` no longer restate the plugin version; `plugin.json` and
  `marketplace.json` are the only sources of truth.
