# Task Checks: [Feature / Bugfix Name]

> **Date:** [today's date]
> **Issue:** [#123 for a GitHub issue, XYZ-123 for a Jira key] _(omit this row entirely when there is no linked issue — never `#none` or empty)_
> **Architecture:** specs/architecture/ARCH-<N>-<slug>.md
> **Phase:** 4 of 7 (Task Checks)

_Do not write an `Approved` row. `/challenge-plan` adds `> **Approved:** YYYY-MM-DD · plan hash …` to this header when the developer approves the list._

## Setup

_The state that more than one check needs. The data and the commands come from "Verification Access" in ARCH. If no check needs shared state, write "None" and no table._

| State                 | How to make it                               | Reset              |
|-----------------------|----------------------------------------------|--------------------|
| [name of the state]   | [action or command from Verification Access] | [how to remove it] |

## T1: [task title, as in TASKS]

### C1.1: [what this check proves]

- Verifies: R1.1, R1.2
- Covers: T1.1, T1.2
- Needs: [a state from the Setup section — omit the line if there is none]
- Input: [exact data, or none]
- Steps:
  1. [action in product terms]
  2. [action in product terms]
- Expected:
  - R1.1: [the result, with the exact values of the criterion]
  - R1.2: [the result, with the exact values of the criterion]

## T2: [task title, as in TASKS]

### C2.1: [a check for a judged criterion, with an operator step]

- Verifies: R2.1, R2.2
- Covers: T2.1
- Input: [exact data, or none]
- Steps:
  1. [action in product terms]
  2. [operator] [the step that only the developer can do]
- Expected:
  - R2.1: Pass if [the pass rule, copied from the Criteria table]. Fail if [its example that fails]
  - R2.2 [operator]: [the result that needs the operator step]

## Challenge log

_Emit the heading and the table header, and leave the rows empty. `/challenge-plan` writes the rows._

| #   | Source | Check | Wrong code that passes, or gap | Resolution |
|-----|--------|-------|--------------------------------|------------|

---

_Rules for the checks. A script checks the form of each one; the meaning needs you._

1. _**Group and ID.** One `## T<n>:` group for each task, in the order of TASKS. The check ID is `C<task number>.<n>`: `C3.1` is the first check of T3. The verifier runs it when T3 is complete. Each task has one or more checks, and a check for each criterion of its `Satisfies` line._
2. _**Verifies.** Name only criteria of that task. Write one `Expected` line for each criterion, and no other `Expected` line._
3. _**Expected, `assert`.** Repeat the exact values of the criterion. The line must not be weaker than the criterion._
4. _**Expected, `judge` and `judge-visual`.** Copy the pass rule from the Criteria table, word for word. The script compares the two texts._
5. _**Covers.** Name each case that the check covers. The input of the check includes the input of each of these cases. Each case with a `verifies` tag is in one or more checks of its task._
6. _**Steps.** Write actions that a person can also do, in product terms. Do not write selectors: they do not exist before the code._
7. _**Operator.** Start a step that only the developer can do with `[operator]`, and put it last in its check. Mark each `Expected` line that needs that step: `- R2.2 [operator]: …`. A line with no mark must not need the step._
8. _**Not the implementer's tests.** Do not use "the tests pass" as the only expected result: the implementer writes those tests. One exception: a criterion that preserves behavior names tests that existed before the task._
9. _**More than one task.** A check that needs more than one task goes in the last of them. That task must depend on the others, directly or through another task._
10. _**Stable IDs and order.** Do not reuse or renumber a check ID after the plan is approved. The checks run in the order of the list._
