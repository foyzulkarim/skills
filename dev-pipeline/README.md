# dev-pipeline

Use the seven-phase pipeline to define, design, plan, implement, and review software changes. Phases 1 to 5 are interactive and end with an approved plan. Phases 6 and 7 run with the developer, or unattended with `/build-feature`. Run optional QA against the running product after implementation.

## Install

Run `npx skills add foyzulkarim/skills` in the project where you want to use the skills. See the [installation guide](../README.md#install) for skill selection, user-wide installation, and the Claude Code marketplace alternative.

This guide uses short skill names. When you install the marketplace plugin, use the `/dev-pipeline:` prefix.

## Pipeline skills

```text
1. Requirements → 2. Architecture → 3. Task generation
                                            |
              +-----------------------------+-----------------------------+
              | manual                                                    | unattended
              v                                                           v
      6. Implementation                           4. Task checks → 5. Plan challenge
              |                                                           |
              v                                                           v
   7. Review, and optional QA                /build-feature: 6, the task check runs, 7
```

| Phase | Skill | Output |
|---|---|---|
| 1 | [`/plan-requirements`](./skills/plan-requirements/SKILL.md) | Requirements, acceptance criteria, and root-cause analysis for a bug |
| 2 | [`/plan-architecture`](./skills/plan-architecture/SKILL.md) | Design decisions, contracts, change footprint, and a path to the task file |
| 3 | [`/generate-tasks`](./skills/generate-tasks/SKILL.md) | Task specifications in `specs/tasks/`, with a verification mode and plan for each task |
| 4 | [`/generate-task-checks`](./skills/generate-task-checks/SKILL.md) | Task checks in `specs/qa/QA-<N>-<slug>.md`: how an independent agent proves each task against the criteria |
| 5 | [`/challenge-plan`](./skills/challenge-plan/SKILL.md) | The challenge log, the developer's approval and the plan hash, in the same file |
| 6 | [`/implement`](./skills/implement/SKILL.md) | Task changes, verification evidence, and task-scoped commits |
| 7 | [`/review`](./skills/review/SKILL.md) | A local report from up to 17 checks. Pipeline mode checks the linked specifications and task evidence. General mode accepts a PR, branch, staged changes, or a diff file |

### Entry points

A manual run does not need Phases 4 and 5. An unattended run needs them: run them after Phase 3, then [`/build-feature`](#unattended-run) runs Phases 6 and 7.

| Work | Phases | Input |
|---|---|---|
| New system | 1 → 2 → 3 → 6 → 7 | Start with the problem in Phase 1 |
| Feature with clear requirements | 2 → 3 → 6 → 7 | Give Phase 2 a brief |
| Bug that needs root-cause analysis | 1 → 3 → 6 → 7 | Run Phase 1 as root-cause analysis. Pass the REQ file to Phase 3 with `from:` |
| Small, well-understood change | 3 → 6 → 7 | Pass the brief to Phase 3 with `for:` |

When Phase 3 starts from a REQ file or a brief, it creates a lightweight ARCH before it writes the tasks. The ARCH and TASKS filenames share the same issue-and-slug suffix and live in separate directories.

Implementation uses `tdd` for test-first work, `test-after` for work verified after each increment, `ui` for human confirmation, or `checklist` for command outcomes. Use `/implement T1 auto` for one task without stepping or `/implement auto` for the pending tasks in dependency order. A whole-plan run needs approval. An autonomous UI task needs human confirmation before the skill marks it done in a separate commit. The `unattended` setting is for the implementer agents of `/build-feature`: they commit a candidate, and a separate agent verifies it.

Review proposes checks for the developer to confirm. Pipeline review always checks task completion. If a required check repeatedly returns no usable report, the verdict is `INCOMPLETE`. A bundled script writes the report, and each report name ends with a timestamp, so a second review does not replace the first. `/build-feature` uses `review auto`, which has no triage question.

### Task checks and plan challenge

Run Phases 4 and 5 after Phase 3, each in a new session. An unattended run needs them. Manual `/implement` does not.

| Skill | Output |
|---|---|
| [`/generate-task-checks`](./skills/generate-task-checks/SKILL.md) | Task checks in `specs/qa/QA-<N>-<slug>.md`: how an independent agent proves each task against the criteria |
| [`/challenge-plan`](./skills/challenge-plan/SKILL.md) | The challenge log, the developer's approval and the plan hash, in the same file |

Phases 3, 4 and 5 run `check-criteria.sh`, which checks the links between criteria, tasks, cases and task checks.

### Unattended run

After the approval of Phase 5, [`/build-feature`](./skills/build-feature/SKILL.md) runs the plan with no developer at the screen. It runs only in Claude Code.

| Station | Work |
|---|---|
| A Task loop | Implement one task, run the full suite, and commit |
| B Gate | The build, the full suite, and each task check, on `HEAD`. The first gate binds each check |
| C Review | The review checks on the change set |
| D Review fix | Fix the blocking findings, then the gate again |

`chain.sh` keeps the state of the run and decides each next station. This version runs one repository. The run never pushes and never opens a pull request. It ends with one report and the verdict `PASS`, `FAIL` or `INCOMPLETE`. During the run, `.claude/settings.local.json` has deny rules for the plan files, a hook that blocks a push and `gh pr create`, and a Stop hook. To stop a run, interrupt it and run `bash <skill folder>/chain.sh enforce off`.

## Optional QA

Run QA when the change has a running surface to verify. Choose whether to run QA before, alongside, or after review.

| Skill | Purpose |
|---|---|
| [`/run-task-checks`](./skills/run-task-checks/SKILL.md) | Proves the work against the running product, and writes the results to a separate file. With approved task checks, it binds each check one time to exact commands, and runs the bindings on a commit. A fresh agent reports the weak bindings. With no specs, it builds a QA plan from a PR or branch diff or a bug report, with coverage, guards, identities, expected results, and operator steps, and runs it |

| Input | Command |
|---|---|
| The checks of one task | `/run-task-checks T3 from: specs/architecture/ARCH-<N>-<slug>.md` |
| All checks of the plan | `/run-task-checks all from: specs/architecture/ARCH-<N>-<slug>.md` |
| The open operator steps, with the developer | `/run-task-checks operator from: specs/architecture/ARCH-<N>-<slug>.md` |
| A QA plan file | `/run-task-checks specs/qa/QA-<N>-<slug>.md` |
| No specs | `/run-task-checks PR 21`, `branch <name>`, or `bug #123` |

Each command accepts `[--env <name>] [--base <url>]`. The default environment is `local`. Store environment values in the gitignored `.env.qa.<name>` file. The `--base` flag overrides the URL. The run checks the target and required values before the first check. Use a test environment with test data.

A command decides an `assert` row. A separate judge compares the evidence of a `judge` row, or the screenshot of a `judge-visual` row, with the written pass rule. The row statuses are `PASS`, `FAIL`, `UNKNOWN` and `PENDING-OPERATOR`. The run has one lane. Evidence stays local, in `.qa-evidence/<attempt ID>/`.

Browser QA uses the bundled Playwright driver. It records video by default and can create a clip for each check from the saved run manifest. See the [browser setup and recording instructions](./skills/run-task-checks/browser-driver.md).

## Supporting skills

| Skill | Purpose |
|---|---|
| [`/start-task`](./skills/start-task/SKILL.md) | Creates or reuses a task branch from a GitHub issue, Jira key, local spec, or brief. It syncs the default branch, pushes the task branch, and writes context. Use `--context-only` for tracker intake on the current branch |
| [`/move-to-worktree`](./skills/move-to-worktree/SKILL.md) | Moves a clean, pushed numeric-issue branch to `.worktrees/<issue#>` and returns the primary checkout to the default branch |
| [`/finish-worktree`](./skills/finish-worktree/SKILL.md) | Removes a GitHub issue's worktree and local branch after the PR merges, the issue closes, and the remote branch is deleted |
| [`/commit`](./skills/commit/SKILL.md) | Creates a local conventional commit. Use `ask` to review the draft and choose which additional files to stage |
| [`/code-quality`](./skills/code-quality/SKILL.md) | Reviews working code for design, test, and performance problems. It saves numbered findings with suggested fixes and ends with the report |
| [`/archive-issue`](./skills/archive-issue/SKILL.md) | Publishes GitHub artifacts to the wiki after merge and issue closure. It publishes Jira artifacts to Confluence before merge. Publication and local cleanup need approval |
| [`/release-notes`](./skills/release-notes/SKILL.md) | Drafts a changelog entry and suggests a semantic version. Choose a baseline when the latest Git tag and changelog version differ |
| [`/sync-skills`](./skills/sync-skills/SKILL.md) | Uses this repository's checkout script to copy skills to another agent's skills directory. Run it from a checkout of this repository |
| [`/session-stats`](./skills/session-stats/SKILL.md) | Displays messages, tokens, cache use, and tool calls for the current Claude Code session or a named session ID |
| [`/session-audit`](./skills/session-audit/SKILL.md) | Audits Claude Code transcripts for estimated token and dollar waste. It ranks changes to habits, skill files, and configuration |
| [`/setup-cost-tracking`](./skills/setup-cost-tracking/SKILL.md) | Logs the cost that Claude Code reports through its statusline. The optional Stop hook records turn boundaries. Setup preserves existing statusline settings and hooks |

For `/move-to-worktree`, ensure Git ignores `.worktrees/` on the feature and default branches. Use `origin/<branch>` as the task branch's upstream. See the [checkout sync commands](../CLAUDE.md#sync-local-skill-copies) for local skill testing.

## Artifact paths

| Artifact | Path |
|---|---|
| Task context | `specs/context/<id>.md` |
| Requirements | `specs/requirements/REQ-<N>-<slug>.md` |
| Architecture | `specs/architecture/ARCH-<N>-<slug>.md` |
| Task specifications and evidence | `specs/tasks/TASKS-<N>-<slug>.md` |
| Review | `specs/reviews/CODE-REVIEW-*.md` |
| Code quality | `specs/reviews/CODE-QUALITY-<slug>.md` |
| Task checks, or a QA plan | `specs/qa/QA-<N>-<slug>.md` |
| QA bindings | `specs/qa/QA-BINDINGS-<N>-<slug>.md` |
| QA results | `specs/qa/QA-RESULTS-<N>-<slug>.md` |
| State record of an unattended run | `specs/reviews/RUN-<N>-<slug>.state.json` |
| Report of an unattended run | `specs/reviews/RUN-<N>-<slug>-<run ID>.md` |
| Session audit | `~/.claude/audit-reports/<YYYY-MM-DDTHHMMSSZ>.md` |

`<N>` is a GitHub issue number or Jira key. An `Issue:` header records `#123` for GitHub or `PROJ-42` for Jira. With no linked issue, omit `<N>-` from the filename. A PR-only QA plan can use `QA-PR-<number>.md`. QA bindings and QA results use the same suffix as their task checks or plan. A second code-quality report for the same branch adds `-2`, then `-3`, and so on.

## Tool requirements

| Tool or capability | Used by |
|---|---|
| Node.js and npm | Skills CLI installation |
| Bash and Git | Git workflows, local scripts, and dashboards. The worktree helpers use Git 2.22 or later |
| `gh` | GitHub intake and archival, PR review, and GitHub worktree cleanup |
| `acli` and optional `python3` | Jira intake. Python converts Jira rich text to Markdown when available |
| `twg` | Jira archival to Confluence |
| `jq` | GitHub intake, session statistics, checkout sync target aliases, and the unattended run |
| Node.js | Task check runs, session audit, and Claude Code cost tracking |
| Playwright and Chromium in the target project | Browser QA |
| FFmpeg with `drawtext` and `libx264` | QA clips. macOS `say` provides optional narration |
| Agent delegation | Review, whole-plan implementation, and the verifier, audit and judge agents of a task check run |
| Claude Code transcripts or settings | Session statistics, session audit, and cost tracking |

See the [changelog](../CHANGELOG.md) for release history.
