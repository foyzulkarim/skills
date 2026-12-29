# CLAUDE.md

This repository ships the `dev-pipeline` agent skills and a Claude Code marketplace. Read the target skill's `SKILL.md` before you change or describe its behavior.

The root [installation guide](README.md#install) starts with `npx skills`. The [plugin README](dev-pipeline/README.md) lists the available skills, pipeline entry points, artifact paths, and prerequisites.

## Repository layout

| Path | Purpose |
|---|---|
| [`.claude-plugin/marketplace.json`](.claude-plugin/marketplace.json) | Marketplace registry |
| [`dev-pipeline/.claude-plugin/plugin.json`](dev-pipeline/.claude-plugin/plugin.json) | Plugin manifest with the `./skills/` directory |
| [`dev-pipeline/skills/`](dev-pipeline/skills) | Skill entry points and bundled files |
| [`dev-pipeline/rules/`](dev-pipeline/rules) | Legacy rule files. Review loads its own check files |
| [`dev-pipeline/scripts/`](dev-pipeline/scripts) | Legacy copies of the architecture helpers. Phase 2 uses the copies next to its `SKILL.md` |
| [`scripts/`](scripts) | Checkout sync script and agent target aliases |
| [`tests/`](tests) | Repository-level Git and tracker regression tests |
| [`docs/`](docs) | Maintainer guides |

The repository uses Markdown, JSON, Bash, JavaScript, and one Python helper for Jira text conversion. Run the standalone suites with Bash and Node.js. The repository has no build system or dependency manifest.

## Pipeline contracts

- Read the `Tasks:` path in ARCH to find TASKS under `specs/tasks/`. The filenames share their suffix. Phase 3 creates a lightweight ARCH when it starts from a REQ or brief. [Task generation](dev-pipeline/skills/generate-tasks/SKILL.md#your-input)
- Keep requirements and architecture in their own artifacts. Record implementation status and verification evidence in TASKS. Legacy ARCH files can still supply embedded tasks. [Implementation](dev-pipeline/skills/implement/SKILL.md#precondition-the-tasks-contract-must-be-resolvable) · [Task procedure](dev-pipeline/skills/implement/task-procedure.md)
- Review dispatch sends each agent the diff command, the full changed-file list, and paths to applicable instructions and artifacts. Each check selects relevant files. Pipeline review requires task completion and retries required checks that return unusable reports. `save-report.sh` writes each report with a timestamped name. `review auto` is the review of an unattended run, with no triage question. [Review dispatch](dev-pipeline/skills/review/SKILL.md#step-3-dispatch-selected-checks)
- Run optional QA independently of review. `run-task-checks` binds each approved task check one time, and runs it on a commit. A fresh agent reports the weak bindings, and blocks nothing. With no specs, it writes a QA plan with the developer. The run has one lane. Browser steps use the bundled driver and clip helper. [Task check run](dev-pipeline/skills/run-task-checks/SKILL.md) · [QA plan](dev-pipeline/skills/run-task-checks/qa-plan.md)
- `/build-feature` runs an approved plan unattended, in Claude Code only. `chain.sh` keeps the state record, decides each next station, and commits the record files. It never pushes and never opens a pull request. Its implementer agents use the `unattended` setting of `implement`. [Unattended run](dev-pipeline/skills/build-feature/SKILL.md)
- Keep GitHub issue artifacts in the PR for archival from the default branch after merge and issue closure. For Jira, archive approved feature-branch artifacts to Confluence before merge. [Archival workflow](dev-pipeline/skills/archive-issue/SKILL.md)

### Bundled references

- Requirements, architecture, task generation, task checks, and the task check run each ship an `artifact-template.md`. `run-task-checks` also ships a bindings template and a QA plan template. Read each template at the point its skill specifies.
- `implement` uses [`task-procedure.md`](dev-pipeline/skills/implement/task-procedure.md) for shared steps and a [mode file](dev-pipeline/skills/implement/modes) for the task's verification mode. An implementer of `/build-feature` also reads [`unattended.md`](dev-pipeline/skills/implement/unattended.md).
- `review` dispatches checks from [`sub-skills/`](dev-pipeline/skills/review/sub-skills). Every check reads [`_protocol.md`](dev-pipeline/skills/review/sub-skills/_protocol.md). The agent compiles results with [`report-template.md`](dev-pipeline/skills/review/report-template.md) and saves the report with [`save-report.sh`](dev-pipeline/skills/review/save-report.sh).
- `code-quality` uses its own [references](dev-pipeline/skills/code-quality/references) and saves a separate report.

## Skill authoring

1. Add `dev-pipeline/skills/<name>/SKILL.md`.
2. Place the skill's helpers and references in the same skill directory.
3. List the skill in the [plugin README](dev-pipeline/README.md).
4. Run relevant regression tests and exercise the skill with a disposable example.

The `./skills/` manifest entry covers new skills under that directory. Put `name`, a one-line `description`, and `model: inherit` in the YAML frontmatter. Add `color` when useful. Keep explicit invocation guidance in the description and use English for instructions and comments.

Use explicit conversation phases for interactive skills. Keep one readiness gate before artifact generation. Use `{base_directory}` for bundled assets and preserve exact command syntax. Bash helpers use `#!/usr/bin/env bash` and `set -euo pipefail`. Document each helper's side effects.

Use the [refactoring guide](docs/skill-refactor-guide.md) to shorten instructions while preserving their contracts.

## Local development

### Regression tests

Run from the repository root. The suites use disposable fixtures and stub external services.

```bash
bash tests/tracker-git.test.sh
bash tests/check-criteria.test.sh
bash tests/chain.test.sh
bash tests/save-report.test.sh
node --test dev-pipeline/skills/run-task-checks/qa.test.mjs
node --test dev-pipeline/skills/session-audit/test/audit.test.mjs
bash dev-pipeline/skills/session-stats/test/dashboard.test.sh
```

Run a bundled helper directly when you need a focused check.

```bash
bash dev-pipeline/skills/plan-architecture/file-tree.sh
bash dev-pipeline/skills/plan-architecture/search-codebase.sh --help
```

### Sync local skill copies

Use [`scripts/sync-skills.sh`](scripts/sync-skills.sh) to test uncommitted changes from this checkout. The default target is `~/.claude/skills/`. The option `--target <dir>` selects another directory. Place it before the command.

| Command | Action |
|---|---|
| `scripts/sync-skills.sh push <skill>` | Copy one skill. Omit the name to copy all skills |
| `scripts/sync-skills.sh pull <skill>` | Copy back a skill marked with this checkout's source. Omit the name to pull all such skills |
| `scripts/sync-skills.sh import <skill>` | Copy a named skill from the target when its name is absent in this checkout |
| `scripts/sync-skills.sh nuke <skill>` | Remove the named target copy when its marker points into this checkout. Omit the name to remove all such copies |
| `scripts/sync-skills.sh --target <dir> push <skill>` | Copy to an explicit target directory |
| `scripts/sync-skills.sh --to <agent> push <skill>` | Resolve the alias and copy to its target |
| `scripts/sync-skills.sh list-targets` | Show aliases and their resolved directories |

Inspect the target before you overwrite or remove an existing skill. A regular `push` refreshes a marked target copy, even when its marker came from another checkout. A `pull` with no name skips a target copy whose skill is no longer in this checkout, and prints the `nuke --force` command for it. A regular `pull` or `nuke` checks that the marker points into this checkout. `push --force` and named `nuke --force` can overwrite or remove unmarked copies.

The alias map is in [`scripts/sync-targets.json`](scripts/sync-targets.json). `--to` and `list-targets` require `jq`. Use `claude` for Claude Code or `agents` for the shared `~/.agents/skills/` directory. The `/sync-skills` skill wraps this script and requires the repository checkout.

## Releases and commits

Update both version fields together when preparing a release.

- [Plugin manifest](dev-pipeline/.claude-plugin/plugin.json) `version`
- [Marketplace registry](.claude-plugin/marketplace.json) `plugins[0].version`

Use Conventional Commits. The `commit` skill excludes sensitive paths and embedded Git repositories from staging. It preserves registered submodules. Read [`CHANGELOG.md`](CHANGELOG.md) for release history.
