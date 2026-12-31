# Tasks

> **Date:** [today's date]
> **Issue:** [#123 for a GitHub issue, XYZ-123 for a Jira key] _(omit this row entirely when there is no linked issue — never `#none` or empty)_

## Task T1: [Clear, Specific Title]

> **Status:** not started
> **Verification:** [tdd | test-after | ui | checklist]
> **Effort:** [xs | s | m | l | xl]
> **Priority:** [critical | high | medium | low]
> **Depends on:** [T2, T3, or "None"]
> **Satisfies:** [criterion IDs from the Criteria tables: R1.1, R1.2, E1.1, AC1 — criteria, not requirements]
> **Footprint slice:** [the exact paths of the New, Modified and Deleted rows of the ARCH Change Footprint that this task owns, each in backticks — e.g., New: `src/auth/AuthService.ts`; Modified: `src/users/UserRepo.ts`. One task owns a path]
> **High-risk areas touched:** [Areas of Impact entries with M/H risk this task touches, or "None"]

### Description

[2-3 sentences: WHAT this delivers and WHY. Context for a developer who has
never seen the codebase.]

### Test Plan

#### Test File(s)
- `tests/...` [path based on project conventions]

#### Test Scenarios

##### [Describe Block — e.g., "User Registration"]

- **T1.1 [test name]** — GIVEN [precondition] WHEN [action] THEN [expected outcome] _(verifies R1.1)_
  - Input: [the exact data that reaches the behavior]
- **T1.2 [test name]** — GIVEN [precondition] WHEN [action] THEN [expected outcome] _(verifies R1.2, R1.3)_
  - Input: [the exact data, or "none"]

##### [Describe Block — e.g., "Registration Validation"]

- **T1.3 [test name]** — GIVEN [precondition] WHEN [action] THEN [expected outcome] _(verifies R2.1)_
  - Input: [the exact data]

##### [Describe Block — e.g., "Registration Error Handling"]

- **T1.4 [test name]** — GIVEN [error condition] WHEN [action] THEN [error handling behavior] _(verifies E1.1)_
  - Input: [the exact data]

##### [Describe Block — e.g., "Resilience"]

- **[test name]** — GIVEN [transient failure] WHEN [action] THEN [recovery behavior] _(guards ARCH forward stress-test: [scenario])_

##### [Describe Block — e.g., "Regression Guard"]

- **[test name]** — GIVEN [existing behavior on touched-but-not-changed file] WHEN [action] THEN [behavior is preserved] _(guards ARCH backward-regression risk for `path/to/file`)_

[All scenarios pulled from the Criteria tables, ARCH forward stress-test
scenarios, and ARCH backward-regression risks for touched-but-not-changed
files. Each test should be independently meaningful and runnable.]

_A scenario or checklist item with a `verifies` tag is a **case**. The rules:_

- _**ID:** the name starts with `T<task number>.<n>`, such as `T1.2`. Do not reuse or renumber an ID after the plan is approved._
- _**Tag:** `_(verifies R1.1)_` names criterion IDs only, each one written out: `_(verifies R1.1, R1.3)_`, never a range. It names only criteria of this task's `Satisfies` line._
- _**Coverage:** each criterion of the `Satisfies` line has one or more cases in this task._
- _**Full result:** the case states the full result of each criterion that its tag names. A case must not state less than its criterion._
- _**Input:** one `  - Input:` line directly below the item, with the exact data that reaches the behavior. If two inputs reach two branches, write two cases. Write `Input: none` when the case has no input data. Never write a secret: write the env name._
- _**Guards:** a `guards` case needs no ID, no criterion and no `Input:` line when an automated test covers it. A guard that no test covers needs an architecture criterion and a task check._

### Implementation Notes

- **Module(s):** [from ARCH's Module Boundaries]
- **Pattern reference:** [existing file to follow — found by scanning src/]
- **Key decisions:** [from ARCH's Architecture Decisions Log — pull only those that constrain this task]
- **Libraries:** [specific packages — from ARCH's Tech Choices and package.json]
- **High-risk callouts:** [for any M/H Area of Impact this task touches: one-line note on what to watch for and how the test plan addresses it]

### Scope Boundaries

- Do NOT [from ARCH's Out of Scope section]
- Do NOT [agent-added boundaries to prevent gold-plating]
- Only implement [exact boundary from ARCH's structure]

### Files Expected

_Anchored on ARCH's Change Footprint — every entry below should map back to a
specific Footprint row, and every Footprint row claimed by this task should
appear here._

**New files:** _(from ARCH "New files / modules")_
- `src/...` [purpose, mirroring ARCH's "Pattern reference" column]
- `tests/...`

**Modified files:** _(from ARCH "Modified files / modules")_
- `src/...` ([what changes here, carried from ARCH])

**Must NOT modify:** _(from ARCH "Touched but not changed", plus task-scoped boundaries)_
- `src/...` (silent-regression hotspot — covered by regression-guard tests above)
- `src/...` (out of scope per ARCH "Out of Scope")

**Also touches:** _(a Footprint file that another task owns and this task also changes — name the owner and the part of the file this task changes; omit when none)_
- `src/...` (owner T[n]: [the part this task changes])

### TDD Sequence (optional)

[If the order of test implementation matters — e.g., build the base class before
testing inheritance — suggest a sequence here. Otherwise omit this section.]

---

_For `ui` and `checklist` tasks, replace the `### Test Plan` section with
`### Verification Checklist`: one item per line — **T[n].[m] [what to observe /
command to run]** — expected: [the observation or output that counts as pass]
_(verifies R2.1)_, with an `  - Input:` line below it, as in the example
below. Each item is a list item that starts with `- **`, with no checkbox.
The case rules above apply to each item with a `verifies` tag. For `ui`
tasks, keep a short `#### Testable Seams` list (render, conditional states,
handlers, a11y basics) that gets component tests. All other sections apply
unchanged in every mode._

```
### Verification Checklist

- **T2.1 [what to observe / command to run]** — expected: [the observation or output that counts as pass] _(verifies R2.1)_
  - Input: [the exact data, or "none"]
```

_For `ui` and `checklist` tasks only, add this block directly below the last
item of `### Verification Checklist`. Emit the heading and the table header, and
leave the rows empty (the row below shows the format) — `/implement` fills one
row per checklist item when the task is done, and `/review` reads it. Omit the block for `tdd` and `test-after` tasks: their tests
are the evidence._

```
### Evidence

| # | Checklist item | Observed result / command output | Screenshot | Date |
|---|----------------|----------------------------------|------------|------|
| 1 | [checklist item 1] | [what was observed, or the key output line; a pointer if long] | `specs/tasks/evidence/<N>-<slug>/T[n]-1.png` or "n/a" | [YYYY-MM-DD] |
```

_Multiple tasks: repeat the full `## Task T[n]` structure above under the single
`# Tasks` heading._

_End the file with one `## Decisions` section, after the last task. Emit the
heading and the table header, and leave the rows empty. In an autonomous run,
`/implement` adds one row for each decision that it makes for a gap in the
plan, and the developer confirms the rows in the report of the run._

```
## Decisions

| # | Task | Decision | Reason | Files |
|---|------|----------|--------|-------|
```

_Status values: `not started` (defined, not picked up) | `in progress`
(implementation underway) | `awaiting confirmation` (an autonomous `ui` task:
evidence recorded, the developer has not confirmed it yet) | `done` (verification
evidence produced) | `blocked` (cannot proceed — the reason and the changed
files are in a `> **Blocked:**` line below the Status; those edits stay
uncommitted until the task runs again). The implement skill
updates this field as it works._
