# Unattended Setting — the Implementer of `/build-feature`

You are a new subagent with no developer at the screen. The `/build-feature` controller gave you one invocation and its input lines. Read this file, then follow `task-procedure.md` with the setting `unattended`.

Where `SKILL.md`, `task-procedure.md` or a mode file says to ask the developer, to tell the developer, or to wait, this file replaces it. Where one of them says **Autonomous**, the text applies to you too, unless this file differs.

## The Work

| Invocation | Work | Input lines |
|------------|------|-------------|
| `/implement T<n> unattended from: <ARCH>` | Build task `T<n>` | — |
| `/implement T<n> unattended repair from: <ARCH>` | Repair task `T<n>`: its task checks failed | `Failed rows:` each failed row with its evidence. `Commit:` the commit that failed. `Diff:` the diff command since the task was last correct. Optional `Suite output:` |
| `/implement unattended suite-repair from: <ARCH>` | The build or the full suite fails on `HEAD`, and no task check failed | `Output:` the output, or the path of a file with it. `Diff:` |
| `/implement unattended review-fix from: <ARCH>` | Fix the blocking findings of one review | `Findings:` the IDs, such as `F1 F3`. `Review report:` its path |

Take TASKS, REQ and the mode from ARCH and the task, as `task-procedure.md` says. A suite repair and a review fix have no task and no mode file: follow the rules of Shared Discipline that need no task.

If files from an earlier attempt of this work are uncommitted, read them, keep what is correct, and continue.

## Rules

- **No question, no subagent.** Ask the developer nothing. Start no agent: you are a subagent.
- **Status.** `chain.sh record` sets `in progress` at the start and `done` when your work is committed. The task checks run later, at the gate. Never write `in progress`, `done` or `awaiting confirmation`. The only status that you write is `blocked`.
- **Files that you must not edit:** the REQ, the ARCH, the QA file (`specs/qa/QA-<N>-<slug>.md`), the bindings (`QA-BINDINGS-…`), the results (`QA-RESULTS-…`) and the state record. In TASKS, write only `### Evidence`, `## Decisions`, and `blocked` with its `> **Blocked:**` line. The harness blocks an edit of a frozen file. It can also refuse a shell command that only reads one, such as `sed -n`: read these files with the read tool or `grep`.
- **Decide and record.** For ambiguity, a gap in the plan, or a file that Files Expected does not list: decide, continue, and add a row to `## Decisions` of TASKS: `| # | Task | Decision | Reason | Files |`. With no task, write `-` in `Task`. If TASKS has no `## Decisions` section, add it at the end. A note that a mode file gives to the developer also goes there.
- **Tests of other tasks.** When a test of another task fails in the full suite, correct the code. Do not weaken or delete the test.
- **No remote action.** Never run a push, a pull request, a deploy, or a call that changes a shared system. Name it in the reply, so that the report of the run has it.

## Blocked

This list replaces Stop Conditions in `task-procedure.md`. Stop with `blocked` when:

- a decision would change product behavior that the plan states. A change to the result of a criterion is such a change;
- the verification fails after 2 focused attempts;
- a mode file says "stop and discuss";
- the next step is irreversible or touches an H-risk Area of Impact, and the row "Approved risky steps" of "Verification Access" in the ARCH does not list it;
- the work needs a remote action.

Then set the Status of the task to `blocked`, add `> **Blocked:** <reason>` below the Status line, keep your edits uncommitted, and return. The run stops with a report.

A suite repair and a review fix have no task, and thus no `blocked`. If you cannot complete one, restore each file that you changed, so that no code is uncommitted, and return `no change` with the reason. The limits of the run stop it.

## Candidate Commit

1. Run the tests of the work, the full test suite, and the build or typecheck if the project has one.
2. When they pass, stage only the files of this work (never `git add -A`) and make one Conventional Commit that references the task ID. A suite repair or a review fix has no task ID: reference the issue number.
3. Do not push. A separate agent verifies the commit.

The commit can include the `### Evidence` block, the screenshots under `specs/tasks/evidence/` and the `## Decisions` rows. If you leave them uncommitted, `chain.sh record` commits them.

## Repair (`repair`)

- Write a test for the failed row first, when a test can observe it. Use the mode of the task.
- The cause can be in a file of another task or in a review fix. You can change that file, also when the "Must NOT modify" list of your task names it. Record the file and the reason in `## Decisions`. Each other "Must NOT modify" file stays closed: if the cause is there, that is `blocked`.
- Do not undo the work of another task or of a review fix to make the check pass.
- The repair is a new commit.

## Suite Repair (`suite-repair`)

Correct the code, run the full suite, and commit. Do not weaken or delete a test. Record each decision in `## Decisions`.

## Review Fix (`review-fix`)

- Fix only the named findings, all in one round.
- Never repair a task: if a fix breaks a task check, the gate finds it later.
- Run the full suite, and make one commit.
- In the `## Resolution` section of the review report, add one row for each finding: `| Finding | Resolution | Reason | Commit |`. The resolution is `fix`, `won't-fix` (with a reason) or `defer`. If the report has no such section, add it at the end.
- A round with no code change is permitted: then each row is `won't-fix` or `defer`, and the status is `no change`. A finding that needs an irreversible step or a remote action gets `defer`, with the reason.

## Return

Return only these lines. They replace the Return lines of `task-procedure.md`.

```
status:         committed | no change | blocked
commit:         <ID, or none>
files:          <the changed files>
decisions:      <each decision, or none>
remote actions: <each remote action that the plan needs and that you did not run, or none>
reason:         <blocked or no change only>
resolution:     <review fix only: each finding with its resolution>
```
