# Architecture: unattended implementation, with criteria decided in phases 1–5

> **Date:** 2026-12-23
> **Issue:** #57
> **Phase:** 2 of 7 (System Architecture)
> **Requirements source:** issue #57 and `specs/context/57.md`
> **Type:** feature
> **Status:** revision 9, a working version. On 2026-12-23 the developer agreed with the recommendations of revision 8, and made the decisions Q32 to Q39 of revision 9. The developer has not yet read this text. Revision 7 was approved on 2026-12-23. No skill is changed yet.

Revision 8 consolidates three model reviews of revision 7. Section 13 shows what it took from them. It is not the last revision: after about two weeks of real runs, section 14 says what to measure and tune.

Revision 9 makes the plan challenge Phase 5, with its own skill `challenge-plan`, and lets one run change a second repository. Section 15 lists the changes.

All steps go on one branch, `feat/57/unattended-implementation-criteria`, and into one pull request. There are no child issues. This file has no `Tasks:` row.

## 1. Decisions

| #   | Decision                                                  | Rejected choice                                                          |
| --- | --------------------------------------------------------- | ------------------------------------------------------------------------ |
| Q1  | Build `run-task-checks` before unattended `implement`              | The order in issue #57. `ui` tasks would have no judge between the steps |
| Q2  | A blocked task stops the run, and the run writes a report | Stash its edits and continue. Git state is more complex                  |
| Q3  | The loops fix failed checks, and Critical, High and Medium findings | Only Critical and High. More manual work                                 |
| Q4  | A script keeps the chain state, and the agent follows it. Revision 8 adds a state record and harness enforcement (Q26) | Prose only. A driver that starts `claude -p`                             |
| Q5  | `run-task-checks` keeps QA without specs (PR, branch, bug)         | Drop it. Users lose a feature                                            |
| Q6  | Each binding has a negative control (revision 8, Q23). Revision 7 had a mutation step for each tested behavior | No check. A weak test then passes                                        |
| Q7  | Version 8.0.0, without #44 C6                             | Include C6                                                               |
| Q8  | The command for the two loops is `/build-feature` (revision 5). It covers the full branch, also for a bugfix, refactor or migration | `/deliver`: it does not push or release. `/build`: it can mean "compile". `/build-tasks`: too similar to `implement`. `ship`: a built-in skill has that name |
| Q9  | One branch and one pull request                           | A child issue and pull request for each step. Too much overhead          |
| Q10 | The skill that runs the checks is `run-task-checks` (revision 5) | `verify`: Claude Code has a bundled skill with that name. `verify-criteria`: the skill verifies the work, not the criteria |
| Q11 | Input data has its own `Input:` line (revision 2)         | Inside `GIVEN`. A script cannot check it, and checklists have no `GIVEN` |
| Q12 | A cold read tests the requirements before Phase 2 (revision 2) | Only the plan challenge. It finds an unclear requirement too late   |
| Q13 | The task checks are written and approved before `implement` (revision 3) | The checking agent writes them after the code. The agent then sets its own exam |
| Q14 | `run-task-checks` runs before `review` (revision 3) | `run-task-checks` after `review`. Review time is lost on work that fails its criteria |
| Q15 | Task checks are Phase 4, an interactive phase with its own file (revision 4). Revision 9 moves the approval to Phase 5 (Q33) | A part of the task spec. Its purpose is then not visible |
| Q16 | Phase 4 has its own skill, `generate-task-checks` (revision 5) | `generate-tasks` runs both phases. One skill then has too many instructions and writes too many files |
| Q17 | Each task has 1 or more checks. No exception (revision 4) | Only tasks with visible behavior. The other tasks then have no judge |
| Q18 | Loop 1 proves each task. Loop 2 reviews the pull request against the requirements (revision 4) | One verification after all tasks. Later tasks then build on a mistake |
| Q19 | Quality has priority over token cost (revision 4) | Skip checks to save tokens. A late fix costs more than an early check |
| Q20 | One gate runs all checks, and only a pass opens the review. A failure goes back to the task loop with the failed task numbers, also after a review fix (revision 7). Q25 defines a pass when operator rows are open | The review fix repairs the broken task. Two skills then repair tasks in different ways |
| Q21 | The first verifier of a task records one binding for each check. A fresh agent audits it. The gate uses it again (revision 8) | Each verifier binds again. Stations A and B can then prove different things, and a weak binding has no reader |
| Q22 | The implementer commits a candidate, and each result names its commit (revision 8). This replaces "commit after the checks pass" | Verify the dirty tree. A result then has no fixed code, and a resume cannot trust it |
| Q23 | A negative control shows that each `assert` binding can fail (revision 8) | Mutate each tested behavior. Not defined for config, docs and judged rows |
| Q24 | The gate also runs the build, the full test suite and the regression guards (revision 8) | Only the named checks. A review fix can then break behavior that no check names |
| Q25 | Operator rows wait until the end. The review still runs, and the verdict is `INCOMPLETE` (revision 8) | Stop at the first operator step, or stop before the review. You then come back two times |
| Q26 | In Claude Code, deny rules protect the frozen files, a hook stops a push, and a Stop hook runs `chain.sh check` (revision 8). Revision 9 replaced the deny rule for the push with a hook, because a deny rule does not match each form of the command | Prose only: the retro's failure can repeat. A driver that starts `claude -p`: too much work for now |
| Q27 | The walkthrough shows risks first, in dependency groups. A plan with more than 12 tasks gets a warning (revision 8). The number 12 is a first value | No limit and one long list: approval fatigue. A hard limit: it conflicts with Q9 |
| Q28 | Architecture criteria use the IDs `AC1`, `AC2` (revision 8) | `A1`: the shipped ARCH template uses `A1` for decisions. Rename the decisions: old ARCH files then change meaning |
| Q29 | The failed task owns a repair. The repair can change the file that caused the failure, with a recorded decision (revision 8) | Only the files of the failed task. "T3 breaks T1" then has no legal repair |
| Q30 | In the autonomous run, an open Critical, High or Medium finding is never `PASS` (revision 8) | The manual rule, `PASS WITH FINDINGS` for Medium. It conflicts with Q3 |
| Q31 | Build the controller and `chain.sh` before the unattended behavior of `implement` and `review` (revision 8) | The revision 7 order. `implement` then hands over to a controller that does not exist |
| Q32 | The plan challenge has its own skill, `challenge-plan` (revision 9). It follows each requirement to its approved checks | A part of `generate-task-checks`: one skill then works task by task and also requirement by requirement. `approve-plan`: it hides the challenge. `trace-requirements`: a second term for the plan challenge |
| Q33 | `challenge-plan` owns the challenge, the challenge log, the walkthrough, the approval and the plan hash (revision 9) | The challenge only: two visits to Phase 4, and a skip needs a new rule |
| Q34 | The plan challenge is Phase 5. `implement` is Phase 6, and `review` is Phase 7 (revision 9) | A gate with no number: it can look optional |
| Q35 | The plan challenge has four more questions that start from the requirement. Question 1 names the code before a bugfix (revision 9) | Only the four questions of revision 8: none asks if the checks of one requirement are sufficient together. A ninth question for a bugfix: more rows |
| Q36 | `check-criteria.sh` rejects the plan when a requirement has no row in the challenge log (revision 9) | A row for each check also: a much longer log. No rule: an empty log passes |
| Q37 | The plan challenge only finds gaps. A check still belongs to one task (revision 9) | Look for checks to merge: a second goal that works against the first one. A check for several tasks: a failure then has no owner |
| Q38 | A requirement that needs a second repository has one plan and one run. Claude Code adds the repository with `add-dir` (revision 9) | One run for each repository: the tasks are then in two plans, and the plan challenge cannot follow a requirement. Out of scope: such work cannot use `/build-feature` |
| Q39 | In 8.0.0, `/build-feature` runs only in Claude Code. Phases 1 to 5 and the manual skills work in each harness (revision 9) | The same rules as prose in other harnesses: a run there can skip a step. Check three more harnesses now: more work, and the result can be "not supported" |

### Steps

| Step | Content                                                              | Done when                                                  |
| ---- | -------------------------------------------------------------------- | ---------------------------------------------------------- |
| 0    | This architecture                                                    | Revision 7 approved. You read revision 9                   |
| 1    | Criterion format, with the additions of revisions 8 and 9                      | You review `docs/criterion-format.md`                      |
| 2    | Phases 1–5 produce the linked criteria, tasks and task checks, and the challenge log. Each reader of the new format changes in the same step | The `check-criteria.sh` tests pass |
| 3    | `run-task-checks` replaces `plan-qa` and `execute-qa`, with bindings, audit and driver corrections | The driver tests pass, old QA plans run, and no active file names an old skill |
| 4    | `chain.sh`, the state record, the enforcement, and the `/build-feature` controller | The `chain.sh` tests pass, with interruption cases |
| 5    | Unattended `implement` and `review`, the two loops, #50, #51, report, version 8.0.0 | The acceptance checks of section 6 pass |

Each step has its own session and commits. Each session starts with a short plan that you confirm. Review the diff of a step before the next step starts.

"Active file" excludes history: `CHANGELOG.md` entries and archived specs keep the old names.

## 2. Summary

The work has five interactive phases and two autonomous loops. The developer controls the five phases. One approval at the end of Phase 5 starts the loops.

The rule of revision 8 is: **approve one time, bind one time, replay on each commit.**

Revision 9 adds one reader before the approval: the plan challenge follows each requirement to its checks.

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

Revision 7 froze the text of a check. It did not freeze the method that proves it, or the commit that the proof belongs to. Revision 8 freezes all three.

| Layer | Content | Author | Independent reader | Frozen by |
| ----- | ------- | ------ | ------------------ | --------- |
| WHAT  | Criteria and task checks, in product terms | Phases 1–4, and the corrections of Phase 5 | Cold read, plan challenge, the developer | The plan hash at approval |
| HOW   | The binding: the exact commands and assertions of a check | The first verifier of the task | A fresh audit agent, and the negative control | The first audited `PASS` of the task |
| PROOF | A result row with its commit | A replay of the binding, and one judge for each judged row | `chain.sh check` | The commit ID in the row |

The replay also saves time. The gate runs after the tasks and after each review fix. It runs recorded commands, and does not find selectors again.

### The five phases

| Phase | Question that it answers | Inherits from | Gives to the next phases |
| ----- | ------------------------ | ------------- | ------------------------ |
| 1. Requirements | What must be true, and why? | The developer | Requirement IDs and criteria (`R1`, `R1.1`) |
| 2. Architecture | Where does it go, and how is it built? | Requirements | Change Footprint, Verification Access, architecture criteria (`AC1`) |
| 3. Tasks | What does the implementer change? | The purpose from requirements, and the structure from architecture | Task numbers (`T3`), each with criteria, cases (`T3.1`) and a footprint slice |
| 4. Task checks | How does an independent agent prove that the task is correct? | The criteria from requirements, and the task number and cases from tasks | Checks (`C3.1`) |
| 5. Plan challenge | Do the approved checks prove each requirement? | All four phases: REQ, ARCH, TASKS and the task checks | The challenge log, your approval and the plan hash |

Each phase has one purpose. A phase does not repeat the content of another phase. Only Phase 5 changes the artifact of another phase, and only to close a gap:

- Tasks guide the implementer. They touch the code.
- Task checks guide the verifier. They do not say how to build.
- The plan challenge follows each requirement to its checks. It does not judge code quality. To close a gap, it corrects the artifact that owns the gap, with you and with the rules of that phase: a check in the QA file, or a criterion in REQ. A gap that needs a new task or a new requirement goes back to the phase that owns it.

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

1. Each requirement has 1 or more criteria.
2. Each criterion has 1 or more tasks, and 1 or more task checks.
3. Each task names the criteria that give its purpose, and the footprint slice that gives its structure. A task without both is not permitted.
4. Each task has 1 or more task checks, and a check for each criterion that it names.
5. Each check belongs to one task, and names only criteria of that task.
6. Each footprint row belongs to 1 or more tasks. The slice uses the exact paths of the rows.
7. Each case with a `verifies` tag has an ID, and 1 or more checks name it (revision 8).
8. Each requirement has 1 or more rows in the challenge log (revision 9).

`check-criteria.sh` checks the links in both directions. `generate-tasks` runs it with `--tasks-only`. `generate-task-checks` runs it with `--no-challenge-log`, which omits link 8, because the log is still empty. `challenge-plan` runs it for all links, before your approval. A missing link stops the phase.

**When a link cannot be made,** go back to the phase that has the gap. Correct it there with the developer, and then correct the phases after it. Do not write a weak check to pass the check.

**Work with no new product behavior** keeps the strict links. A refactor, a dependency update or a docs change gets a criterion that preserves existing behavior. Section 4 has the rule.

## 3. Scope from #44 (agreed 2026-12-23)

| #44 item             | #57 takes                                                                        | #44 keeps                                                       |
| -------------------- | -------------------------------------------------------------------------------- | --------------------------------------------------------------- |
| F6 amendments        | The record of each decision, in TASKS. You confirm one time, in the final report | Footprint guard, drift indicator                                |
| F8 `/address-review` | Triage, fix, "Resolution" section                                                | PR comments, issues for deferred findings, pane, early findings |
| F9 live QA board     | Nothing                                                                          | All. It reads `run-task-checks` results                                  |
| F2, F7               | Nothing                                                                          | All. They read `run-task-checks` results, not QA results                 |
| Companion signals    | The rule changes: a suggested case enters through `generate-tasks`               | The signals                                                     |

#57 also fixes #50 (report names collide) and #51 (report write not enforced). Both are part of step 5, before the fix loop.

## 4. Criterion format (step 1)

One row is one observable result. The tiers come from `plan-qa`. The full format is in `docs/criterion-format.md`.

```markdown
## Criteria

| ID   | Source | Tier   | Observable result                       | Pass rule                        |
| ---- | ------ | ------ | --------------------------------------- | -------------------------------- |
| R1.1 | R1     | assert | A duplicate email returns status 409    | —                                |
| R1.2 | R1     | assert | The response body names the email field | —                                |
| R1.3 | R1     | assert | A duplicate email creates no account    | —                                |
| R2.1 | R2     | judge  | The error tells the user what to do     | Pass if it names one next action, such as "Sign in instead". Fail if it only states the problem, such as "Invalid email" |
```

| Rule      | Detail                                                                        |
| --------- | ----------------------------------------------------------------------------- |
| ID        | `<source ID>.<n>`. A source is a requirement (`R`, `N`) or an edge case (`E`) |
| Tier      | `assert`, `judge` or `judge-visual`                                           |
| Pass rule | Mandatory for `judge` and `judge-visual`: `Pass if` and `Fail if`, each with one example. `—` for `assert` |
| One property | A `judge` row has one property. Two properties are two rows                |
| Exact value | An `assert` row names the exact value, element or message. The `Expected` line of its check repeats it |
| Negative row | Each `R` source has a row for what must not happen, or the REQ says why it has none |
| Input     | Each case has an `Input:` line with the exact data. Write `Input: none` if it has none |
| Stable ID | Do not reuse or renumber an ID after approval                                 |
| Coverage  | Each source has 1 or more rows. Each row has 1 or more cases in TASKS, and 1 or more task checks. Each case is in 1 or more checks |

`docs/` does not ship with the skills. `docs/criterion-format.md` is the maintainer reference, and each template contains the rules that it needs.

**Architecture criteria.** Some tasks have no result that a user can see, such as a migration. ARCH then has a table with the heading `## Architecture Criteria` and the same columns. Its IDs are `AC1`, `AC2`, and its Source is the requirement that the row serves or protects. The Architecture Decisions Log keeps its `A1` IDs.

**Criteria that preserve behavior.** A refactor, a dependency update, a docs change or a regression guard often has this honest result: existing behavior does not change. Write it as an architecture criterion, such as "The existing tests in `tests/parser/` pass, and the task changes none of them". Its check can use "the tests pass", because the tests existed at the approval commit.

A regression guard that an automated test covers needs no criterion: the gate runs the suite. A guard that no test covers needs an architecture criterion and a check.

The table is in REQ. With no REQ, it is in ARCH next to "Inferred Requirements". This covers the `for:` path. The bugfix path uses the REQ.

**Lightweight ARCH.** On the bugfix and `for:` paths, `generate-tasks` writes the ARCH. That ARCH now also has the Criteria table (only when there is no REQ), the architecture criteria and "Verification Access". The cold read then reads that ARCH.

| Phase               | Adds                                                                                                        | Gate before the next phase                                  |
| ------------------- | ----------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| `plan-requirements` | The Criteria table. It replaces the "Acceptance Criterion" column                                           | No source without a row. No `judge` row without a pass rule. The cold read has no open question |
| `plan-architecture` | A "Verification Access" section, and the architecture criteria                                              | Each criterion has a way to observe it |
| `generate-tasks` | The criteria and the footprint slice in each task. A case ID, `_(verifies R1.1)_` and the input data on each scenario or checklist item | `check-criteria.sh --tasks-only` passes. The developer agrees with the tasks |
| `generate-task-checks` | The task checks, grouped by task, and the Setup section | `check-criteria.sh` passes |
| `challenge-plan` | The challenge log, the approval date and the plan hash, all in the QA file | Each requirement has a row, each row has a resolution, `check-criteria.sh` passes again, and the developer approves the list |

**Verification Access** has these parts:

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

**Interview.** The questions of `plan-qa` Phase B move to the phase that can answer them.

| Question                                                     | Phase               |
| ------------------------------------------------------------ | ------------------- |
| "What would you do, in order, to convince yourself it works?" | `plan-requirements` |
| "Give one result that you would accept, and one that you would reject" | `plan-requirements` |
| "What must not happen?"                                      | `plan-requirements` |
| Traps, state setup, test accounts, operator steps            | `plan-architecture` |

**Cold read.** Before the REQ is final, a separate agent reads only the REQ. It does not see the conversation. For each criterion it writes one result that passes and one that fails. It also lists each question that it cannot answer, and each kind of input that no row covers. You compare its results with your intent. A difference shows an unclear criterion, and you correct the row. With no REQ, the cold read uses the ARCH.

**Task checks (Phase 4).** `generate-task-checks` reads REQ, ARCH and TASKS. It writes `specs/qa/QA-<N>-<slug>.md`, one group for each task. Each check has the criteria that it verifies, the cases that it covers, the input, the steps and the expected results. The steps are actions in product terms, because selectors do not exist yet. A `## Setup` section at the top prepares shared state, and a check names the state that it needs.

**Plan challenge (Phase 5).** `challenge-plan` starts a separate agent that reads REQ, ARCH, TASKS and the task checks. Phases 1 to 4 each look at their own artifact. The plan challenge follows each requirement through all of them, and finds what the approved checks do not prove. A requirement often needs several tasks, such as a form, an API route and their connection, and no single task proves it.

The script already proves that each link exists. The agent does not follow the links again. It judges only if the chain is strong enough.

| #   | Asked for | Question |
| --- | --------- | -------- |
| 1   | Each check | "Which wrong code would pass this check?" It must examine other paths, boundary values and other kinds of input. For a bugfix, it examines the code before the fix first |
| 2   | Each `Expected` line | "Is this weaker than its criterion?" |
| 3   | The requirements | "Which result does a requirement state that no criterion row has?" |
| 4   | Each check | "Which later task or operator step does this check depend on?" |
| 5   | Each requirement | "If each check that names its criteria passes, how can the requirement still be false?" |
| 6   | Each requirement that more than one task builds | "Which check runs the full path, from the user action to the final result?" |
| 7   | Each requirement with more than one interaction | "Which sequence of interactions does no check run?" |
| 8   | Each requirement | "Where does the requirement put the result (screen, response, database, log, other system), and which check observes it there?" |

Questions 5 to 8 and the bugfix sentence are from revision 9.

Example: R1 is "The user changes the phone number in the profile form and clicks Save. The new number is stored, and it shows after a reload." T1 builds the API route. T2 builds the form, and it depends on T1. `C1.1` calls the API and reads the row. `C2.1` reads the "Saved" message.

| Question | Answer | Resolution |
| -------- | ------ | ---------- |
| 5 | No check reloads the page | `added C2.2` |
| 6 | No check clicks Save and then reads the database. The form can send a field name that the API ignores | `added C2.3` |
| 7 | No check does: change, Save, change again, Save | `added C2.4` |
| 8 | R1 puts the result in the database. `C2.1` observes only the message | `covered by C2.3` |

The new checks need T1 and T2, so they are in T2: a check that needs more than one task goes in the last of them (`docs/criterion-format.md`, rule 8).

The agent writes each answer as one row in the `## Challenge log` of the QA file. Each requirement gets 1 or more rows. "No gap found" is also a row, with the resolution `covered by` and the checks that cover it.

**Challenge log.** Each row gets one resolution: `covered by C3.2`, `added C3.4`, `corrected R1.2`, or `accepted: <reason>`. Only you can accept a risk. `check-criteria.sh` rejects a row with no resolution, and a requirement with no row.

**Walkthrough and approval (Phase 5).** After the challenge, `challenge-plan` shows the items in this order, one dependency group of tasks at a time:

1. The challenge log rows that are open or accepted.
2. Operator steps and approved risky steps.
3. Negative rows, boundary cases, and checks that share state with another task.
4. The other checks. You can read them or accept them as a group.

You accept, change, add or remove checks. The agent then runs `check-criteria.sh` again. A plan with more than 12 tasks gets a warning, with a proposal to divide it into two runs.

At your approval, `challenge-plan` writes the approval date and the plan hash into the QA file. The run cannot start without them. This approval covers the work of Phases 1 to 4, and it is where you control what "done" means.

## 5. Protection of the criteria

**Plan hash.** The hash covers REQ, ARCH, TASKS and the task checks, as they are at your approval. `chain.sh approve` calculates it again. If it is different, the plan changed after your approval, and the run does not start.

**Approval commit.** `chain.sh approve` then commits the plan files as `chore(<N>): approve plan`. Only the plan files can be uncommitted at that time. The script compares the current files with that commit at each station change.

| Frozen    | Can change                                          |
| --------- | --------------------------------------------------- |
| REQ, ARCH, task checks | —                                |
| TASKS     | `Status`, `Blocked`, `### Evidence`, `## Decisions` |
| A binding, after its audit | Only the verifier, with a reason and a new audit |
| Tests and fixtures that existed at the approval commit | A change is permitted, and the report lists it. The `test-coverage` review check reads each one |

The script detects an edit and stops the run. In Claude Code, deny rules also block the edit tools for the frozen files (section 6). A shell command can still change a file, so the comparison stays.

**Amendment.** When a frozen file is wrong, the run stops with `INCOMPLETE`. You correct the file in the phase that owns it, run Phases 4 and 5 for the changed parts, and approve again. `challenge-plan` removes the challenge log rows of each changed requirement, and asks its questions again. The new approval commit removes the results and bindings of the changed tasks. The other results stay valid until the next gate.

## 6. Chain control (steps 4 and 5)

`/build-feature <ARCH>` runs in the main agent. `chain.sh` keeps the state, so a context compaction loses nothing.

| Command            | Effect                                                                  |
| ------------------ | ----------------------------------------------------------------------- |
| `chain.sh approve` | Checks the plan hash and coverage, commits the plan, starts the state record |
| `chain.sh next`    | Prints the next station, its input and the counters, such as "A: T3, T5 (gate failures: 1)" |
| `chain.sh record`  | Writes the start or the end of an attempt, sets the task status, and commits the record files |
| `chain.sh check`   | Fails if a frozen file changed, a result is missing or belongs to another commit, a review started without a valid gate pass, or a report is missing |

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

| Harness | Mechanism |
| ------- | --------- |
| Claude Code | Deny rules for the edit tools on REQ, ARCH and the task checks. A `PreToolUse` hook blocks each form of the `git` command that pushes. A Stop hook runs `chain.sh check`, and tells the agent to continue when the run has no final verdict |
| Other harnesses | Not supported in 8.0.0 (Q39). `/build-feature` says so and does not start. Phases 1 to 5 and the manual skills still work |

The preflight shows the settings change, and you approve it. `/build-feature` removes it when the run ends. The Claude Code documentation gave these answers on 2026-12-23. Step 4 still tests each one in a real run.

| Question | Answer in the documentation |
| -------- | --------------------------- |
| A deny rule for `git push` | Not sufficient. A Bash rule matches the command text: `Bash(git push *)` does not match `git -C . push origin main`. So a `PreToolUse` hook reads each Bash command and blocks a push |
| A deny rule for the edit tools | It does not stop a shell command that changes the file. The plan hash and `chain.sh check` detect that change (section 5) |
| Subagents | They inherit the permission rules of the main conversation, and hooks from settings files also apply in them |
| The Stop hook | It can prevent the stop and continue the conversation |

The settings syntax, from the same documentation:

| Rule | Syntax |
| ---- | ------ |
| A frozen file | `Edit(/specs/qa/QA-<N>-<slug>.md)` in `permissions.deny`. A path that starts with `/` is relative to the first repository. An `Edit` rule also covers the write tool |
| A push | A `PreToolUse` hook with the matcher `Bash`. It reads `tool_input.command`, and it prints `permissionDecision: "deny"` for a `git` command with `push`. It cannot see a push inside a script that the agent runs |
| The end of a turn | A `Stop` hook. Exit code 2 prevents the stop |
| Location | A project settings file of the first repository. Hooks do not load from another folder |

The syntax is from the documentation. No real run has used it (`?`).

Three limits stay, and the report states them:

- A script cannot prove that an independent agent did a verification. The report gives the number of subagents that the controller started.
- Nothing blocks network access. The run uses only the environments in Verification Access.
- The push hook reads only the command text. It cannot see a push inside a script that the agent runs.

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

**Test on 2026-12-23.** A subagent read, edited, created and committed files in a disposable second repository, with no prompt. The session was in auto mode, and the repository was not an additional directory. The test thus proves subagent access in auto mode. It does not prove that `add-dir` gives the access in another permission mode (`?`). Step 4 tests the permission mode that the run uses.

### Preflight and approval

**Preflight, while you are present:**

- Only plan files are uncommitted.
- The plan hash and the coverage are correct.
- The base ref of the default branch is resolved from the local repository and recorded. The run does not contact the remote.
- For plans with a running surface: the `.env.qa.<name>` names exist, and the app starts from the checkout.
- With a second repository: its checkout is at the path that you gave, its tree is clean, its base ref is recorded, and the `CLAUDE.md` variable is set.
- The enforcement is in place.

**The approval text grants by name:** subagents; these commits: the plan, each task candidate, each repair, each review fix and each record, in each repository of the plan; no push. The permission mode of the harness must not prompt during the run.

**Controller.** The main agent is the controller. It starts each implementer, verifier, audit agent, judge and review check, and gives the results of one to the next. It does not write code, and it does not judge a result. In station C it dispatches the review checks itself, and compiles the report with the template. `chain.sh` keeps its state.

The controller starts all subagents. No step needs a subagent to start a subagent.

### Acceptance checks for step 5

`tests/chain.test.sh` covers the state rules with fixture files. Each row is one test.

| Case | Required result |
| ---- | --------------- |
| A check or a criterion is missing | `approve` refuses |
| The plan changed after the approval | `approve` refuses |
| A frozen file changed during the run | `check` fails |
| An old `PASS` after a new code commit | `check` fails, and `next` gives B |
| A gate that stopped in the middle | `next` gives B, never C |
| The third gate failure in a row | `next` gives the report, verdict `FAIL` |
| An operator row is open | The verdict is `INCOMPLETE` |
| A blocking finding is open after 2 rounds | The verdict is `FAIL` |
| A cycle in the task dependencies | `check-criteria.sh` rejects the plan |
| A requirement has no row in the challenge log | `check-criteria.sh` rejects the plan |
| A push in another form, such as `git -C <path> push` | The hook blocks it |

Two runs on a disposable example complete the step: one with three correct tasks, and one where T3 breaks T1. A happy run alone is not sufficient.

## 7. The steps of the run

The run is a machine with four stations. Each station has one purpose, and its output is the input of the next one. The controller moves the work between them.

| Station       | Input                                              | Work                                        | Output                             | Next                    |
| ------------- | -------------------------------------------------- | ------------------------------------------- | ---------------------------------- | ----------------------- |
| A Task loop   | Task numbers. For a repair, also the failed rows and their evidence | `implement`, a candidate commit, then `run-task-checks` for that task | A verified commit for each task, and its bindings | B |
| B Gate        | `HEAD`                                             | The build, the suite, and a replay of all bindings | Pass, or the failed task numbers   | Pass: C. Fail: A        |
| C Review      | All changes since the last review, and the requirements | `review auto`                          | Findings, or none                  | Critical, High or Medium: D. Other: report |
| D Review fix  | Critical, High and Medium findings                 | Fixes the findings only                     | One commit                         | B, always               |

### Station A: task loop

1. The controller starts an implementer for the next task number, in the order of the dependencies.
2. The implementer builds the task, runs the task's own tests, and commits the candidate. The task status stays `in progress`.
3. The controller starts a fresh verifier with the checks of this task and the candidate commit.
4. The first time, the verifier writes the binding of each check and runs it, with its negative control. A fresh audit agent then reads each binding.
5. If a row fails, the controller gives the failed row and its evidence to an implementer. The repair is a new commit. Then the checks of the task run again.
6. If all rows pass, `chain.sh record` sets the status to `done` and commits the records. Then the next task starts.

The first time, the input is all task numbers. After a failure at the gate, it is only the failed ones. The check ID gives the number: if `C3.1` fails, the input is T3.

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
| A binding does not resolve, such as a selector that a review fix renamed | A fresh verifier decides: product failure or old binding. It can bind one time again, with a reason and a new audit. This is not a repair round |
| The build or the suite fails, and no check owns the failure | A repair with no task number goes to A. The implementer gets the output and the diff since the last gate pass |

### Station C: review

The controller runs `review auto`. The first review examines the change set that the pull request will have: the branch against the recorded base ref. A later review examines the open findings and all changes since the last review. That includes each review fix and each task repair. Low and Manual findings go into the report.

The run does not open the pull request. That step stays with the developer.

### Station D: review fix

An implementer fixes all findings of one review in one round, runs the suite, and commits the fix. If the fix breaks a task, the gate finds it, and station A repairs the task. The review fix never repairs a task. A commit can thus have a failed check for a short time, but the review never starts from that state.

Each finding gets `fix`, `won't-fix` (with a reason) or `defer`, and an entry in the "Resolution" section of the review report. A round with no code change still counts as a round.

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
| A limit is reached, a task is `blocked`, or a Critical, High or Medium finding is open | `FAIL` |
| A row is `UNKNOWN` or `PENDING-OPERATOR`, or a required review check gave no report | `INCOMPLETE` |
| The gate passed for `HEAD`, and the review has nothing to fix | `PASS` |

The report says "not ready to merge" for each verdict except `PASS`. You can accept an open finding after the run. The agent cannot.

### implement

Collaborative `/implement T<n>` does not change. Only autonomous runs change.

| Stop today                            | Change                                                |
| ------------------------------------- | ----------------------------------------------------- |
| A `ui` task waits for confirmation    | No `awaiting confirmation`. `run-task-checks` judges it |
| Ambiguity, or an unlisted file        | Decide, record in `## Decisions`, continue            |
| The decision changes product behavior | Stop. A change to a criterion result is such a change |
| Verification fails                    | 2 focused attempts, then `blocked` (today: 1)         |
| "Stop and discuss" in the `checklist` and `test-after` modes | `blocked`, with the reason. The run stops with a report |
| Irreversible or H-risk step           | Continue only if ARCH lists it and you approved it    |
| Remote action                         | Never run it. Put it in the report                    |

The implementer commits its candidate. It does not set `done`, and it does not edit a binding or a result.

### run-task-checks (replaces `plan-qa` and `execute-qa`)

It runs with no operator: in station A for one task, and in station B for all tasks. A fresh subagent gets the approved checks, the other artifacts, the candidate commit and the diff command. It does not get the implementer's reasoning.

**Bind (station A, the first time for a task).**

1. Read each check of the approved list. Do not add, remove, change or replace a check.
2. Write the binding of each row in `specs/qa/QA-BINDINGS-<N>-<slug>.md`. A binding uses the step format of the current QA plans: `[bash]` and `[browser]` steps, and one assertion for each `Expected` line.
3. Follow the binding rules below.
4. Run the binding and its negative control on the candidate commit.

| Binding rule | Detail |
| ------------ | ------ |
| Observe the product | Use the running app, a command or stored data. A test that the implementer wrote is not sufficient as the only evidence |
| Prove each property | For "the error is visible below the field": the correct element, its visibility, and its text. Three assertions |
| Exact values | The assertion uses the values of the `Expected` line |
| Negative control | For each `assert` row: break the behavior in a temporary worktree of the candidate commit, and the assertion must fail there. When that is not practical, use an input or a state that must fail. Record the baseline pass and the control failure |
| Control validity | A control that fails for another reason, such as a missing dependency, is not valid. The row is `UNKNOWN` |

Judged rows have no negative control in 8.0.0. The `Fail if` example of the pass rule calibrates the judge.

**Audit.** A fresh agent reads the approved check and its binding. It answers: "Which wrong code would pass this binding?" It also checks the binding rules. A rejected binding goes back to the verifier one time. After a second rejection, the row is `UNKNOWN`, plan.

**Run (stations A and B).**

1. Start or restart the app from the commit under test, with the Start command. If the app cannot be shown to run that commit, each row that needs the app is `UNKNOWN`.
2. Run the Setup section, then the bindings in the order of the list. Run the Reset steps between checks.
3. Judge each `judge` and `judge-visual` row with its own fresh judge. The judge gets only the pass rule and the evidence.
   - Write the evidence before the verdict: the command and its output, or the screenshot path. The judge must open the screenshot.
   - A row that does not meet its rule is `FAIL`. The judge cannot excuse it as minor.
4. Write `QA-RESULTS-<N>-<slug>.md`, with one result for each check and criterion. Each run is a new section with its attempt ID, station, commit and a completion line. Do not overwrite an earlier section.
5. Save the evidence of each attempt in its own folder. A later run must not overwrite a screenshot.

An idea for a new check goes into the report as a suggestion. It does not change the verdict.

**Rules that move from `execute-qa`.** The new skill keeps these. The table "Checklist for step 3" below has the full list.

- The production guard: never run against production or an environment that shares production data.
- Never read, print or save a value from `.env.qa.*`. Remove secrets from evidence before it is saved.
- The environment check before the first check, and a hard failure when it fails.
- One identity for each driver, and explicit preconditions.
- Case markers for network assertions, and log checks on the new part of the log only.
- A screenshot on each browser failure.

Parallel lanes do not move: the run uses one lane.

**Checklist for step 3.** The codex review (section 4.6) listed the behavior that can be lost when `plan-qa` and `execute-qa` are removed. In step 3, give each row an answer: keep, replace, or drop with a reason. `PLAN` is `dev-pipeline/skills/plan-qa/SKILL.md`. `EXEC` is `dev-pipeline/skills/execute-qa/SKILL.md`. The line numbers were checked on 2026-12-23.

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

One lane does not stop shared-state contamination between checks. The "Environment reset" row is the answer to that.

**Driver corrections (step 3).**

| Correction | Reason |
| ---------- | ------ |
| Accept a dot in a case ID, in `qa-browser.mjs` and `qa-clips.mjs` | Both reject `C3.1` today |
| A viewport option, recorded with the evidence | A `judge-visual` rule names a viewport |
| A text assertion on a hidden element must not prove "visible" | `expect-text` passes on a hidden element today. A binding adds a visibility assertion |
| Console errors belong to one case | An error of one check reaches the next check today |
| The clip helper knows `UNKNOWN` and `PENDING-OPERATOR` | It knows only the old verdicts |

**With no specs (PR, branch, bug),** there is no approved list and no task. The skill writes a QA plan in the current format with you, and you approve it. That plan is both the check and the binding. An old QA plan runs the same way, and its `PARTIAL` and `SKIPPED` results map to `UNKNOWN`. The old commands stay until old plans pass the step 3 tests.

### review

A new `auto` argument skips the triage question. It runs each review check, except when the diff makes its "When to skip" rule true. It starts only after the gate passes. `requirement-coverage` reads the `Verifies:` lines and the results as evidence. `test-coverage` always runs, and reads each changed test and fixture that existed at the approval commit. The report lists each skip with its reason. Each check gets one rule: read only.

`auto` has its own verdict table. The manual table does not change.

| First matching condition | Verdict | Controller |
| ------------------------ | ------- | ---------- |
| A required check returned no usable report after one retry | `INCOMPLETE` | Stop with a report |
| Critical, High or Medium ≥ 1 | `FAIL` | D, if a round is left. If not, report |
| Low or Manual ≥ 1 | `PASS WITH FINDINGS` | Report. Manual findings are in the part that needs you |
| Else | `PASS` | Report |

### report files (#50, #51)

Each review report name gets a timestamp, so a second round does not overwrite the first. `review/save-report.sh` writes the report and prints its path. The script builds the name itself, so it does not wait for #48. `chain.sh check` detects a missing report. It cannot force the write.

### fix

In station A, a failed row gets a test first, when a test can observe it. Both stations use the task modes.

In station D, a `won't-fix` or a `defer` on a Critical, High or Medium finding keeps the finding open. The verdict is then `FAIL`, and you decide after the run.

### report

`specs/reviews/RUN-<N>-<slug>-<run ID>.md`. `chain.sh record` commits it, so it is in the pull request. A second run does not overwrite the first report.

The report has the items that need you first, in this order:

1. The verdict, and "not ready to merge" if it is not `PASS`.
2. `UNKNOWN` rows and operator steps, as exact commands.
3. Decisions that the agent made, to confirm.
4. Open findings and Manual findings.
5. Each changed test, fixture and binding, and each accepted risk from the challenge log.
6. Judged rows, with the paths to screenshots and clips.
7. The number of rounds, gate runs and subagents, and the three limits of section 6.

No push. No pull request.

## 8. Change Footprint

Paths are under `dev-pipeline/skills/`, unless they start with another root folder.

### New

| Path                                                               | Step |
| ------------------------------------------------------------------ | ---- |
| `docs/criterion-format.md`                                         | 1    |
| `generate-task-checks/{SKILL.md,artifact-template.md}`               | 2    |
| `generate-task-checks/check-criteria.sh`, and a copy in `generate-tasks/` and in `challenge-plan/`. `tests/check-criteria.test.sh` also fails when the copies differ | 2 |
| `challenge-plan/SKILL.md` | 2 |
| `run-task-checks/SKILL.md`, `run-task-checks/artifact-template.md`, `run-task-checks/bindings-template.md` | 3 |
| `build-feature/SKILL.md`, `build-feature/chain.sh`, `tests/chain.test.sh` | 4 |
| The enforcement settings that `/build-feature` writes and removes | 4 |
| `review/save-report.sh`, `tests/save-report.test.sh` (#51) | 5 |

### Moved and deleted

| Path                                                                | Step |
| ------------------------------------------------------------------- | ---- |
| `execute-qa/{qa-browser.mjs,qa-clips.mjs,qa.test.mjs}` to `run-task-checks/` | 3    |
| Delete `plan-qa/` and `execute-qa/`, after old plans pass the tests | 3    |

### Modified

| Path                                                                                                           | Change                                           | Step |
| -------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ | ---- |
| `plan-requirements/{SKILL.md,artifact-template.md}`                                                            | Criteria table, interview questions, cold read   | 2    |
| `plan-architecture/{SKILL.md,artifact-template.md}`                                                            | Verification Access with its Repositories part, architecture criteria (`AC`), criteria with no REQ | 2    |
| `generate-tasks/{SKILL.md,artifact-template.md}`                                                               | `Satisfies`, exact footprint paths, case IDs, `Input:` line, gate, next command, `## Decisions`, lightweight ARCH contents | 2    |
| `review/sub-skills/requirement-coverage.md`                                                                    | Read the Criteria table, `R1.1` tags, `Verifies:` lines and results | 2    |
| `review/sub-skills/task-completion.md`                                                                         | `Satisfies` in place of `Satisfies REQs`         | 2    |
| `implement/{SKILL.md,modes/ui.md}`, `review/SKILL.md`, `plan-architecture/SKILL.md`, `generate-tasks/SKILL.md` | New skill names and driver path                  | 3    |
| `archive-issue/SKILL.md`, `README.md`, `dev-pipeline/README.md`, `CLAUDE.md`, `AGENTS.md`, `docs/skill-refactor-guide.md` | New skill names and test path, `QA-BINDINGS-<N>-*.md` row | 3    |
| Plugin and marketplace manifests                                                                               | The description names the new skill              | 3    |
| `.gitignore`                                                                                                   | The comment names the new skill. Evidence folders for each attempt | 3    |
| `scripts/sync-skills.sh`                                                                                       | Decide how a target copy of a deleted skill is removed. Today a `pull` can create the skill again | 3    |
| `implement/{SKILL.md,task-procedure.md,modes/*.md}`                                                            | Unattended rules, candidate commit, repair scope, `blocked` in place of "stop and discuss" | 5    |
| `review/SKILL.md`, `review/sub-skills/{_protocol.md,task-completion.md,test-coverage.md}`                      | `auto` and its verdict table, read only, no `awaiting confirmation`, repair decision files, changed tests | 5    |
| `review/{SKILL.md,report-template.md}` | Resolution section, timestamped names (#50), script write (#51) | 5 |
| `archive-issue/SKILL.md`                                                                                       | `RUN-<N>-*` rows                                 | 5    |
| `start-task/SKILL.md`, `move-to-worktree/SKILL.md`                                                             | The next commands and the phase numbers          | 5    |
| Each file that says "Phase N of 5"                                                                             | Seven phases: 1–5 interactive, 6 implement, 7 review | 5    |
| Plugin and marketplace manifests, `CHANGELOG.md`                                                               | 8.0.0                                            | 5    |

## 9. Retro findings

| Finding or gate                             | Decision                                                                     |
| ------------------------------------------- | ---------------------------------------------------------------------------- |
| Gate 1, ID script                           | Keep, per result row and per case. The plan challenge checks the meaning     |
| Gate 2, `console.error`                     | `ui` cases assert `console-errors`, for one case at a time. Test setup stays in the consumer project |
| Gate 3, `file:line` citations               | One rule in `plan-architecture`                                              |
| Gate 4, pending operator step               | `PENDING-OPERATOR`. Not High, not hidden, and the report says "not ready to merge" |
| Weak `THEN`, missing input, unclear element | Criterion rows, input data, case links, plan challenge, challenge log        |
| A criterion became a weaker proxy           | The challenge log, the binding audit                                         |
| Skipped subagents and commits               | The approval grants both. The Stop hook runs `chain.sh check`                |
| Visual baselines need a push                | The agent cannot push. It goes into the report as an operator step           |
| Self-chosen mutation checks                 | The verifier writes the negative control, and the audit agent reads it       |
| Duplication                                 | The `review` code quality check, then the fix loop. No new pass              |
| 23 tasks in one PR                          | A warning above 12 tasks, and a walkthrough in groups. No hard limit         |

## 10. Areas of Impact and risks

| Area                               | Risk | Why                                      | Mitigation                                                       |
| ---------------------------------- | ---- | ---------------------------------------- | ---------------------------------------------------------------- |
| Users of `/plan-qa`, `/execute-qa` | H    | The commands are removed                 | Major version, changelog. Old QA plans run in `run-task-checks`, proven by tests in step 3 |
| Old REQ and TASKS files            | M    | They have no Criteria table              | Manual skills still accept them. `/build-feature` refuses them         |
| Unattended commits                 | M    | No person sees each one                  | A candidate, repair and record commit for each task. No push     |
| A weak binding                     | M    | The verifier selects the assertion after the code exists | Binding rules, audit, negative control. The report lists each new binding |
| An approved criterion that is wrong | M   | Each station then proves the wrong thing | Cold read, challenge log, risk-first walkthrough. No design removes this risk |
| Cost and time of a run             | M    | A verifier, an audit and judges for each task, and two loops | Accepted (Q19). The gate is a replay. The report gives the numbers |
| The harness settings change        | M    | `/build-feature` writes deny rules and a hook | You approve it in the preflight. The run removes it at the end |
| A second repository | M | Its hooks and settings do not load. Subagent access is tested only in auto mode | One plan and one state record. A commit for each repository in each result. Step 4 tests the permission mode of the run |
| One large pull request | M | Late review finds errors late | Review each step before the next |
| Long-lived branch | L | `master` moves during the work | Merge `master` at the start of each step |

| Failure                              | Response                                         |
| ------------------------------------ | ------------------------------------------------ |
| The session stops in the middle      | `/build-feature` again. `chain.sh next` uses the state record and the resume rules |
| The app or env fails during `run-task-checks` | `UNKNOWN`, environment. One retry, then `INCOMPLETE`. Never PASS |
| The app runs an old build            | The verifier starts it from the commit under test. If not proven: `UNKNOWN` |
| A review check returns nothing       | Retry one time, then `INCOMPLETE` (current rule) |
| The agent edits a criterion or a check | The deny rule blocks the edit tools. `chain.sh check` stops the run |
| A repair weakens a test              | The report lists each changed test. `test-coverage` reads it |
| A limit in section 7 is reached      | Stop. The report lists the open problems. The verdict is never PASS |

## 11. Out of scope

- Push, pull request creation and every remote action by `/build-feature`.
- The #44 items in the "keeps" column of section 3.
- Parallel tasks.
- A hard limit on plan size.
- `/build-feature` in a harness other than Claude Code (Q39).
- A lessons file that turns each escaped defect into a permanent check. Make it a separate issue after some `/build-feature` runs give real lessons.

Revision 8 does not include these review proposals. Section 14 examines them again after the trial.

| Proposal | Reason |
| -------- | ------ |
| A driver that starts the agents (`claude -p`) | Q26 first. Examine it if a run still skips steps |
| Trusted execution events from the harness | No portable mechanism |
| No network access during the run | Tests and local apps need the network |
| Calibration of judges, and an agreement measurement | It needs data from real runs |
| A negative control for judged rows | The `Fail if` example is the first step |
| A turn limit and a spend limit for each subagent | Not verified for each harness. The report gives the numbers first |

## 12. Ideas from Anthropic (revision 2, updated in revision 8)

"Read" means that the source page was read. Two of the three reviews opened the pages again and confirmed the rows.

| Idea                                                              | Source                 | Use here                                 |
| ----------------------------------------------------------------- | ---------------------- | ---------------------------------------- |
| Two experts must reach the same verdict on a good task            | [Evals][e], read       | Cold read                                |
| Test where a behavior must occur, and where it must not           | [Evals][e], read       | Negative row                             |
| One isolated judge for each dimension, with "Unknown" as a permitted answer | [Evals][e], read | One property for each row, one fresh judge for each judged row, `UNKNOWN` |
| An evaluator finds a real problem, then excuses it                | [Harness][h], read     | The judge cannot excuse a failed row     |
| Examples with scores calibrate an evaluator                       | [Harness][h], read     | `Pass if` and `Fail if` with examples    |
| Ask for evidence, not a statement of success                      | [Best practices][b], read | Evidence before the verdict           |
| Claude interviews the user until it can write the spec            | [Best practices][b], read | Interview questions                   |
| A rule with no exception belongs in a hook or a deny rule         | [Best practices][b], from the qwen review | Q26                    |
| The bottleneck moves to the steps before and after the build      | [Playbook][p], read    | Risk-first walkthrough, report order     |
| Protect tests during repairs                                      | [Playbook][p], from the codex review | The report and `test-coverage` read each changed test |
| Each incident becomes a permanent check                           | [Playbook][p], confirmed by two reviews | Out of scope for 8.0.0      |

| Idea not used                                              | Reason                                                                  |
| ---------------------------------------------------------- | ----------------------------------------------------------------------- |
| Generator and evaluator agree on "done" before each sprint | Decision 2 in `specs/context/57.md`: the implementer does not set criteria                       |
| Criteria in JSON, because a model changes JSON less often  | You must read the table. The plan hash and `chain.sh check` detect an edit |
| 3 fix rounds                                               | You decided on 2. No cited source gives a general limit of 3            |

[e]: https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents
[h]: https://www.anthropic.com/engineering/harness-design-long-running-apps
[b]: https://code.claude.com/docs/en/best-practices
[p]: https://claude.com/resources/articles/the-ai-native-sdlc-playbook

## 13. Revision 8: what the three reviews changed

The review reports are not in the working tree. Commit `7b6542b` has them. To read one, use `git show 7b6542b:specs/architecture/<file>`. All three gave the verdict "Ready after fixes", and none rejected the four phases or the four stations.

| Review | File | Findings |
| ------ | ---- | -------- |
| qwen | `ARCH-57-design-review-qwen4-max.md` | 22 |
| deepseek | `ARCH-REVIEW-57-unattended-implementation-criteria-deepseek-v4.1-flash-1214.md` | 20 |
| codex | `ARCH-REVIEW-57-unattended-implementation-criteria-codex-gpt-6.md` | 40 |

| Problem | qwen | deepseek | codex | Answer in revision 8 |
| ------- | ---- | -------- | ----- | -------------------- |
| The verifier selects the real assertion after approval | F3 | F1 | F02 | Q21: binding, audit, replay (sections 2, 7) |
| A `PASS` is not tied to a commit or to the running app | F17 | F5 | F01, F03, F11 | Q22, the state record, the Start command (sections 6, 7) |
| A weak check passes a long walkthrough | F19 | F2, F3, F19 | §3.1, §4.5 | Case links, challenge log, Q27 (section 4) |
| `PENDING-OPERATOR` and `UNKNOWN` have no next station | F2 | F4 | F08 | Q25, two kinds of `UNKNOWN`, amendment (sections 5, 7) |
| The important rules are prose only | F1, F6 | Enforcement map | F06, F07 | Q26 (section 6) |
| A repair cannot change the file that caused the failure | F4 | F7 | F12, F28 | Q29 (section 7) |
| The gate skips the suite and the guards. A repair can weaken a test | F5 | — | F04, F16, F34 | Q24, the frozen table (sections 5, 7) |
| The mutation step is not defined for most checks | F15, F16 | F16, F17 | F05 | Q23 (section 7) |
| Counters, verdicts and the approval commit are not complete | F11, F12 | F6, F8–F10 | F09, F10, F13–F15, F25–F27 | Plan hash, counters, verdict tables (sections 5, 7) |
| Entry paths, formats and migration have gaps | F7, F8, F10, F13, F14, F20 | F11–F15, F20 | F17–F24, F32, F33, F37–F39 | Sections 4, 7 and 8 |

Two parts are from the consolidation, not from a review: the candidate commit (Q22), and the gate as a replay of bindings. One part differs from all three reviews: operator rows do not stop the review (Q25).

Revision 8 has no paper run. Do one at the start of step 2, with the "T3 breaks T1" case and one operator row.

## 14. Review after the trial

Use `/build-feature` on real work for about two weeks. Then read the run reports and tune this design. Record these numbers from the reports:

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

Then decide on the proposals in section 11.

## 15. Revision 9: what changed

The developer made these decisions on 2026-12-23, after revision 8.

| Decision | Change | Sections |
| -------- | ------ | -------- |
| Q32, Q33, Q34 | The plan challenge leaves `generate-task-checks`. It is Phase 5, with the skill `challenge-plan`, and it owns the walkthrough, the approval and the plan hash | 2, 4, 8 |
| Q35 | Questions 5 to 8, and the bugfix sentence in question 1 | 4 |
| Q36 | A requirement with no row in the challenge log stops the approval | 2, 4, 6 |
| Q37 | The plan challenge does not look for checks to merge | 2, 4 |
| Q38 | One plan and one run for two repositories | 4, 6, 10 |
| Q26 | A hook stops a push. A deny rule is not sufficient | 6 |
| Q39 | `/build-feature` runs only in Claude Code | 6, 11 |

These files have the same changes:

| File | Change |
| ---- | ------ |
| `docs/criterion-format.md` | The eight questions, a Source column in the challenge log, the rule for a requirement with no row, and Phase 5 as the owner of the challenge log and the approval |
| `ARCH-57-flow.svg`, `ARCH-57-overview.svg` | A fifth phase box for `challenge-plan` |
