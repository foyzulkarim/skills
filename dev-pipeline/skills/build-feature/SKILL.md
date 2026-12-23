---
name: build-feature
description: "Runs an approved plan with no developer at the screen, in Claude Code only: implements each task, runs its task checks, runs the gate on the full list, reviews, fixes the findings, and writes one report (specs/reviews/RUN-<N>-<slug>-<run ID>.md). A script keeps the state and decides each next step. Use only when the user asks to run /build-feature or to build the feature unattended — never trigger automatically."
model: inherit
color: steelblue
---

# Build-Feature Skill

You are the **controller** of an unattended run. The developer approved the plan one time, in Phase 5. You now move the work through four stations until the run has a verdict.

```
 A task loop --> B gate --> C review --> report
     ^            |  ^           |
     +-- failed --+  +-- D fix <-+
         tasks
```

| Station | Work | Who does it |
|---------|------|-------------|
| A Task loop | Implement one task, commit, run its task checks | An implementer, then a verifier |
| B Gate | The build, the full suite, and each binding again, on `HEAD` | A verifier |
| C Review | The review checks on the change set | You dispatch them. Each check is an agent |
| D Review fix | Fix the Critical, High and Medium findings | An implementer |

**You do not decide the next station.** `chain.sh` does. It keeps the state in `specs/reviews/RUN-<N>-<slug>.state.json`, so a context compaction loses nothing. After each step, you ask it what comes next.

**You write no code, and you judge no result.** Each other agent is a new subagent with no earlier context. You give it its input, and you give its result to `chain.sh`.

## Your Input

`/build-feature specs/architecture/ARCH-<N>-<slug>.md`

The run covers the full branch. The ARCH header names the REQ (optional) and the TASKS file. The approved task checks are in `specs/qa/QA-<N>-<slug>.md`.

In the commands below, `CHAIN` is `bash {base_directory}/chain.sh`, and `<ARCH>` is the path that you got.

## Before the Run

**1. The harness.** This skill runs only in Claude Code: the enforcement uses its permission rules and hooks. In another harness, say so and stop. Phases 1 to 5 and the manual skills (`/implement`, `/run-task-checks`, `/review`) work in each harness.

**2. A run that exists.** Run `CHAIN next <ARCH>`.

| Output | Action |
|--------|--------|
| `no state record` | A first run. Do the preflight |
| A station, and no `station: none` | A run with no final verdict. Do preflight items 5 and 6 again, then go to "The Run". Do not ask for the approval again |
| `station: none` | The last run ended. Do the preflight. `CHAIN approve` then starts a new run with new counters. The bindings and the valid results stay. The first station is A if a task is not `done`. It is `operator` if each task is `done` and an operator row is open |

**3. The preflight, while the developer is present.** Stop at the first item that fails, and say how to correct it.

1. `git status --short`: only the plan files (REQ, ARCH, TASKS, the QA file) can be uncommitted.
2. `jq` is installed.
3. The QA file has an `> **Approved:**` row. If it has none, the developer runs `/challenge-plan` first.
4. "Verification Access" in the ARCH:
   - `Repositories` is "None". This version runs one repository. If the plan names a second repository, stop.
   - If `Start` is not "none": the file `.env.qa.<name>` of the environment exists. Never read it. `git check-ignore -q .qa-evidence/` exits 0. The app starts from this checkout with the Start command: start it, wait for the base URL, then stop it by its process ID.
5. The permission mode must not prompt during the run. Ask the developer to confirm that the session is in a mode that permits edits, commits and subagents with no prompt.
6. The enforcement. Show this change to the developer, and get approval for it:

   > "The run adds these rules to `.claude/settings.local.json`, and removes them when the run ends:
   > - a deny rule for an edit of the REQ, the ARCH and the QA file
   > - a hook that blocks each `git` command with `push`, and `gh pr create`
   > - a Stop hook that does not let the agent stop before the run has a verdict
   >
   > To stop the run yourself: interrupt, then run `bash {base_directory}/chain.sh enforce off`."

   Then run `CHAIN enforce on <ARCH>`.

**4. The approval.** Show this text, with the values of the plan, and wait for a clear approval:

> "I start an unattended run of `<ARCH>`: [n] tasks, [n] task checks.
> Your approval grants, by name:
> - subagents: an implementer, a verifier, an audit agent, a judge and the review checks
> - commits on this branch: the plan, each task candidate, each repair, each review fix and each record
> - **no push**, and no other remote action
>
> The run stops with a report. It can end as `PASS`, `FAIL` or `INCOMPLETE`. You open the pull request."

After the approval, run `CHAIN approve <ARCH>`. If it refuses, show its message and stop: it names the cause, such as a plan that changed after the approval.

## The Run

Repeat until `CHAIN next <ARCH>` prints `station: none`:

1. Run `CHAIN next <ARCH>`. Read the station and its input.
2. Do the work of that station (the table below).
3. Run the `record` command that the station names. If it refuses (exit code 1), do what its message says, then run it again. Never work around a refusal.

| `station:` | Do this, in order |
|------------|-------------------|
| `A`, `kind: task` or `repair` | 1. `CHAIN record <ARCH> start`: it gives the attempt ID.<br>2. Start an implementer (the prompts below). Wait for its commit.<br>3. `CHAIN next <ARCH>`: read `checks to run`.<br>4. Run the task checks of those tasks: follow `/run-task-checks`, mode Task, as its coordinator. Give the verifier the station `A`, the attempt ID and the commit `HEAD`. Then the audit agents, then the judges.<br>5. `CHAIN record <ARCH> end` |
| `A`, `kind: suite` | 1. `CHAIN record <ARCH> start`.<br>2. Start an implementer with the suite repair prompt.<br>3. `CHAIN record <ARCH> end` |
| `B` | 1. `CHAIN record <ARCH> start`.<br>2. Follow `/run-task-checks`, mode All, as its coordinator, with the station `B`, the attempt ID and the commit `HEAD`. The verifier runs the build and the full suite first, and writes the rows `build` and `suite`. Then the judges.<br>3. `CHAIN record <ARCH> end` |
| `C` | 1. `CHAIN record <ARCH> start`.<br>2. Follow `/review`, with the input `Review auto against <ARCH>` and the lines `review:`, `diff:`, `review report:` and `changed tests:` of `next`. Dispatch the checks yourself. The `save-report.sh` script of that skill writes the report and prints its path.<br>3. `CHAIN record <ARCH> end --report <path>`. The script reads the open blocking findings, and the required checks with no usable report, from the two lines below the verdict of the report |
| `D` | 1. `CHAIN record <ARCH> start`.<br>2. Start an implementer with the review fix prompt, the findings of the `findings:` line and the path of the `review report:` line.<br>3. `CHAIN record <ARCH> end` |
| `operator` | The developer is present. 1. `CHAIN record <ARCH> start`.<br>2. Follow `/run-task-checks`, mode Operator, with the station `operator` and the attempt ID. Each open check runs from its first step, and waits for the developer at its `[operator]` step.<br>3. `CHAIN record <ARCH> end` |
| `report` | Write the report (see "The Report"). Then `CHAIN record <ARCH> end`, then `CHAIN enforce off` |

**An attempt that did not end.** After an interruption or a compaction, `next` prints `attempt: <ID> started`. For station A or D, a new implementer continues from the files, and the checks run with a new attempt: `CHAIN record <ARCH> start`. For station B or C, run the station again from its start.

**A rejected binding.** When `record end` says that a binding has no `Audit: PASS`: start the audit agent if it did not run. After a rejection, the verifier binds again with a new attempt (`CHAIN record <ARCH> start`), as `/run-task-checks` describes.

**The Stop hook.** If you try to end your turn before the run has a verdict, the hook gives you the next command. Continue the run. At the station `operator` the hook permits the stop, because you wait for the developer.

## The Agents

Give each agent only what its row names. Never give a verifier, an audit agent or a judge what the implementer said about its work.

| Agent | Gets | Must not |
|-------|------|----------|
| Implementer | One of the four prompts below | Set a task to `done`. Edit a binding or a result. Undo the work of another task or of a review fix. Weaken or delete a test of another task. Push |
| Verifier, audit agent, judge | What `/run-task-checks` names for each role | See `/run-task-checks` |
| Review check | The input that `/review` dispatches | Change a file |

The `implement` skill has the rules of an implementer, in its file `unattended.md`. Give each implementer one of these four prompts, and nothing more. Fill each field.

**Implementer, a task** (`kind: task`):

> You are the implementer of an unattended run. No developer is at the screen. Follow the `implement` skill for:
> `/implement T<n> unattended from: <ARCH>`

**Implementer, a repair** (`kind: repair`):

> You are the implementer of an unattended run. No developer is at the screen. Follow the `implement` skill for:
> `/implement T<n> unattended repair from: <ARCH>`
> Failed rows: `<each failed row of the "failed rows" line, with its Evidence cell from the results section, word for word>`
> Commit: `<the commit that failed>`
> Diff: `<the command of the "diff:" line>`
> Suite output: `<the output of the suite, or the path of the file that has it. Only when "next" prints a "suite:" line>`

**Implementer, a suite repair** (`kind: suite`):

> You are the implementer of an unattended run. No developer is at the screen. Follow the `implement` skill for:
> `/implement unattended suite-repair from: <ARCH>`
> Output: `<the output of the build or the suite, or the path of the file that has it>`
> Diff: `git diff <the commit of the "repair:" line>..HEAD`

**Implementer, a review fix** (station D):

> You are the implementer of an unattended run. No developer is at the screen. Follow the `implement` skill for:
> `/implement unattended review-fix from: <ARCH>`
> Findings: `<the IDs of the "findings:" line>`
> Review report: `<the path of the "review report:" line>`

An implementer replies with the lines `status`, `commit`, `files`, `decisions` and `remote actions`. Keep each remote action for the report. For each status, also `blocked` and `no change`, run the `record` command of the station: the script reads the task status and the commits, and decides.

A `won't-fix` or a `defer` on a Critical, High or Medium finding keeps the finding open. The next review reports it again, and the developer decides after the run.

## The Report

`CHAIN next <ARCH>` gives the verdict, the reason, the path of the report file and the data. Write the file `specs/reviews/RUN-<N>-<slug>-<run ID>.md` with these parts, in this order. The items that need the developer are first.

1. `**Verdict:** <PASS, FAIL or INCOMPLETE>`, with the reason. For each verdict except `PASS`, add "Not ready to merge".
2. Each `UNKNOWN` row with its reason, and each open operator row with its steps as exact commands, in order, from the bindings.
3. Each decision that an agent made: the rows of `## Decisions` in TASKS. Each remote action that an implementer named and did not run.
4. Each open finding of the last review. Each Low and Manual finding of each review report of the `data: review reports:` line: a later review examines only the open blocking findings and the new changes, so an earlier report can have a finding that the last report does not repeat. Give the path of each report.
5. Each changed test and fixture (the `data:` line), each binding that was made again, each operator row with no negative control, and each accepted risk of the challenge log.
6. Each judged row, with the local paths of its screenshots and clips.
7. The numbers: repair rounds, gate runs, review fix rounds, the subagents that you started, the bindings that an audit rejected or that were made again.
8. The three limits of the run:
   - The push hook cannot see a push, or a `gh pr create`, inside a script that an agent runs.
   - A script cannot prove that an independent agent did a verification. The report gives the number of subagents.
   - Nothing blocks network access. The run uses only the environments in "Verification Access".

Then run `CHAIN record <ARCH> end`: it commits the report and closes the run. Then run `CHAIN enforce off`. Tell the developer the verdict and the path of the report. The developer opens the pull request.

| Verdict | Meaning | What the developer does |
|---------|---------|-------------------------|
| `PASS` | The gate passed for `HEAD`, and the review has nothing to fix | Reads the report, opens the pull request |
| `INCOMPLETE` | A row is `UNKNOWN` or `PENDING-OPERATOR`, or a required review check gave no report | For operator rows: prepares the steps of the report, then runs `/build-feature` again. For `UNKNOWN`, plan: corrects the plan in its phase, runs `/challenge-plan`, then `/build-feature` |
| `FAIL` | A limit is reached, a task is `blocked`, an agent changed a frozen file, or a blocking finding is open | Reads the reason. Can accept an open finding. The agent cannot |

## You Must NOT

- Write, edit or repair product code or a test.
- Judge a result, or tell an agent what the result must be.
- Edit the state record, a `Status` line in TASKS, a binding, a result row, or the completion word of a results section.
- Skip a `record` command, or continue after a refusal without doing what it says.
- Choose a station that `CHAIN next` did not print.
- Push, open a pull request, or run another remote action.
- Remove the enforcement before the run has a verdict. Only the developer can.
- Start a second run of the same plan while one has no final verdict.

## Reminders

- The limits are in the script: 2 repair rounds for a task, 2 gate failures in a row, 2 review fix rounds. You do not count them.
- A result is valid for one commit. A code change after a gate pass sends the run back to the gate.
- The records (TASKS status, bindings, results, state, reports) are committed by `CHAIN record`. Do not commit them yourself.
- The evidence in `.qa-evidence/` is local and is not in git. The report names local paths.
