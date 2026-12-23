# Architecture: unattended implementation, with criteria decided in phases 1–5

> **Date:** 2026-12-23
> **Issue:** #57
> **Phase:** 2 of 7 (System Architecture)
> **Requirements source:** issue #57 and `specs/context/57.md`
> **Type:** feature
> **Status:** draft, not approved. The developer made the decisions Q1 to Q47. No skill is changed yet.

This document states the current design only. The earlier text, with its history and its sources, is in git: `git show 20a6978:specs/architecture/ARCH-57-unattended-implementation-criteria.md`.

`docs/criterion-format.md` has the formats and the rules of the criteria, cases, task checks, challenge log, bindings and results. This document does not repeat them.

All steps go on one branch, `feat/57/unattended-implementation-criteria`, and into one pull request. There are no child issues. This file has no `Tasks:` row.

## 1. Summary

The work has five interactive phases and two autonomous loops. You control the five phases. One approval at the end of Phase 5 starts the loops.

The rule is: **approve one time, bind one time, replay on each commit.**

`/build-feature` runs the two loops. They contain Phase 6 (`implement`) and Phase 7 (`review`), with `run-task-checks` between them.

![Overview of the flow](ARCH-57-overview.svg)

The detailed diagram is [ARCH-57-flow.svg](ARCH-57-flow.svg).

```
 INTERACTIVE, with the developer

 1 REQUIREMENTS ----> 2 ARCHITECTURE
      |     |               |
      |     +-------+-------+
      |             v
      |          3 TASKS
      |             |
      +------+------+
             v
 4 TASK CHECKS --> 5 PLAN CHALLENGE --> developer approves (plan hash)
```

```
 AUTONOMOUS, by the controller agent and chain.sh

          task numbers: first all of them, later only the failed ones
                 |
                 v
 A TASK LOOP     implement + commit --> run the checks of the task --> record
                 ^                      (first time: bind + audit)       |
                 | failed task numbers                        all tasks done
                 |                                                       v
 B GATE          +---------- fail ---------- replay ALL bindings on HEAD <--+
                                             + build + suite                |
                                                       |                    |
                                                     pass                   |
                                                       v                    |
 C REVIEW                      all changes since the last review            |
                                        |              |                    |
                               nothing to fix      findings                 |
                                        v              v                    |
                                     REPORT      D REVIEW FIX --------------+
```

Loop 1 is A and B. Loop 2 is C, D and B. Section 7 has the input and output of each station.

### Three frozen layers

A check has three layers. Each layer is frozen at its own time.

| Layer | Content | Author | Independent reader | Frozen by |
| ----- | ------- | ------ | ------------------ | --------- |
| WHAT  | Criteria and task checks, in product terms | Phases 1–4, and the corrections of Phase 5 | Cold read, plan challenge, the developer | The plan hash at approval |
| HOW   | The binding: the exact commands and assertions of a check | The first verifier of the task | A fresh audit agent, and the negative control | Its audit |
| PROOF | A result row with its commit | A replay of the binding, and one judge for each judged row | `chain.sh check` | The commit ID in the row |

The replay also saves time. The gate runs after the tasks and after each review fix. It runs recorded commands, and does not find selectors again.

### Terms

| Term | Meaning |
| ---- | ------- |
| Criterion | One observable result of a requirement (`R1.1`) or of the architecture (`AC1`) |
| Case | One input and result that the implementer tests (`T3.1`). It is in TASKS |
| Task check | How an independent agent proves a task (`C3.1`). "Check" with no other word is a task check |
| Review check | One of the checks that `review` dispatches. It is not a task check |
| QA file | `specs/qa/QA-<N>-<slug>.md`. It has the Setup section, the task checks, the challenge log and the approval line |
| Approved list | The task checks of the QA file, after your approval |
| QA plan | The file of the old skills `plan-qa` and `execute-qa`. `run-task-checks` uses it only with no specs |
| Row | One task check with one criterion, such as `C3.1 / R1.1`. A row has one binding, and one result in each run |
| Binding | The exact commands and assertions that prove one row |
| Plan files | REQ, ARCH, TASKS and the QA file. The plan hash covers them |
| Frozen files | REQ, ARCH and the QA file. TASKS is frozen except four parts (section 5) |
| Record files | TASKS, the results, the bindings, the state record, the review reports and the evidence |
| Candidate commit | The commit of an implementer that a verifier examines |
| Repair round | One repair after a failed row in station A. `chain.sh` counts it. It is not one of the 2 focused attempts of the implementer inside a task |
| Blocking finding | A Critical, High or Medium finding of the review |
| Operator step | A step that only you can do. It starts with `[operator]` |
| Operator row | A row with an `Expected` line that needs an operator step |

## 2. Steps

| Step | Content | Done when |
| ---- | ------- | --------- |
| 0 | This architecture | You approve this document |
| 1 | Criterion format | You review `docs/criterion-format.md` |
| 2 | Phases 1–5 produce the linked criteria, tasks and task checks, and the challenge log. Each reader of the new format changes in the same step | The `check-criteria.sh` tests pass |
| 3 | `run-task-checks` replaces `plan-qa` and `execute-qa`, with bindings, audit and driver corrections | The driver tests pass, old QA plans run, and no active file names an old skill |
| 4 | `chain.sh`, the state record, the enforcement, and the `/build-feature` controller | The `chain.sh` tests pass, with interruption cases, and the real-run tests of section 14 pass |
| 5 | Unattended `implement` and `review`, the two loops, #50, #51, report, version 8.0.0 | The two runs of section 14 are complete |

- Each step has its own session and commits. Each session starts with a short plan that you confirm.
- Merge `master` at the start of each step.
- Review the diff of a step before the next step starts.
- Do a paper run of this design at the start of step 2, with the "T3 breaks T1" case and one operator row. Add each gap that it finds to section 13.

"Active file" excludes history: `CHANGELOG.md` entries and archived specs keep the old names.

### Scope of each step session

Each session reads sections 1, 2 and 13. This table gives the other parts.

| Step | Sections | Other source | Footprint rows (section 8) | Checklist (section 14) |
| ---- | -------- | ------------ | -------------------------- | ---------------------- |
| 1 | 4 | `docs/criterion-format.md`, all of it | Step 1 | — |
| 2 | 4, and "Plan hash" in 5 | `docs/criterion-format.md`, all of it | Step 2 | — |
| 3 | "Verification Access" in 4. In 7: agents, `run-task-checks`, row results | `docs/criterion-format.md`: "Bindings", "Results" | Step 3 | Step 3 |
| 4 | 5, 6. In 7: transitions, counters, row results, verdict | — | Step 4 | Step 4 |
| 5 | 3, 7 | — | Step 5 | Step 5 |

## 3. Scope from #44

| #44 item | #57 takes | #44 keeps |
| -------- | --------- | --------- |
| F6 amendments | The record of each decision, in TASKS. You confirm one time, in the final report | Footprint guard, drift indicator |
| F8 `/address-review` | Triage, fix, "Resolution" section | PR comments, issues for deferred findings, pane, early findings |
| F9 live QA board | Nothing | All. It reads `run-task-checks` results |
| F2, F7 | Nothing | All. They read `run-task-checks` results, not QA results |
| Companion signals | The rule changes: a suggested case enters through `generate-tasks` | The signals |

#57 also fixes #50 (report names collide) and #51 (report write not enforced). Both are part of step 5, before the fix loop.

## 4. The plan: phases 1 to 5

| Phase | Skill | Question that it answers | Adds | Gate before the next phase |
| ----- | ----- | ------------------------ | ---- | -------------------------- |
| 1. Requirements | `plan-requirements` | What must be true, and why? | The Criteria table (`R1.1`). It replaces the "Acceptance Criterion" column | No source without a row. No `judge` row without a pass rule. The cold read has no open question |
| 2. Architecture | `plan-architecture` | Where does it go, and how is it built? | A "Verification Access" section, and the architecture criteria (`AC1`) | Each criterion has a way to observe it |
| 3. Tasks | `generate-tasks` | What does the implementer change? | The criteria and the footprint slice in each task (`T3`). A case ID (`T3.1`), `_(verifies R1.1)_` and the input data on each scenario or checklist item | `check-criteria.sh --tasks-only` passes. You agree with the tasks |
| 4. Task checks | `generate-task-checks` | How does an independent agent prove that the task is correct? | The task checks (`C3.1`), grouped by task, and the Setup section | `check-criteria.sh --no-challenge-log` passes |
| 5. Plan challenge | `challenge-plan` | Do the approved checks prove each requirement? | The challenge log, the approval date and the plan hash, all in the QA file | Each requirement has a row, each row has a resolution, `check-criteria.sh` passes for all rules, and you approve the task checks |

Each phase has one purpose. A phase does not repeat the content of another phase.

- A task inherits its purpose from the criteria, and its structure from the Change Footprint. Tasks guide the implementer.
- Task checks guide the verifier. They do not say how to build.
- The plan challenge follows each requirement to its checks. It does not judge code quality.
- Only Phase 5 changes the artifact of another phase, and only to close a gap. It corrects the artifact that owns the gap, with you and with the rules of that phase: a check in the QA file, or a criterion in REQ. A gap that needs a new task or a new requirement goes back to the phase that owns it.
- In Phase 2, each statement about existing code cites `file:line`.

### Phases 4 and 5 are mandatory

`generate-task-checks` and `challenge-plan` are separate skills, so these rules prevent a skip:

1. `generate-tasks` ends with the exact command for Phase 4, and `generate-task-checks` ends with the exact command for Phase 5.
2. `/build-feature` refuses to start without an approved list that covers each task. Only `challenge-plan` writes the approval date and the plan hash.
3. If REQ, ARCH or TASKS changes after approval, the plan hash is no longer correct. Run Phases 4 and 5 again for the changed parts.

Run each of the two phases in a new session. The agent then reads only the files, and an unclear task becomes visible before `implement`.

### The links are strict

```
 R1 ----> R1.1 ---------------+-------------> C3.1
  |                           |                ^
  +--> Change Footprint --> task T3 --> case T3.1
```

`check-criteria.sh` checks each link in both directions. A missing link stops the phase. `docs/criterion-format.md` has the link rules ("How the parts connect") and the full list of what the script rejects ("What the script checks").

**When a link cannot be made,** go back to the phase that has the gap. Correct it there with the developer, and then correct the phases after it. Do not write a weak check to pass the check.

**Work with no new product behavior** keeps the strict links. A refactor, a dependency update or a docs change gets an architecture criterion that preserves existing behavior. A task with no result that a user can see, such as a migration, also gets architecture criteria.

### Where the criteria are

The Criteria table is in REQ. With no REQ, it is in ARCH next to "Inferred Requirements". This covers the `for:` path. The bugfix path uses the REQ.

**Lightweight ARCH.** On the bugfix and `for:` paths, `generate-tasks` writes the ARCH. That ARCH also has the Criteria table (only when there is no REQ), the architecture criteria and "Verification Access". The cold read then reads that ARCH.

`docs/` does not ship with the skills. `docs/criterion-format.md` is the maintainer reference, and each template contains the rules that it needs.

### Verification Access (Phase 2)

| Part | Content |
| ---- | ------- |
| Start | The command that starts the app from a checkout, and how to read the running revision if the project can show it |
| Suite | The commands for the build and the full test suite |
| Observe | How to observe each kind of result: routes, pages, logs, database reads. Stable hooks, such as test IDs, if the project has a convention |
| Data | Test data, accounts and identities, with env names. Never a secret value |
| Reset | What to clean between checks |
| Environment | The environments that a check can use. Never production, and never one that shares production data |
| Approved risky steps | Each irreversible or H-risk step that you approve for the run |
| Operator steps | Each step that only you can do. Replace it with test access when that is possible |
| Repositories | Each other repository that a task changes, by name. Section 6 has the rules |

A plan with no running surface, such as a docs change, writes "Start: none". The preflight then needs no app.

### Interview (Phases 1 and 2)

The questions of `plan-qa` Phase B move to the phase that can answer them.

| Question | Phase |
| -------- | ----- |
| "What would you do, in order, to convince yourself it works?" | `plan-requirements` |
| "Give one result that you would accept, and one that you would reject" | `plan-requirements` |
| "What must not happen?" | `plan-requirements` |
| Traps, state setup, test accounts, operator steps | `plan-architecture` |

### Cold read (Phase 1)

Before the REQ is final, a separate agent reads only the REQ. It does not see the conversation. For each criterion it writes one result that passes and one that fails. It also lists each question that it cannot answer, and each kind of input that no row covers. You compare its results with your intent. A difference shows an unclear criterion, and you correct the row. With no REQ, the cold read uses the ARCH.

### Task checks (Phase 4)

`generate-task-checks` reads REQ, ARCH and TASKS. It writes `specs/qa/QA-<N>-<slug>.md`, one group for each task. The steps are actions in product terms, because selectors do not exist yet. A `## Setup` section at the top prepares shared state, and a check names the state that it needs.

### Plan challenge (Phase 5)

`challenge-plan` starts a separate agent that reads REQ, ARCH, TASKS and the task checks. Phases 1 to 4 each look at their own artifact. The plan challenge follows each requirement through all of them, and finds what the approved checks do not prove. A requirement often needs several tasks, such as a form, an API route and their connection, and no single task proves it.

The script already proves that each link exists. The agent does not follow the links again. It judges only if the chain is strong enough. It only finds gaps: it does not look for checks to merge (Q37).

The agent asks the eight questions of `docs/criterion-format.md` ("Challenge log"). Questions 5 to 8 start from the requirement, and ask if its checks prove it together.

Example: R1 is "The user changes the phone number in the profile form and clicks Save. The new number is stored, and it shows after a reload." T1 builds the API route. T2 builds the form, and it depends on T1. `C1.1` calls the API and reads the row. `C2.1` reads the "Saved" message.

| Question | Answer | Resolution |
| -------- | ------ | ---------- |
| 5 | No check reloads the page | `added C2.2` |
| 6 | No check clicks Save and then reads the database. The form can send a field name that the API ignores | `added C2.3` |
| 7 | No check does: change, Save, change again, Save | `added C2.4` |
| 8 | R1 puts the result in the database. `C2.1` observes only the message | `covered by C2.3` |

The new checks need T1 and T2, so they are in T2: a check that needs more than one task goes in the last of them.

The agent writes each answer as one row in the `## Challenge log` of the QA file. Each requirement gets 1 or more rows, and each row gets one resolution. "No gap found" is also a row. Only you can accept a risk.

**Walkthrough and approval.** After the challenge, `challenge-plan` shows the items in this order, one dependency group of tasks at a time:

1. The challenge log rows that are open or accepted.
2. Operator steps and approved risky steps.
3. Negative rows, boundary cases, and checks that share state with another task.
4. The other checks. You can read them or accept them as a group.

You accept, change, add or remove checks. The agent then runs `check-criteria.sh` again. A plan with more than 12 tasks gets a warning, with a proposal to divide it into two runs.

At your approval, `challenge-plan` writes the approval date and the plan hash into the QA file. The run cannot start without them. This approval covers the work of Phases 1 to 4, and it is where you control what "done" means.

## 5. Protection of the plan

**Plan hash.** The hash covers REQ, ARCH, TASKS and the task checks, as they are at your approval. `chain.sh approve` calculates it again. If it is different, the plan changed after your approval, and the run does not start.

**Approval commit.** `chain.sh approve` then commits the plan files as `chore(<N>): approve plan`. Only the plan files can be uncommitted at that time. The script compares the current files with that commit at each station change. It detects an edit and stops the run with the verdict `FAIL`. The report names the file. You restore the file, and run `/build-feature` again. Section 6 has the harness rules that also block the edit.

| Frozen | Can change |
| ------ | ---------- |
| REQ, ARCH, task checks | — |
| TASKS | `Status`, `Blocked`, `### Evidence`, `## Decisions` |
| A frozen binding | Only the verifier, with a reason and a new audit |
| Tests and fixtures that existed at the approval commit | A change is permitted, and the report lists it. The `test-coverage` review check reads each one |

**Amendment.** When a frozen file is wrong, the run stops with `INCOMPLETE`. You correct the file in the phase that owns it, run Phases 4 and 5 for the changed parts, and approve again. `challenge-plan` removes the challenge log rows of each changed requirement, and asks its questions again. The new approval commit removes the results and bindings of the changed tasks. The other results stay valid until the next gate.

## 6. Chain control (steps 4 and 5)

`/build-feature <ARCH>` runs in the main agent. `chain.sh` keeps the state, so a context compaction loses nothing.

| Command | Effect |
| ------- | ------ |
| `chain.sh approve` | Checks the plan hash, runs its copy of `check-criteria.sh` for the coverage, commits the plan, starts the state record |
| `chain.sh next` | Prints the next station, its input and the counters, such as "A: T3, T5 (gate failures: 1)" |
| `chain.sh record` | Writes the start or the end of an attempt, sets the task status, and commits the record files |
| `chain.sh check` | Fails if a frozen file changed, a result is missing or belongs to another commit, a review started without a valid gate pass, or a report is missing |

The main agent is the controller. Section 7 ("Agents") has its rules.

### State record

The file is `specs/reviews/RUN-<N>-<slug>.state.json`. Only `chain.sh` writes it. It has the minimum that a resume needs. Add a field only when a real run shows the need.

| Field | Content |
| ----- | ------- |
| Run | Run ID, approval commit, plan hash, base ref. With a second repository: its name, its base ref and its `HEAD` at the approval |
| Attempt | Station, attempt ID, task numbers, candidate commit (one for each repository that the attempt changed), `started` or `completed` |
| Counters | Repair rounds of the current task, gate failures in a row, review fix rounds |
| Review | The commit of the last review, and the IDs of open findings |
| Next | The next station |

**A result is valid for one commit.** Each result section names the commit that it verified. A gate pass is valid for `HEAD` only if no file changed after that commit, except the record files of the run. The record files are TASKS, the results, the bindings, the state record, the review reports and the evidence.

**Resume.** Only committed work is verified, so a dirty tree is never trusted.

| State at the resume | Action |
| ------------------- | ------ |
| Station A or D started, and files are uncommitted | A new implementer continues that task or fix from the files |
| Station B or C started and not completed | Run the station again from its start |
| An attempt completed | `chain.sh next` gives the next station |

### Enforcement

In 8.0.0, `/build-feature` runs only in Claude Code (Q39). In another harness it says so and does not start. Phases 1 to 5 and the manual skills work in each harness.

| Rule | Mechanism in Claude Code | Limit |
| ---- | ------------------------ | ----- |
| No edit of a frozen file | A deny rule in `permissions.deny` for each of REQ, ARCH and the task checks, such as `Edit(/specs/qa/QA-<N>-<slug>.md)`. A path that starts with `/` is relative to the first repository. An `Edit` rule also covers the write tool | It does not stop a shell command that changes the file. The plan hash and `chain.sh check` detect that change (section 5) |
| No push | A `PreToolUse` hook with the matcher `Bash`. It reads `tool_input.command`, and it prints `permissionDecision: "deny"` for a `git` command with `push`. A deny rule is not sufficient: `Bash(git push *)` does not match `git -C . push origin main` | It cannot see a push inside a script that the agent runs |
| No stop before the final verdict | A `Stop` hook runs `chain.sh check`. Exit code 2 prevents the stop, and the agent continues | — |
| The rules apply to subagents | Subagents inherit the permission rules of the main conversation. Hooks from settings files also apply in them | — |
| Location | A project settings file of the first repository | Hooks do not load from another folder |

The mechanisms and the syntax are from the Claude Code documentation, read on 2026-12-23. No real run has used them (`?`). Step 4 tests each row in a real run (section 14).

The preflight shows the settings change, and you approve it. `/build-feature` removes it when the run ends.

The report states three limits: the limit of the push hook, and these two.

- A script cannot prove that an independent agent did a verification. The report gives the number of subagents that the controller started.
- Nothing blocks network access. The run uses only the environments in Verification Access.

### A second repository (Q38)

A requirement can need changes in two repositories, such as a front end and an API. The run then has one plan and two repositories, so the plan challenge reads all tasks of the requirement.

| Part | Rule |
| ---- | ---- |
| Plan | REQ, ARCH, TASKS, the QA file and the state record are in the first repository. "Verification Access" names the second repository. A footprint path in it starts with that name, such as `api:src/routes/profile.ts` |
| Access | You add the second checkout to the session with `--add-dir <path>` or `/add-dir <path>`, and name the path at the preflight. The path is not in a spec file. Files there follow the same permission rules |
| Commits | An implementer commits in each repository that it changes. Each result section, each binding and each attempt name one commit for each repository |
| Gate | A gate pass is valid only for the two `HEAD` commits together. The build, the suite and the Start command run for each repository that has them in Verification Access |
| Review | The change set has the changes of both repositories, each against its base ref |
| Push | Never, in both repositories |

In sections 5 to 7 and in `docs/criterion-format.md`, read "the commit" and "`HEAD`" as one for each repository. For the second repository, "the approval commit" is its `HEAD` at the approval.

Limits, from the Claude Code documentation on 2026-12-23:

- Hooks and settings load only from the repository where the session starts. The hooks of the second repository do not run.
- The `CLAUDE.md` of the second repository does not load by default. Start the session with `CLAUDE_CODE_ADDITIONAL_DIRECTORIES_CLAUDE_MD=1`, so that the agents get its rules. Its `AGENTS.md` does not load.

**Test on 2026-12-23.** A subagent read, edited, created and committed files in a disposable second repository, with no prompt. The session was in auto mode, and the repository was not an additional directory. The test does not prove that `add-dir` gives the access in another permission mode (`?`). Step 4 tests the permission mode that the run uses (section 14).

### Preflight and approval

**Preflight, while you are present:**

- Only plan files are uncommitted.
- The plan hash and the coverage are correct.
- The base ref of the default branch is resolved from the local repository and recorded. The run does not contact the remote.
- For plans with a running surface: the `.env.qa.<name>` names exist, and the app starts from the checkout.
- With a second repository: its checkout is at the path that you gave, its tree is clean, its base ref is recorded, and the `CLAUDE.md` variable is set.
- The enforcement is in place.

**The approval text grants by name:** subagents; these commits: the plan, each task candidate, each repair, each review fix and each record, in each repository of the plan; no push. The permission mode of the harness must not prompt during the run.

## 7. The run

The run is a machine with four stations. Each station has one purpose, and its output is the input of the next one. The controller moves the work between them.

| Station | Input | Work | Output |
| ------- | ----- | ---- | ------ |
| A Task loop | Task numbers. For a repair, also the failed rows and their evidence | `implement`, a candidate commit, then `run-task-checks` for that task | A verified commit for each task, and its bindings |
| B Gate | `HEAD` | The build, the suite, and a replay of all bindings | Pass, or the failed task numbers |
| C Review | All changes since the last review, and the requirements | `review auto` | Findings, or none |
| D Review fix | Critical, High and Medium findings | Fixes the findings only | One commit |

### Transitions

`chain.sh next` implements this table. The sections after it give the details of each row.

| From | Event | Next | Counter |
| ---- | ----- | ---- | ------- |
| Approval | `chain.sh approve` passes | A, with all task numbers | Each counter is 0 |
| A | Each row of the task that the agent can run is `PASS`, and a task number is left | A, with the next task | Repair rounds: 0 for the new task |
| A | A row is `FAIL`, and the task had fewer than 2 repair rounds | A, with a repair of the same task | Repair rounds: +1 |
| A | A row is `FAIL` after 2 repair rounds, or the implementer sets the task to `blocked` | Report, `FAIL` | — |
| A | Each task number of the input is `done` | B | — |
| A or B | A row is `UNKNOWN`, environment | The same station, one more try. Then: report, `INCOMPLETE` | — |
| A or B | A row is `UNKNOWN`, plan | Report, `INCOMPLETE` | — |
| Each station | `chain.sh check` finds that an agent changed a frozen file | Report, `FAIL`. The report names the file | — |
| B | The build fails, or the suite fails and no check owns the failure | A, with a repair that has no task number. Then B | Gate failures: +1. No repair round counter |
| B | A row is `FAIL`, and the product is wrong | A, with the failed task numbers | Gate failures: +1 |
| B | A binding does not resolve | A fresh verifier decides. Old binding: a new binding and a new audit, then the gate runs that row again and continues. Product failure: the row is `FAIL` | — |
| B | The third gate failure in a row | Report, `FAIL` | — |
| B | The build and the suite pass, and each row that the agent can run is `PASS` | C | Gate failures: 0 |
| C | A blocking finding is open, and station D ran fewer than 2 times | D | — |
| C | A blocking finding is open, and station D ran 2 times | Report, `FAIL` | — |
| C | No blocking finding is open, and a required check gave no usable report after one retry | Report, `INCOMPLETE` | — |
| C | The review has nothing to fix | Report: `PASS`, or `INCOMPLETE` when an operator row is open | — |
| D | The fix is committed. A round with no code change also counts | B | Review fix rounds: +1 |
| Report, with open operator rows | You do the steps, and run `/build-feature` again | The open rows run with you, then B | — |

Section 6 has the transitions of a resume. Section 5 has the amendment.

### Agents

The controller starts each other agent. No step needs a subagent to start a subagent. Each other agent is a new subagent with no earlier context.

| Agent | Station | Gets | Writes | Must not |
| ----- | ------- | ---- | ------ | -------- |
| Controller: the main agent | All | The output of `chain.sh next`, and the result of each agent | Nothing. It gives the results of one agent to the next. In station C it dispatches the review checks itself, and compiles the report with the template | Write code. Judge a result |
| Implementer | A, D | A: the task. For a repair, also the failed rows, their evidence and the diff since the task passed. D: the blocking findings of one review | Code, tests, a commit, and `## Decisions` in TASKS | Set a task to `done`. Edit a binding or a result. Undo the work of another task or of a review fix. Repair a task in station D. Run a remote action |
| Verifier | A, B | The approved list, the other artifacts, the candidate commit and the diff command | Bindings (the first time for a task), results and evidence | Get the reasoning of the implementer. Add, remove, change or replace a check |
| Audit agent | A, and B after a new binding | The approved check and its binding | The audit result of the binding | — |
| Judge: one for each `judge` and `judge-visual` row | A, B | Only the pass rule and the evidence | The result of the row, after the evidence | Excuse a failed row as minor |
| Review check | C | The input that `review` dispatches | Findings | Change a file |

### Station A: task loop

1. The controller starts an implementer for the next task number, in the order of the dependencies.
2. The implementer builds the task, runs the task's own tests, and commits the candidate. The task status stays `in progress`.
3. The controller starts a fresh verifier with the checks of this task and the candidate commit.
4. The first time, the verifier writes the binding of each check and runs it. A fresh audit agent then reads each binding. The negative control of a row runs at its first `PASS`.
5. If a row fails, the controller gives the failed row and its evidence to an implementer. The repair is a new commit. Then the checks of the task run again, with the same bindings.
6. If all rows pass, `chain.sh record` sets the status to `done` and commits the records. Then the next task starts.

The first time, the input is all task numbers. After a failure at the gate, it is only the failed ones. The check ID gives the number: if `C3.1` fails, the input is T3.

A failed row gets a test first, when a test can observe it. Stations A and D use the task modes.

**Repair scope.** The failed task owns the repair request. The cause can be in another task or in a review fix, so the implementer also gets the diff since the task passed. For a first failure, that is the diff of the candidate.

- The repair can change the file that caused the failure, also when another task owns it. The implementer records the file and the reason in `## Decisions`.
- It must not undo the work of another task or of a review fix to make the check pass.
- The checks of each task that owns a changed file run again in station A. The gate then runs all checks.
- The `task-completion` review check accepts a file that a recorded repair decision names.

### Station B: gate

The gate runs on `HEAD`, in this order:

1. `chain.sh check`.
2. The build and the full test suite, with the commands from Verification Access. A failed build stops the gate. A failed suite does not: the gate continues, so one return has all failures.
3. A replay of all `assert` bindings.
4. One fresh judge for each `judge` and `judge-visual` row. A judged row does not run when an `assert` row of the same check fails.

Only a pass opens the review. The gate does not repair anything: it sends the failed task numbers to station A.

| Gate result | Action |
| ----------- | ------ |
| A row fails, and the product is wrong | The task number goes to A |
| A binding does not resolve, such as a selector that a review fix renamed | A fresh verifier decides: product failure or old binding. It can bind one time again, with a reason and a new audit. The gate then runs that row again and continues. This is not a repair round |
| The build or the suite fails, and no check owns the failure | A repair with no task number goes to A. The implementer gets the output and the diff since the last gate pass. After the repair commit, the gate runs again. This repair has no repair round counter: the gate failure counter limits it |

### Station C: review

The controller runs `review auto`. The first review examines the change set that the pull request will have: the branch against the recorded base ref. A later review examines the open findings and all changes since the last review. That includes each review fix and each task repair. Low and Manual findings go into the report.

The run does not open the pull request. That step stays with the developer.

### Station D: review fix

An implementer fixes all findings of one review in one round, runs the suite, and commits the fix. If the fix breaks a task, the gate finds it, and station A repairs the task. The review fix never repairs a task. A commit can thus have a failed check for a short time, but the review never starts from that state.

Each finding gets `fix`, `won't-fix` (with a reason) or `defer`, and an entry in the "Resolution" section of the review report. A round with no code change still counts as a round. A `won't-fix` or a `defer` on a Critical, High or Medium finding keeps the finding open. The verdict is then `FAIL`, and you decide after the run.

### Limits and counters

`chain.sh` keeps the counters in the state record.

| Counter | Counts | Limit | Starts again at 0 | At the limit |
| ------- | ------ | ----- | ----------------- | ------------ |
| Repair rounds of a task | Each repair after a failed row in station A | 2 | When the task enters station A again | The task is `blocked`. Stop, verdict `FAIL` |
| Gate failures in a row | Each gate that sends work to A | 2 | After a gate pass | The third failure stops the run, verdict `FAIL` |
| Review fix rounds | Each time station D runs | 2 | Never | A review with a blocking finding after round 2 gives `FAIL` |

These do not count as a round: the implementer's own attempts inside one task, an `UNKNOWN` retry, an environment failure, and a new binding.

### Row results

| Result | Meaning | Controller |
| ------ | ------- | ---------- |
| `PASS` | The evidence meets the criterion | — |
| `FAIL` | The evidence does not meet it. No "minor" exception | Repair in station A |
| `UNKNOWN`, environment | The app, the env or a driver failed, or the running revision is not proven | One more try. Then stop, verdict `INCOMPLETE` |
| `UNKNOWN`, plan | The check cannot run as written, or no binding passes its audit | Stop, verdict `INCOMPLETE`. Use the amendment path of section 5 |
| `PENDING-OPERATOR` | The step needs you | Continue. See below |

**Operator rows (Q25).**

1. An `[operator]` step is the last step of its check. The steps before it run. Each `Expected` line that needs the step is `PENDING-OPERATOR`.
2. A task passes station A, and the gate passes, when each row that the agent can run is `PASS`.
3. The review runs. The best possible verdict is `INCOMPLETE`.
4. The report gives the operator steps as exact commands, in order.
5. After you do them, run `/build-feature` again. It runs the open rows with you, then the full gate. A failure starts the normal loops.

Phase 2 replaces an operator step with test access when that is possible. If a later task needs the state that an operator step makes, the plan is not ready for an unattended run. The plan challenge looks for this (question 4).

### Verdict of the run

The first matching row gives the verdict. A stop always writes a report.

| Condition | Verdict |
| --------- | ------- |
| A limit is reached, a task is `blocked`, an agent changed a frozen file, or a Critical, High or Medium finding is open | `FAIL` |
| A row is `UNKNOWN` or `PENDING-OPERATOR`, or a required review check gave no report | `INCOMPLETE` |
| The gate passed for `HEAD`, and the review has nothing to fix | `PASS` |

The report says "not ready to merge" for each verdict except `PASS`. You can accept an open finding after the run. The agent cannot.

### implement

Collaborative `/implement T<n>` does not change. Only autonomous runs change.

| Stop today | Change |
| ---------- | ------ |
| A `ui` task waits for confirmation | No `awaiting confirmation`. `run-task-checks` judges it |
| Ambiguity, or an unlisted file | Decide, record in `## Decisions`, continue |
| The decision changes product behavior | `blocked`, with the reason. The run stops with a report. A change to a criterion result is such a change |
| Verification fails | 2 focused attempts, then `blocked` (today: 1) |
| "Stop and discuss" in the `checklist` and `test-after` modes | `blocked`, with the reason. The run stops with a report |
| Irreversible or H-risk step | Continue only if ARCH lists it and you approved it |
| Remote action | Never run it. Put it in the report |

### run-task-checks

It replaces `plan-qa` and `execute-qa`. A fresh verifier runs it with no operator: in station A for one task, and in station B for all tasks.

**Bind (station A, the first time for a task).**

1. Read each check of the approved list. Do not add, remove, change or replace a check.
2. Write the binding of each row in `specs/qa/QA-BINDINGS-<N>-<slug>.md`. `docs/criterion-format.md` ("Bindings") has the format and the binding rules.
3. Run the binding on the candidate commit. Run the negative control of a row at its first `PASS`.

Judged rows have no negative control in 8.0.0. The `Fail if` example of the pass rule calibrates the judge.

A `ui` case asserts `console-errors`, for one case at a time. The test setup for `console.error` stays in the consumer project.

**Audit.** A fresh agent reads the approved check and its binding. It answers: "Which wrong code would pass this binding?" It also checks the binding rules. A negative control that does not fail also rejects the binding. A rejected binding goes back to the verifier one time. After a second rejection, the row is `UNKNOWN`, plan.

**Run (stations A and B).**

1. Start or restart the app from the commit under test, with the Start command. If the app cannot be shown to run that commit, each row that needs the app is `UNKNOWN`.
2. Run the Setup section, then the bindings in the order of the QA file. Run the Reset steps between checks.
3. Judge each `judge` and `judge-visual` row with its own fresh judge.
   - Write the evidence before the verdict: the command and its output, or the screenshot path. The judge must open the screenshot.
   - A row that does not meet its rule is `FAIL`.
4. Write `QA-RESULTS-<N>-<slug>.md`, with one result for each check and criterion. Each run is a new section with its attempt ID, station, commit and a completion line. Do not overwrite an earlier section.
5. Save the evidence of each attempt in its own folder. A later run must not overwrite a screenshot.

An idea for a new check goes into the report as a suggestion. It does not change the verdict.

**With no specs (PR, branch, bug),** there is no approved list and no task. The skill writes a QA plan in the current format with you, and you approve it. That plan is both the check and the binding. An old QA plan runs the same way, and its `PARTIAL` and `SKIPPED` results map to `UNKNOWN`. The old commands stay until old plans pass the step 3 tests.

Section 14 has the step 3 checklist for the behavior of the old skills, and the driver corrections.

### review

A new `auto` argument skips the triage question. It runs each review check, except when the diff makes its "When to skip" rule true. It starts only after the gate passes. `requirement-coverage` reads the `Verifies:` lines and the results as evidence. `test-coverage` always runs, and reads each changed test and fixture that existed at the approval commit. The report lists each skip with its reason. Each check gets one rule: read only.

`auto` has its own verdict table. The manual table does not change.

| First matching condition | Verdict | Controller |
| ------------------------ | ------- | ---------- |
| Critical, High or Medium ≥ 1 | `FAIL` | D, if a round is left. If not, report |
| A required check returned no usable report after one retry | `INCOMPLETE` | Stop with a report |
| Low or Manual ≥ 1 | `PASS WITH FINDINGS` | Report. Manual findings are in the part that needs you |
| Else | `PASS` | Report |

The run table of this section has the same order: `FAIL` comes before `INCOMPLETE` (Q40). A required check that returned no usable report runs again in the next review.

**Report files (#50, #51).** Each review report name gets a timestamp, so a second round does not overwrite the first. `review/save-report.sh` writes the report and prints its path. The script builds the name itself, so it does not wait for #48. `chain.sh check` detects a missing report. It cannot force the write.

### Report of the run

The file is `specs/reviews/RUN-<N>-<slug>-<run ID>.md`. `chain.sh record` commits it, so it is in the pull request. A second run does not overwrite the first report.

The report has the items that need you first, in this order:

1. The verdict, and "not ready to merge" if it is not `PASS`.
2. `UNKNOWN` rows and operator steps, as exact commands.
3. Decisions that the agent made, to confirm.
4. Open findings and Manual findings.
5. Each changed test, fixture and binding, and each accepted risk from the challenge log.
6. Judged rows, with the paths to screenshots and clips.
7. The number of rounds, gate runs and subagents, and the three limits of section 6.

## 8. Change Footprint

Paths are under `dev-pipeline/skills/`, unless they start with another root folder.

### New

| Path | Step |
| ---- | ---- |
| `docs/criterion-format.md` | 1 |
| `generate-task-checks/{SKILL.md,artifact-template.md}` | 2 |
| `generate-task-checks/check-criteria.sh`, and a copy in `generate-tasks/` and in `challenge-plan/`. `tests/check-criteria.test.sh` also fails when the copies differ | 2 |
| `challenge-plan/SKILL.md` | 2 |
| `run-task-checks/SKILL.md`, `run-task-checks/artifact-template.md`, `run-task-checks/bindings-template.md` | 3 |
| `build-feature/SKILL.md`, `build-feature/chain.sh`, `tests/chain.test.sh` | 4 |
| `build-feature/check-criteria.sh`, a fourth copy. The copy test of step 2 then includes it | 4 |
| The enforcement settings that `/build-feature` writes and removes | 4 |
| `review/save-report.sh`, `tests/save-report.test.sh` (#51) | 5 |

### Moved and deleted

| Path | Step |
| ---- | ---- |
| `execute-qa/{qa-browser.mjs,qa-clips.mjs,qa.test.mjs}` to `run-task-checks/` | 3 |
| Delete `plan-qa/` and `execute-qa/`, after old plans pass the tests | 3 |

### Modified

| Path | Change | Step |
| ---- | ------ | ---- |
| `plan-requirements/{SKILL.md,artifact-template.md}` | Criteria table, interview questions, cold read | 2 |
| `plan-architecture/{SKILL.md,artifact-template.md}` | Verification Access with its Repositories part, architecture criteria (`AC`), criteria with no REQ, the `file:line` rule | 2 |
| `generate-tasks/{SKILL.md,artifact-template.md}` | `Satisfies`, exact footprint paths, case IDs, `Input:` line, gate, next command, `## Decisions`, lightweight ARCH contents | 2 |
| `review/sub-skills/requirement-coverage.md` | Read the Criteria table, `R1.1` tags, `Verifies:` lines and results | 2 |
| `review/sub-skills/task-completion.md` | `Satisfies` in place of `Satisfies REQs` | 2 |
| `implement/{SKILL.md,modes/ui.md}`, `review/SKILL.md`, `plan-architecture/SKILL.md`, `generate-tasks/SKILL.md` | New skill names and driver path | 3 |
| `archive-issue/SKILL.md`, `README.md`, `dev-pipeline/README.md`, `CLAUDE.md`, `AGENTS.md`, `docs/skill-refactor-guide.md` | New skill names and test path, `QA-BINDINGS-<N>-*.md` row | 3 |
| Plugin and marketplace manifests | The description names the new skill | 3 |
| `.gitignore` | The comment names the new skill. Evidence folders for each attempt | 3 |
| `scripts/sync-skills.sh` | Decide how a target copy of a deleted skill is removed. Today a `pull` can create the skill again | 3 |
| `implement/{SKILL.md,task-procedure.md,modes/*.md}` | Unattended rules, candidate commit, repair scope, `blocked` in place of "stop and discuss" | 5 |
| `review/SKILL.md`, `review/sub-skills/{_protocol.md,task-completion.md,test-coverage.md}` | `auto` and its verdict table, read only, no `awaiting confirmation`, repair decision files, changed tests | 5 |
| `review/{SKILL.md,report-template.md}` | Resolution section, timestamped names (#50), script write (#51) | 5 |
| `archive-issue/SKILL.md` | `RUN-<N>-*` rows | 5 |
| `start-task/SKILL.md`, `move-to-worktree/SKILL.md` | The next commands and the phase numbers | 5 |
| Each file that says "Phase N of 5" | Seven phases: 1–5 interactive, 6 implement, 7 review | 5 |
| Plugin and marketplace manifests, `CHANGELOG.md` | 8.0.0 | 5 |

## 9. Decisions

This table has one purpose: it stops a new proposal of a choice that was already rejected. The sections in brackets have the full rule.

| # | Decision | Rejected choice |
| --- | -------- | --------------- |
| Q1 | `run-task-checks` is built before unattended `implement` (section 2) | The order in issue #57: `ui` tasks would have no judge between the steps |
| Q2 | A blocked task stops the run, with a report (section 7) | Stash its edits and continue: git state is more complex |
| Q3 | The loops fix failed checks and blocking findings (section 7) | Only Critical and High: more manual work |
| Q4 | `chain.sh` keeps the state, and the harness enforces the rules (section 6) | Prose only. A driver that starts `claude -p` |
| Q5 | `run-task-checks` keeps QA with no specs (section 7) | Drop it: users lose a feature |
| Q6 | Each `assert` binding has a negative control (Q23) | No check: a weak test then passes |
| Q7 | Version 8.0.0, without #44 C6 | Include C6 |
| Q8 | The command is `/build-feature`, for each type of work | `/deliver`: it does not push or release. `/build`: it can mean "compile". `/build-tasks`: too similar to `implement`. `ship`: a built-in skill has that name |
| Q9 | One branch and one pull request | A child issue and pull request for each step: too much overhead |
| Q10 | The skill name is `run-task-checks` | `verify`: Claude Code has a bundled skill with that name. `verify-criteria`: the skill verifies the work, not the criteria |
| Q11 | Input data has its own `Input:` line | Inside `GIVEN`: a script cannot check it, and checklists have no `GIVEN` |
| Q12 | A cold read before Phase 2 (section 4) | Only the plan challenge: it finds an unclear requirement too late |
| Q13 | The task checks are approved before `implement` (section 4) | The checking agent writes them after the code: the agent then sets its own exam |
| Q14 | `run-task-checks` runs before `review` (section 7) | After `review`: review time is lost on work that fails its criteria |
| Q15 | Task checks are Phase 4, with their own file (section 4) | A part of the task spec: its purpose is then not visible |
| Q16 | Phase 4 has its own skill, `generate-task-checks` | `generate-tasks` runs both phases: one skill then has too many instructions and writes too many files |
| Q17 | Each task has 1 or more checks. No exception | Only tasks with visible behavior: the other tasks then have no judge |
| Q18 | Loop 1 proves each task. Loop 2 reviews the pull request (section 1) | One verification after all tasks: later tasks then build on a mistake |
| Q19 | Quality has priority over token cost | Skip checks to save tokens: a late fix costs more than an early check |
| Q20 | One gate before the review, also after a review fix (section 7) | The review fix repairs the broken task: two skills then repair tasks in different ways |
| Q21 | The first verifier writes the bindings one time. A fresh agent audits them, and the gate replays them (section 7) | Each verifier binds again: stations A and B can then prove different things, and a weak binding has no reader |
| Q22 | A candidate commit, and each result names its commit (sections 6, 7) | Commit after the checks pass, and verify the dirty tree: a result then has no fixed code, and a resume cannot trust it |
| Q23 | The negative control shows that an `assert` binding can fail (`docs/criterion-format.md`) | Mutate each tested behavior: not defined for config, docs and judged rows |
| Q24 | The gate also runs the build, the suite and the regression guards (section 7) | Only the named checks: a review fix can then break behavior that no check names |
| Q25 | Operator rows wait until the end, with the verdict `INCOMPLETE` (section 7) | Stop at the first operator step, or stop before the review: you then come back two times |
| Q26 | Deny rules, a push hook and a Stop hook in Claude Code (section 6) | Prose only: an agent can skip subagents and commits. A deny rule for the push: it does not match each form of the command. A driver that starts `claude -p`: too much work for now |
| Q27 | A risk-first walkthrough, and a warning above 12 tasks. The number 12 is a first value (section 4) | No limit and one long list: approval fatigue. A hard limit: it conflicts with Q9 |
| Q28 | Architecture criteria use the IDs `AC1`, `AC2` | `A1`: the shipped ARCH template uses `A1` for decisions. Rename the decisions: old ARCH files then change meaning |
| Q29 | The failed task owns the repair, and the repair can change the file that caused the failure (section 7) | Only the files of the failed task: "T3 breaks T1" then has no legal repair |
| Q30 | An open blocking finding is never `PASS` in the autonomous run (section 7) | The manual rule, `PASS WITH FINDINGS` for Medium: it conflicts with Q3 |
| Q31 | The controller and `chain.sh` are built before unattended `implement` and `review` (section 2) | `implement` first: it then hands over to a controller that does not exist |
| Q32 | The plan challenge has its own skill, `challenge-plan` (section 4) | A part of `generate-task-checks`: one skill then works task by task and also requirement by requirement. `approve-plan`: it hides the challenge. `trace-requirements`: a second term for the plan challenge |
| Q33 | `challenge-plan` owns all of Phase 5: the challenge, the log, the walkthrough, the approval and the plan hash (section 4) | The challenge only: two visits to Phase 4, and a skip needs a new rule |
| Q34 | The plan challenge is Phase 5. `implement` is Phase 6, and `review` is Phase 7 | A gate with no number: it can look optional |
| Q35 | Eight questions. Questions 5 to 8 start from the requirement. Question 1 examines the code before a bugfix | Only questions 1 to 4: none asks if the checks of one requirement are sufficient together. A ninth question for a bugfix: more rows |
| Q36 | A requirement with no row in the challenge log stops the approval | A row for each check also: a much longer log. No rule: an empty log passes |
| Q37 | The plan challenge only finds gaps. A check belongs to one task | Look for checks to merge: a second goal that works against the first one. A check for several tasks: a failure then has no owner |
| Q38 | One plan and one run for two repositories, with `add-dir` (section 6) | One run for each repository: the tasks are then in two plans, and the plan challenge cannot follow a requirement. Out of scope: such work cannot use `/build-feature` |
| Q39 | In 8.0.0, `/build-feature` runs only in Claude Code (section 6) | The same rules as prose in other harnesses: a run there can skip a step. Check three more harnesses now: more work, and the result can be "not supported" |
| Q40 | `FAIL` comes before `INCOMPLETE` in the review `auto` table and in the run table (section 7) | `INCOMPLETE` first in the review table: a known blocking finding then waits for a missing report |
| Q41 | `build-feature/` has its own copy of `check-criteria.sh`, and `chain.sh approve` runs it (sections 6, 8) | Check only the plan hash: a plan that no script checked can then start |
| Q42 | A binding is frozen after its audit (sections 1, 5) | Frozen at the first `PASS` of the task: a verifier can then write a new binding during a repair |
| Q43 | A repair with no task number has no repair round counter. The gate failure counter limits it (section 7) | — |
| Q44 | After a new binding at the gate, the gate runs that row again and continues (section 7) | — |
| Q45 | A frozen file that an agent changed stops the run with `FAIL` (sections 5, 7) | `INCOMPLETE`: a broken rule then looks like work that is not complete |
| Q46 | A decision that changes product behavior sets the task to `blocked`, so the verdict is `FAIL` (section 7) | `INCOMPLETE`: it needs a new task status for the same stop |
| Q47 | The negative control of a row runs at its first `PASS`. A control that does not fail rejects the binding (section 7) | Run it with the first run: a failed first run has no baseline pass |

## 10. Risks

| Area | Risk | Why | Mitigation |
| ---- | ---- | --- | ---------- |
| Users of `/plan-qa`, `/execute-qa` | H | The commands are removed | Major version, changelog. Old QA plans run in `run-task-checks`, proven by tests in step 3 |
| Old REQ and TASKS files | M | They have no Criteria table | Manual skills still accept them. `/build-feature` refuses them |
| Unattended commits | M | No person sees each one | A candidate, repair and record commit for each task. No push |
| A weak binding | M | The verifier selects the assertion after the code exists | Binding rules, audit, negative control. The report lists each new binding |
| An approved criterion that is wrong | M | Each station then proves the wrong thing | Cold read, challenge log, risk-first walkthrough. No design removes this risk |
| Cost and time of a run | M | A verifier, an audit and judges for each task, and two loops | Accepted (Q19). The gate is a replay. The report gives the numbers |
| The harness settings change | M | `/build-feature` writes deny rules and hooks | You approve it in the preflight. The run removes it at the end |
| A second repository | M | Its hooks and settings do not load. Subagent access is tested only in auto mode | One plan and one state record. A commit for each repository in each result. Step 4 tests the permission mode of the run |
| One large pull request | M | Late review finds errors late | Review each step before the next |
| Long-lived branch | L | `master` moves during the work | Merge `master` at the start of each step |

## 11. Out of scope

- Push, pull request creation and every remote action by `/build-feature`.
- The #44 items in the "keeps" column of section 3.
- Parallel tasks.
- A hard limit on plan size.
- `/build-feature` in a harness other than Claude Code (Q39).
- A lessons file that turns each escaped defect into a permanent check. Make it a separate issue after some `/build-feature` runs give real lessons.

These proposals are deferred. Section 12 examines them again after the trial.

| Proposal | Reason |
| -------- | ------ |
| A driver that starts the agents (`claude -p`) | Q26 first. Examine it if a run still skips steps |
| Trusted execution events from the harness | No portable mechanism |
| No network access during the run | Tests and local apps need the network |
| Calibration of judges, and an agreement measurement | It needs data from real runs |
| A negative control for judged rows | The `Fail if` example is the first step |
| A turn limit and a spend limit for each subagent | Not verified for each harness. The report gives the numbers first |

## 12. Review after the trial

This design is a working version. Use `/build-feature` on real work for about two weeks. Then read the run reports and tune this design. Record these numbers from the reports:

| Measure | Question that it answers |
| ------- | ------------------------ |
| Gate runs for each run, and the time of each | Is the replay fast enough? |
| Bindings that the audit rejected, and bindings that were made again | Are the binding rules too strict or too weak? |
| `UNKNOWN` rows, by kind | Is Verification Access complete? Are the checks runnable as written? |
| Operator rows for each run | Can Phase 2 replace more of them? |
| Defects that you found after a `PASS` | Which layer let it through: criterion, check, binding or judge? |
| Correct code that got a `FAIL` | Which rule is too strict? |
| Minutes that you used in the walkthrough and on the report | Is the bottleneck smaller? |
| Stops by a limit | Are 2 rounds and 12 tasks the correct values? |

Then decide on the deferred proposals in section 11.

## 13. Open points

No design decision is open.

Step 4 tests two points in a real run. Each has a `?` in section 6, and section 14 has the tests.

- The enforcement settings.
- `add-dir` in a permission mode other than auto mode.

## 14. Checklists for the steps

### Step 3: behavior of `plan-qa` and `execute-qa`

`run-task-checks` keeps these rules of `execute-qa`:

- The production guard: never run against production or an environment that shares production data.
- Never read, print or save a value from `.env.qa.*`. Remove secrets from evidence before it is saved.
- The environment check before the first check, and a hard failure when it fails.
- One identity for each driver, and explicit preconditions.
- Case markers for network assertions, and log checks on the new part of the log only.
- A screenshot on each browser failure.

Parallel lanes do not move: the run uses one lane. One lane does not stop shared-state contamination between checks. The "Environment reset" row below is the answer to that.

This table lists the behavior that can be lost when `plan-qa` and `execute-qa` are removed. In step 3, give each row an answer: keep, replace, or drop with a reason. `PLAN` is `dev-pipeline/skills/plan-qa/SKILL.md`. `EXEC` is `dev-pipeline/skills/execute-qa/SKILL.md`. The line numbers were checked on 2026-12-23.

| Behavior today | Source | Result if it is lost |
| -------------- | ------ | -------------------- |
| Changed-file coverage map | `PLAN:129-135` | A new code path has no approved case |
| Step-specific guards | `PLAN:139` | The verifier checks raw HTML when only the rendered DOM proves the result |
| Identity separation | `plan-qa/artifact-template.md:47-54` | A second login invalidates the first session. Correct code fails |
| Environment reset between cases | `PLAN:116` | A record from an earlier run makes a later check pass incorrectly |
| Explicit preconditions | `EXEC:23` | The app is reachable, but the necessary data is absent |
| Production-data protection | `EXEC:70-71` | A local app uses a shared data store |
| Approval for a driver migration | `EXEC:84-95` | A substring assertion becomes an exact assertion, or the reverse |
| Execution order and isolation | `EXEC:25-33` | A later case depends on state that an earlier case did not declare |
| Browser case markers | `EXEC:163-179` | An earlier request satisfies the current assertion |
| Screenshot inspection | `EXEC:316-322` | The verifier records an image path and does not examine the image |
| Failure evidence | `EXEC:273-274` | The repair gets an incomplete explanation of a browser failure |
| Log correlation | `EXEC:299-305` | An earlier log entry satisfies a later check |
| Browser installation and version checks | `EXEC:108-121` | The unattended run finds missing or old drivers |
| Operator continuation | `EXEC:35-39` | A step in the middle of a case stays unfinished |
| More than one QA plan for an issue | `PLAN:223` | A bug investigation replaces an approved feature plan |
| Regression scope for a standalone bug | `PLAN:63-67` | A reproduction passes while adjacent behavior breaks |
| Separate confidence for judged rows | `EXEC:329-334` | The report cannot separate a mechanical result from a visual judgment |

### Step 3: driver corrections

| Correction | Reason |
| ---------- | ------ |
| Accept a dot in a case ID, in `qa-browser.mjs` and `qa-clips.mjs` | Both reject `C3.1` today |
| A viewport option, recorded with the evidence | A `judge-visual` rule names a viewport |
| A text assertion on a hidden element must not prove "visible" | `expect-text` passes on a hidden element today. A binding adds a visibility assertion |
| Console errors belong to one case | An error of one check reaches the next check today |
| The clip helper knows `UNKNOWN` and `PENDING-OPERATOR` | It knows only the old verdicts |

### Step 4: fixture tests

`tests/chain.test.sh` covers the state rules with fixture files. Each row is one test.

| Case | Required result |
| ---- | --------------- |
| A check or a criterion is missing | `approve` refuses |
| The plan changed after the approval | `approve` refuses |
| A frozen file changed during the run | `check` fails, and the verdict is `FAIL` |
| An old `PASS` after a new code commit | `check` fails, and `next` gives B |
| A gate that stopped in the middle | `next` gives B, never C |
| The third gate failure in a row | `next` gives the report, verdict `FAIL` |
| An operator row is open | The verdict is `INCOMPLETE` |
| A blocking finding is open after 2 rounds | The verdict is `FAIL` |
| A cycle in the task dependencies | `check-criteria.sh` rejects the plan |
| A requirement has no row in the challenge log | `check-criteria.sh` rejects the plan |
| A push in another form, such as `git -C <path> push` | The hook blocks it |

Add one test for each row of the "Transitions" table in section 7 that this table does not cover.

### Step 4: tests in a real run

These tests prove the rows of the "Enforcement" table in section 6. The documentation gives each mechanism, but no real run has used it.

| Test | Required result |
| ---- | --------------- |
| The main agent uses an edit tool on a frozen file | The deny rule blocks it |
| A subagent uses an edit tool on a frozen file | The deny rule blocks it |
| A subagent runs a `git` command with `push` | The hook blocks it |
| The agent ends its turn before the final verdict | The Stop hook prevents the stop, and the agent continues |
| The run ends | `/build-feature` removes the settings change |
| A subagent edits and commits in a second repository, in the permission mode of the run | No prompt |

### Step 5: two runs

Two runs on a disposable example complete the step: one with three correct tasks, and one where T3 breaks T1. A happy run alone is not sufficient.
