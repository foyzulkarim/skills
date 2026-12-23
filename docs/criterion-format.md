# Criterion format

A criterion is one observable result that must be true when the work is done. Phase 1 writes the criteria, and Phase 4 writes the task checks from them. Phase 5 challenges the plan, and the developer approves the list there, before implementation. `run-task-checks` then binds each check to exact commands, and judges each task, and later the full work, against that list.

This file is the maintainer reference for issue #57. It does not ship with the skills. Each skill template must contain the rules that it needs. The design is in `ARCH-57-unattended-implementation-criteria.md`.

## Where each part goes

| Part           | File                                                      | Written by           |
| -------------- | --------------------------------------------------------- | -------------------- |
| Criteria table | REQ. With no REQ, ARCH, next to "Inferred Requirements"   | `plan-requirements`, or the skill that writes the ARCH |
| Cases          | TASKS, as test scenarios or checklist items               | `generate-tasks`     |
| Task checks, Setup | `specs/qa/QA-<N>-<slug>.md`                           | `generate-task-checks` |
| Challenge log, approval line | The same QA file                            | `challenge-plan`, with the developer |
| Bindings       | `specs/qa/QA-BINDINGS-<N>-<slug>.md`                      | `run-task-checks`, the first time it runs a task |
| Results        | `specs/qa/QA-RESULTS-<N>-<slug>.md`                       | `run-task-checks`    |

## How the parts connect

| Part              | ID     | Purpose                              | Inherits from                                        |
| ----------------- | ------ | ------------------------------------ | ---------------------------------------------------- |
| Requirement       | `R1`   | What must be true, and why           | The developer                                        |
| Criterion         | `R1.1` | One observable result of it          | Its requirement                                      |
| Task              | `T3`   | What the implementer changes         | Criteria (purpose) and Change Footprint (structure)  |
| Case              | `T3.1` | One input and result that the implementer tests | Its task and its criteria                 |
| Task check        | `C3.1` | How the verifier proves the task     | Criteria (what to prove), the task number (where) and the cases (which inputs) |
| Binding           | `C3.1 / R1.1` | The exact commands and assertions of one row | Its check                             |

Three layers are frozen, each at its own time:

| Layer | Content | Frozen by |
| ----- | ------- | --------- |
| WHAT  | Criteria and task checks | The plan hash at approval |
| HOW   | Bindings | The audit of the binding |
| PROOF | Results | The commit ID in each result |

Strict rules:

1. Each criterion has one or more tasks, and one or more task checks.
2. Each task names one or more criteria and a footprint slice. A task without both is not permitted.
3. Each task has one or more task checks, and a check for each criterion that it names.
4. Each check belongs to one task, and names only criteria of that task.
5. Each case with a `verifies` tag is named by one or more checks of its task.
6. Each requirement has one or more rows in the challenge log.
7. If a link cannot be made, correct the phase that has the gap. Do not write a weak check.

## Criteria table

The heading is `## Criteria`. The table has these five columns, in this order. It replaces the "Acceptance Criterion" column of the requirement tables.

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
3. Name the exact element, value or message. "The status is red" is not sufficient if the page has two statuses. "Is rejected" is not sufficient if the result is status 409.
4. Give each `R` source a negative row: a result that must not happen. State it with `no`, `not`, `never` or `cannot`, because the script finds a negative row by these words. If there is none, write `No negative row: <source ID> — <reason>` below the table.
5. Do not change, reuse or renumber an ID after approval.
6. Write `\|` for a `|` in a cell.

### Architecture criteria

Use these for a task with no result that a user can see, such as a migration. They are in ARCH, below `## Architecture Criteria`, with the same columns. The ID is `AC1`, `AC2`, and the Source is the requirement that the row serves or protects. The Architecture Decisions Log keeps its `A1` IDs.

| ID  | Source | Tier   | Observable result                               | Pass rule |
| --- | ------ | ------ | ----------------------------------------------- | --------- |
| AC1 | R1     | assert | The migration applies to the current schema     | —         |
| AC2 | R1     | assert | The rollback of the migration restores the old schema | —   |

Do not use an architecture criterion when a requirement criterion can prove the task.

**Criteria that preserve behavior.** For a refactor, a dependency update or a docs change, the honest result is often that existing behavior does not change. Write that as an architecture criterion, and name the tests that prove it.

| ID  | Source | Tier   | Observable result                                                         | Pass rule |
| --- | ------ | ------ | ------------------------------------------------------------------------- | --------- |
| AC3 | R2     | assert | The existing tests in `tests/parser/` pass, and the task changes none of them | —     |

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
> **Footprint slice:** Modified: `src/services/registration.ts`; New: `src/services/duplicate-check.ts`
```

`Satisfies` replaces `Satisfies REQs`, and names criteria, not requirements.

The footprint slice uses the exact paths of the ARCH Change Footprint rows that the task owns. A description without the path is not sufficient. A path in a second repository starts with the name of that repository, such as `api:src/routes/profile.ts`.

Each footprint path has one owner: it is in the slice of one task. Another task that changes the same file names the path in its `Also touches` line, with the owner:

```markdown
**Also touches:**
- `src/services/registration.ts` (owner T1: [the part that this task changes])
```

A case is a test scenario or a checklist item in TASKS. It has three additions to the current format.

1. **An ID** at the start of the name: `T<task number>.<n>`, such as `T1.2`.
2. **A tag** at the end of the item: `_(verifies R1.1)_`. For more than one criterion: `_(verifies R1.1, R1.3)_`.
3. **An `Input:` line** below the item, indented two spaces.

```markdown
- **T1.1 [name]** — GIVEN [precondition] WHEN [action] THEN [result] _(verifies R1.1)_
  - Input: [exact data]

- **T2.1 [what to observe]** — expected: [observation] _(verifies R2.1)_
  - Input: none
```

### Rules

1. Give each criterion that the task names one or more cases in that task.
2. State the full result of each criterion that the tag names. A case must not state less than its criterion.
3. Write the exact input that reaches the behavior. If two inputs reach two branches, write two cases.
4. Write `Input: none` when the case has no input data.
5. Never write a secret. Write the env name.
6. Keep the current tags for a case that guards an ARCH risk, such as `_(guards ARCH backward-regression risk for <path>)_`. It needs no ID, no criterion and no `Input:` line when an automated test covers it: the gate runs the full suite. A guard that no test covers needs an architecture criterion and a check. A `verifies` tag names criterion IDs only, so a case for an ARCH forward stress-test uses `_(guards ARCH forward stress-test: <scenario>)_`.
7. Do not reuse or renumber a case ID after approval.

The tag `_(verifies REQ edge case)_` is replaced by the ID of the edge case row, such as `_(verifies E1.1)_`.

## Task checks

This is Phase 4. `generate-task-checks` writes the list after `generate-tasks`. In Phase 5, `challenge-plan` challenges the list, and the developer goes through it and approves it before `implement` starts. After that, no agent can change it.

TASKS tells the implementer what to build and test. The task checks tell an independent agent how to judge the result.

```markdown
## T3: [task title]

### C3.1: [what this check proves]

- Verifies: R1.1, R1.2
- Covers: T3.1, T3.2
- Needs: [a state from the Setup section. Omit the line if there is none]
- Input: [exact data, or none]
- Steps:
  1. [action in product terms]
- Expected:
  - R1.1: [the result, with exact values]
  - R1.2: [the result, with exact values]
```

### Rules

1. Group the checks by task. The ID is `C<task number>.<n>`, so `C3.1` is the first check of T3. The verifier runs it when T3 is complete.
2. Write one `Expected` line for each criterion that the check verifies. For `assert`, repeat the exact values of the criterion. The line must not be weaker than the criterion.
3. For `judge` and `judge-visual`, copy the pass rule from the Criteria table into the `Expected` line.
4. Name each case that the check covers in the `Covers:` line. The input of the check must include the input of each of these cases.
5. Write the steps so that a person can also do them. Do not write selectors: they do not exist before the code.
6. Start a step that only the developer can do with `[operator]`. Put it last in its check, because each step after it also waits for the developer. Mark each `Expected` line that needs the step: `- R2.2 [operator]: [the result]`. A line with no mark must not need the step. Only a marked row can be `PENDING-OPERATOR`.
7. Do not use "the tests pass" as the only expected result: the implementer wrote those tests. One exception: a criterion that preserves behavior names tests that existed before the task.
8. If a check needs more than one task, put it in the last of them. That task must depend on the others, directly or through another task.
9. Do not reuse or renumber a check ID after approval.
10. The checks run in the order of the list.

### Setup

The QA file has one `## Setup` section before the first task. It prepares the state that more than one check needs. The data and the commands come from "Verification Access" in ARCH.

```markdown
## Setup

| State                 | How to make it                              | Reset                 |
| --------------------- | ------------------------------------------- | --------------------- |
| [name of the state]   | [action or command from Verification Access] | [how to remove it]    |
```

Write "None" if no check needs shared state.

### Challenge log

This is Phase 5. `challenge-plan` starts a separate agent that reads REQ, ARCH, TASKS and the task checks. The agent follows each requirement to its checks, and finds what the checks do not prove. It does not follow the links again: the script does that. It does not look for checks to merge.

| #   | Asked for | Question |
| --- | --------- | -------- |
| 1   | Each check | "Which wrong code would pass this check?" Examine other paths, boundary values and other kinds of input. For a bugfix, examine the code before the fix first |
| 2   | Each `Expected` line | "Is this weaker than its criterion?" |
| 3   | The requirements | "Which result does a requirement state that no criterion row has?" |
| 4   | Each check | "Which later task or operator step does this check depend on?" |
| 5   | Each requirement | "If each check that names its criteria passes, how can the requirement still be false?" |
| 6   | Each requirement that more than one task builds | "Which check runs the full path, from the user action to the final result?" |
| 7   | Each requirement with more than one interaction | "Which sequence of interactions does no check run?" |
| 8   | Each requirement | "Where does the requirement put the result (screen, response, database, log, other system), and which check observes it there?" |
| 9   | The criteria | "Which two criteria cannot be true together?" Examine criteria of different tasks that name the same element, value or data |

The agent writes one row for each answer. Each requirement needs one or more rows: "no gap found" is also a row. Each row needs one resolution before the approval.

```markdown
## Challenge log

| #   | Source | Check | Wrong code that passes, or gap            | Resolution                  |
| --- | ------ | ----- | ----------------------------------------- | --------------------------- |
| 1   | R1     | C1.1  | [answer of the plan challenge]            | [one of the four below]     |
| 2   | R1     | —     | [answer about the requirement as a whole] | [one of the four below]     |
```

The Source column has the ID of the source: `R`, `N` or `E`. Each `R` and `N` source needs one or more rows. The Check column has `—` when the answer is about the requirement as a whole. For question 9, write the row for one of the two sources, and name the two criteria in the answer.

After an amendment, remove the rows of each changed requirement, and ask the questions again.

| Resolution | Meaning |
| ---------- | ------- |
| `covered by C3.2` | Another check already fails that wrong code. For a row with no gap: the named checks prove the requirement |
| `added C3.4` | A new check now fails it |
| `corrected R1.2` | The criterion or the check was corrected |
| `accepted: <reason>` | The developer accepts the risk. No agent can write this |

### Approval

After the developer approves the list, `challenge-plan` writes this line in the header:

```markdown
> **Approved:** YYYY-MM-DD · plan hash `<12 characters>`
```

The plan hash is the first 12 characters of the SHA-256 of REQ, ARCH, TASKS and the QA file, in that order. The `Approved` line is not part of it. With no REQ, the hash starts with ARCH. `check-criteria.sh --hash` prints it. `chain.sh approve` calculates it again, and refuses a different value.

## Bindings

A binding is the exact method that proves one row. `run-task-checks` writes it the first time that it runs a task. A fresh agent audits it. After that, the gate runs the same binding again on each new commit.

```markdown
## C3.1

> **Bound at:** [commit] · **Audit:** PASS, YYYY-MM-DD

| Row         | Steps                              | Assertion                    | Negative control                         |
| ----------- | ---------------------------------- | ---------------------------- | ---------------------------------------- |
| C3.1 / R1.1 | `[bash] …` or `[browser] …`        | [what the output must be]    | [the change, and the result that must fail] |
```

The steps use the format of the current QA plans: a `[bash]` or `[browser]` tag, driver commands with relative URLs, and env names for secrets. The rows of one check are one sequence: the steps have one numbering through the check.

The `Audit` field is `pending` until the audit agent writes `PASS, YYYY-MM-DD` or `REJECTED, YYYY-MM-DD — <reason>`. A result row counts only when its binding has `Audit: PASS`.

The file starts with one `## Run setup` section: the Start command, the shell setup, the preconditions, the identities and the setup states. They come from "Verification Access" in ARCH and from the `## Setup` table of the QA file. The audit agent reads this section with each binding.

### Rules

1. Observe the product: the running app, a command, or stored data. A test that the implementer wrote is not sufficient as the only evidence.
2. Write one assertion for each property of the `Expected` line. "The error is visible below the field" needs the correct element, its visibility and its text.
3. Use the exact values of the `Expected` line.
4. Give each `assert` row a negative control. Rule 8 has the one exception. Break the behavior in a temporary worktree of the commit under test: the assertion must fail there. When that is not practical, use an input or a state that must fail.
5. Run the control at the first `PASS` of the row. Record the baseline pass and the control failure. A control that does not fail rejects the binding: it goes back to the verifier one time, with a new audit. After a second rejection, the row is `UNKNOWN`, plan. A control that fails for another reason is not valid, and the row is `UNKNOWN`, environment.
6. `judge` and `judge-visual` rows have no negative control: write `none: judged`. Their steps collect the evidence, and the pass rule is the assertion.
7. Do not change a binding after its audit. If it no longer resolves, only the verifier can write it again, one time, with a new audit. A `> **Rebound:** [commit] — [reason]` line below the `Bound at` line gives the reason.
8. Bind and audit an operator row with the other rows of its check. Its steps contain the `[operator]` step. Its negative control runs at its first `PASS`, if the control needs no operator step. If it does, write `none: operator`.

The audit agent answers one question for each binding: "Which wrong code would pass this binding?"

## Results

`run-task-checks` writes one result for each check and criterion, such as `C3.1 / R1.1`. Each run is a new section. Do not overwrite an earlier section.

```markdown
## Run [attempt ID] · station [A, B, operator or manual] · commit [ID] · [complete or stopped]

| Row         | Evidence                         | Status |
| ----------- | -------------------------------- | ------ |
| C3.1 / R1.1 | [command and output, or a path]  | PASS   |
```

A section of station B starts with two rows, `build` and `suite`, for the build and the full test suite. `chain.sh` reads them.

A result is valid only for the commit in its section header. With a second repository, the header has one commit for each repository, such as `commit 1a2b3c4 · api 5d6e7f8`. The `Bound at` line of a binding uses the same form. A section without `complete` is not a pass.

| Status             | Meaning                                                  | Effect on the run       |
| ------------------ | -------------------------------------------------------- | ----------------------- |
| `PASS`             | The evidence meets the criterion                         | —                       |
| `FAIL`             | The evidence does not meet it. No "minor" exception      | A repair. `FAIL` if the row is still open at the end |
| `UNKNOWN`          | The environment failed, or the check cannot run as written. Write which of the two: `UNKNOWN, environment` or `UNKNOWN, plan` | `INCOMPLETE` |
| `PENDING-OPERATOR` | The step needs the developer. Each `Expected` line with the `[operator]` mark has this status | `INCOMPLETE` |

A `FAIL` row goes to a repair first. A `FAIL` row that is still open at the end makes the run `FAIL`, even with other `INCOMPLETE` rows. Write the evidence before the status. Save the evidence of each run in its own folder, `.qa-evidence/<attempt ID>/`. The folder is local, and git ignores it.

The verifier writes the rows. Each judge writes the status of its row. Only `chain.sh record` writes `complete` or `stopped` in the header.

A run of `/run-task-checks` with no controller has the station `manual`, and its coordinator writes `complete` or `stopped`. A `manual` section is not a pass of a `/build-feature` run.

The result of an operator row is also valid only for its commit. A later code change makes the row `PENDING-OPERATOR` again.

## What the script checks

`check-criteria.sh` is step 2 of issue #57. It is one Bash file with POSIX `awk`. Its one argument is the ARCH path. It finds the REQ and the TASKS file from the `Requirements source` and `Tasks` rows of the ARCH header, and the QA file from the stem of the ARCH file name. It prints one line for each failure, and its exit code is 1 when a rule fails. `generate-tasks` runs it with `--tasks-only`, which omits the rules for task checks. `generate-task-checks` runs it with `--no-challenge-log`, which omits the two rules for the challenge log, because the log is still empty. `challenge-plan` runs it for all rules, before the approval. It must reject the plan and name the row or case when:

- there is no Criteria table, or its columns are different
- an ID is duplicated, or does not match `^((R|N|E)[0-9]+\.[0-9]+|AC[0-9]+)$`
- an `R`, `N` or `E` ID does not start with its source ID
- a source in the requirement or edge case tables has no row, or a row has an unknown source
- an `R` source has no negative row and no `No negative row:` line
- the tier is not one of the three
- a `judge` or `judge-visual` row does not have both `Pass if` and `Fail if`
- a task has no `Satisfies` criteria or no footprint slice
- a footprint slice has a path that is not a New, Modified or Deleted row of the ARCH Change Footprint
- a New, Modified or Deleted row of the Change Footprint belongs to no task
- a footprint path is in the slice of two tasks
- an `Also touches` line names a path that is not a row of the Change Footprint, or does not name the task that owns the path
- a task depends on a task that does not exist, or the dependencies have a cycle
- a criterion is in no task, or a task names an unknown criterion
- a criterion that a task names has no case in that task
- a tag names a criterion that its task does not name, uses a range such as `R1.1–R1.3`, or has a text that is not a criterion ID, such as `REQ edge case`
- a case with a `verifies` tag has no ID, a duplicated ID, or an ID without its task number, or the tag is not in a list item
- a case with a `verifies` tag has no `Input:` line, or the line is empty

Not with `--tasks-only`:

- a task has no task check, or a group in the list has no task
- a criterion that a task names has no check in the group of that task
- a check names a criterion that its task does not name
- a check ID is duplicated or does not have its task number, or a check has no `Covers:`, `Input:`, `Steps:` or `Expected:` part
- a `Covers:` line names a case of another task, or a case with a `verifies` tag is in no check
- the criteria in `Verifies:` and the `Expected` lines are not the same
- the pass rule in an `Expected` line is not the same as in the Criteria table
- an `[operator]` step is not the last step of its check
- a check has an `[operator]` step and no `Expected` line with the `[operator]` mark, or it has a marked line and no `[operator]` step

Not with `--tasks-only` or `--no-challenge-log`:

- a row of the challenge log has no resolution, or a resolution that is not one of the four, or a `covered by` or `added` resolution that names a check that is not in the list
- an `R` or `N` source has no row in the challenge log

The script checks form, not meaning. These checks need a reader:

| Check                                                            | Done by        |
| ---------------------------------------------------------------- | -------------- |
| The criterion is clear, and its negative row is correct          | Cold read      |
| The case or check is as strong as its criterion, and wrong code fails it | Plan challenge, recorded in the challenge log |
| The checks of one requirement prove it together | Plan challenge, questions 5 to 8 |
| No two criteria conflict | Plan challenge, question 9 |
| The list proves what the developer wants                         | The developer, in the walkthrough |
| The binding proves its check                                     | The audit agent |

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
| R1.1 | R1     | assert | Registration with an email in use returns status 409 | — |
| R1.2 | R1     | assert | The rejected registration creates no account       | — |
| R2.1 | R2     | judge  | The error below the email field gives a next step  | Pass if it names one next action, such as "Sign in instead". Fail if it only states the problem, such as "Invalid email" |
| E1.1 | E1     | assert | Registration with an email that differs only in letter case returns status 409 | — |

No negative row: R2 — it only defines the text of an error.
```

TASKS:

```markdown
## Task T1: Reject a duplicate email

> **Depends on:** None
> **Satisfies:** R1.1, R1.2, E1.1
> **Footprint slice:** Modified: `src/services/registration.ts`

- **T1.1 rejects an email in use** — GIVEN an account with the email WHEN a person registers with it THEN the response is 409 and the number of accounts does not change _(verifies R1.1, R1.2)_
  - Input: existing `ana@example.com`; new `ana@example.com`
- **T1.2 ignores letter case** — GIVEN an account with the email WHEN a person registers with a different letter case THEN the response is 409 _(verifies E1.1)_
  - Input: existing `ana@example.com`; new `Ana@Example.com`

## Task T2: Show a helpful duplicate error

> **Depends on:** T1
> **Satisfies:** R2.1
> **Footprint slice:** Modified: `src/pages/register/form.tsx`

- **T2.1 the error below the email field** — expected: the text names one next action _(verifies R2.1)_
  - Input: existing `ana@example.com`; new `ana@example.com`
```

Task checks:

```markdown
> **Approved:** 2026-12-23 · plan hash `3f9a1c07b2e4`

## Setup

| State                         | How to make it                          | Reset              |
| ----------------------------- | --------------------------------------- | ------------------ |
| Account `ana@example.com`     | The seed command in Verification Access | Delete the account |

## T1: Reject a duplicate email

### C1.1: A duplicate email is rejected

- Verifies: R1.1, R1.2
- Covers: T1.1
- Needs: Account `ana@example.com`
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
- Covers: T1.2
- Needs: Account `ana@example.com`
- Input: existing `ana@example.com`; new `Ana@Example.com`
- Steps:
  1. Send a registration with the new email.
- Expected:
  - E1.1: the response status is 409

## T2: Show a helpful duplicate error

### C2.1: The error helps the person continue

- Verifies: R2.1
- Covers: T2.1
- Needs: Account `ana@example.com`
- Input: existing `ana@example.com`; new `ana@example.com`
- Steps:
  1. Open the registration page.
  2. Register with the new email.
  3. Read the error below the email field.
- Expected:
  - R2.1: Pass if it names one next action, such as "Sign in instead". Fail if it only states the problem, such as "Invalid email"

## Challenge log

| #   | Source | Check | Wrong code that passes, or gap                             | Resolution                                   |
| --- | ------ | ----- | ---------------------------------------------------------- | -------------------------------------------- |
| 1   | R1     | C1.1  | Code that rejects only an email with no space at the end   | accepted: the form removes spaces before it sends |
| 2   | R2     | C2.1  | An error text in a hidden element                          | corrected R2.1: "below the email field" means visible there |
| 3   | R2     | —     | No gap found. C2.1 runs the full path: the page, the registration and the error | covered by C2.1 |
```

Bindings, written by `run-task-checks` after T1 is implemented:

```markdown
## C1.1

> **Bound at:** 1a2b3c4 · **Audit:** PASS, 2026-12-23

| Row         | Steps                                                        | Assertion                    | Negative control                                              |
| ----------- | ------------------------------------------------------------ | ---------------------------- | ------------------------------------------------------------- |
| C1.1 / R1.1 | `[bash]` send the registration to the local app, print the status | The output is `409`     | Worktree with no duplicate check: the output is `201`         |
| C1.1 / R1.2 | `[bash]` count the accounts before and after the registration | The two counts are the same | The same worktree: the second count is larger by 1            |
```
