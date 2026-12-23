# Skill refactoring guide

Reduce the instructions an agent must load. Preserve the skill's behavior, decisions, and output format. Use [`plan-requirements`](../dev-pipeline/skills/plan-requirements/SKILL.md) and [`plan-architecture`](../dev-pipeline/skills/plan-architecture/SKILL.md) as current examples.

## Shorten the instructions

1. Keep the description on one line. State the purpose, output, and conditions for invoking the skill.
2. Preserve `name`, `model`, and optional `color` in the frontmatter.
3. Keep each principle where the agent needs to apply it. Refer to it from other sections.
4. Combine duplicate readiness checks into one gate.
5. State the input, output, and next phase in a short paragraph. Link to the [pipeline diagram](../dev-pipeline/README.md#pipeline-skills) if needed.
6. Place local conversation rules in the relevant phase. Keep shared rules once.
7. Keep the fewest examples that show each distinct decision, format, or failure case.

Preserve explicit invocation conditions so the agent can match a request to the skill. Keep skills model-invocable. The repository removed `disable-model-invocation` to support autonomous runs.

## Load references when needed

Keep an artifact template in the skill directory when the skill needs it only at the end. Point to `{base_directory}/artifact-template.md` and name the exact step that reads it. Require the agent to use that template for the artifact.

| Current example | File layout |
|---|---|
| Requirements and architecture | Each skill loads its artifact template when it writes the document. [Requirements](../dev-pipeline/skills/plan-requirements/SKILL.md#requirements-artifact-format) · [Architecture](../dev-pipeline/skills/plan-architecture/SKILL.md#architecture-artifact-format) |
| Task generation and QA | Each skill ships a template for its document or report. [Task template](../dev-pipeline/skills/generate-tasks/artifact-template.md) · [QA plan template](../dev-pipeline/skills/run-task-checks/qa-plan-template.md) · [QA results template](../dev-pipeline/skills/run-task-checks/artifact-template.md) |
| Implementation | The entry point selects a task, the shared procedure, and one verification mode. [Task procedure](../dev-pipeline/skills/implement/task-procedure.md) · [Modes](../dev-pipeline/skills/implement/modes) |
| Review | Checks share a protocol. The review agent loads its report template when it compiles the report. [Protocol](../dev-pipeline/skills/review/sub-skills/_protocol.md) · [Report template](../dev-pipeline/skills/review/report-template.md) |
| Code quality | Keep procedure in `SKILL.md` and rule criteria in the references. [Skill](../dev-pipeline/skills/code-quality/SKILL.md) · [References](../dev-pipeline/skills/code-quality/references) |

Keep short, immediate procedures inline when a separate file would add a read without saving context.

## Preserve the contract

- Keep artifact fields, file paths, and required output wording.
- Keep decision thresholds, probe categories, and acceptance criteria.
- Keep approval gates, stop conditions, and failure handling.
- Keep exact command examples and `{base_directory}` paths.
- Keep examples that specify how the agent must handle a distinct case.

## Verify the result

1. Compare the old and new instructions for required inputs, decisions, outputs, and failure paths.
2. Check that all references resolve and that each file loads at the intended step.
3. Run the [relevant regression commands](../CLAUDE.md#regression-tests).
4. Use the [checkout sync script](../CLAUDE.md#sync-local-skill-copies) to test changes in an agent with a disposable example.

Use line counts to find areas to inspect. Check behavior and the amount of content the agent must load before you accept a cut.
