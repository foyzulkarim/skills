# AGENTS.md

This repository contains the `dev-pipeline` agent skills and their Claude Code marketplace. Read [`CLAUDE.md`](CLAUDE.md) first for repository conventions. Use each skill's `SKILL.md` and bundled files as the source for its behavior.

## Working agreement

Modify files only when the user explicitly requests an edit. Treat analysis, reports, and approved plans as read-only until the user explicitly authorizes changes.

## Verification

Run the relevant suite from the repository root. There is no build or package-manager setup.

| Command | Coverage |
|---|---|
| `bash tests/tracker-git.test.sh` | Commit and worktree guards, architecture search, tracker intake, and archival Git contracts |
| `bash tests/check-criteria.test.sh` | Links between criteria, tasks, cases, task checks and the challenge log. The copies of `check-criteria.sh` are identical |
| `bash tests/chain.test.sh` | State rules of an unattended run: stations, counters, verdicts, the push hook and the Stop hook |
| `bash tests/save-report.test.sh` | Review report names and the report write |
| `node --test dev-pipeline/skills/run-task-checks/qa.test.mjs` | QA browser driver and clips |
| `node --test dev-pipeline/skills/session-audit/test/audit.test.mjs` | Session audit artifacts and cost rules |
| `bash dev-pipeline/skills/session-stats/test/dashboard.test.sh` | Claude Code session dashboard |

Node.js runs browser and shell QA, session audit, and cost tracking. Bash helpers also use standard command-line tools. See the [tool requirements](dev-pipeline/README.md#tool-requirements) for skill-specific dependencies.

## Distribution and local development

The public [installation guide](README.md#install) starts with `npx skills`. Use the [checkout sync script](CLAUDE.md#sync-local-skill-copies) to test local changes. Inspect the destination before overwriting or removing skill copies.

Put each skill under `dev-pipeline/skills/<name>/`. Keep helpers next to its `SKILL.md` and reference them through `{base_directory}`. Use YAML frontmatter with `name`, a one-line `description`, and `model`. `color` is optional. Use the [refactoring guide](docs/skill-refactor-guide.md) for template extraction and verification.

Add new skills to the [plugin README](dev-pipeline/README.md). The plugin manifest already lists the `./skills/` directory. Update both manifest version fields together for a release. [Version fields](CLAUDE.md#releases-and-commits)

## Pipeline details

- Keep GitHub issue artifacts in the PR so `/archive-issue` can read them from the default branch after merge and issue closure. The Jira workflow uses approved artifacts from the feature branch. [Archive skill](dev-pipeline/skills/archive-issue/SKILL.md)
- Review check files in `review/sub-skills/` are bundled references. The dispatcher supplies each agent the diff command, full changed-file list, stack summary, and applicable paths. Each agent reads `_protocol.md` and its check file. [Review dispatch](dev-pipeline/skills/review/SKILL.md#step-3-dispatch-selected-checks)
- Run the architecture helper copies inside `dev-pipeline/skills/plan-architecture/`. [Architecture context gathering](dev-pipeline/skills/plan-architecture/SKILL.md#context-gathering)

Use Conventional Commits. The `commit` skill filters sensitive paths and embedded repositories during staging. [Commit skill](dev-pipeline/skills/commit/SKILL.md)
