# foyzulkarim/skills

`dev-pipeline` is a collection of agent skills for planning, implementing, and reviewing software changes. It also includes optional browser and shell QA, Git workflows, and Claude Code session tools.

## Install

Run this command in the project where you want to use the skills.

```bash
npx skills add foyzulkarim/skills
```

List the available skills or select specific skills and an agent.

```bash
npx skills add foyzulkarim/skills --list
npx skills add foyzulkarim/skills --skill plan-requirements plan-architecture --agent claude-code
```

Add `--global` to install for your user account. The default is project scope. Use the skill name in your agent, such as `/plan-requirements` in Claude Code. [Skills CLI command reference](https://github.com/vercel-labs/skills/blob/main/docs/commands.md#skills-add)

### Claude Code marketplace

To install the Claude Code plugin, run these commands in a Claude Code session.

```text
/plugin marketplace add foyzulkarim/skills
/plugin install dev-pipeline@foyzulkarim-skills
```

Invoke a marketplace skill with its plugin prefix, such as `/dev-pipeline:plan-requirements`. [Claude Code plugin installation](https://code.claude.com/docs/en/plugins/install) · [Skill locations and names](https://code.claude.com/docs/en/skills#choose-where-skills-load)

## Use the skills

- Start with the [pipeline and skill catalog](./dev-pipeline/README.md). It covers all seven phases, the unattended run, optional QA, and the supporting skills.
- Check the [tool requirements](./dev-pipeline/README.md#tool-requirements) for the skills you plan to use. Some need a specific CLI, data source, or agent capability.
- Use the [local development commands](./CLAUDE.md#local-development) to test changes from this checkout. Use `npx skills` for standard installation.

## Repository layout

| Path | Contents |
|---|---|
| [`dev-pipeline/skills/`](./dev-pipeline/skills) | Skill instructions, templates, scripts, and reference files |
| [`scripts/`](./scripts) | Skill sync script and agent target aliases |
| [`tests/`](./tests) | Git and tracker regression suite. Other suites are with their skills |
| [`docs/`](./docs) | Maintainer guide for refactoring skills |
| [`CLAUDE.md`](./CLAUDE.md) and [`AGENTS.md`](./AGENTS.md) | Repository and agent instructions |
| [`CHANGELOG.md`](./CHANGELOG.md) | Release history |

## Case study

Claude Lens V2 grew to 127,000 lines in 21 days. The retrospective covers 54 pull requests, the five pipeline phases, and parallel worktrees. [Presentation](https://github.com/foyzulkarim/claude-lens/blob/main/docs/claude-lens-v2-presentation.html) · [Merged PR report](https://github.com/foyzulkarim/claude-lens/blob/main/docs/merged-pr-report.md)
