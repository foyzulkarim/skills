# Task Completion Check

_Read `_protocol.md` first. This check uses the specialized output format below, not the generic findings table._

**Scope:** files changed in the implementation, plus the ARCH document (Change Footprint, Areas of Impact), the task specs (Verification, Files Expected, Must NOT modify, Satisfies, verification plan — from the linked TASKS-`<N>-<slug>.md` in modern mode, or from ARCH's embedded `# Tasks` section in pre-5.0.0 ARCH), and the linked REQ. Pipeline mode only.
**Report section title:** `Task Completion`

Trace every task from ARCH → task spec → implementation, verifying completeness and correctness. **The REQ-to-test trace is owned by the requirement-coverage check** — do not make a REQ table here.

## Severity Calibration

- 🔴 Critical: Missing acceptance criteria, broken core functionality, must-fix before merge
- 🟠 High: Significant gap vs spec, auth/authz issue, type safety hole
- 🟡 Medium: Minor deviation from spec, missing edge case verification
- 💭 Low: Suggestion or minor inconsistency
- ⚠️ Manual: Cannot verify from code — developer must check manually

## Focus Areas

- Each criterion in the task's `Satisfies` field has a task item (a Test Plan scenario or a Verification Checklist item with a `_(verifies …)_` tag) that this check verifies. A plan from before 8.0.0 has a `Satisfies REQs` field with requirement IDs: read it the same way
- **A pending operator step is not a finding.** When the task checks have a result row with `PENDING-OPERATOR` for an item, list the item as `⏳ Pending operator`. 🟠 High stays for missing code, a missing test, and missing evidence that the agent can produce
- **Verification evidence matches the task's `Verification` mode:** `tdd`/`test-after` tasks — every Test Plan scenario has a corresponding test that exists and asserts the scenario; `ui` tasks — the task's `### Evidence` block in the TASKS file has a row for every Verification Checklist item (observation plus a screenshot path under `specs/tasks/evidence/<N>-<slug>/`), plus tests for the listed testable seams; `checklist` tasks — the `### Evidence` block has a row for every command/outcome item with actual output. A `ui`/`checklist` task with no `### Evidence` block is a finding (🟠 High) — except when the TASKS file has no `### Evidence` heading anywhere: then it is ⚠️ Manual ("TASKS file predates the Evidence block"), not 🟠 High. A task whose Status is `awaiting confirmation` is a finding (🟠 High: not confirmed by a human); a Verification Checklist item with no row is a finding (🟡 Medium; 🟠 High when the item backs an acceptance criterion); a cited screenshot path that does not exist is a finding (🟡 Medium). Do NOT flag a `ui`/`checklist` task for missing unit tests the spec never required — flag missing *evidence* instead. In an `auto` run, see "In an `auto` run"
- **Change Footprint adherence:** every file in the task's Files Expected matches the ARCH Change Footprint, and every Change Footprint row owned by the task is present in the diff
- No file in "Must NOT modify" was touched (these are silent-regression hotspots — verify a regression-guard test exists and asserts the unchanged behavior; do not run it)
- No unexpected files were created beyond what the task spec lists — flag scope drift. In an `auto` run, see "In an `auto` run"
- **Areas of Impact coverage:** for any M/H risk area touched, confirm the High-Risk Callouts in Implementation Notes were addressed and that the regression-guard or stress test exists with matching assertions (static-only — not run)
- Scope boundaries from the task spec were respected
- Key decisions from ARCH's Architecture Decisions Log were followed
- Things that cannot be verified from code are flagged as manual checks

## In an `auto` run

An unattended run built the tasks: the dispatch prompt has a `Results:` line. These rules replace the matching rules above.

- **No confirmation of a `ui` task.** No developer confirmed it, and this is not a finding. Its evidence is the result rows of its task checks in the results file: `run-task-checks` judged them. Cite the row and its commit. A checklist item that a `PASS` row proves needs no other evidence.
- **A file outside Files Expected** is accepted when a row of `## Decisions` in TASKS names it: a repair or the implementer recorded the reason. Cite the row. With no such row, it stays a finding.
- **The files of the run are not scope drift:** the plan files, the results, the bindings, the state record and the reports (`specs/qa/`, `specs/reviews/`).
- **A later review** (the prompt has an `Earlier review:` line): the diff has only the changes since that review. A Change Footprint row that is not in this diff is not a finding for that reason.

## Check-Specific Rules

- Read the ARCH and REQ documents fully before starting; build your checklist from verification items, `Satisfies` fields, and Change Footprint rows.
- Test existence and assertion content is read statically, never executed. Do not claim a test "passes"; claim a test "exists and asserts X." If a task's verification mode is `tdd`/`test-after`, the test's *existence* with matching assertions is the evidence; trust the developer's claim of execution.
- False-positive addition: if an unexpected file appears, confirm it is not listed in an "also touches" note in the task spec. The task's Status and `### Evidence` edits in the TASKS file and its screenshots under `specs/tasks/evidence/` are not scope drift.

## Output Format (specialized)

```
## Task Completion

**Verification Plan ({mode}):** [X/Y items verified]
| # | Item | Status | Evidence |
|---|------|--------|----------|
| 1 | [from task spec] | ✅ Verified | [test name / screenshot / command output] |
| 2 | [from task spec] | ❌ Missing | [evidence not found] |
| 3 | [from task spec] | ⏳ Pending operator | [result row of the task checks] |

**Change Footprint Adherence:**
| ARCH Footprint Row | In Diff? | Notes |
|--------------------|----------|-------|
| New: src/auth/AuthService.ts | ✅ | matches |
| Modified: src/users/UserRepo.ts | ✅ | matches |
| Touched-not-changed: src/api/routes.ts | ✅ untouched | regression-guard test exists + asserts unchanged behavior (🛑 static only — not run) |
| (unexpected) src/api/middleware.ts | ❌ | NOT in Footprint — scope drift |

**Areas of Impact (M/H risk):**
| Area | Risk | Callout addressed? | Regression-guard tests? |
|------|------|--------------------|------------------------|
| UserService callers | M | ✅ | 🛑 static only — regression-guard test exists + asserts |

**Scope:** [✅ Respected | ❌ Violated — explanation]
**ARCH Decisions:** [✅ Followed | ❌ Deviated — explanation]
```

Then write the counts line and the Findings Table of `_protocol.md`, with one row for each row above that is not ✅ or ⏳, and a severity from the Severity Calibration.

Zero-findings variant: same header block with all ✅ counts, the counts line `**Counts:** 🔴 0 · 🟠 0 · 🟡 0 · 💭 0 · ⚠️ 0`, and `**Result:** ✅ All requirements verified.` Coverage checklist lists verification items, Footprint rows, Must-NOT-modify status, and Areas of Impact status.
