# Architecture: unattended implementation, with criteria decided in the planning phases

> **Date:** 2026-12-31
> **Issue:** #57
> **Revision:** 10
> **Requirements source:** issue #57 and `specs/context/57.md`
> **Type:** feature
> **Status:** draft for the developer's review. The developer approved the 16 part decisions (Q168 to Q183) on 2026-12-31. The design decisions Q184 to Q197 in section 10 are from the agent, and wait for the developer. No skill has changed.

This document states the design that the next steps build. The skills on this branch still follow revision 9. Its text is in git: `git show f1c2d18:specs/architecture/ARCH-57-unattended-implementation-criteria.md`. Where `docs/criterion-format.md` or a skill differs from this document, this document is correct, and step 1 to step 6 (section 8) remove the difference.

`specs/context/57.md` has the evidence: two trial runs, and one run on real work.

## 1. Summary

The rule is: **decide early, prove by risk, run the full gate at the end.**

- The developer reads and decides the requirements and the architecture. An independent agent challenges these two files before a task exists.
- The agents write the tasks and the task checks. The developer sees only the decisions that are open, and approves one time.
- The run proves the work with checks whose number follows the risk. It repeats a check only when a change can affect it.

| Revision 9 | Revision 10 |
| ---------- | ----------- |
| The plan challenge is after the task checks | It is directly after the architecture |
| The developer goes through each check | The developer goes through a decision page |
| Each criterion has a task check | The risk of the task decides if a criterion has a task check or a committed test |
| A criterion is written up to 5 times | It is written one time, and then cited by ID |
| Each gate runs each row | The first gate and the last gate run each row. A gate between them runs the affected rows |
| A failed test always causes a repair | An unstable test that the branch did not cause goes into the report |
| A Medium finding always causes a gate and a review | Only a product defect or a broken test does |
| The run can only end | The run can also pause, and take a small plan amendment |

```
 PLANNING, with the developer

 1 REQUIREMENTS --> 2 ARCHITECTURE --> 3 PLAN CHALLENGE --> developer decides
                                                                  |
 +----------------------------------------------------------------+
 v
 4 TASKS --> 5 TASK CHECKS + audit + preflight --> ONE APPROVAL (plan hash)
```

```
 THE RUN, by the controller agent and chain.sh

 A TASKS ------> B FIRST GATE ------> C REVIEW ------> B LAST GATE ----> REPORT
 one agent       full: bind and       all changes      full, on HEAD
 for each        run each row            |    ^
 task                 |                  |    |
                    fail              blocking|
                      v               finding | pass
                 A REPAIR                |    |
                      |                  v    |
                      |               D FIX   |
                      |                  |    |
                      +--> B PARTIAL <---+    |
                           GATE --------------+
```

A last gate that fails also goes to A REPAIR. If the first gate passes, and the review changes no product code, the first gate is also the last gate.

### Terms

| Term | Meaning |
| ---- | ------- |
| Criterion | One observable result of a requirement (`R1.1`), an edge case (`E1.1`) or the architecture (`AC1`) |
| Task check | How an independent agent proves criteria of one task (`C3.1`). "Check" with no other word is a task check |
| Row | One check with one criterion, such as `C3.1 / R1.1`. It has one binding, and one result in each gate that runs it |
| Binding | The exact commands and assertions that prove one row |
| Review check | One of the checks that `review` dispatches. It is not a task check |
| Plan files | REQ, ARCH, TASKS and the QA file. The plan hash covers them |
| Record files | TASKS, the results, the bindings, the state record and the reports. `chain.sh record` commits them |
| Test file | A file that matches the `Tests` patterns of "Verification Access" |
| Product file | Each other file, except a docs file, a plan file and a record file |
| Full gate | The build, the suite and each row, on `HEAD` |
| Partial gate | The build and the affected rows, on `HEAD` |

## 2. The phases

| Phase | Skill | Question | Gate before the next phase |
| ----- | ----- | -------- | -------------------------- |
| 1. Requirements | `plan-requirements` | What must be true, and why? | The cold read has no open question. Each assumption is in the table |
| 2. Architecture | `plan-architecture` | Where does it go, and how do we observe it? | Each area has a risk level. "Verification Access" is complete |
| 3. Plan challenge | `challenge-plan` | What is wrong or absent in these two files? | Each gap has a resolution. The developer confirms the two files |
| 4. Tasks | `generate-tasks` | What does each implementer change? | `check-criteria.sh --tasks-only` passes |
| 5. Task checks | `generate-task-checks` | How does an independent agent prove it? | The audit and the preflight are done, `check-criteria.sh` passes, and the developer approves |
| 6. Implement | `implement` | — | In a run: station A |
| 7. Review | `review` | — | In a run: station C |

`challenge-plan` moves from Phase 5 to Phase 3. The approval, the plan hash and the decision page move to `generate-task-checks`.

**The short paths** (a bugfix, or `for: <brief>`) have no Phase 2. `generate-tasks` writes the lightweight ARCH, with its risk levels and "Verification Access", and stops. It gives `/challenge-plan` as the next command. After the challenge, `generate-tasks from: <ARCH>` writes the tasks. The order is thus the same on each path.

### Phase 1: requirements

1. Read the issue, the linked documents and the related behavior first.
2. Ask only what these sources do not answer. Give a recommendation with each question.
3. Do not ask a fixed set of questions for each requirement. The rules "Maximum detail" and "three questions for each requirement" are removed.
4. Write a negative row when something must not happen. A requirement with no such result needs no row and no `No negative row:` line.
5. When the person who must decide is not available, write an assumption, and continue.

```markdown
## Assumptions

| # | Assumption | Who confirms | Cost to change later (L/M/H) | Status |
| - | ---------- | ------------ | ---------------------------- | ------ |
```

The report of the run and the pull request list each assumption that is still open, with the highest cost first.

The cold read stays: a separate agent reads only the REQ, and lists what it cannot answer.

### Phase 2: architecture

The interview follows the same rule: read the code first, then ask. Each statement about existing code cites `file:line`.

**Risk levels.** The "Areas of Impact" table already has a risk column. It gets a fixed rule, and the developer confirms the levels.

| Level | The area has one or more of these facts |
| ----- | --------------------------------------- |
| High | It changes stored data, a migration, permissions, authentication, money or a legal text. It changes a contract that another system or team uses. A step cannot be reversed |
| Medium | It changes what a user sees or does. It changes code that a feature outside this plan uses. It has few or no tests today |
| Low | None of these, and committed tests can prove the result |

**Out of scope.** The Change Footprint is the scope of the run. The ARCH also names each area that the developer wants unchanged.

**Verification Access** keeps its parts (Start, Suite, Observe, Data, Reset, Environment, Approved risky steps, Repositories). It gets these changes:

| Part | Change |
| ---- | ------ |
| Suite | Also names each CI check that can run locally, such as lint, types and static analysis. It lists the CI checks that cannot run locally, for the report |
| Tests | New: the path patterns of the test files |
| Data | Says who makes each item, and when. The developer can then prepare it during the planning |
| Operator steps | A list for the report. A check never depends on one |

### Phase 3: plan challenge

A new agent, with no conversation context, reads the REQ, the ARCH and the code that they name. This includes the source of another repository or service that the ARCH cites, when it is available. It asks:

| # | Question |
| - | -------- |
| 1 | Which statement about the existing code, data or another system is false? Read the source, and cite `file:line` |
| 2 | Which rule gives a wrong result for real data? Use sample data when the project has some |
| 3 | Which result does a requirement state that no criterion has? |
| 4 | Which rule applies in more than one place (page, component, route), and which place has no criterion? |
| 5 | Which two criteria cannot be true together? |
| 6 | Which edge case cannot occur? |
| 7 | Where does each requirement put its result, and can "Verification Access" observe it there? |
| 8 | Which risk level or footprint row is wrong or absent? |

The agent writes the challenge log in the ARCH. It writes a row only for a gap. One line names each source that it examined and that has no gap.

```markdown
## Challenge log

Examined, no gap: R1, R3, R4, N1

| # | Source | Gap | Evidence | Resolution |
| - | ------ | --- | -------- | ---------- |
```

The resolution is `corrected <ID>`, `removed <ID>`, `assumption <n>` or `accepted: <reason>`. The agent corrects a gap that has one correct answer, and shows the change. The developer decides each other gap. Only the developer can accept a risk.

### Phase 4: tasks

TASKS does not repeat the ARCH or the REQ. A task has these parts and no others:

```markdown
## Task T3: [title]

> **Status:** not started
> **Depends on:** T1
> **Risk:** M
> **Verification:** [tdd | test-after | ui | checklist]
> **Satisfies:** R1.1, R1.2, AC1
> **Footprint slice:** [the exact paths of the ARCH rows that this task owns]
> **Also touches:** [a path that another task owns, with the owner. Omit when none]

[Goal: 1 or 2 sentences. A note only for what the ARCH does not say.]
```

- The risk of a task is the highest level of the areas that it changes.
- The test scenarios (`T3.1`) are removed. The implementer reads the criteria and designs the tests. When a result needs an exact input, the criterion states that input.
- The implementer does not read the task checks. It gets a failed row with its evidence in a repair.
- `### Evidence` stays for manual `/implement`. A run saves no screenshot in `specs/`.
- `## Decisions` stays at the end of the file.

### Phase 5: task checks

**The number follows the risk.** Each criterion has one proof: a task check, or a committed test.

| Risk of the task | Task checks | Committed tests |
| ---------------- | ----------- | --------------- |
| High | Each criterion | Also, where a test can observe the result |
| Medium | One check of the full user path for each requirement. Each negative criterion. Each `judge` and `judge-visual` criterion | Each other criterion |
| Low | Only `judge` and `judge-visual` criteria | Each other criterion |

A project with no test suite has no Low area: a criterion that a test cannot prove needs a task check.

The QA file lists the second group in one line for each task: `Proved by tests: R1.2, R1.4`. The `requirement-coverage` review check finds the committed test of each ID in that line. An absent test is a High finding.

**A check cites the criterion, and does not copy it.** An `Expected` line has the criterion ID. It adds text only for the exact value that this input gives.

```markdown
### C3.1: [what this check proves]

- Verifies: R1.1, R1.2
- Input: [exact data]
- Steps:
  1. [an action in product terms]
- Expected:
  - R1.1
  - R1.2: with this input, [the exact value]
```

**The check audit, before the approval.** A new agent reads the REQ, the ARCH, TASKS and the QA file. It asks:

1. Which wrong code would pass this check?
2. If each check of a requirement passes, how can the requirement still be false?
3. Which check runs the full path, from the user action to the final result?
4. Which place, kind of input or sequence of actions has no proof?
5. Is a criterion in "Proved by tests" too difficult for a test to observe?

The author of the checks corrects each weak check one time. A second audit does not run. A weakness that stays goes on the decision page.

**The preflight runs before the approval,** while the developer is present:

- the credentials file, the test data, the app start, the browser driver and the permission mode;
- the shell hooks of the machine, with one example of each command type that the run needs;
- **the baseline:** the build and the full suite on the current commit, before any change. The result is saved with its commit in `.qa-evidence/baseline.json`. A failed build stops here.

`chain.sh approve` copies the baseline into the state record. It refuses a baseline when a product file changed after its commit. For manual work with `/implement`, the preflight is not necessary.

**The decision page.** The developer does not go through the files. The skill shows one page:

1. Each open assumption with a Medium or High cost.
2. Each risk that is accepted or that needs a decision, and each weak check that stays.
3. Each approved risky step, and each operator step.
4. The risk level and the number of checks of each task.
5. The areas that stay unchanged.
6. The tests that already fail.

The one question is: "Do you approve this plan as the definition of done?" After a clear yes, the skill writes the `Approved` row with the plan hash.

### check-criteria.sh

One copy, in `generate-task-checks/`. The other skills call `{base_directory}/../generate-task-checks/check-criteria.sh`. If the file is absent, the skill stops and names the skill to install. `chain.sh` uses the same path.

| Rule | Change |
| ---- | ------ |
| Each criterion has a case and a check | Each criterion has one proof: a check or a `Proved by tests` line of its task |
| A case with no ID, tag or input | Removed, with the cases |
| `Expected` has the same text as the criterion | Removed. The line needs a valid ID |
| Each `R` source has a negative row or a `No negative row:` line | Removed |
| Each `R` and `N` source has a row in the challenge log | It is in a row, or in the line `Examined, no gap:` |
| New | A High task has a check for each criterion. A `judge` or `judge-visual` criterion has a check. The risk of a task agrees with the areas |

The other link rules stay.

## 3. The run

`/build-feature <ARCH>` runs in the main agent, in Claude Code only. `chain.sh` keeps the state and decides each next station. The controller writes no code and judges no result.

| Station | Work | Output |
| ------- | ---- | ------ |
| A Tasks | One new implementer for each task: build, tests, full suite, commit | One commit |
| B Gate | Full or partial (below) | Pass, or the failed rows |
| C Review | `review auto` on the changes since the last review | Findings, each with an effect |
| D Fix | One implementer fixes the findings of one review | One commit |

### Transitions

`chain.sh next` implements this table. The first row that matches applies.

| From | Event | Next | Counter |
| ---- | ----- | ---- | ------- |
| Approval | `approve` passes | A, with all tasks | All 0 |
| A | A task is left | A, next task | — |
| A | A task is `blocked` | Paused, plan | — |
| A | The first pass is complete | B, full | — |
| A | A repair is committed | B, partial | — |
| B | A row is `UNKNOWN`, environment | One more try of these rows. Then: paused, environment | — |
| B | A row is `UNKNOWN`, plan | Paused, plan | — |
| B | The gate fails for the third time in a row | Report, `FAIL` | — |
| B | A row fails, or the build or the suite fails | A, repair | Gate failures +1 |
| B | Pass, and a product file changed since the last review, or no review ran | C | Gate failures 0 |
| B | Pass, no unreviewed change, and no full gate is valid for `HEAD` | B, full | Gate failures 0 |
| B | Pass, no unreviewed change, and a full gate is valid for `HEAD` | Report, `PASS` | — |
| C | A blocking finding is open, and D ran fewer than 2 times | D | — |
| C | A blocking finding is open, and D ran 2 times | Report, `FAIL` | — |
| C | A required check gave no usable report after one retry | Report, `INCOMPLETE` | — |
| C | Only test findings are open, and no test-only round ran | D, tests only | — |
| C | Nothing to fix | B, full, or the report when a full gate is valid for `HEAD` | — |
| D | No file changed, and a blocking finding is still open | Report, `FAIL` | — |
| D | A product file changed | B, partial | Fix rounds +1 |
| D | Only test files or docs changed, and the suite passed | As "C, nothing to fix" | — |
| Each station | An agent changed a plan file or a frozen binding | Report, `FAIL` | — |
| Paused | The developer continues | The station that paused | — |
| Paused | The developer amends the plan | See "Amendment" | — |
| Paused | The developer ends the run | Report, `INCOMPLETE` | — |

**When a full gate is valid.** Its commit is `HEAD`, or only test files, docs and record files changed after it, and the suite passed on the last change. `PASS` always needs a valid full gate. A partial gate never gives a verdict.

### Station B: the gates

| | First gate | Partial gate | Last gate |
| - | ---------- | ------------ | --------- |
| When | After the first pass of A | After a repair or a product fix | Before the report, if no full gate is valid |
| Build | Yes | Yes | Yes |
| Suite | Yes | Only if it failed in the last gate | Yes |
| Rows | All. Bind each one first | The affected rows | All |

**Affected rows.** `chain.sh` calculates them from the changed files since the last gate:

1. each row that did not pass, and each other row of the same task;
2. each row of a task that owns a changed file, or that names it in `Also touches`;
3. each row with no result, after an amendment.

A changed file that no task owns adds no row. The report lists it. A change can also affect a task that is not in this list, such as a second user of a shared style file. The last gate finds that. This is the accepted risk of Q175 and Q178.

A verifier binds and runs the checks of one task group. One verifier works at a time. A binding is frozen after its first run, and has the same `Rebound:` rule as in revision 9.

**There is no audit of the bindings.** The audit is in Phase 5. The binding template keeps the rules that the audits used most: each visible property needs a visibility assertion, and a photo or an icon needs an assertion that it loaded.

### A failed suite

The verifier follows these steps before it writes `FAIL`:

| Step | Result | Status |
| ---- | ------ | ------ |
| 1. Compare with the baseline | The test failed there too | Known. Report it |
| 2. Run the failed test file alone | It fails again | `FAIL`, with a repair |
| 3. Run the full suite one more time | The same test fails again | `FAIL`, with a repair |
| | The test passes | Unstable. Report it |

A test that this branch added or changed is never "known" or "unstable": it gets a repair. The suite row is `PASS` with the list of the unstable tests. The report gives each test, its failure text and the number of failures. No agent repairs an unstable test in the run. A branch can cause an unstable test through load or shared state, so the report calls the cause "not confirmed".

### Judges

1. The verifier saves the evidence, and writes its SHA-256 and the SHA-256 of the reference in the row.
2. If the two values, and the pass rule, are the same as in an earlier `PASS` of this run, the row is `PASS, same evidence as <attempt>`. No judge starts.
3. If not, one new judge starts. It gets the pass rule, the path of the evidence, the path of the reference and the path of its own output file. It does not get the results file.
4. `chain.sh record` copies the status and the `Seen:` sentence from the output file into the row.

### Station C: review

The 17 review checks and their skip rules stay. Each finding gets a second field, `Effect`:

| Effect | Meaning | Critical or High | Medium |
| ------ | ------- | ---------------- | ------ |
| `product` | A user, another system or the data gets a wrong result | Blocks | Blocks |
| `broken-test` | A test fails, or it passes with wrong code | Blocks | Blocks |
| `test` | A test is absent | Blocks | Fixed in station D. It causes no gate and no review |
| `code` | Structure, types, names, comments or docs | Blocks | Fixed only when station D already runs for a blocking finding. If not, the report lists it |

Low and Manual findings go into the report. The second review examines the open findings and the changes since the first one.

### Station D: scope

Station D can change only these files: a footprint path, a file that this branch already changed, and a new test file. `chain.sh record end` compares the commit with this list, and refuses another file.

A finding that needs a different file gets the resolution `needs you`. A Medium finding with this resolution does not block: it is in the first part of the report. A Critical or High finding stays open, and the verdict is `FAIL`.

The same rule applies to a suite repair. A task repair in station A can change a file of another task, as in revision 9. It cannot change a file outside the footprint: that is `blocked`.

### Pause

`chain.sh pause <ARCH> <environment | plan | developer> "<reason>"` sets the run to `paused`.

- The Stop hook permits a stop while the run is paused. The deny rules and the push block stay.
- The state, the counters and the results stay. `/build-feature <ARCH>` continues the run.
- `chain.sh` itself sets `environment` and `plan`. The controller uses `developer` only when the developer asks for a break. The script cannot prove this, so the report lists each pause with its reason.

### Amendment

An amendment changes the plan inside an open run, with the developer present.

1. `chain.sh amend <ARCH> start`: the run must be paused. The script removes the deny rules of the plan files.
2. The agent makes the change that the developer asked for.
3. A new agent audits each check that is new or changed, with the questions of Phase 5. A removal needs no audit.
4. The developer approves the difference.
5. `chain.sh amend <ARCH> end`: the script runs `check-criteria.sh`, writes the new hash, commits the plan, removes the bindings and the results of the changed checks, and adds the deny rules again.

The run ID and the counters stay. A task whose criteria did not change stays `done`: only its changed rows run again. A task with a changed criterion also stays `done`, because the current code can already be correct. The gate decides.

An amendment can change or remove a criterion, a check or a setup state. It can add a check. It cannot add a requirement, a task or a footprint path: the script refuses these, and the developer ends the run and plans again.

**Before a run starts,** a changed plan file needs only a new approval in Phase 5, with an audit of the changed checks. The plan challenge runs again only for a requirement that is new or changed.

### Enforcement

| Rule | Mechanism | Change |
| ---- | --------- | ------ |
| No edit of a plan file | Deny rules, and the plan hash | The hash check also covers the frozen bindings |
| No push, no pull request | `hook-push` | None |
| No stop before the verdict | `hook-stop` | It also permits a stop while the run is paused |
| Wait for a subagent | `hook-stop` reads `background_tasks` | An implementer must not end its turn while its own background command runs. It runs a long command in the foreground, or waits for it. The hook then always sees the subagent `?` |

`?`: not tested. In the real run, the hook did not see an implementer that waited for its own background command. The list that the hook got at that time is not recorded. Step 4 tests this first.

### State record

The fields of revision 9 stay, with these changes:

- New: `paused` with its reason, the baseline failures, the last full gate commit, the hash of each binding, and the hash of each judged evidence.
- Removed: the `operator` station, and the command `chain.sh check`. Each command that changes the state checks the plan files itself.
- `record start` writes the state file and does not commit. `record end` makes one commit for the attempt. A resume reads the file in the working tree.

### Verdict

| Condition, the first match | Verdict |
| -------------------------- | ------- |
| A limit is reached, a frozen file changed, or a blocking finding is open | `FAIL` |
| A required review check gave no report, or the developer ended a paused run | `INCOMPLETE` |
| A full gate is valid for `HEAD`, and no blocking finding is open | `PASS` |

An operator row does not change the verdict. The report gives `PASS`, and below it "Do these before the merge", with the operator steps. The report says "Not ready to merge" for each verdict except `PASS`.

### Report

The parts that need the developer are first:

1. The verdict, and the list "Do these before the merge": operator steps, `needs you` findings, manual checks, and CI checks that did not run locally.
2. Open assumptions.
3. Decisions of the agents that change what a user sees, then the other decisions.
4. **Problems outside the plan:** the problem, its evidence, and if it is older than the branch (yes, no, not confirmed). Each agent reports them in a reply line `outside the plan:`.
5. Findings that are not fixed.
6. Unstable tests, changed tests, files that no task owns, and accepted risks.
7. Judged rows, with the paths of the screenshots and clips.
8. The numbers: gates by type, time for each station, subagents, pauses and amendments.
9. The limits of the run.

## 4. Protection of the plan

| Frozen | Can change |
| ------ | ---------- |
| REQ, ARCH, the QA file | Only through an amendment |
| TASKS | `Status`, `Blocked`, `### Evidence`, `## Decisions` |
| A frozen binding | Only the verifier, one time, with a reason |
| Tests that existed at the approval | A change is permitted, and the report lists it. The `test-coverage` review check reads each one |

## 5. What stays from revision 9

These parts do not change. The skills already have them.

- One new implementer for each task, and the four forms of the `unattended` setting: task, repair, suite repair and review fix.
- The tiers `assert`, `judge` and `judge-visual`, and the pass rules with `Pass if` and `Fail if`.
- The strict links: a criterion has a task, a footprint path has one owner, and the dependencies have no cycle.
- The rules of `run-task-checks` for the environment, secrets, production data, evidence folders, case markers, logs and one lane.
- The QA plan mode, for work with no specs.
- The timestamped review reports and `save-report.sh` (#50, #51).
- No push, no pull request and no other remote action in a run.
- One repository for each run. The design for a second repository is in revision 9, section 6.
- Old plans: `/build-feature` refuses a plan of revision 9. The manual skills accept it.

## 6. The new rules on the real run

This is a calculation from the records of the run on real work, not a measurement.

| Item | What occurred | With revision 10 |
| ---- | ------------- | ---------------- |
| A wrong rule in the requirements | Found because the developer asked for an extra check after Phase 2 | Question 1 of the plan challenge looks for it |
| A dependency that was not installed, and a broken build command | Found by the first implementer, during the run | The baseline finds the two before the approval |
| Gates | 7 full gates | 2 full and 2 partial, if no other failure occurs |
| Suite failures | 4 of 7 gates, each with different tests | Each test follows the steps of "A failed suite" |
| Later judged screenshots | 34 of 40 had the same hash as an image that had already passed | Those 34 need no judge |
| A review fix that changed a shared file outside the plan | Committed | `record end` refuses it. The finding is `needs you` |
| A plan correction of one character | The run ended as `FAIL`, and a second run started | One amendment |
| Two breaks | The developer removed the enforcement each time | Two pauses |

## 7. Risks

| Risk | Answer |
| ---- | ------ |
| A regression shows only at the last gate | Accepted (Q175, Q178). The last gate still prevents a `PASS` |
| A Low criterion has no independent proof | The `requirement-coverage` review check finds its test, and `test-coverage` reads it |
| The model gives a risk level that is too low | The rule has facts, the plan challenge examines the level (question 8), and the developer sees it on the decision page |
| A weak binding stays unseen | Accepted. The binding rules cover the common faults. In the real run, an audit named a gap that an automatic review later reported as a defect, and nobody used that line. The defect is not reproduced |
| The branch causes a test that looks unstable | The report lists it, and CI runs it again |
| The developer approves a plan that the developer did not read in full | Intended. The developer reads the REQ and the ARCH, and the decision page for the rest |
| The levels and the limits are first values | Compare them after 2 or more runs in different projects (Q166) |

## 8. Steps

Each step has its own session and commits, on this branch. The developer reviews a step before the next one starts. Each step keeps the tests green.

| Step | Content | Main files | Done when |
| ---- | ------- | ---------- | --------- |
| 1 | The format, and one copy of the script | `docs/criterion-format.md`, `generate-task-checks/check-criteria.sh`, `tests/check-criteria.test.sh` | The tests cover each changed rule. The three other copies are deleted |
| 2 | Phases 1 to 3 | `plan-requirements/`, `plan-architecture/`, `challenge-plan/` | A disposable example gives a REQ and an ARCH with a challenge log |
| 3 | Phases 4 and 5 | `generate-tasks/`, `generate-task-checks/` | The example gets an approved plan, with the decision page and the preflight |
| 4 | The state machine | `build-feature/`, `tests/chain.test.sh` | One test for each row of "Transitions", and tests for pause, amendment, scope, affected rows and a waiting implementer |
| 5 | The gate | `run-task-checks/` | The unstable test steps and the judge files work in the example |
| 6 | Implement and review | `implement/`, `review/` | Each finding has an effect, and station D follows the scope |
| 7 | Phase numbers, READMEs, `CLAUDE.md`, `CHANGELOG.md` (the 8.0.0 entry), manifests | The files that name a phase or a removed part | All suites in `CLAUDE.md` pass |
| 8 | One run on real work | — | The numbers of section 9 are recorded |

A delete of a file needs the developer's approval in its step. `ARCH-57-overview.svg` and `ARCH-57-flow.svg` show revision 9. This document does not use them. Delete them in step 7.

## 9. What to measure in the next run

| Measure | Real run, revision 9 | Target |
| ------- | -------------------- | ------ |
| Active minutes for each task | 57 | Less than 35 |
| Rows that ran again after a `PASS` | 1,262 of 1,491 | Less than one full repeat |
| Gates with no product defect after the first review | 3 | 1 |
| Judges | 52 | Less than 20 |
| Problems that a person or a tool found after the run | 2 from an automatic review, and 1 failed static analysis rule with no effect at run time. No human review yet | Record each one, with the part that missed it |
| Plan files, lines | 2,857 | Less than 1,500 |

The targets are judgments of the agent. They are not proven to be possible.

## 10. Decisions

**Approved by the developer on 2026-12-31:**

| Q | Part | Decision |
| - | ---- | -------- |
| Q168 | Interviews | Change: code first, ask only what is missing, list the assumptions |
| Q169 | Criteria table | Change: write each criterion one time |
| Q170 | Phase 3, tasks | Change: a short task list |
| Q171 | Phase 4, task checks | Change: the number follows the risk |
| Q172 | Plan challenge | Change: directly after Phase 2 |
| Q173 | `check-criteria.sh` | Change: one copy |
| Q174 | One implementer for each task | Keep |
| Q175 | Bindings and replay | Change: no replay of rows that are not affected |
| Q176 | Audit | Change: audit the checks before the approval |
| Q177 | Judges | Change: one file for each judge, and a new judge only for a changed image |
| Q178 | Gate | Change: affected checks after a fix, one full gate at the end, unstable tests go into the report |
| Q179 | Review | Change: only a product defect or a broken test causes a new gate, and fixes stay in scope |
| Q180 | `chain.sh` | Change: less state, a pause and a small amendment |
| Q181 | Push block and Stop hook | Keep, with one correction |
| Q182 | Operator station | Remove: a list in the report |
| Q183 | Report | Keep, with a part for problems outside the plan |

**Decided by the agent to complete the design. The developer has not confirmed these:**

| Q | Decision | Reason | Other choice |
| - | -------- | ------ | ------------ |
| Q184 | The approval and the plan hash move to `generate-task-checks` | It is now the last planning phase | A separate approval skill |
| Q185 | The risk rule of Phase 2, and the number of checks for each level | Q171 needs a rule that a script can check | The model proposes a number for each task |
| Q186 | TASKS has no test scenarios. The implementer does not read the task checks | The scenarios repeat the criteria. The checks stay independent | Keep the scenarios for High tasks |
| Q187 | The audit of the bindings is removed | Q176 moves the audit. Two audits add time | Keep it for High tasks |
| Q188 | "Affected" is the failed task and the owners of the changed files, without the tasks that depend on them | With the dependent tasks, one shared file selects most of the plan | Include the dependent tasks |
| Q189 | The baseline runs in the preflight, and a failed test gets three steps | It separates an old failure, a real failure and an unstable test | Run the suite in a second checkout of the base |
| Q190 | A judged row with the same hashes gets no judge | 34 of 40 images were the same in the real run | Judge only in the last gate |
| Q191 | The field `Effect`, and its table | `chain.sh` needs a value that it can read | Use only the severity |
| Q192 | The scope of station D is the footprint and the files that the branch changed | A script can check it | A list of protected paths |
| Q193 | A `blocked` task and an `UNKNOWN`, plan row pause the run. Before, they ended it | An amendment can then correct the plan | Keep `FAIL` and `INCOMPLETE` |
| Q194 | An open operator step does not prevent `PASS` | Q182 removes the station | A verdict `PASS, with steps` |
| Q195 | The one copy of the script is in `generate-task-checks/` | The four skills are used together | A shared folder |
| Q196 | The preflight runs before the approval | The developer is present, and can prepare the data early | Keep it in `/build-feature` |
| Q197 | One record commit for each attempt | The real run had about two for each attempt, at about 13 seconds each | No change |

`/build-feature` repeats the fast parts of the preflight at its start, because time can pass after the approval: the clean tree, the plan hash, the credentials file, the app start and the enforcement.
