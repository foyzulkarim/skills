# Criterion format

A criterion is one observable result that must be true when the work is done. Phases 1–3 write the criteria, the developer approves them, and `verify-criteria` judges the work against them.

This file is the maintainer reference for issue #57. It does not ship with the skills. Each skill template must contain the rules that it needs. The design is in `ARCH-57-unattended-implementation-criteria.md`.

## Where each part goes

| Part           | File                                                      | Written by           |
| -------------- | --------------------------------------------------------- | -------------------- |
| Criteria table | REQ. With no REQ, ARCH, next to "Inferred Requirements"   | `plan-requirements`, or the skill that writes the ARCH |
| Cases          | TASKS, as test scenarios or checklist items               | `generate-tasks`     |
| Results        | `specs/qa/QA-RESULTS-<N>-<slug>.md`                        | `verify-criteria`    |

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

## Cases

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

1. Give each criterion one or more cases.
2. State the full result of each criterion that the tag names. A case must not state less than its criterion.
3. Write the exact input that reaches the behavior. If two inputs reach two branches, write two cases.
4. Write `Input: none` when the case has no input data.
5. Never write a secret. Write the env name.
6. Keep the current tags for a case that guards an ARCH risk, such as `_(guards ARCH backward-regression risk for <path>)_`. It needs no criterion and no `Input:` line.

The tag `_(verifies REQ edge case)_` is replaced by the ID of the edge case row, such as `_(verifies E1.1)_`.

## Results

| Status             | Meaning                                                  | Effect on the run       |
| ------------------ | -------------------------------------------------------- | ----------------------- |
| `PASS`             | The evidence meets the criterion                         | —                       |
| `FAIL`             | The evidence does not meet it. No "minor" exception      | `FAIL`                  |
| `UNKNOWN`          | The evidence is not sufficient for a verdict             | `INCOMPLETE`            |
| `PENDING-OPERATOR` | A step needs the developer                               | `INCOMPLETE`            |

One `FAIL` makes the run `FAIL`, even with other `INCOMPLETE` rows. Write the evidence before the status.

## What the script checks

`check-criteria.sh` is step 2 of issue #57. It must reject the plan and name the row or case when:

- there is no Criteria table, or its columns are different
- an ID is duplicated, or does not match `^(R|N|E)[0-9]+\.[0-9]+$`
- the ID does not start with its source ID
- a source in the requirement or edge case tables has no row, or a row has an unknown source
- the tier is not one of the three
- a `judge` or `judge-visual` row does not have both `Pass if` and `Fail if`
- a criterion has no case, or a tag names an unknown criterion
- a case with a `verifies` tag has no `Input:` line, or the line is empty

The script checks form, not meaning. These checks need a reader:

| Check                                                            | Done by        |
| ---------------------------------------------------------------- | -------------- |
| The criterion is clear, and its negative row is correct          | Cold read      |
| The case is as strong as its criterion, and wrong code fails it  | Plan challenge |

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
- **rejects an email in use** — GIVEN an account with the email WHEN a person registers with it THEN the response is 409 and the number of accounts does not change _(verifies R1.1, R1.2)_
  - Input: existing `ana@example.com`; new `ana@example.com`
- **ignores letter case** — GIVEN an account with the email WHEN a person registers with a different letter case THEN the response is 409 _(verifies E1.1)_
  - Input: existing `ana@example.com`; new `Ana@Example.com`
- **the error below the email field** — expected: the text names one next action _(verifies R2.1)_
  - Input: existing `ana@example.com`; new `ana@example.com`
```
