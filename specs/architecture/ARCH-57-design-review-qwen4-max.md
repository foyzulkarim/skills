# Design review: ARCH-57 unattended implementation criteria

> **Date:** 2026-12-23
> **Reviewer model:** alibaba-token-plan/qwen4-max:high
> **Target:** `specs/architecture/ARCH-57-unattended-implementation-criteria.md` (revision 7)
> **Scope:** read-only design review. Nothing edited, created, or committed except this report.

Read: the design, `docs/criterion-format.md`, `specs/context/57.md`, `specs/context/retro-review-gates.md`, both SVGs, all eight affected skills with their templates, all four implement modes, all 17 review sub-skills, and the four cited Anthropic pages. Traced the machine and did one paper run. Branch confirmed: `feat/57/unattended-implementation-criteria`, clean tree.

## 1. Verdict

**Ready after fixes.** The shape is right: four interactive phases, frozen criteria, a gate that repairs nothing, and a review fix that always returns to the gate. But the machine has one dead end (`PENDING-OPERATOR`), the strongest anti-cheat rules are prose that a model can forget, and the verifier's runtime "binding" is an unapproved, unstable choice that can turn a strong check into a weak one. Fix the Critical and High rows before step 2; most fixes are one paragraph each.

What is good, in one line each:

- The strict link model (criterion → task → check, both directions) is sound and script-checkable in form.
- Freezing by an approval commit, with an explicit list of mutable TASKS sections, is the right mechanism.
- `UNKNOWN` and `PENDING-OPERATOR` can never become PASS. Correct.
- Station separation is clean: the gate repairs nothing; D always returns to B.
- The decisions table with rejected alternatives, and the retro→design trace, are honest and useful.

## 2. Findings (most severe first)

| ID | Sev | Location | Problem | Failure scenario | Smallest fix |
|----|-----|----------|---------|------------------|--------------|
| F1 | Critical | ARCH-57:227 "The script does not force the agent to continue"; :439 rejects the Stop hook; retro cause 6 | Nothing forces the controller to run `chain.sh check`, start subagents, or commit per task. The approval "grants" permission (:229) but does not force execution. This is the exact failure that caused this work. The cited best-practices page says a zero-exception rule belongs in a hook or deny rule, not prose. | Context compaction drops the "run chain.sh" step. The implementer edits frozen `C3.1` to match its code. The fresh verifier reads the edited file and passes. The controller never runs `chain.sh check`. Report says PASS. | Add Claude Code deny rules for the frozen files and for `git push`/remote, plus a Stop hook that runs `chain.sh check`. Keep prose for other harnesses. |
| F2 | High | ARCH-57:283 "`PENDING-OPERATOR` … Continues"; :252 "If all checks pass, the controller commits"; :260 "Only a full pass opens the review" | Dead end. An operator check is not a pass, so station A cannot commit the task, and the gate cannot open review. "Continues" does not say to where. Steps after an `[operator]` step depend on it; their status is undefined. | `C2.1` has `[operator] approve the email`. T2 never commits. The controller "continues" to T3 on top of uncommitted T2 edits. `chain.sh check` then fails: "a task has no … commit". Or the gate fails T2, sends it to A, and A burns 2 fix rounds on a step no agent can do. | Define per station: the first `PENDING-OPERATOR` stops the run with an `INCOMPLETE` report. Never send an operator step to station A. |
| F3 | High | ARCH-57:302–309; docs/criterion-format.md:128–151 | The verifier binds product-term steps to commands at run time. Nothing forbids binding a check to the implementer's own weak test. The binding is not reused at the gate (fresh verifier, free choice). "Run only the tests that a check names" (:304) names a field the format does not have. Mutation failure has no defined status, and a trivial mutation (change a string the test asserts) satisfies it. | Check says "the response status is 409". Verifier binds it to the implementer's unit test, which mocks the service and asserts 409. Wrong code passes A and B. Mutation changes the mock's expected string; the test fails; the check looks strong. Or: A binds to a real request, B binds to curl, sees a different element, FAILs correct code twice, run stops. | Bind once, record, reuse at the gate. Forbid implementer-authored tests as the only evidence. Define mutation-fail → `UNKNOWN`. Add a test-name field or delete "tests that a check names". |
| F4 | High | ARCH-57:254 "The check ID gives the number: if `C3.1` fails, the input is T3"; :256; task-procedure.md:24 "Change Footprint is the hard scope contract" | The gate attributes a failure to the task that owns the check, not the task that caused it. The repair implementer gets the diff but no authority to edit the causing task's files. The design's "unlisted file → decide, record, continue" conflicts with the hard scope contract, and review's task-completion check flags unexpected files as scope drift. | T3's migration adds `expires_at NOT NULL`. T1's check fails at the gate. Gate returns T1. T1's footprint excludes the migration. The implementer either stops (blocked) or edits T3's file; then task-completion reports scope drift → a Medium finding → D "fixes" it by reverting → the gate fails again. | Let the gate name the causing task from the diff, or state that a repair may edit the causing task's footprint with a `## Decisions` entry, and re-run that task's checks too. Tell task-completion to accept repair-decision files. |
| F5 | High | ARCH-57:304 "Run only the tests that a check names"; criterion-format.md:117 guard cases "needs no criterion"; :270 D commits then gates | Regression guards have no criterion, so no check names them, so the gate never runs them. Station D runs no tests before its commit. A review fix that breaks a "touched but not changed" behavior is invisible to the gate; task-completion reads guard tests statically, never executes them. | D extracts a helper and changes a caller's contract. No criterion covers that caller. Gate: all named checks PASS. Review: guard test "exists and asserts X" ✅. Report PASS. The regression ships. | Gate also runs each task's regression-guard tests and the project suite (Q19 accepts the cost), or give guards criteria and checks. |
| F6 | High | ARCH-57:298–312 vs execute-qa/SKILL.md:70–71, :349, :76 | §7 is the spec for the new SKILL.md, and it omits execute-qa's safety and operational prose: the production guard, "never read/print `.env.qa.*`", `env-check`, driver copy/daemon lifecycle, video. Also "no push" is prose (:229) while the required non-prompting permission mode (e.g. `bypassPermissions`) allows push. | The rewrite drops the production guard; a check runs against a URL that shares production data. Or: the retro's pressure repeats — a visual baseline "needs a push" — and a subagent pushes because nothing denies it. | Enumerate the carry-over rules in §7. Require deny rules for push/remote and frozen paths (they hold in every permission mode). |
| F7 | Medium | plan-architecture/artifact-template.md:131–132 (`A1`, `A2` = decisions); criterion-format.md:56–62 (`A1` = criterion) | ID collision in the same ARCH file. `Satisfies: A1` is ambiguous to a reader and to the script. The duplicate-ID check either rejects every ARCH with a decisions log, or misses the ambiguity. | ARCH has decision A1 "use Prisma" and criterion A1 "migration rolls back". Task T2 says `Satisfies: A1`. check-criteria.sh cannot tell which table owns it. | Rename decisions-log IDs to `D1…` (or criteria to `AC1`). One template edit. |
| F8 | High | ARCH-57:132 "Each footprint row belongs to 1 or more tasks"; criterion-format.md:234 slice = "Modified: registration service (duplicate check)"; generate-tasks/artifact-template.md:14 | The footprint slice has no machine-checkable syntax. ARCH rows are paths; the example slice is prose. The script cannot verify row→task coverage without fuzzy matching, which is gameable. | Task slice says "Modified: registration service". ARCH row is `src/services/registration.ts`. The script substring-matches "registration" and passes; the row `src/services/registration-validator.ts` is claimed by no task and nobody notices. | Define the slice as exact footprint paths (or row IDs). Update the format example and the template. |
| F9 | High | criterion-format.md:128–151 (check = Verifies/Input/Steps/Expected only); example C1.1 assumes an existing account | Checks have no setup/precondition field and no stated order or isolation. plan-qa had Preconditions and Shell Setup; the new format drops them. Input implies state that nothing creates. | Gate runs C2.1 ("a redeemed code") before C1.1, or a prior run consumed the code. No setup step exists. Verifier marks `UNKNOWN`; retry; run stops on correct code. Or the verifier silently skips setup and judges polluted state → false PASS. | Add a shared Setup section to the QA file (idempotent commands) and a per-check `Needs:` line; state that checks run in list order. |
| F10 | Medium | ARCH-57:180, :185; generate-tasks/SKILL.md:53–66 (lightweight ARCH contents) | On the bugfix and `for:` paths, plan-architecture is skipped. Nobody writes Verification Access or architecture criteria; the lightweight ARCH contents list has neither. Cold-read timing ("before Phase 2") is undefined when there is no Phase 2. | A bugfix run reaches the gate. The verifier has no env names, no test accounts, no trap list. It improvises access; checks go `UNKNOWN`. | Extend the lightweight ARCH contents with Verification Access + Criteria; say generate-tasks writes them and the cold read reads that ARCH. |
| F11 | Medium | ARCH-57:277 (stop after 2 send-backs) vs ARCH-57-flow.svg stop box "the gate sent work back 2 times in a row, **and fails again**" | Off-by-one: text stops on the 2nd failure; the diagram stops on the 3rd. Also undefined: does a task's 2-fix-round budget reset when the gate returns it? | Gate fails T1, A fixes, gate fails T1 again. Text: stop now. Diagram: one more repair allowed. The controller picks either; the report cannot say which rule ran. | Pick one semantics; write the reset rule for both counters in the limits table. |
| F12 | Medium | ARCH-57:243 "Findings: D. None: report" vs :264 "Low findings go into the report"; D input = C/H/M (:244) | The station table sends any findings to D; the prose and D's input filter say C/H/M only. Low-only and ⚠️ Manual findings have no defined path. | Review returns 3 Low + 1 Manual. Table → D. D has nothing to fix. Does it make an empty commit? Go to B? Skip to report? Undefined. | Table row: "C/H/M findings: D. Otherwise: report." Say Manual findings go to the report. |
| F13 | Medium | ARCH-57:44 step-3 done "no file names an old skill"; :381 manifests in step 5; AGENTS.md:16; :352 build-feature SKILL in step 5 vs :375 handover in step 4 | Step 3's acceptance is false when step 3 ends: both manifest descriptions still name `plan-qa + execute-qa` (marketplace.json:12, plugin.json:3), and AGENTS.md:16 still points at `execute-qa/qa.test.mjs` — AGENTS.md is not in the footprint at all. Step 4 gives implement a controller handover, but the controller skill exists only in step 5. | After step 3, the repo's own verification table runs a deleted path. After step 4, a session testing `/implement auto` hands over to a controller that does not exist. | Move manifest description edits to step 3; add AGENTS.md; reword done-when to "no shipped skill file"; define step-4 interim behavior or merge steps 4–5. |
| F14 | Medium | ARCH-57:349 "`generate-tasks` uses the same script" (script lives in `generate-task-checks/`); CLAUDE.md sync table | Cross-skill script dependency. `sync-skills.sh push generate-tasks` copies one directory; the script is not in it. | A user syncs only generate-tasks. Phase 3 calls `{base_directory}/../generate-task-checks/check-criteria.sh` — missing. The phase gate silently cannot run. | Bundle the script in both skills (one source, copy at build) or move it to a shared path each skill ships. |
| F15 | Medium | ARCH-57:309 "Break each tested behavior in a temporary worktree … Its test must fail" | The browser driver hits the running app at `QA_BASE_URL`; a worktree does not change that app. For `judge`, `judge-visual`, and checklist checks there is no "test". The step is undefined for exactly the checks Q1 was meant to protect. | C2.1 is judge-visual. Verifier edits code in the worktree; the daemon still serves the main tree; the screenshot is unchanged; "its test must fail" has no meaning. Verifier improvises a verdict. | Scope mutation to assert checks with a runnable test; for browser checks, restart the app from the worktree or exempt them with a stated reason. |
| F16 | Medium | criterion-format.md:148 rule 6; ARCH-57:309 | Rule 6 forbids "the tests pass" as the only expected result because "the implementer wrote those tests". For a refactor, the suite pre-exists the task — the rationale does not apply, but the rule still blocks it. Docs/dependency tasks have no "tested behavior" to mutate. | A rename refactor cannot write a legal check without re-asserting every behavior the existing suite covers. The author writes a weak proxy check to satisfy the form — the exact behavior §2 forbids. | Exempt pre-existing tests in rule 6; define a mutation exemption for non-behavior tasks. |
| F17 | Medium | ARCH-57:219–227, :310, :404 | `chain.sh` derives state from files+git, but the results format has no run-kind (A-partial vs B-full) or completion marker. Mid-station resume cannot distinguish "implementer mid-task" from "review fix mid-commit" (both dirty trees). Review `INCOMPLETE` has no next station. | Session stops mid-gate. The results file holds 12 of 20 PASS rows. `chain.sh next` cannot tell a partial gate from a passed gate; it may open review early. | Specify a run header (station, scope, complete flag, commit) in the results template; write resume rules per station; map review INCOMPLETE to stop+report. |
| F18 | Medium | ARCH-57 limits table (:276–278); best-practices "Let Claude run without you", question 4 | Round limits bound stations, not turns inside a subagent. No `--max-turns` or spend cap anywhere. The cited page recommends both for unattended runs. | An implementer ignores its stop conditions and loops on a failing build for hours. Q19 accepts the cost of checks, not a runaway. | Set a per-subagent turn cap and a per-run budget; report when hit. |
| F19 | Medium | ARCH-57:194–196 walkthrough; :389 "23 tasks in one PR — Not solved here" (judgment) | For 20 tasks the walkthrough is 60–100 checks plus plan-challenge answers plus the cold-read comparison — hours of focused reading. The design's only defense against a weak criterion is human attention, and it defers the plan-size problem. | At check 70 the developer types "approve" without reading. A proxy criterion ("the error names a next action") ships. Every station then verifies the weak criterion faithfully. | See decision D5. |
| F20 | Low | ARCH-57:395 "old QA plans stay readable by `run-task-checks`" | Old plans use `CASE-NN`, `[assert]` tags, Guards, lanes, and verdicts `PARTIAL`/`SKIPPED`. The new format uses `C<n>.<n>`, `Verifies:`, and four new statuses. No mapping is defined. | A user runs an old plan. The skill cannot map `PARTIAL` to `UNKNOWN` or a `CASE` to a criterion; "readable" is unsupported. | Define a legacy read path (PARTIAL→UNKNOWN, SKIPPED→UNKNOWN) or drop the claim. |
| F21 | Low | ARCH-57:276–278, :334; :378 "#51 report write not enforced" | The report verdict vocabulary is incomplete: a blocked task or a gate-limit stop has no named verdict (only "never PASS"). And #51 is detection, not enforcement: `save-report.sh` still must be called by the agent. | Two runs stop at limits; one report says FAIL, one says INCOMPLETE, for the same state. | Name the verdict for every stop; call #51 "detected", not "enforced". |
| F22 | Low | ARCH-57-flow.svg "criteria that the check must prove" arrow | The arrow starts only at Requirements. Architecture criteria (`A1`) also feed checks; that path is not drawn. | A reader concludes checks verify only R-criteria and writes no check for `A1`. | Add the ARCH→checks arrow, or label the existing one "REQ + ARCH criteria". |

### Section 12 citations — checked, all correct

All four pages were opened. Every "read" claim matches the source:

- Evals: "two domain experts would independently reach the same pass/fail verdict"; "Test both the cases where a behavior *should* occur and where it *shouldn't*"; "grade each dimension with an isolated LLM-as-judge" + return "Unknown". ✓
- Harness: "I watched it identify legitimate issues, then talk itself into deciding they weren't a big deal"; "calibrated the evaluator using few-shot examples with detailed score breakdowns". ✓
- Best practices: "ask Claude for *evidence* … 'All tests pass' on its own tells you very little"; "Interview me until you could write the spec". ✓
- Playbook: "The bottleneck moves to the steps to the left and right of the build phase". ✓ The second-hand incident claim is also correct: "Each production incident gets an eval … stays in the suite as a regression test." ✓

Two nuances, not errors: the playbook's "two or three rounds" is about visual iteration, not a review-fix cap (the design rejects it anyway). And the best-practices page recommends hooks/deny rules and spend caps that the design cites but does not adopt — that is F1 and F18. The Harness page also warns that separation alone does not remove judge leniency; the design has no verifier-tuning loop (lessons file is out of scope). Guess: this will matter in the first real runs.

## 3. The three most probable ways wrong code gets a PASS

1. **A weak criterion, approved by a tired developer.** No rule is broken. The criterion is a proxy (the retro's "no sample content" → "search two names" is the template). The plan challenge is one LLM pass; the walkthrough is 60+ rows. Every station then proves the wrong thing, faithfully, end to end. Most probable because it needs only fatigue, and the design defers the size problem (F19).
2. **A weak runtime binding.** The verifier chooses how to observe. It binds a 409 check to the implementer's mocked unit test, or reads the wrong element, or uses curl where the DOM matters. The binding is unapproved and can differ between A and B. The mutation check can be satisfied by a trivial edit, and its failure has no defined status (F3, F15).
3. **The controller forgets the chain.** Compaction drops `chain.sh check` or the subagent rule — the retro's cause 6, under the same prose-only mitigation. Frozen checks get edited or skipped; the fresh verifier reads the edited list; review's requirement-coverage "reads the verification results as evidence" instead of auditing assertions; the report is clean (F1, F5).

## 4. Paper run

Feature: **invite-code signup**, 3 tasks. Artifacts in the exact format:

REQ criteria:

| ID | Source | Tier | Observable result | Pass rule |
|----|--------|------|-------------------|-----------|
| R1.1 | R1 | assert | Signup with a valid unused code returns 201 and creates one account | — |
| R1.2 | R1 | assert | Signup with an unknown code creates no account | — |
| R2.1 | R2 | assert | A second signup with a redeemed code returns 409 | — |
| R2.2 | R2 | assert | A second signup with a redeemed code creates no account | — |
| R3.1 | R3 | assert | Signup with a code older than 7 days returns 410 | — |

No negative row: R3 — its only result is a refusal (R3.1).

TASKS (headers and cases):

```markdown
## Task T1: Sign up with an invite code
> **Depends on:** None
> **Satisfies:** R1.1, R1.2
> **Footprint slice:** Modified: signup service (code validation); New: invite lookup
- **valid code creates an account** — GIVEN a valid unused code WHEN signup with it THEN 201 and one new account _(verifies R1.1)_
  - Input: code `INV-VALID-1`; email `new@example.com`
- **unknown code creates nothing** — GIVEN no such code WHEN signup with it THEN no new account _(verifies R1.2)_
  - Input: code `INV-NOPE`; email `x@example.com`

## Task T2: Redeem marks the code used
> **Depends on:** T1
> **Satisfies:** R2.1, R2.2
> **Footprint slice:** Modified: invite repo (mark used)
- **second use refused** — GIVEN a redeemed code WHEN signup again THEN 409 and no new account _(verifies R2.1, R2.2)_
  - Input: code `INV-VALID-1` (redeemed); email `second@example.com`

## Task T3: Expire codes after 7 days
> **Depends on:** T1
> **Satisfies:** R3.1
> **Footprint slice:** Modified: invites migration (expires_at); New: expiry sweep
- **old code refused** — GIVEN a code created 8 days ago WHEN signup with it THEN 410 _(verifies R3.1)_
  - Input: code `INV-OLD-1` aged 8 days; email `old@example.com`
```

Task checks (`> **Approved:** 2026-12-23`):

```markdown
## T1: Sign up with an invite code
### C1.1: A valid code creates one account
- Verifies: R1.1
- Input: code `INV-VALID-1`; email `new@example.com`
- Steps:
  1. Seed a valid unused code.
  2. Count accounts.
  3. Sign up with the code and email.
  4. Count accounts again.
- Expected:
  - R1.1: the response status is 201; the count grew by exactly 1
### C1.2: An unknown code creates nothing
- Verifies: R1.2
- Input: code `INV-NOPE`; email `x@example.com`
- Steps:
  1. Count accounts.
  2. Sign up with the code.
  3. Count accounts again.
- Expected:
  - R1.2: the two counts are the same
## T2: Redeem marks the code used
### C2.1: A redeemed code is refused
- Verifies: R2.1, R2.2
- Input: code `INV-VALID-1` (redeemed); email `second@example.com`
- Steps:
  1. Redeem the code once.
  2. Count accounts.
  3. Sign up again with the same code.
  4. Count accounts again.
- Expected:
  - R2.1: the response status is 409
  - R2.2: the two counts are the same
## T3: Expire codes after 7 days
### C3.1: An old code is refused
- Verifies: R3.1
- Input: code `INV-OLD-1` aged 8 days; email `old@example.com`
- Steps:
  1. Create a code with creation time 8 days ago.
  2. Sign up with it.
- Expected:
  - R3.1: the response status is 410
```

Trace: approve → A(T1,T2,T3) → B fails C1.1 (T3's `expires_at NOT NULL` broke T1's seed) → A repairs T1 → B passes → C finds Medium duplication → D extracts a helper and breaks T2's 409 path → B fails C2.1 → A repairs T2 without undoing D → B passes → C clean → report PASS. The loop structure works; the counters bound it. The gaps:

- **G1 — Status and commit handover.** task-procedure.md:46–47 has the implementer set `done` and commit. ARCH-57:252 has the controller commit after checks pass. Who sets `done`, and what is the status when checks fail after the implementer finished? Not stated.
- **G2 — Setup.** C1.1 step 1 "seed a valid unused code", C2.1 "redeem once", C3.1 "create a code 8 days ago" — the format has no setup field and no command source. Verification Access might hold them, but no rule connects a check to it (F9, F10).
- **G3 — Attribution.** The gate returns T1 for C1.1, but the cause is T3's migration, outside T1's footprint. The design gives the diff but not the authority; the scope contract and the unlisted-file rule conflict (F4). Whether T3's checks must re-run after the repair is unstated.
- **G4 — Repair baseline.** "The diff since the task passed" has no baseline for a first-attempt failure (the task never passed).
- **G5 — Counters.** T1 used one fix round. If T1 breaks again after a later gate cycle, does it have 2 fresh rounds or 1 left? And the gate stop is 2nd vs 3rd failure (F11).
- **G6 — Mid-gate stop.** A partial results section is indistinguishable from a passed gate; no completion marker (F17).
- **G7 — Operator variant.** Add `[operator] confirm the email` to C2.1 and the run has no legal path (F2).
- **G8 — Mutation.** C3.1 has a test; fine. Make C2.1 a judge row and "its test must fail" is undefined; a failed mutation has no status (F3, F15).
- **G9 — Review INCOMPLETE.** If task-completion returns no usable report twice, the next station is undefined (F17).
- **G10 — Low/Manual findings.** The C→D table and prose disagree (F12).
- **G11 — Recovery.** A mid-run `UNKNOWN` plan error needs a Phase 4 re-run, but `chain.sh approve` wants a clean tree and the blocked task's edits are uncommitted by design. The recovery path is unstated.

## 5. Decisions for the developer

**D1 — Enforcement (F1, F6).**

- (a) Keep prose + `chain.sh` as designed. Accept the retro's failure mode as residual risk.
- (b) **Recommended:** add Claude Code deny rules (frozen files, `git push`, remote) and a Stop hook running `chain.sh check`. The design's own cited source recommends exactly this; the pipeline already targets Claude Code. Keep prose for other harnesses.
- (c) Revisit Q4: `chain.sh` launches `claude -p` subagents. Strongest enforcement, most work.

**D2 — Operator steps (F2).**

- (a) **Recommended:** the first `PENDING-OPERATOR` stops the run with an `INCOMPLETE` report listing the exact commands. Simple, honest, matches "no operator".
- (b) Park the task, continue independent tasks, commit only passed ones. More state, more resume rules.
- (c) Prompt mid-run. Breaks the unattended promise.

**D3 — Binding and mutation (F3, F15, F16).**

- (a) As designed: free binding each run, universal mutation step.
- (b) **Recommended:** bind once and reuse at the gate; forbid implementer tests as sole evidence; mutation applies only to assert checks with a runnable test; mutation-fail = `UNKNOWN`; exempt pre-existing suites in rule 6.
- (c) Developer approves bindings at first run. Safest, but adds an operator step to every task.

**D4 — Gate scope (F5).**

- (a) Named checks only (current text).
- (b) **Recommended:** named checks + regression guards + the project suite at the gate. Q19 already accepts the cost; this closes the review-fix regression hole.
- (c) Named checks + guards only. Cheaper, still misses suite-level breaks.

**D5 — Plan size and walkthrough fatigue (F19).**

- (a) No cap (current; "Not solved here").
- (b) **Recommended:** keep sprint-sized REQs, add a task-count warning, and approve Phase 4 in dependency-group chunks with a separate approval per chunk. The final approval stays one act, but attention is bounded.
- (c) Hard cap (e.g. 12 tasks per run); split larger plans into child runs. Conflicts with Q9's one-branch rule.

## 6. What I did not check

- No scripts or tests were run (read-only review; the new scripts do not exist yet). Feasibility claims about `check-criteria.sh` and `chain.sh` are static reasoning, marked as such.
- `qa-browser.mjs` internals (66 KB) were not read; its documented CLI in execute-qa/SKILL.md was trusted.
- Issues #44, #50, #51 themselves were not read — only the design's summaries of them.
- Other harnesses' subagent and permission behavior was not verified; the design itself marks this "(?)".
- The retro's numbers were not re-verified (private project); they were used as given.
- The whole repo was grepped for old-skill references, but unrelated skills (commit, start-task, session-audit, etc.) were not full-read.
- The paper run is on paper: the gaps are places where the documents give no rule, not observed runtime failures.
