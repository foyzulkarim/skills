# dev-pipeline

Use the five-phase pipeline to define, design, implement, and review software changes. Run optional QA against the running product after implementation.

## Install

Run `npx skills add foyzulkarim/skills` in the project where you want to use the skills. See the [installation guide](../README.md#install) for skill selection, user-wide installation, and the Claude Code marketplace alternative.

This guide uses short skill names. When you install the marketplace plugin, use the `/dev-pipeline:` prefix.

## Pipeline skills

```text
1. Requirements → 2. Architecture → 3. Task generation → 4. Implementation
                                                                |
                                          +---------------------+-----+
                                          v                           v
                                      5. Review                   Optional QA
```

| Phase | Skill | Output |
|---|---|---|
| 1 | [`/plan-requirements`](./skills/plan-requirements/SKILL.md) | Requirements, acceptance criteria, and root-cause analysis for a bug |
| 2 | [`/plan-architecture`](./skills/plan-architecture/SKILL.md) | Design decisions, contracts, change footprint, and a path to the task file |
| 3 | [`/generate-tasks`](./skills/generate-tasks/SKILL.md) | Task specifications in `specs/tasks/`, with a verification mode and plan for each task |
| 4 | [`/implement`](./skills/implement/SKILL.md) | Task changes, verification evidence, and task-scoped commits |
| 5 | [`/review`](./skills/review/SKILL.md) | A local report from up to 17 checks. Pipeline mode checks the linked specifications and task evidence. General mode accepts a PR, branch, staged changes, or a diff file |

### Entry points

| Work | Phases | Input |
|---|---|---|
| New system | 1 → 2 → 3 → 4 → 5 | Start with the problem in Phase 1 |
| Feature with clear requirements | 2 → 3 → 4 → 5 | Give Phase 2 a brief |
| Bug that needs root-cause analysis | 1 → 3 → 4 → 5 | Run Phase 1 as root-cause analysis. Pass the REQ file to Phase 3 with `from:` |
| Small, well-understood change | 3 → 4 → 5 | Pass the brief to Phase 3 with `for:` |

When Phase 3 starts from a REQ file or a brief, it creates a lightweight ARCH before it writes the tasks. The ARCH and TASKS filenames share the same issue-and-slug suffix and live in separate directories.

Implementation uses `tdd` for test-first work, `test-after` for work verified after each increment, `ui` for human confirmation, or `checklist` for command outcomes. Use `/implement T1 auto` for one task without stepping or `/implement auto` for the pending tasks in dependency order. A whole-plan run needs approval. An autonomous UI task needs human confirmation before the skill marks it done in a separate commit.

Review proposes checks for the developer to confirm. Pipeline review always checks task completion. If a required check repeatedly returns no usable report, the verdict is `INCOMPLETE`.

### Task checks and plan challenge

Run these two skills after Phase 3, each in a new session. They are Phases 4 and 5 of the seven-phase flow for unattended implementation. Manual `/implement` does not need them.

| Skill | Output |
|---|---|
| [`/generate-task-checks`](./skills/generate-task-checks/SKILL.md) | Task checks in `specs/qa/QA-<N>-<slug>.md`: how an independent agent proves each task against the criteria |
| [`/challenge-plan`](./skills/challenge-plan/SKILL.md) | The challenge log, the developer's approval and the plan hash, in the same file |

Phases 3, 4 and 5 run `check-criteria.sh`, which checks the links between criteria, tasks, cases and task checks.

## Optional QA

Run QA when the change has a running surface to verify. Choose whether to run QA before, alongside, or after review.

| Skill | Purpose |
|---|---|
| [`/plan-qa`](./skills/plan-qa/SKILL.md) | Builds a QA plan from pipeline artifacts, a PR or branch diff, or a bug report. The plan records coverage, guards, identities, expected results, lanes, and operator handoffs |
| [`/execute-qa`](./skills/execute-qa/SKILL.md) | Runs a QA plan against the selected test environment. It runs shell and browser steps and appends verdicts and evidence to a separate results file |

Run `/execute-qa <plan> [--env <name>] [--base <url>]`. The default environment is `local`. Store environment values in the gitignored `.env.qa.<name>` file. The `--base` flag overrides the URL. The executor checks the target and required values before cases begin. It records unit and integration suite preconditions as skipped. Use a test environment with test data.

The executor verifies `[assert]` mechanically. It compares `[judge]` evidence or `[judge-visual]` screenshots against the plan's written criteria. For a multi-lane plan, the main agent runs lane 1 first. The remaining lanes use parallel agents and separate browser contexts.

Browser QA uses the bundled Playwright driver. It records video by default and can create per-case clips from the saved run manifest. See the [browser setup and recording instructions](./skills/execute-qa/SKILL.md#browser-driver).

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
| QA plan | `specs/qa/QA-<N>-<slug>.md` |
| QA results | `specs/qa/QA-RESULTS-<N>-<slug>.md` |
| Session audit | `~/.claude/audit-reports/<YYYY-MM-DDTHHMMSSZ>.md` |

`<N>` is a GitHub issue number or Jira key. An `Issue:` header records `#123` for GitHub or `PROJ-42` for Jira. With no linked issue, omit `<N>-` from the filename. A PR-only QA plan can use `QA-PR-<number>.md`. QA results use the same suffix as their plan. A second code-quality report for the same branch adds `-2`, then `-3`, and so on.

## Tool requirements

| Tool or capability | Used by |
|---|---|
| Node.js and npm | Skills CLI installation |
| Bash and Git | Git workflows, local scripts, and dashboards. The worktree helpers use Git 2.22 or later |
| `gh` | GitHub intake and archival, PR review, and GitHub worktree cleanup |
| `acli` and optional `python3` | Jira intake. Python converts Jira rich text to Markdown when available |
| `twg` | Jira archival to Confluence |
| `jq` | GitHub intake, session statistics, and checkout sync target aliases |
| Node.js | QA execution, session audit, and Claude Code cost tracking |
| Playwright and Chromium in the target project | Browser QA |
| FFmpeg with `drawtext` and `libx264` | QA clips. macOS `say` provides optional narration |
| Agent delegation | Review, whole-plan implementation, and multi-lane QA |
| Claude Code transcripts or settings | Session statistics, session audit, and cost tracking |

See the [changelog](../CHANGELOG.md) for release history.
