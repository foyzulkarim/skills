# Criterion format

A criterion is one observable result that must be true when the work is done. Phase 1 writes the criteria, and Phase 4 writes the task checks from them. The developer approves the list before implementation. `run-task-checks` then judges each task, and later the full work, against that list.

This file is the maintainer reference for issue #57. It does not ship with the skills. Each skill template must contain the rules that it needs. The design is in `ARCH-57-unattended-implementation-criteria.md`.

## Where each part goes

| Part           | File                                                      | Written by           |
| -------------- | --------------------------------------------------------- | -------------------- |
| Criteria table | REQ. With no REQ, ARCH, next to "Inferred Requirements"   | `plan-requirements`, or the skill that writes the ARCH |
| Cases          | TASKS, as test scenarios or checklist items               | `generate-tasks`     |
| Task checks    | `specs/qa/QA-<N>-<slug>.md`                               | `generate-task-checks`, with the developer |
| Results        | `specs/qa/QA-RESULTS-<N>-<slug>.md`                        | `run-task-checks`    |

## How the parts connect

| Part              | ID     | Purpose                              | Inherits from                                        |
| ----------------- | ------ | ------------------------------------ | ---------------------------------------------------- |
| Requirement       | `R1`   | What must be true, and why           | The developer                                        |
| Criterion         | `R1.1` | One observable result of it          | Its requirement                                      |
| Task              | `T3`   | What the implementer changes         | Criteria (purpose) and Change Footprint (structure)  |
| Task check | `C3.1` | How the verifier proves the task     | Criteria (what to prove) and the task number (where) |

Strict rules:

1. Each criterion has one or more tasks, and one or more task checks.
2. Each task names one or more criteria and a footprint slice. A task without both is not permitted.
3. Each task has one or more task checks, and a check for each criterion that it names.
4. Each check belongs to one task, and names only criteria of that task.
5. If a link cannot be made, correct the phase that has the gap. Do not write a weak check.

## Criteria table

The heading is `## Criteria`. The table has these five columns, in this order.

| Column            | Content                                                                    |
| ----------------- | -------------------------------------------------------------------------- |
| ID                | `<source ID>.<n>`, for example `R1.2`                                      |
| Source            | One ID: a requirement (`R1`, `N1`) or an edge case (`E1`)                  |
| Tier              | `assert`, `judge` or `judge-visual`                                        |
| Observable result | One result, in product terms                                               |
| Pass rule         | `—` for `assert`. `Pass if … Fail if …` for `judge` and `judge-visual`     |

### Rules

1. Write one result in one row. "Returns 409 and names the field" is two rows.
2. Give each source one or more rows.
3. Name the exact element, value or message. "The status is red" is not sufficient if the page has two statuses.
4. Give each `R` source a negative row: a result that must not happen. If there is none, write `No negative row: <source ID> — <reason>` below the table.
5. Do not change, reuse or renumber an ID after approval.
6. Write `\|` for a `|` in a cell.

### Architecture criteria

Use these for a task with no result that a user can see, such as a migration. They are in ARCH, below `## Architecture Criteria`, with the same columns. The ID is `A1`, `A2`, and the Source is the requirement that the row serves or protects.

| ID  | Source | Tier   | Observable result                                              | Pass rule |
| --- | ------ | ------ | -------------------------------------------------------------- | --------- |
| A1  | R1     | assert | The migration applies, and its rollback restores the old schema | —         |

Do not use an architecture criterion when a requirement criterion can prove the task.

### Tiers

| Tier           | Use it when                                               | Evidence                       |
| -------------- | --------------------------------------------------------- | ------------------------------ |
| `assert`       | A command or a test can decide the result. The default    | The command and its output     |
| `judge`        | The result is a quality of text or behavior               | The text or output, quoted     |
| `judge-visual` | The result is visible only in the rendered page           | The screenshot path            |

Do not use `judge` when `assert` is possible.

### Pass rules

A pass rule has one property, one example that passes, and one example that fails. Two persons who read the rule must give the same verdict.

| Quality | Pass rule                                                                                                                                 |
| ------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| Bad     | Pass if the message is clear                                                                                                              |
| Bad     | Pass if the message is short and tells the user what to do (two properties)                                                               |
| Good    | Pass if it names one next action, such as "Sign in instead". Fail if it only states the problem, such as "Invalid email"                  |

For `judge-visual`, name the viewport. If a design reference exists, name its file. "Matches the design" is not a pass rule.

## Tasks and cases

The header of each task has these two lines:

```markdown
> **Satisfies:** R1.1, R1.2
> **Footprint slice:** [the ARCH Change Footprint rows that this task owns]
```

`Satisfies` replaces `Satisfies REQs`, and names criteria, not requirements.

A case is a test scenario or a checklist item in TASKS. It has two additions to the current format.

1. **A tag** at the end of the item: `_(verifies R1.1)_`. For more than one criterion: `_(verifies R1.1, R1.3)_`.
2. **An `Input:` line** below the item, indented two spaces.

```markdown
- **[name]** — GIVEN [precondition] WHEN [action] THEN [result] _(verifies R1.1)_
  - Input: [exact data]

- **[what to observe]** — expected: [observation] _(verifies R2.1)_
  - Input: none
```

### Rules

1. Give each criterion that the task names one or more cases in that task.
2. State the full result of each criterion that the tag names. A case must not state less than its criterion.
3. Write the exact input that reaches the behavior. If two inputs reach two branches, write two cases.
4. Write `Input: none` when the case has no input data.
5. Never write a secret. Write the env name.
6. Keep the current tags for a case that guards an ARCH risk, such as `_(guards ARCH backward-regression risk for <path>)_`. It needs no criterion and no `Input:` line.

The tag `_(verifies REQ edge case)_` is replaced by the ID of the edge case row, such as `_(verifies E1.1)_`.

## Task checks

This is Phase 4. `generate-task-checks` writes the list after `generate-tasks`. The developer goes through the list and approves it before `implement` starts. After that, no agent can change it.

TASKS tells the implementer what to build and test. The task checks tell an independent agent how to judge the result.

```markdown
## T3: [task title]

### C3.1: [what this check proves]

- Verifies: R1.1, R1.2
- Input: [exact data, or none]
- Steps:
  1. [action in product terms]
- Expected:
  - R1.1: [the result, with exact values]
  - R1.2: [the result, with exact values]
```

### Rules

1. Group the checks by task. The ID is `C<task number>.<n>`, so `C3.1` is the first check of T3. The verifier runs it when T3 is complete.
2. Write one `Expected` line for each criterion that the check verifies.
3. For `judge` and `judge-visual`, copy the pass rule from the Criteria table into the `Expected` line.
4. Write the steps so that a person can also do them. Do not write selectors: they do not exist before the code.
5. Start a step that only the developer can do with `[operator]`.
6. Do not use "the tests pass" as the only expected result. The implementer wrote those tests.
7. If a check needs more than one task, put it in the last of them. That task must depend on the others, directly or through another task.
8. Do not reuse or renumber a check ID after approval.
9. Write `> **Approved:** YYYY-MM-DD` in the header only after the developer approves the list.

## Results

`run-task-checks` writes one result for each check and criterion, such as `C3.1 / R1.1`. It writes its selectors and commands here, not in the list.

| Status             | Meaning                                                  | Effect on the run       |
| ------------------ | -------------------------------------------------------- | ----------------------- |
| `PASS`             | The evidence meets the criterion                         | —                       |
| `FAIL`             | The evidence does not meet it. No "minor" exception      | `FAIL`                  |
| `UNKNOWN`          | The evidence is not sufficient, or the check cannot run as written | `INCOMPLETE`            |
| `PENDING-OPERATOR` | A step needs the developer                               | `INCOMPLETE`            |

One `FAIL` makes the run `FAIL`, even with other `INCOMPLETE` rows. Write the evidence before the status.

## What the script checks

`check-criteria.sh` is step 2 of issue #57. `generate-tasks` runs it for the task rules, and `generate-task-checks` runs it for all rules. It must reject the plan and name the row or case when:

- there is no Criteria table, or its columns are different
- an ID is duplicated, or does not match `^((R|N|E)[0-9]+\.[0-9]+|A[0-9]+)$`
- an `R`, `N` or `E` ID does not start with its source ID
- a source in the requirement or edge case tables has no row, or a row has an unknown source
- the tier is not one of the three
- a `judge` or `judge-visual` row does not have both `Pass if` and `Fail if`
- a task has no `Satisfies` criteria or no footprint slice
- a criterion is in no task, or a task names an unknown criterion
- a criterion that a task names has no case in that task
- a tag names a criterion that its task does not name, or uses a range such as `R1.1–R1.3`
- a case with a `verifies` tag has no `Input:` line, or the line is empty
- a Change Footprint row in ARCH belongs to no task
- a task has no task check, or a group in the list has no task
- a criterion that a task names has no check in the group of that task
- a check names a criterion that its task does not name
- a check ID is duplicated or does not have its task number, or a check has no `Input:`, `Steps:` or `Expected:` part
- the criteria in `Verifies:` and the `Expected` lines are not the same
- the pass rule in an `Expected` line is not the same as in the Criteria table

The script checks form, not meaning. These checks need a reader:

| Check                                                            | Done by        |
| ---------------------------------------------------------------- | -------------- |
| The criterion is clear, and its negative row is correct          | Cold read      |
| The case or check is as strong as its criterion, and wrong code fails it | Plan challenge |
| The list proves what the developer wants                         | The developer, in the walkthrough |

## Example

REQ:

```markdown
## Functional Requirements

| ID  | Requirement                                          |
| --- | ---------------------------------------------------- |
| R1  | A person cannot register an email that is in use     |
| R2  | The duplicate email error helps the person continue  |

## Edge Cases & Failure Modes

| ID  | Scenario                                | Decision            | Rationale           |
| --- | --------------------------------------- | ------------------- | ------------------- |
| E1  | The email differs only in letter case   | Treat as duplicate  | It is one mailbox   |

## Criteria

| ID   | Source | Tier   | Observable result                                  | Pass rule |
| ---- | ------ | ------ | -------------------------------------------------- | --------- |
| R1.1 | R1     | assert | Registration with an email in use is rejected as a duplicate | — |
| R1.2 | R1     | assert | The rejected registration creates no account       | — |
| R2.1 | R2     | judge  | The error below the email field gives a next step  | Pass if it names one next action, such as "Sign in instead". Fail if it only states the problem, such as "Invalid email" |
| E1.1 | E1     | assert | An email that differs only in letter case is rejected as a duplicate | — |

No negative row: R2 — it only defines the text of an error.
```

TASKS:

```markdown
## Task T1: Reject a duplicate email

> **Depends on:** None
> **Satisfies:** R1.1, R1.2, E1.1
> **Footprint slice:** Modified: registration service (duplicate check)

- **rejects an email in use** — GIVEN an account with the email WHEN a person registers with it THEN the response is 409 and the number of accounts does not change _(verifies R1.1, R1.2)_
  - Input: existing `ana@example.com`; new `ana@example.com`
- **ignores letter case** — GIVEN an account with the email WHEN a person registers with a different letter case THEN the response is 409 _(verifies E1.1)_
  - Input: existing `ana@example.com`; new `Ana@Example.com`

## Task T2: Show a helpful duplicate error

> **Depends on:** T1
> **Satisfies:** R2.1
> **Footprint slice:** Modified: registration form (error text)

- **the error below the email field** — expected: the text names one next action _(verifies R2.1)_
  - Input: existing `ana@example.com`; new `ana@example.com`
```

Task checks:

```markdown
> **Approved:** 2026-12-23

## T1: Reject a duplicate email

### C1.1: A duplicate email is rejected

- Verifies: R1.1, R1.2
- Input: existing `ana@example.com`; new `ana@example.com`
- Steps:
  1. Count the accounts.
  2. Send a registration with the new email.
  3. Count the accounts again.
- Expected:
  - R1.1: the response status is 409
  - R1.2: the two counts are the same

### C1.2: Letter case does not make a new email

- Verifies: E1.1
- Input: existing `ana@example.com`; new `Ana@Example.com`
- Steps:
  1. Send a registration with the new email.
- Expected:
  - E1.1: the response status is 409

## T2: Show a helpful duplicate error

### C2.1: The error helps the person continue

- Verifies: R2.1
- Input: existing `ana@example.com`; new `ana@example.com`
- Steps:
  1. Open the registration page.
  2. Register with the new email.
  3. Read the error below the email field.
- Expected:
  - R2.1: Pass if it names one next action, such as "Sign in instead". Fail if it only states the problem, such as "Invalid email"
```
