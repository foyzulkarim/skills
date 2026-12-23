# Architecture: unattended implementation, with criteria decided in phases 1–3

> **Date:** 2026-12-23
> **Issue:** #57
> **Phase:** 2 of 5 (System Architecture)
> **Requirements source:** issue #57 and `specs/context/57.md`
> **Type:** feature
> **Status:** final. Revision 7 approved by the developer on 2026-12-23. The decisions table shows the revision of each later decision. No skill is changed yet.

All steps go on one branch, `feat/57/unattended-implementation-criteria`, and into one pull request. There are no child issues. This file has no `Tasks:` row.

## 1. Decisions

| #   | Decision                                                  | Rejected choice                                                          |
| --- | --------------------------------------------------------- | ------------------------------------------------------------------------ |
| Q1  | Build `run-task-checks` before unattended `implement`              | The order in issue #57. `ui` tasks would have no judge between the steps |
| Q2  | A blocked task stops the run, and the run writes a report | Stash its edits and continue. Git state is more complex                  |
| Q3  | The loops fix failed checks, and Critical, High and Medium findings | Only Critical and High. More manual work                                 |
| Q4  | A script keeps the chain state, and the agent follows it  | Prose only. A driver that starts `claude -p`                             |
| Q5  | `run-task-checks` keeps QA without specs (PR, branch, bug)         | Drop it. Users lose a feature                                            |
| Q6  | `run-task-checks` runs a mutation check in a temporary worktree    | No check. A weak test then passes                                        |
| Q7  | Version 8.0.0, without #44 C6                             | Include C6                                                               |
| Q8  | The command for the two loops is `/build-feature` (revision 5). It covers the full branch, also for a bugfix, refactor or migration | `/deliver`: it does not push or release. `/build`: it can mean "compile". `/build-tasks`: too similar to `implement`. `ship`: a built-in skill has that name |
| Q9  | One branch and one pull request                           | A child issue and pull request for each step. Too much overhead          |
| Q10 | The skill that runs the checks is `run-task-checks` (revision 5) | `verify`: Claude Code has a bundled skill with that name. `verify-criteria`: the skill verifies the work, not the criteria |
| Q11 | Input data has its own `Input:` line (revision 2)         | Inside `GIVEN`. A script cannot check it, and checklists have no `GIVEN` |
| Q12 | A cold read tests the requirements before Phase 2 (revision 2) | Only the plan challenge. It finds an unclear requirement too late   |
| Q13 | The task checks are written and approved before `implement` (revision 3) | The checking agent writes them after the code. The agent then sets its own exam |
| Q14 | `run-task-checks` runs before `review` (revision 3) | `run-task-checks` after `review`. Review time is lost on work that fails its criteria |
| Q15 | Task checks are Phase 4, an interactive phase with its own file and approval (revision 4) | A part of the task spec. Its purpose is then not visible |
| Q16 | Phase 4 has its own skill, `generate-task-checks` (revision 5) | `generate-tasks` runs both phases. One skill then has too many instructions and writes too many files |
| Q17 | Each task has 1 or more checks. No exception (revision 4) | Only tasks with visible behavior. The other tasks then have no judge |
| Q18 | Loop 1 proves each task. Loop 2 reviews the pull request against the requirements (revision 4) | One verification after all tasks. Later tasks then build on a mistake |
| Q19 | Quality has priority over token cost (revision 4) | Skip checks to save tokens. A late fix costs more than an early check |
| Q20 | One gate runs all checks, and only a pass opens the review. A failure goes back to the task loop with the failed task numbers, also after a review fix (revision 7) | The review fix repairs the broken task. Two skills then repair tasks in different ways |

### Steps

| Step | Content                                                              | Done when                                                  |
| ---- | -------------------------------------------------------------------- | ---------------------------------------------------------- |
| 0    | This architecture                                                    | Approved                                                   |
| 1    | Criterion format                                                     | Done. The format is in `docs/criterion-format.md`          |
| 2    | Phases 1–4 produce the linked criteria, tasks and task checks  | The `check-criteria.sh` tests pass                         |
| 3    | `run-task-checks` replaces `plan-qa` and `execute-qa`                         | The moved driver tests pass, and no file names an old skill |
| 4    | Unattended `implement` and `review`, criteria protection             | The `chain.sh` tests pass                                  |
| 5    | #50, #51, then the two loops, `/build-feature`, report, version 8.0.0      | A run on a disposable example ends with a report           |

Each step has its own session and commits. Each session starts with a short plan that you confirm. Review the diff of a step before the next step starts.

## 2. Summary

The work has four interactive phases and two autonomous loops. The developer controls the four phases. One approval at the end of Phase 4 starts the loops.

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
 4 TASK CHECKS --> plan challenge --> developer approves
```

```
 AUTONOMOUS, by the controller agent

          task numbers: first all of them, later only the failed ones
                 |
                 v
 A TASK LOOP     implement --> run the checks of the task --> commit
                 ^                                              |
                 | failed task numbers                all tasks done
                 |                                              v
 B GATE          +---------------- fail ---------------- run ALL checks <---+
                                                                |           |
                                                              pass          |
                                                                v           |
 C REVIEW                         pull request against the requirements     |
                                                 |              |           |
                                               none         findings        |
                                                 v              v           |
                                              REPORT      D REVIEW FIX -----+
```

Loop 1 is A and B. Loop 2 is C, D and B. Section 7 has the input and output of each station.

### The four phases

| Phase | Question that it answers | Inherits from | Gives to the next phases |
| ----- | ------------------------ | ------------- | ------------------------ |
| 1. Requirements | What must be true, and why? | The developer | Requirement IDs and criteria (`R1`, `R1.1`) |
| 2. Architecture | Where does it go, and how is it built? | Requirements | Change Footprint, Verification Access, architecture criteria (`A1`) |
| 3. Tasks | What does the implementer change? | The purpose from requirements, and the structure from architecture | Task numbers (`T3`), each with criteria and a footprint slice |
| 4. Task checks | How does an independent agent prove that the task is correct? | The criteria from requirements, and the task number from tasks | Checks (`C3.1`), approved by the developer |

Each phase has one purpose. A phase does not repeat or change the content of another phase:

- Tasks guide the implementer. They touch the code.
- Task checks guide the verifier. They do not say how to build.

### Phase 4 is mandatory

`generate-task-checks` is a separate skill, so these rules prevent a skip:

1. `generate-tasks` ends with the exact command for Phase 4.
2. `/build-feature` refuses to start without an approved list that covers each task.
3. If REQ, ARCH or TASKS changes after approval, the approval is no longer valid. Run Phase 4 again for the changed parts.

Run Phase 4 in a new session. It then reads only the files, and an unclear task becomes visible before `implement`.

### The links are strict

```
 R1 ----> R1.1 ---------------+-------------> C3.1
  |                           |                ^
  +--> Change Footprint --> task T3 -----------+
```

1. Each requirement has 1 or more criteria.
2. Each criterion has 1 or more tasks, and 1 or more task checks.
3. Each task names the criteria that give its purpose, and the footprint slice that gives its structure. A task without both is not permitted.
4. Each task has 1 or more task checks, and a check for each criterion that it names.
5. Each check belongs to one task, and names only criteria of that task.
6. Each footprint row belongs to 1 or more tasks.

`check-criteria.sh` checks the links in both directions. `generate-tasks` runs it for the links of the tasks. `generate-task-checks` runs it for all links. A missing link stops the phase.

**When a link cannot be made,** go back to the phase that has the gap. Correct it there with the developer, and then correct the phases after it. Do not write a weak check to pass the check.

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

One row is one observable result. The tiers come from `plan-qa`.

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
| Negative row | Each `R` source has a row for what must not happen, or the REQ says why it has none |
| Input     | Each case has an `Input:` line with the exact data. Write `Input: none` if it has none |
| Stable ID | Do not reuse or renumber an ID after approval                                 |
| Coverage  | Each source has 1 or more rows. Each row has 1 or more cases in TASKS, and 1 or more task checks |

`docs/` does not ship with the skills. `docs/criterion-format.md` is the maintainer reference, and each template contains the rules that it needs.

**Architecture criteria.** Some tasks have no result that a user can see, such as a migration. ARCH then has a table with the heading `## Architecture Criteria` and the same columns. Its IDs are `A1`, `A2`, and its Source is the requirement that the row serves or protects. The task still has a purpose from a requirement, and the verifier has a result to judge.

The table is in REQ. With no REQ, it is in ARCH next to "Inferred Requirements". This covers the `for:` path. The bugfix path uses the REQ.

| Phase               | Adds                                                                                                        | Gate before the next phase                                  |
| ------------------- | ----------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| `plan-requirements` | The Criteria table. It replaces the "Acceptance Criterion" column                                           | No source without a row. No `judge` row without a pass rule. The cold read has no open question |
| `plan-architecture` | A "Verification Access" section: how to observe, test data, env names, approved risky steps, operator steps. The architecture criteria | Each criterion has a way to observe it |
| `generate-tasks` | The criteria and the footprint slice in each task. `_(verifies R1.1)_` and the input data on each scenario or checklist item | `check-criteria.sh` passes for the tasks. The developer agrees with the tasks |
| `generate-task-checks` | The task checks, grouped by task | `check-criteria.sh` passes, then the plan challenge, then the developer approves the list |

**Interview.** The questions of `plan-qa` Phase B move to the phase that can answer them.

| Question                                                     | Phase               |
| ------------------------------------------------------------ | ------------------- |
| "What would you do, in order, to convince yourself it works?" | `plan-requirements` |
| "Give one result that you would accept, and one that you would reject" | `plan-requirements` |
| "What must not happen?"                                      | `plan-requirements` |
| Traps, state setup, test accounts, operator steps            | `plan-architecture` |

**Cold read.** Before the REQ is final, a separate agent reads only the REQ. It does not see the conversation. For each criterion it writes one result that passes and one that fails. It also lists each question that it cannot answer. You compare its results with your intent. A difference shows an unclear criterion, and you correct the row. With no REQ, the cold read uses the ARCH.

**Task checks (Phase 4).** `generate-task-checks` reads REQ, ARCH and TASKS. It writes `specs/qa/QA-<N>-<slug>.md`, one group for each task. Each check has the criteria that it verifies, the input, the steps and the expected results. The steps are actions in product terms, because selectors do not exist yet. The format is in `docs/criterion-format.md`.

**Plan challenge.** A separate agent reads REQ, ARCH, TASKS and the task checks. For each case and each check it answers: "Which wrong code would pass this case?" It also looks for a result that a requirement states and no criterion row has. You resolve each answer in the walkthrough.

**Walkthrough and approval.** You go through the task checks with the agent, one group of checks at a time. You accept, change, add or remove checks. The agent then runs `check-criteria.sh` again. The run cannot start before you approve the list. This approval covers all four phases, and it is where you control what "done" means.

## 5. Protection of the criteria

`/build-feature` commits the approved artifacts as `chore(<N>): approve plan`. The script compares the current files with that commit.

| Frozen    | Can change                                          |
| --------- | --------------------------------------------------- |
| REQ, ARCH, task checks | —                                |
| TASKS     | `Status`, `Blocked`, `### Evidence`, `## Decisions` |

The script detects an edit and stops the run. It cannot prevent the edit, and it does not stop a deliberate false approval commit.

## 6. Chain control (steps 4 and 5)

`/build-feature <ARCH>` runs in the main agent. `chain.sh` derives the state from files and git, so a context compaction loses nothing.

| Command            | Effect                                                                  |
| ------------------ | ----------------------------------------------------------------------- |
| `chain.sh approve` | Checks for a clean tree and coverage, then commits the plan             |
| `chain.sh next`    | Prints the next station and its input, such as "A: T3, T5"              |
| `chain.sh check`   | Fails if criteria changed, a task has no passing result or no commit, a review started without a passed gate, or a report is missing |

The script does not force the agent to continue. It makes a skipped step visible.

**Preflight, while you are present:** clean tree, coverage, `.env.qa.<name>` names, app reachable. **The approval text grants by name:** subagents, one commit for each verified task and review fix, no push. The permission mode of the harness must not prompt during the run.

**Controller.** The main agent is the controller. It starts each implementer, verifier and review agent, and gives the results of one to the next. It does not write code, and it does not judge a result. `chain.sh` keeps its state.

The controller starts all subagents. No step needs a subagent to start a subagent. I did not check other harnesses (`?`).

## 7. The steps of the run

The run is a machine with four stations. Each station has one purpose, and its output is the input of the next one. The controller moves the work between them.

| Station       | Input                                              | Work                                        | Output                             | Next                    |
| ------------- | -------------------------------------------------- | ------------------------------------------- | ---------------------------------- | ----------------------- |
| A Task loop   | Task numbers. For a repair, also the failed checks and their evidence | `implement`, then `run-task-checks` for that task | One commit for each task that passes | B                |
| B Gate        | The committed work                                 | `run-task-checks` for all tasks             | Pass, or the failed task numbers   | Pass: C. Fail: A        |
| C Review      | The pull request change set and the requirements   | `review`                                    | Findings, or none                  | Findings: D. None: report |
| D Review fix  | Critical, High and Medium findings                 | Fixes the findings only                     | One commit                         | B, always               |

### Station A: task loop

1. The controller starts an implementer for the next task number, in the order of the dependencies.
2. The implementer builds it, runs the task's own tests, and hands over to the controller.
3. The controller starts a fresh verifier with the checks of this task only.
4. If a check fails, the controller gives the failed check and its evidence to an implementer. Then a fresh verifier runs all checks of the task again.
5. If all checks pass, the controller commits the task and starts the next one.

The first time, the input is all task numbers. After a failure at the gate, it is only the failed ones. The check ID gives the number: if `C3.1` fails, the input is T3.

For a repair, the implementer also gets the diff since the task passed, because the cause can be in another task or in a review fix. It must not undo that work to make the check pass.

### Station B: gate

A fresh verifier runs **all** checks. Only a full pass opens the review. The gate does not repair anything: it sends the failed task numbers to station A.

### Station C: review

`review` examines the change set that the pull request will have: the branch against the default branch. It compares it with the requirements, and uses the review angles that it has today. After a review fix, it examines the old findings and the new code of the fix. Low findings go into the report.

The run does not open the pull request. That step stays with the developer.

### Station D: review fix

An implementer fixes all findings of one review in one round, and the controller commits the fix. If this breaks a task, the gate finds it, and station A repairs the task. The review fix never repairs a task. A commit can thus have a failed check for a short time, but the review and the report never start from that state.

### Limits

| Limit                                      | Value | After that                                             |
| ------------------------------------------ | ----- | ------------------------------------------------------ |
| Fix rounds for one task in station A       | 2     | The task is `blocked`. The run stops with a report     |
| Times in a row that the gate sends work back | 2   | The run stops with a report. A pass starts a new count |
| Review fix rounds                          | 2     | Verdict `FAIL`. The report lists the findings          |

| Result             | Controller                                                              |
| ------------------ | ----------------------------------------------------------------------- |
| `UNKNOWN`          | Starts the verifier one more time. If it stays `UNKNOWN`, the run stops |
| `PENDING-OPERATOR` | Continues. The final verdict is `INCOMPLETE`                            |

### implement

Collaborative `/implement T<n>` does not change. Only autonomous runs change.

| Stop today                            | Change                                                |
| ------------------------------------- | ----------------------------------------------------- |
| A `ui` task waits for confirmation    | Status `done` after evidence. `run-task-checks` judges it      |
| Ambiguity, or an unlisted file        | Decide, record in `## Decisions`, continue            |
| The decision changes product behavior | Stop. A change to a criterion result is such a change |
| Verification fails                    | 2 focused attempts, then `blocked` (today: 1)         |
| Irreversible or H-risk step           | Continue only if ARCH lists it and you approved it    |
| Remote action                         | Never run it. Put it in the report                    |

### run-task-checks (replaces `plan-qa` and `execute-qa`)

It runs with no operator: in station A for one task, and in station B for all tasks. A fresh subagent gets the approved checks, the other artifacts and the diff command. It does not get the implementer's reasoning.

1. Read each check of the approved list. Do not add, remove, change or replace a check.
2. Bind the steps to selectors and commands. Write the binding in the results file, not in the list.
3. Run the checks with the current drivers, in one lane. Run only the tests that a check names.
4. Judge `judge` and `judge-visual` rows against the written pass rule only. Judge one row at a time.
   - Write the evidence before the verdict: the command and its output, or the screenshot path.
   - A row that does not meet its rule is `FAIL`. The judge cannot excuse it as minor.
   - If the evidence is not sufficient, or a check cannot run as written, the status is `UNKNOWN`. The run is then `INCOMPLETE`.
5. Break each tested behavior in a temporary worktree that has the current changes. Its test must fail.
6. Write `QA-RESULTS-<N>-<slug>.md`, with one result for each check and criterion. Add a section for each run, and do not overwrite an earlier one. `chain.sh check` fails if a result is missing.

An operator step gets the status `PENDING-OPERATOR`. The run is then `INCOMPLETE`, not `PASS`. The file names stay, so `archive-issue` still finds them.

An idea for a new check goes into the report as a suggestion. It does not change the verdict.

**With no specs (PR, branch, bug),** there is no approved list. The skill first writes the list with you, and you approve it. Then it runs the same steps.

### review

A new `auto` argument skips the triage question. It runs each review check, except when the diff makes its "When to skip" rule true. It starts only after the gate passes. `requirement-coverage` reads the verification results as evidence. `test-coverage` always runs. The report lists each skip with its reason. Each check gets one rule: read only.

### report files (#50, #51)

Each review report name gets a timestamp, so a second round does not overwrite the first. `review/save-report.sh` writes the report and prints its path. The script builds the name itself, so it does not wait for #48.

### fix

In station A, a failed check gets a test first, when a test can observe it. Both stations use the task modes.

In station D, each finding gets `fix`, `won't-fix` (with a reason) or `defer`. It also gets an entry in a "Resolution" section of the review report. A `won't-fix` on a Critical or High finding does not change the verdict to PASS.

### report

`specs/reviews/RUN-<N>-<slug>.md`, with the items that need you first: verdict, `UNKNOWN` rows, decisions to confirm, open findings, operator steps as exact commands, paths to screenshots and clips. No push. No pull request.

## 8. Change Footprint

Paths are under `dev-pipeline/skills/`, unless they start with another root folder. Step numbers show the order after Q1.

### New

| Path                                                               | Step |
| ------------------------------------------------------------------ | ---- |
| `docs/criterion-format.md`                                         | 1    |
| `generate-task-checks/{SKILL.md,artifact-template.md}`               | 2    |
| `generate-task-checks/check-criteria.sh`, `tests/check-criteria.test.sh`. `generate-tasks` uses the same script | 2    |
| `run-task-checks/SKILL.md`, `run-task-checks/artifact-template.md`                   | 3    |
| `build-feature/chain.sh`, `tests/chain.test.sh`                          | 4    |
| `build-feature/SKILL.md` | 5 |
| `review/save-report.sh`, `tests/save-report.test.sh` (#51) | 5 |

### Moved and deleted

| Path                                                                | Step |
| ------------------------------------------------------------------- | ---- |
| `execute-qa/{qa-browser.mjs,qa-clips.mjs,qa.test.mjs}` to `run-task-checks/` | 3    |
| Delete `plan-qa/` and `execute-qa/`                                 | 3    |

### Modified

| Path                                                                                                           | Change                                           | Step |
| -------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ | ---- |
| `plan-requirements/{SKILL.md,artifact-template.md}`                                                            | Criteria table, interview questions, cold read   | 2    |
| `plan-architecture/{SKILL.md,artifact-template.md}`                                                            | Verification Access, architecture criteria, criteria with no REQ | 2    |
| `generate-tasks/{SKILL.md,artifact-template.md}`                                                               | Phase 3 links, `Input:` line, gate, next command, `## Decisions` | 2    |
| `review/sub-skills/requirement-coverage.md`                                                                    | Read the Criteria table and `R1.1` tags          | 2    |
| `implement/{SKILL.md,modes/ui.md}`, `review/SKILL.md`, `plan-architecture/SKILL.md`, `generate-tasks/SKILL.md` | New skill names and driver path                  | 3    |
| `archive-issue/SKILL.md`, `README.md`, `dev-pipeline/README.md`, `CLAUDE.md`, `docs/skill-refactor-guide.md`   | New skill names and test path                    | 3    |
| `implement/{SKILL.md,task-procedure.md,modes/ui.md}`                                                           | Unattended rules, handover to the controller     | 4    |
| `review/SKILL.md`, `review/sub-skills/{_protocol.md,task-completion.md}`                                       | `auto`, read only, no `awaiting confirmation`    | 4    |
| `review/{SKILL.md,report-template.md}` | Resolution section, timestamped names (#50), script write (#51) | 5 |
| `archive-issue/SKILL.md`                                                                                       | `RUN-<N>-*.md` row                               | 5    |
| Each file that says "Phase N of 5"                                                                             | Six phases: 1–4 interactive, 5 implement, 6 review | 5    |
| Plugin and marketplace manifests, `CHANGELOG.md`                                                               | 8.0.0                                            | 5    |

## 9. Retro findings

| Finding or gate                             | Decision                                                                     |
| ------------------------------------------- | ---------------------------------------------------------------------------- |
| Gate 1, ID script                           | Keep, per result row. The plan challenge checks the meaning                  |
| Gate 2, `console.error`                     | `ui` cases assert `console-errors`. Test setup stays in the consumer project |
| Gate 3, `file:line` citations               | One rule in `plan-architecture`                                              |
| Gate 4, pending operator step               | `PENDING-OPERATOR`. Not High, and not hidden                                 |
| Weak `THEN`, missing input, unclear element | Criterion rows, input data, plan challenge                                   |
| Skipped subagents and commits               | The approval grants both. `chain.sh check` detects a skip                    |
| Visual baselines need a push                | The agent cannot push. It goes into the report as an operator step           |
| Self-chosen mutation checks                 | `run-task-checks` chooses them                                                        |
| Duplication                                 | The `review` code quality check, then the fix loop. No new pass              |
| 23 tasks in one PR                          | Not solved here                                                              |

## 10. Areas of Impact and risks

| Area                               | Risk | Why                                      | Mitigation                                                       |
| ---------------------------------- | ---- | ---------------------------------------- | ---------------------------------------------------------------- |
| Users of `/plan-qa`, `/execute-qa` | H    | The commands are removed                 | Major version, changelog, old QA plans stay readable by `run-task-checks` |
| Old REQ and TASKS files            | M    | They have no Criteria table              | Manual skills still accept them. `/build-feature` refuses them         |
| Unattended commits                 | M    | No person sees each one                  | One commit for each task and fix, no push                        |
| Cost and time of a run             | M    | A verifier for each task, and two loops  | Accepted (Q19). Report the number of rounds and subagents        |
| One large pull request | M | Late review finds errors late | Review each step before the next |
| Long-lived branch | L | `master` moves during the work | Merge `master` at the start of each step |

| Failure                              | Response                                         |
| ------------------------------------ | ------------------------------------------------ |
| The session stops in the middle      | `/build-feature` again. `chain.sh next` finds the step |
| The app or env fails during `run-task-checks` | Status `INCOMPLETE` with the reason. Never PASS  |
| A review check returns nothing       | Retry one time, then `INCOMPLETE` (current rule) |
| The agent edits a criterion or a check | `chain.sh check` stops the run                   |
| A limit in section 7 is reached      | Stop. The report lists the open problems. The verdict is never PASS |

## 11. Out of scope

- Push, pull request creation and every remote action by `/build-feature`.
- The #44 items in the "keeps" column of section 3.
- Parallel tasks.
- A limit on plan size.
- A lessons file that turns each escaped defect into a permanent check. Make it a separate issue after some `/build-feature` runs give real lessons.

## 12. Revision 2: ideas from Anthropic (2026-12-23)

"Read" means that the source page was read. "Second-hand" means a summary only.

| Idea                                                              | Source                 | Use here                                 |
| ----------------------------------------------------------------- | ---------------------- | ---------------------------------------- |
| Two experts must reach the same verdict on a good task            | [Evals][e], read       | Cold read                                |
| Test where a behavior must occur, and where it must not           | [Evals][e], read       | Negative row                             |
| One judge for each dimension, with "Unknown" as a permitted answer | [Evals][e], read      | One property for each row, `UNKNOWN`     |
| An evaluator finds a real problem, then excuses it                | [Harness][h], read     | The judge cannot excuse a failed row     |
| Examples with scores calibrate an evaluator                       | [Harness][h], read     | `Pass if` and `Fail if` with examples    |
| Ask for evidence, not a statement of success                      | [Best practices][b], read | Evidence before the verdict           |
| Claude interviews the user until it can write the spec            | [Best practices][b], read | Interview questions                   |
| The bottleneck moves to the steps before and after the build      | [Playbook][p], read    | Task check walkthrough, report order |
| Each incident becomes a permanent check                           | [Playbook][p], second-hand | Out of scope for 8.0.0               |

| Idea not used                                              | Reason                                                                  |
| ---------------------------------------------------------- | ----------------------------------------------------------------------- |
| Generator and evaluator agree on "done" before each sprint | Decision 2: the implementer does not set criteria                       |
| Criteria in JSON, because a model changes JSON less often  | You must read the table. `chain.sh check` detects an edit               |
| 3 fix rounds (second-hand)                                 | You decided on 2                                                        |
| A Stop hook that enforces the chain                        | It works only in Claude Code. Examine it again if a run skips steps     |

[e]: https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents
[h]: https://www.anthropic.com/engineering/harness-design-long-running-apps
[b]: https://code.claude.com/docs/en/best-practices
[p]: https://claude.com/resources/articles/the-ai-native-sdlc-playbook
