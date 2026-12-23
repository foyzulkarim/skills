# Architecture Review — ARCH-57: unattended implementation criteria

> **Date:** 2026-12-23
> **Branch:** `feat/57/unattended-implementation-criteria`
> **Target:** `specs/architecture/ARCH-57-unattended-implementation-criteria.md`
> **Reviewer:** omp
> **Mode:** read-only paper review, before step 2

## 1. Verdict

**Ready after fixes.** The core is sound: four interactive phases, one approval, strict links, and stations A–D. But the verifier chooses the real binding after the code exists (F1), cases are not linked to checks (F2), and assert checks are not tied to the criterion text (F3). Fix those and the state table before step 2; otherwise wrong code can pass or correct code can dead-end.

---

## 2. Findings

`ARCH` means `specs/architecture/ARCH-57-unattended-implementation-criteria.md`.

| ID | Severity | Location | Problem | Failure scenario | Smallest fix |
|---|---|---|---|---|---|
| F1 | **Critical** | `ARCH:200, 302-303`; `docs/criterion-format.md:146,155`; `ARCH:309` | Checks are approved as product text. `run-task-checks` chooses selectors and commands after the code exists. The only protection is prose: “Do not add, remove, change or replace a check” (`ARCH:302`). The same agent picks the binding, runs it, and writes the result. Step 5 mutation only covers “tested behavior” (`ARCH:309`). The implementer owns those tests. | R1.1 says “returns 409”. The verifier binds it to a test double, a hidden element, or a selector that matches unrelated markup. The wrong code passes. | Record the binding in a committed file before the run. Have a second fresh agent check each binding against the approved check text. Or have the developer approve bindings once. |
| F2 | **Critical** | `docs/criterion-format.md:112-117,176-187`; `ARCH:127-132` | The strict links connect criterion → task → check. They never connect TASKS cases to checks. The script checks that a criterion has a case and a check. It does not check that every case, input, and branch is covered. | T1 has two cases for E1.1: exact email and mixed-case email. C1.1 verifies E1.1 but uses the exact email. The script passes. Code that is case-sensitive passes. | Give cases stable IDs. Require each check to cite the case IDs and exact `Input:`. Script both directions. |
| F3 | **Critical** | `docs/criterion-format.md:137,145,185-187,194`; `ARCH:202` | For `assert` rows, the script does not compare the `Expected` line with the criterion. It checks names and the `judge` pass rule only. The plan challenge is prose. | Criterion R1.1 says status 409. C1.1 Expected says “the duplicate is rejected”. Wrong code returns 200 with an error body and passes. A tired developer may not notice in a 20-task walkthrough. | Require each `assert` Expected to repeat the criterion result with exact values. Script the comparison. Record one resolution per plan-challenge answer. |
| F4 | **High** | `ARCH:252,260,280-283,312`; `docs/criterion-format.md:161-162` | `PENDING-OPERATOR` says “Continues” (`ARCH:283`). But a task is committed only when all checks pass (`ARCH:252`), and review opens only on a full pass (`ARCH:260`). `UNKNOWN` stops after one retry. A bad check cannot be repaired because checks are frozen. | T2 has an operator step. No commit, no gate, no review. The controller “continues” nowhere. A selector error gives `UNKNOWN` twice; every rerun stops; correct code never reaches review. | Define exact transitions: does a pending task commit? Does the report come now? Split `UNKNOWN` into plan error and product error; define a re-approval path. |
| F5 | **High** | `ARCH:219,225,310`; `docs/criterion-format.md:155` | Results are append-only. The design never says a PASS belongs to the current commit. `chain.sh check` fails if “a task has no passing result or no commit” (`ARCH:225`), not if it has no passing result for HEAD. | Gate passes at commit A. A review fix commits B and breaks T1. `chain.sh next` sees the old PASS for T1/A and opens review at B. | Put the commit SHA in each result and gate pass. Require a gate pass for HEAD. Any new commit invalidates the gate. |
| F6 | **High** | `ARCH:213,219,276-278`; flow diagram “sent work back 2 times in a row, and fails again” | “Fix rounds” does not say if the first failed check is round 1. The diagram waits for a third gate failure; the table stops after two sends. Counters are not persisted. TASKS allowed fields (`ARCH:213`) exclude them. | Session stops after one repair. Resume resets the count and loops, or the initial failure counts and blocks after one fix. Gate fails twice: text says stop, diagram says fail again. | Define the exact increment and off-by-one. Persist counters in a committed state section or state file. Print counts in `chain.sh next`. |
| F7 | **High** | `ARCH:256,292`; `implement/task-procedure.md:21,57`; `review/sub-skills/task-completion.md:22-24,53` | Repair may need to edit another task’s file (`ARCH:256`). Existing implement says “Change Footprint is the hard scope contract” and “unlisted file … stop condition” (`task-procedure.md:21`). Review flags “No unexpected files … scope drift” (`task-completion.md:24`). | T3 breaks T1. T1 repair edits T3’s file. `task-completion` reports scope drift and review fails correct code. Or the implementer stops. | Define repair scope. Update task-procedure and task-completion to allow cited repair files. Or send repair to every affected task owner. |
| F8 | **High** | `ARCH:18,244,264,278`; `review/SKILL.md:186,192` | The design sends Medium findings to D and says after 2 rounds the verdict is `FAIL`. Current review says “Must-fix = 🔴 Critical and 🟠 High” and Medium alone is “⚠️ PASS WITH FINDINGS” (`review/SKILL.md:186,192`). The footprint never changes the severity or verdict rules. | One Medium style finding remains after 2 rounds. Review reports `PASS WITH FINDINGS`. Station C sees no FAIL. Or the report says FAIL against the review verdict. | Change the review verdict table and station C mapping. Decide the Medium rule. Add `review/SKILL.md` to the change list for this rule. |
| F9 | **High** | `ARCH:204,208,223,229`; `docs/criterion-format.md:151` | Phase 4 writes `> **Approved:** ...` after developer approval, making the QA file dirty. `chain.sh approve` “Checks for a clean tree … then commits the plan” (`ARCH:223`). If artifacts are uncommitted, clean tree fails. If they are committed, the approve commit is empty. | Developer approves. The Approved line is added. `/build-feature` refuses preflight. Or approve creates an empty commit with no approved artifacts to compare. | Define the order. Let `/build-feature` commit the dirty approved artifacts after approval; require only unrelated files to be clean. State exactly what `approve plan` contains. |
| F10 | **High** | `ARCH:243-244,264,330,406`; `review/SKILL.md:190-193` | Station C outputs findings or none. Review can return `INCOMPLETE` or `⚠️ Manual`. Only Critical, High, Medium go to D; Low goes to the report. No rule exists for Manual or INCOMPLETE. | A required check returns no report twice → `INCOMPLETE`. The controller has no next station. A Manual finding goes to neither D nor the report and disappears. | Define C outputs: `INCOMPLETE` stops with a report; Manual becomes an operator step in the report. Add both to the flow and limits. |
| F11 | **High** | `ARCH:304,316`; `plan-qa/SKILL.md:24,39,127-177,215`; `execute-qa/SKILL.md:42,70-72,313-315` | `run-task-checks` says “in one lane” and “Run only the tests that a check names” (`ARCH:304`); task checks have no test names. The design drops or fails to carry: lanes, identities, env-check, guards, coverage map, production guard, secret handling, preconditions, operator resume, and driver setup. The no-spec path has no tasks or criteria, but the check format requires `Verifies:` and `C<task>.<n>`. | A PR or branch check cannot be written in the new format. A UI check runs against the wrong environment. A project trap is missed. An operator step never resumes. An env secret leaks into a plan. | Keep the existing QA safety sections in `run-task-checks`. Define the no-spec format (synthetic `T0` or old QA table). Put the required sections in the template. |
| F12 | **High** | `ARCH:180`; `generate-tasks/SKILL.md:38,40,60-62` | The `for:` path skips Phases 1 and 2. Its lightweight ARCH contains only “Inferred Requirements”, “Change Footprint”, and “Out of Scope” (`generate-tasks:60-62`). It has no Criteria table and no Verification Access. The design puts no-REQ criteria in ARCH and Verification Access in `plan-architecture`. The bugfix path skips Phase 2 too. | `generate-tasks for: ...` writes an ARCH with no Criteria. Phase 4 fails “no Criteria table”, or tasks have no criterion. Bugfix checks have no test data, env names, or operator steps. | Add the Criteria table and Verification Access to the lightweight ARCH in `generate-tasks`. Add it to step 2. Run the cold read for the `for:` path. |
| F13 | **High** | `ARCH:359-374`; `review/sub-skills/task-completion.md:5,20`; `implement/modes/checklist.md:7`; `AGENTS.md:16`; `dev-pipeline/README.md:40`; `generate-tasks/artifact-template.md:13,120`; `review/sub-skills/requirement-coverage.md:14` | The change footprint omits files and rules that must change: tdd/test-after/checklist modes still say developer stops; task-completion still asks for `Satisfies REQs`; generate-tasks template still has `Satisfies REQs` and `awaiting confirmation`; README still promises human UI confirmation; AGENTS.md still names `execute-qa/qa.test.mjs`; requirement-coverage still reads the QA `Req` column, not `Verifies:` or QA results. | After all steps, task-completion flags every task for missing `Satisfies REQs`. An unattended checklist task stops because it must “tighten it with the developer first”. Step 3’s “no file names an old skill” fails on AGENTS.md. | Add every listed file to steps 2–5 and update those rules. Add `requirement-coverage` to read `Verifies:` and `QA-RESULTS`. |
| F14 | **Medium** | `docs/criterion-format.md:56`; `plan-architecture/artifact-template.md:127-132` | Architecture criteria use `A1`, `A2`. The Architecture Decisions Log also uses `A1`, `A2`. Same prefix, two meanings. | A task says `Satisfies: A1`. A reader cannot tell decision A1 from criterion A1. A duplicate-ID script may reject or ignore one table. | Rename criteria to `AC1` or `AD-1`. Update the regex, script, and docs. |
| F15 | **Medium** | `docs/criterion-format.md:92,181`; `generate-tasks/artifact-template.md:14`; `plan-architecture/artifact-template.md:100` | `Footprint slice` is free text. ARCH rows are paths in four tables. The footprint includes “Touched but not changed”, which tasks must NOT modify. A script cannot decide ownership reliably. | A task says “New: AuthService”; ARCH says `src/auth/AuthService.ts`. The script false-rejects or matches any substring. A touched-not-changed row belongs to no task and rejects a valid plan. | Give each footprint row a stable ID or exact path. Put row IDs in the task header. Define whether touched-not-changed rows are owned or excluded. |
| F16 | **Medium** | `docs/criterion-format.md:54-62,148` | Architecture criteria cannot be used when a requirement criterion can prove the task. A task check may not use “the tests pass” as the only result (`docs:148`). For a refactor, dependency bump, or docs change, the honest result is “existing behavior/tests remain unchanged”. | A refactor task invents a fake product result. Or its only valid check is “tests pass”, which is banned. The developer writes a weak check to get past the gate. | Add an explicit `regression` architecture criterion whose check is the existing suite plus mutation. Allow it for refactor, dependency, and docs tasks. |
| F17 | **Medium** | `ARCH:309`; `execute-qa/SKILL.md:120-121` | Mutation runs in a temporary worktree “that has the current changes”. Station A changes are uncommitted until checks pass. A worktree from HEAD lacks them. UI checks need the app, `.env.qa.<name>`, and `scripts/qa-browser.mjs` copied and Playwright installed (`execute-qa:120-121`). `judge` checks have no test to fail. | A T2 UI check cannot run step 5. The verifier marks `UNKNOWN` or skips. Or the mutation runs against the old commit and passes. | Limit mutation to test-backed `assert` checks. Define how to apply the uncommitted patch and env to the worktree. Exclude UI and judge checks. |
| F18 | **Medium** | `ARCH:305,426`; [Evals](https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents) Step 5 | The cited source says to grade each dimension with an **isolated** LLM judge. The design uses one fresh verifier to judge all rows of a task or run in one context. No calibration or agreement check exists. | The verifier is lenient across many `judge` rows. One positive mood carries across rows. No one measures whether two judges agree. | Use one judge per row or per criterion for `judge` and `judge-visual`. Calibrate with developer examples. Measure agreement on a sample. |
| F19 | **Medium** | `ARCH:202-204` | Walkthrough is one group per task. 20 tasks × 1+ checks × plan-challenge answers. No summary-first view and no sampling. | A tired developer skims and approves a weak check. This is exactly the false-PASS path the design is meant to stop. | Show a risk-based summary first. Require one explicit resolution for every plan-challenge answer. Allow a sample audit, or cap task count. |
| F20 | **Low** | `docs/criterion-format.md:50,168-187,219,267` | The script list omits the negative-row rule (`docs:50`). It does not define a tasks-only mode for `generate-tasks`; full rules require task checks that do not exist yet. The example criterion says “rejected as a duplicate” (`docs:219`) but C1.1 expects status 409 (`docs:267`). | A missing negative row passes. `generate-tasks` fails on missing checks before Phase 4 starts. Copying the example creates a check stronger than its criterion. | Add a negative-row check. Add `--tasks-only`. Make the example criterion include 409 or make the Expected match its text. |

### Enforcement map

| Rule | How enforced | Risk |
|---|---|---|
| Criteria/task/check link form | `check-criteria.sh` detects | Good, but form only |
| Frozen REQ/ARCH/QA/TASKS fields | `chain.sh check` detects against approval commit | Detection only; deliberate false approval not stopped (`ARCH:215`) |
| Binding steps to selectors/commands | Prose only (`ARCH:303`) | **Critical** |
| Plan challenge | Prose only (`ARCH:202`) | **Critical** |
| Check strength and `assert` Expected | Prose only; script checks names, not meaning | **Critical** |
| Mutation check | Prose only | High |
| Commit per task / gate order | `chain.sh check` detects, but commit identity and counters are undefined | High |
| No push / no remote action | Approval text and prose | Medium |
| Operator step handling | Prose; verifier self-reports status | High |
| Secret names, production guard, env-check | Prose in `run-task-checks` (currently in `execute-qa`) | High |

### Section 12 check

I opened the four cited pages. The nine “read” ideas exist. One mismatch: [Evals](https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents) Step 5 says to use an **isolated** judge per dimension; the design uses one verifier for all rows (`ARCH:305`, F18). The “3 fix rounds” row is marked second-hand. The Harness page shows Build/QA rounds 1–3, not a rule of three fix rounds. That is not a false citation, but it is not a direct source claim.

---

## 3. Three most probable ways wrong code gets a PASS

1. **Weak binding chosen by the verifier (F1).** Check text is approved in product terms. After the code exists, the verifier chooses the selector, command, or test. A selector matching the wrong element, a curl call to a test double, or a task test weakened by the implementer can make the check green.
2. **A check tests only one branch of a case (F2).** TASKS names two inputs or branches. The check verifies the criterion once with one input. The script passes because it never links cases to checks. The untested branch is wrong.
3. **An `assert` Expected is weaker than the criterion (F3).** Criterion says “status 409”; check says “rejected”. The script checks only that the criterion ID appears in `Verifies:` and `Expected:`. The developer approves the weaker line, and code returning 200 with an error body passes.

---

## 4. Paper run

### Feature

“An owner invites a teammate by email; the teammate sees and accepts the invitation.”

ARCH footprint for this paper run:

```markdown
### New files / modules

| Path | Purpose | Pattern reference |
| --- | --- | --- |
| `src/invites/repository.ts` | Store and query invitations | `src/users/repository.ts` |
| `src/invites/service.ts` | Create and accept invitations | `src/users/service.ts` |
| `src/invites/routes.ts` | HTTP endpoints | `src/users/routes.ts` |
| `src/invites/list.ts` | List pending invitations | `src/users/list.ts` |
| `src/invites/accept.ts` | Accept an invitation | `src/users/service.ts` |

### Modified files / modules

| Path | What changes here |
| --- | --- |
| `src/db/schema.ts` | Add invitation table; adjust the duplicate rule after acceptance |
```

### Criteria

```markdown
## Criteria

| ID   | Source | Tier   | Observable result | Pass rule |
| ---- | ------ | ------ | ----------------- | --------- |
| R1.1 | R1     | assert | An invitation to an email with no pending invitation creates exactly one pending invitation | — |
| R1.2 | R1     | assert | A second invitation to an email with a pending invitation returns 409 and creates no new invitation | — |
| E1.1 | E1     | assert | An invitation to a pending email in a different letter case returns 409 | — |
| R2.1 | R2     | assert | The invited person sees one pending invitation in their list | — |
| R2.2 | R2     | assert | Accepting a pending invitation adds the person as a member | — |
| R2.3 | R2     | assert | Accepting an accepted invitation adds no second membership | — |
```

### Tasks

```markdown
## Task T1: Create an invitation

> **Status:** not started
> **Verification:** tdd
> **Effort:** s
> **Priority:** high
> **Depends on:** None
> **Satisfies:** R1.1, R1.2, E1.1
> **Footprint slice:** New: `src/invites/repository.ts`, `src/invites/service.ts`, `src/invites/routes.ts`
> **High-risk areas touched:** None

### Test Plan

#### Test File(s)
- `tests/invites/create.test.ts`

#### Test Scenarios

##### Create
- **creates one pending invitation** — GIVEN no pending invitation WHEN the owner invites `ana@example.com` THEN one pending invitation is stored _(verifies R1.1)_
  - Input: owner `owner@example.com`; invitee `ana@example.com`
- **rejects a duplicate** — GIVEN a pending invitation WHEN the owner invites `ana@example.com` again THEN the response is 409 and the count stays 1 _(verifies R1.2)_
  - Input: pending `ana@example.com`; new `ana@example.com`
- **rejects a different-case duplicate** — GIVEN a pending invitation for `ana@example.com` WHEN the owner invites `Ana@Example.com` THEN the response is 409 _(verifies E1.1)_
  - Input: pending `ana@example.com`; new `Ana@Example.com`

## Task T2: List pending invitations

> **Status:** not started
> **Verification:** ui
> **Effort:** s
> **Priority:** high
> **Depends on:** T1
> **Satisfies:** R2.1
> **Footprint slice:** New: `src/invites/list.ts`
> **High-risk areas touched:** None

### Verification Checklist

- **the pending invitation list** — expected: the list shows `ana@example.com` once with status `Pending` _(verifies R2.1)_
  - Input: pending invitation for `ana@example.com`; signed-in person `ana@example.com`

### Evidence

| # | Checklist item | Observed result / command output | Screenshot | Date |
|---|----------------|----------------------------------|------------|------|
| 1 | the pending invitation list | | `specs/tasks/evidence/57-invites/T2-1.png` | |

## Task T3: Accept an invitation

> **Status:** not started
> **Verification:** tdd
> **Effort:** s
> **Priority:** high
> **Depends on:** T1, T2
> **Satisfies:** R2.2, R2.3
> **Footprint slice:** Modified: `src/db/schema.ts`; New: `src/invites/accept.ts`
> **High-risk areas touched:** Medium — shared invitation lookup

### Test Plan

#### Test File(s)
- `tests/invites/accept.test.ts`

#### Test Scenarios

##### Accept
- **accepts a pending invitation** — GIVEN a pending invitation WHEN `ana@example.com` accepts THEN one membership exists and the invitation is accepted _(verifies R2.2)_
  - Input: pending invitation for `ana@example.com`
- **accepts only once** — GIVEN an accepted invitation WHEN `ana@example.com` accepts again THEN still one membership exists _(verifies R2.3)_
  - Input: accepted invitation for `ana@example.com`
```

### Task checks

```markdown
> **Approved:** 2026-12-23

## T1: Create an invitation

### C1.1: One pending invitation is created

- Verifies: R1.1
- Input: owner `owner@example.com`; invitee `ana@example.com`; no pending invitation
- Steps:
  1. Invite `ana@example.com` as `owner@example.com`.
  2. Read the pending invitations for `ana@example.com`.
- Expected:
  - R1.1: exactly one pending invitation exists for `ana@example.com`

### C1.2: A duplicate is rejected

- Verifies: R1.2
- Input: pending `ana@example.com`; new `ana@example.com`
- Steps:
  1. Invite `ana@example.com` again.
  2. Read the pending invitation count.
- Expected:
  - R1.2: the response status is 409 and exactly one pending invitation exists

### C1.3: Letter case is the same email

- Verifies: E1.1
- Input: pending `ana@example.com`; new `Ana@Example.com`
- Steps:
  1. Invite `Ana@Example.com`.
- Expected:
  - E1.1: the response status is 409

## T2: List pending invitations

### C2.1: The invited person sees one pending invitation

- Verifies: R2.1
- Input: pending invitation for `ana@example.com`; signed-in person `ana@example.com`
- Steps:
  1. Open the pending invitations list as `ana@example.com`.
  2. Read the row for `ana@example.com`.
- Expected:
  - R2.1: the list shows `ana@example.com` exactly once with status `Pending`

## T3: Accept an invitation

### C3.1: Accepting adds one member

- Verifies: R2.2
- Input: pending invitation for `ana@example.com`
- Steps:
  1. Accept the invitation as `ana@example.com`.
  2. Read the membership for `ana@example.com`.
- Expected:
  - R2.2: exactly one membership exists for `ana@example.com`

### C3.2: Accepting twice adds no second membership

- Verifies: R2.3
- Input: accepted invitation for `ana@example.com`
- Steps:
  1. Accept the invitation again as `ana@example.com`.
  2. Read the membership count.
- Expected:
  - R2.3: exactly one membership exists for `ana@example.com`
```

### Trace

1. Phase 1 writes criteria. Cold read passes. Phase 2 writes footprint and Verification Access. Phase 3 writes tasks. `check-criteria.sh` passes for tasks. Phase 4 writes checks. Plan challenge runs. Developer approves and the `Approved:` line is written.
2. `/build-feature` approves. **Gap:** Phase 4 just made the QA file dirty, but `chain.sh approve` requires a clean tree and then commits the plan.
3. Station A T1, T2, T3 pass and are committed. **Gap:** the verifier in A needs the diff of uncommitted work. The design says “the diff command” but not which one. **Gap:** the task commit does not say whether it includes `QA-RESULTS` and the TASKS status.
4. Gate runs all checks. C1.2 fails because T3 changed the duplicate rule to allow a new invite after acceptance. T1 is sent back.
5. T1 repair edits T3’s schema/service files. **Gap:** T1’s footprint does not include them. `task-procedure` says stop on an unlisted file. `task-completion` later flags it as scope drift. **Gap:** which commit is now “T1’s commit”?
6. Gate passes. Review finds one Medium finding in the list query. **Gap:** current review says Medium-only is `PASS WITH FINDINGS`; the design sends it to D. Does D run?
7. D fixes the list query and commits. Gate runs all checks. C2.1 fails. T2 is sent back.
8. T2 repair fixes the list query. **Gap:** T2’s repair touches the D fix. `task-completion` may call it unexpected. **Gap:** after gate passes, review examines “the old findings and the new code of the fix” (`ARCH:264`). It does not say whether it also examines the T2 repair commit.
9. Gate passes. Review has no findings. Report is written. **Gap:** if C2.1 had an `[operator]` step, T2 would be `PENDING-OPERATOR`: no commit, no gate, no review. **Gap:** if C1.3 could not run as written, `UNKNOWN` twice stops the run; the frozen check cannot be fixed.

---

## 5. Decisions the developer must make

1. **How to stop a weak binding.**
   - (a) Keep the verifier’s binding in prose. **Not enough; F1.**
   - (b) Verifier writes the binding to a committed file; a second fresh agent checks it against the approved text before PASS.
   - (c) Developer approves the binding once after code exists. This loses the “no human after approval” rule.
   - **Recommendation: (b).** Add a sample developer audit.

2. **How to connect cases to checks.**
   - (a) Add case IDs and require every check to cite its cases and exact Input; script both directions.
   - (b) Drop TASKS cases and let task checks be the only spec.
   - (c) Keep prose only. **F2 remains.**
   - **Recommendation: (a).**

3. **What happens on `PENDING-OPERATOR` and `UNKNOWN`.**
   - (a) Stop the run immediately and write the report.
   - (b) Commit the task with `INCOMPLETE`, continue to the report, and never open review.
   - (c) Pause and ask the developer. This is not unattended.
   - **Recommendation: (b) for `PENDING-OPERATOR`; (a) for `UNKNOWN` caused by a product failure; define a re-approval path for a plan error.**

4. **Who owns a repair.**
   - (a) Repair task may touch any cited file; update `task-procedure` and `task-completion`.
   - (b) Send the repair to every task that owns a changed file.
   - (c) Reject repair across task files. T3-breaks-T1 would dead-end.
   - **Recommendation: (a).** Record the repair files in the task commit.

5. **What a Medium finding does.**
   - (a) Medium blocks like High; final verdict `FAIL` after 2 rounds. Update `review/SKILL.md`.
   - (b) Medium goes to D, but the final verdict is `PASS WITH FINDINGS` if any Medium remains.
   - (c) D fixes only Critical and High. This changes Q3.
   - **Recommendation: (a)** if quality is the priority, but update the review verdict table and flow diagram.

6. **When the approval commit is made, and where counters live.**
   - (a) After developer approval, `/build-feature` commits the dirty approved files. Only unrelated files must be clean.
   - (b) Phase 4 commits the Approved line; `/build-feature` makes an empty marker commit.
   - (c) Store an approval hash in a state file instead of a commit.
   - **Recommendation: (a).** Store round counters in a committed state section or state file; print them in `chain.sh next`.

7. **How to keep QA without specs.**
   - (a) `run-task-checks` supports two formats: the new task-check format with specs, and the old QA table for PR/branch/bug.
   - (b) Define a synthetic `T0` and criteria for no-spec work.
   - (c) Drop no-spec mode. This changes Q5.
   - **Recommendation: (a).** Keep the production guard, env-check, guards, and operator rules.

8. **How `for:` and bugfix get criteria and Verification Access.**
   - (a) `generate-tasks` writes the Criteria table and Verification Access into the lightweight ARCH, and runs the cold read.
   - (b) Force Phase 1 and Phase 2 for every task.
   - (c) Allow small changes with no criteria.
   - **Recommendation: (a).**

9. **How to run the mutation check.**
   - (a) Only for test-backed `assert` checks. Apply the uncommitted patch to the worktree and provide env.
   - (b) Move mutation after the task commit, in a temporary worktree.
   - (c) Drop mutation.
   - **Recommendation: (a).** Exclude UI and judge checks explicitly.

10. **What strict-link exception exists for refactor/dependency/docs tasks.**
    - (a) Add a `regression` architecture criterion; its check is the existing suite plus mutation.
    - (b) Keep the ban on “tests pass” and require a product-visible result.
    - (c) Exempt refactor, dependency, and docs tasks from criteria.
    - **Recommendation: (a).**

---

## 6. What I did not check

- I did not run code, scripts, or tests. This was read-only. `check-criteria.sh`, `chain.sh`, and `save-report.sh` do not exist yet.
- I did not read `qa-browser.mjs`, `qa-clips.mjs`, or `qa.test.mjs` source. I read the QA skills and templates only.
- I did not verify how Claude Code actually treats subagents, permissions, or compaction. The “session stops” and “harness prompts” behavior is design reasoning, not an observed run.
- I did not test the paper run in a real repository. The exact commands and outputs are not verified.
- I read all changed skills, the templates, the implement modes, all 17 review sub-skills, and `archive-issue`. I did not read unrelated skills such as `commit`, `start-task`, `move-to-worktree`, `finish-worktree`, `session-*`, or `code-quality`.
- I did not inspect the private consumer project from the retro; only the sanitized `specs/context/retro-review-gates.md`.
- I opened the four Anthropic pages in Section 12 and checked the claims. I did not audit other external sources.
