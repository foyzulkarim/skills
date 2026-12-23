# Architecture review for #57 — Unattended implementation criteria

## 1. Verdict

**Ready after fixes. Do not start Step 2 yet.**

The four phases and the two loops are sound. The approval, verification, and recovery rules have gaps that can give wrong code a `PASS`. The architecture needs stronger contracts before implementation starts.

Codex (GPT-6) reviewed branch `feat/57/unattended-implementation-criteria` at commit `24ed9de`. The working tree was clean before and after the original read-only review on 2026-12-23.

The most serious problem is that **the design freezes the written checks but leaves the method of proving them open to interpretation.**

## 2. Findings

### Source references

I use these abbreviations to keep the findings table readable. Each reference includes the source line number and the relevant quotation.

| Reference | File |
|---|---|
| ARCH | [ARCH-57-unattended-implementation-criteria.md](../architecture/ARCH-57-unattended-implementation-criteria.md) |
| FORMAT | [criterion-format.md](../../docs/criterion-format.md) |
| FLOW | [ARCH-57-flow.svg](../architecture/ARCH-57-flow.svg) |
| OVERVIEW | [ARCH-57-overview.svg](../architecture/ARCH-57-overview.svg) |
| CONTEXT | [57.md](../context/57.md) |
| RETRO | [retro-review-gates.md](../context/retro-review-gates.md) |
| REQ | [plan-requirements/SKILL.md](../../dev-pipeline/skills/plan-requirements/SKILL.md) |
| PA | [plan-architecture/SKILL.md](../../dev-pipeline/skills/plan-architecture/SKILL.md) |
| TASKS | [generate-tasks/SKILL.md](../../dev-pipeline/skills/generate-tasks/SKILL.md) |
| IMPL | [implement/SKILL.md](../../dev-pipeline/skills/implement/SKILL.md) |
| PROC | [implement/task-procedure.md](../../dev-pipeline/skills/implement/task-procedure.md) |
| PLAN | [plan-qa/SKILL.md](../../dev-pipeline/skills/plan-qa/SKILL.md) |
| EXEC | [execute-qa/SKILL.md](../../dev-pipeline/skills/execute-qa/SKILL.md) |
| BROWSER | [qa-browser.mjs](../../dev-pipeline/skills/execute-qa/qa-browser.mjs) |
| CLIPS | [qa-clips.mjs](../../dev-pipeline/skills/execute-qa/qa-clips.mjs) |
| REVIEW | [review/SKILL.md](../../dev-pipeline/skills/review/SKILL.md) |
| COVER | [requirement-coverage.md](../../dev-pipeline/skills/review/sub-skills/requirement-coverage.md) |
| COMPLETE | [task-completion.md](../../dev-pipeline/skills/review/sub-skills/task-completion.md) |
| ARCHIVE | [archive-issue/SKILL.md](../../dev-pipeline/skills/archive-issue/SKILL.md) |

The quoted text is verified. The failure scenarios are hypothetical unless I explicitly identify a test result.

### Critical findings

| ID | Severity | Location | Problem | Failure scenario | Smallest fix |
|---|---|---|---|---|---|
| F01 | Critical | [ARCH:225,310](../architecture/ARCH-57-unattended-implementation-criteria.md#L225) — “a task has no passing result”, “Add a section for each run” | Results have no specified relationship to the exact code under verification. | B passes. D changes code. The next B stops halfway. Old passing rows still exist for every check. A resumed controller can accept them. | Give each attempt a unique ID. Bind its complete results to the approval revision, station, and exact source snapshot. |
| F02 | Critical | [ARCH:302–304](../architecture/ARCH-57-unattended-implementation-criteria.md#L302) — “Bind the steps to selectors and commands” | The verifier chooses the actual assertion after approval. Each fresh verifier can choose differently. | The requirement says an error must be visible. The verifier reads hidden DOM text. A and B pass. The user sees nothing. | Record one binding per check. Validate it independently. Require explicit visibility and state assertions. Treat unexplained binding changes as `UNKNOWN`. |
| F03 | Critical | [ARCH:229,260](../architecture/ARCH-57-unattended-implementation-criteria.md#L229) — “app reachable”, “A fresh verifier runs **all** checks” | A reachable application can run an earlier build. | D breaks the frontend. B checks the previous static build at the same URL. Every check passes. | Require proof that each running application uses the candidate source. Rebuild or restart it before verification when necessary. |
| F04 | Critical | [ARCH:208–215](../architecture/ARCH-57-unattended-implementation-criteria.md#L208) — “compares the current files with that commit” | The frozen list excludes executable tests, helpers, fixtures, and bindings. | A repair changes the test fixture so the failing branch is unreachable. The approved Markdown stays identical. The test and verification pass. | Protect existing assertions, fixtures, and approved bindings during repairs. Require independent review of any necessary change to them. |
| F05 | Critical | [ARCH:304,309](../architecture/ARCH-57-unattended-implementation-criteria.md#L304) — “Run only the tests that a check names”, “Its test must fail.” | Mutation verification has no validity rules. | The temporary worktree lacks a dependency. The test fails before reaching the assertion. The verifier accepts the failure as proof of a strong test. | Require a passing baseline in the same environment. Require an intentional mutation and the expected assertion failure. Record both. |
| F06 | Critical | [ARCH:219,227,385](../architecture/ARCH-57-unattended-implementation-criteria.md#L219) — “derives the state from files and git”, “detects a skip” | Files and Git cannot establish that an independent agent performed the work. | The controller implements T1 and writes its own verification results. The commit and all required rows exist. No script can distinguish this from independent verification. | Record trusted execution events from the harness. Otherwise describe independence as a procedural rule with a known limitation. |
| F07 | Critical | [ARCH:229,296,412](../architecture/ARCH-57-unattended-implementation-criteria.md#L229) — “must not prompt”, “Remote action”, “every remote action” | The design has no enforceable boundary for unattended commands. | An existing project test contacts a shared environment. A verifier starts it automatically. The controller cannot undo the action. | Establish a local-only execution environment. Deny network access and unapproved irreversible operations at the harness level. |

### High findings

| ID | Severity | Location | Problem | Failure scenario | Smallest fix |
|---|---|---|---|---|---|
| F08 | High | [ARCH:252,260,283](../architecture/ARCH-57-unattended-implementation-criteria.md#L252) — “If all checks pass”, “Only a full pass”, “Continues” | `PENDING-OPERATOR` contradicts the transition rules. | T1 requires an operator action. T2 depends on T1. T1 cannot pass or commit. The controller must also continue. | Define an explicit pending state, dependency rule, report exit, and resume procedure. |
| F09 | High | [ARCH:223,208](../architecture/ARCH-57-unattended-implementation-criteria.md#L223) — “Checks for a clean tree and coverage, then commits the plan” | Approval can reject its own input. | Phase 4 writes the approved QA file. Git reports an uncommitted file. `approve` refuses to commit it. | Permit only the exact expected plan changes during approval. Reject unrelated changes. |
| F10 | High | [FORMAT:151](../../docs/criterion-format.md#L151) — `> **Approved:** YYYY-MM-DD`. [ARCH:115,215](../architecture/ARCH-57-unattended-implementation-criteria.md#L115) — “approval is no longer valid”, “does not stop a deliberate false approval commit” | The date does not identify the content the developer approved. | The developer approves the list. Another session edits a check before `chain.sh approve`. The date survives. The script freezes the edited version. | Capture the approved content identity at approval time. Reject any difference before the approval commit. |
| F11 | High | [ARCH:219,404](../architecture/ARCH-57-unattended-implementation-criteria.md#L219) — “a context compaction loses nothing”, “finds the step” | Several materially different states have identical recoverable information. | The verifier passed T1 before commit. The session stops. Someone changes T1 again. Git still has the same `HEAD`. | Define durable attempt records, completion markers, source identity, and recovery rules for each station. |
| F12 | High | [ARCH:254–256](../architecture/ARCH-57-unattended-implementation-criteria.md#L254) — “only the failed ones”, “must not undo that work” | The failed check identifies the affected task. It does not identify the defective task. | T3 introduces a conflicting route. T1 fails. Repair requires changing T3's file, which T1 cannot modify under its original scope. | Keep T1 as the repair request. Allow a documented repair of the actual cause. Reverify every affected task. |
| F13 | High | [ARCH:264,320](../architecture/ARCH-57-unattended-implementation-criteria.md#L264) — “old findings and the new code of the fix”, “runs each review check”. [REVIEW:207–210](../../dev-pipeline/skills/review/SKILL.md#L207) — “Do NOT re-run checks that already passed clean.” | The review after a repair has two incompatible scopes. | D changes validation. A repairs another task in a different file. The second review examines only the original finding and D's file. | Define one complete automatic review scope. Include every change since the previous review, including A repairs. |
| F14 | High | [ARCH:244,330](../architecture/ARCH-57-unattended-implementation-criteria.md#L244) — “One commit”, “`fix`, `won't-fix`” or “`defer`” | D can leave findings unresolved without a defined transition or verdict. | D defers a High finding. No code changes. B passes. C finds the same problem. The controller can repeat or produce an unjustified verdict. | Define verdicts for every resolution and severity. Count no-change rounds. Prohibit `PASS` with unresolved blocking findings. |
| F15 | High | [ARCH:278,320](../architecture/ARCH-57-unattended-implementation-criteria.md#L278) — “Review fix rounds”, “each review check”. [REVIEW:186–193](../../dev-pipeline/skills/review/SKILL.md#L186) — “Must-fix”, “PASS WITH FINDINGS” | Existing review verdicts conflict with the autonomous repair policy. | A review has one Medium finding. The current review returns `PASS WITH FINDINGS`. The controller reports success instead of starting D. | Give automatic mode its own explicit decision table. Include Manual findings and missing review results. |
| F16 | High | [ARCH:304](../architecture/ARCH-57-unattended-implementation-criteria.md#L304) — “Run only the tests that a check names”. [FORMAT:127–149](../../docs/criterion-format.md#L127) — “Steps”, “Expected” | The approved check format has no explicit test reference or final regression-suite requirement. | D changes a shared utility. All named checks pass. An existing unrelated integration test fails. The final gate never executes it. | Require the full applicable regression suite and build at B. Define a separate result for failures outside task checks. |
| F17 | High | [FORMAT:143](../../docs/criterion-format.md#L143) — “`C<task number>.<n>`”. [BROWSER:284,819–822](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L284) and [CLIPS:48,144](../../dev-pipeline/skills/execute-qa/qa-clips.mjs#L48) — `^[A-Za-z0-9][A-Za-z0-9_-]*$` | Both current drivers reject the proposed check IDs. | `case C3.1` fails. Omitting the marker can make a network assertion use an earlier request. | Add a reversible driver-ID mapping or extend both validators. Test the new IDs. |
| F18 | High | [FORMAT:84](../../docs/criterion-format.md#L84) — “name the viewport”. [BROWSER:969–986](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L969) — `browser.newContext(opts)` | The current browser driver offers no viewport setting. | The approved check requires a 375-pixel viewport. The verifier captures the default desktop layout. A mobile defect remains invisible. | Add viewport control and record the actual viewport with the evidence. |
| F19 | High | [ARCH:134](../architecture/ARCH-57-unattended-implementation-criteria.md#L134) — “checks the links in both directions”. [FORMAT:176–187](../../docs/criterion-format.md#L176) — “a task has no `Satisfies` criteria or no footprint slice” | The script contract does not define stable footprint identifiers or dependency validation. | T1 depends on T2. T2 depends on T1. Both have valid criteria, cases, and checks. The run cannot begin. | Give footprint rows stable IDs. Validate references, ownership, missing dependencies, cycles, and cross-task check ordering. |
| F20 | High | [ARCH:185,364–365](../architecture/ARCH-57-unattended-implementation-criteria.md#L185) — “Verification Access”. [TASKS:38–67](../../dev-pipeline/skills/generate-tasks/SKILL.md#L38) — “Lightweight ARCH” | The brief and bugfix entry paths have no complete Phase 2 replacement. | A bugfix goes directly from REQ to task generation. Its lightweight ARCH omits environment setup, operator steps, and risk approvals. | Require equivalent Phase 2 information in every lightweight ARCH. Apply the same readiness checks. |
| F21 | High | [ARCH:316,395](../architecture/ARCH-57-unattended-implementation-criteria.md#L316) — “runs the same steps”, “old QA plans stay readable”. [EXEC:18,39,84–95](../../dev-pipeline/skills/execute-qa/SKILL.md#L18) — “Older `QA-NN` case IDs still work” | Legacy and standalone QA have no defined conversion contract. | A standalone bug plan has no task numbers or requirement IDs. The new result and coverage rules cannot associate its checks with tasks. | Specify an independent standalone format and a legacy adapter. Test representative old plans before removing the old skills. |
| F22 | High | [ARCH:229,412](../architecture/ARCH-57-unattended-implementation-criteria.md#L229) — “app reachable”, “every remote action”. [REVIEW:35](../../dev-pipeline/skills/review/SKILL.md#L35) — `git remote show origin` | Existing review preflight can access the remote repository. | An unattended review contacts `origin` to discover the default branch. This violates the design's remote-action rule. | Resolve and record the local default ref before approval. Use that ref throughout the run. See [Git remote documentation](https://git-scm.com/docs/git-remote). |
| F23 | High | [ARCH:231–233](../architecture/ARCH-57-unattended-implementation-criteria.md#L231) — “The controller starts all subagents.” [REVIEW:90–108](../../dev-pipeline/skills/review/SKILL.md#L90) — “spawn all selected checks” | Review dispatch ownership is ambiguous. | The controller starts a review agent. The review agent tries to start 17 agents. A harness that prohibits nested delegation cannot complete C. | Make the controller perform review dispatch directly. Give it a defined collection and compilation procedure. |
| F24 | High | [ARCH:344–346](../architecture/ARCH-57-unattended-implementation-criteria.md#L344) — “`generate-tasks` uses the same script”. [README.md:13–18](../../README.md#L13) — “select specific skills” | A required script belongs to another independently installable skill. | A user installs only `generate-tasks`. Its mandatory checker does not exist in the installed skill directory. | Bundle the checker with each consumer or define and verify supported installation dependencies. |

### Medium and Low findings

| ID | Severity | Location | Problem | Failure scenario | Smallest fix |
|---|---|---|---|---|---|
| F25 | Medium | [ARCH:276–278,294](../architecture/ARCH-57-unattended-implementation-criteria.md#L276) — “Fix rounds for one task”, “2 focused attempts” | The design does not distinguish implementation attempts from verifier-requested repairs. | The implementer uses two attempts. The verifier finds another defect. One controller blocks immediately. Another gives two additional attempts. | Define the event that increments each counter and when each counter resets. |
| F26 | Medium | [FORMAT:164](../../docs/criterion-format.md#L164) — “One `FAIL` makes the run `FAIL`”. [ARCH:282–283](../architecture/ARCH-57-unattended-implementation-criteria.md#L282) — “the run stops”, “final verdict is `INCOMPLETE`” | Mixed-result precedence is incomplete. | B finds one failed task and one persistent `UNKNOWN`. It is unclear whether A repairs the failure or the run stops. | Separate attempt results, routing decisions, and terminal verdicts. Define precedence for each combination. |
| F27 | Medium | [ARCH:270](../architecture/ARCH-57-unattended-implementation-criteria.md#L270) — “the review and the report never start from that state”. [ARCH:276–278,408](../architecture/ARCH-57-unattended-implementation-criteria.md#L276) — “stops with a report” | The report rule contradicts the failure exits. | D breaks T2. B reaches its limit. The controller must report the failure but the current commit has a failed check. | Prohibit review from a failed gate. Always permit a failure report. |
| F28 | Medium | [ARCH:292](../architecture/ARCH-57-unattended-implementation-criteria.md#L292) — “an unlisted file”, “continue”. [PROC:21–22](../../dev-pipeline/skills/implement/task-procedure.md#L21) — “hard scope contract”. [COMPLETE:24](../../dev-pipeline/skills/review/sub-skills/task-completion.md#L24) — “flag scope drift” | Recorded deviations can become automatic findings. | T1 needs an additional helper. The agent records the decision. C reports scope drift. D removes a necessary helper. | Define which deviations are permitted. Make review inspect their reasons and require approval for protected files. |
| F29 | Medium | [ARCH:306,310](../architecture/ARCH-57-unattended-implementation-criteria.md#L306) — “the screenshot path”, “do not overwrite an earlier one”. [EXEC:152](../../dev-pipeline/skills/execute-qa/SKILL.md#L152) — `.qa-screenshots/<plan-stem>/<case>.png` | Historical rows can point to overwritten evidence. | A saves a passing screenshot. B overwrites the image with a failing result. Both result rows now show the same image. | Give every attempt and mutation its own evidence directory. |
| F30 | Medium | [ARCH:381](../architecture/ARCH-57-unattended-implementation-criteria.md#L381) — “`ui` cases assert `console-errors`”. [BROWSER:801–803](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L801) — `entry.consoleErrors.splice(0)` | Console errors belong to a context, without case boundaries. | T1 produces an error after its final assertion. T2 reads the buffer and receives T1's error. The controller repairs the wrong task. | Associate console errors with case boundaries. Specify how to handle late errors and context cleanup. |
| F31 | Medium | [FORMAT:155–164](../../docs/criterion-format.md#L155) — “one result for each check and criterion”. [CLIPS:38–44,65–71](../../dev-pipeline/skills/execute-qa/qa-clips.mjs#L38) — “PARTIAL”, “SKIPPED” | Clip verdicts cannot represent the new results directly. | One check has a passing row and a pending row. The clip helper rejects `PENDING-OPERATOR`. A `PASS` narration would be misleading. | Define a check-level verdict reduction and extend the clip vocabulary. |
| F32 | Medium | [FORMAT:47,60](../../docs/criterion-format.md#L47) — “Write one result in one row”, “The migration applies, and its rollback restores the old schema” | The architecture criterion example violates the format. | The migration applies. Rollback fails. The example encourages a combined result that conceals which operation failed. | Split application and rollback into separate criteria. |
| F33 | Medium | [FORMAT:56](../../docs/criterion-format.md#L56) — “The ID is `A1`, `A2`”. [Architecture template:127–132](../../dev-pipeline/skills/plan-architecture/artifact-template.md#L127) — “Architecture Decisions Log”, `A1` | Architecture decisions and architecture criteria share IDs. | An agent reads “A1” in a repair instruction and follows a design decision instead of the verification criterion. | Use different prefixes. For example, retain `A1` for criteria and use `D1` for decisions. |
| F34 | Medium | [FORMAT:117](../../docs/criterion-format.md#L117) — “It needs no criterion and no `Input:` line.” [ARCH:172](../architecture/ARCH-57-unattended-implementation-criteria.md#L172) — “Each case has an `Input:` line” | Regression guards have conflicting input rules and no mandatory gate ownership. | A backward-regression case needs a specific legacy record. Its fixture stays unspecified. The verifier never repeats that case at B. | Make risk cases explicit gate inputs. Require fixture data where the guard depends on it. |
| F35 | Medium | [ARCH:229](../architecture/ARCH-57-unattended-implementation-criteria.md#L229) — “`.env.qa.<name>` names, app reachable”. [TASKS:23](../../dev-pipeline/skills/generate-tasks/SKILL.md#L23) — “Config, dependency bumps, docs, scripts, chores” | Application preflight is unconditional. | A documentation-only change has no application or QA environment. A correct plan cannot start. | Derive preflight requirements from the approved drivers and checks. |
| F36 | Medium | [ARCH:306,334](../architecture/ARCH-57-unattended-implementation-criteria.md#L306) — “the command and its output”, “exact commands”. [EXEC:349](../../dev-pipeline/skills/execute-qa/SKILL.md#L349) — “or echo a value from it” | The new evidence contract does not preserve the old secret-handling rules explicitly. | An HTTP command prints a session token. The agent includes it in a report that later enters the repository. | Require redaction before saving evidence. Preserve environment references and exclude credentials from committed artifacts. |
| F37 | Medium | [ARCH:334](../architecture/ARCH-57-unattended-implementation-criteria.md#L334) — “`RUN-<N>-<slug>.md`”. [ARCH:324](../architecture/ARCH-57-unattended-implementation-criteria.md#L324) — “does not overwrite the first” | Only review reports receive collision protection. | A second complete run overwrites the first RUN report. Its decisions and unresolved findings disappear. | Give RUN reports unique run IDs. Preserve completed reports. |
| F38 | Medium | [ARCH:44,356–357](../architecture/ARCH-57-unattended-implementation-criteria.md#L44) — “no file names an old skill”, “Delete `plan-qa/` and `execute-qa/`”. [AGENTS.md:16](../../AGENTS.md#L16) — `execute-qa/qa.test.mjs` | The change footprint misses active instructions and sets an impossible historical-reference condition. | The documented test command breaks. A literal old-name search also fails on historical release notes. | Update active references. Exclude historical records and migration documentation from the old-name check. |
| F39 | Low | [ARCH:1,5,373](../architecture/ARCH-57-unattended-implementation-criteria.md#L1) — “phases 1–3”, “2 of 5”, “Six phases” | Old phase descriptions remain in the approved design. | A later session treats Phase 4 as implementation and omits check generation. | Correct the design title, metadata, and remaining active phase references. |
| F40 | Low | [ARCH:439](../architecture/ARCH-57-unattended-implementation-criteria.md#L439) — “It works only in Claude Code.” | The statement about Stop hooks is factually incorrect for current Codex. | A developer rejects an available enforcement mechanism because of the stated limitation. | Document harness-specific support and limitations. See [Codex hooks](https://developers.openai.com/codex/hooks/). |

### What works well

The following decisions survived the review.

- **One independent gate.** [ARCH:260](../architecture/ARCH-57-unattended-implementation-criteria.md#L260) correctly states, “Only a full pass opens the review.”
- **Return failed task numbers.** [ARCH:254](../architecture/ARCH-57-unattended-implementation-criteria.md#L254) gives a simple and useful ownership rule for failures.
- **Always return D to B.** [ARCH:244](../architecture/ARCH-57-unattended-implementation-criteria.md#L244) says “B, always”. Both diagrams show that transition.
- **Separate checks from implementation instructions.** [ARCH:106–107](../architecture/ARCH-57-unattended-implementation-criteria.md#L106) gives each artifact a clear purpose.
- **Separate review findings from automatic implementation.** [ARCH:320](../architecture/ARCH-57-unattended-implementation-criteria.md#L320) requires review checks to remain read-only.
- **Keep manual collaboration.** [ARCH:287](../architecture/ARCH-57-unattended-implementation-criteria.md#L287) preserves collaborative implementation.
- **Preserve the original evidence of failure.** [ARCH:310](../architecture/ARCH-57-unattended-implementation-criteria.md#L310) correctly requires previous result sections to remain available.
- **Keep quality ahead of cost.** [ARCH:34](../architecture/ARCH-57-unattended-implementation-criteria.md#L34) makes the correct trade-off for this workflow.

## 3. The three most probable ways wrong code gets a PASS

These rankings are my judgment. I have no production measurements for the proposed system.

### 1. Every check passes, but the checks prove too little

**Probability estimate — highest.**

This already happened in the original run.

[RETRO:34](../context/retro-review-gates.md#L34) describes the original requirement as “No sample content in the product”. The verification became “a search for 2 fixed names”.

The new format does not eliminate this failure.

Consider an invoice search feature.

| Phase | What happens |
|---|---|
| Requirements | R1 requires search results to exclude archived invoices. |
| Architecture | The agent identifies the invoice query and search endpoint. |
| Tasks | T1 uses one active invoice and one archived invoice. |
| Task checks | C1.1 searches for the archived invoice by its exact reference. |
| Approval | The developer accepts the example. |

The implementation correctly excludes archived invoices during exact-reference searches. It includes them during partial-name searches.

| Station | Result |
|---|---|
| A | The exact-reference check passes. |
| B | The same check passes again. |
| C | Review sees a matching requirement, scenario, and assertion. It misses the separate partial-name query. |
| D | Review requests an unrelated cleanup. The cleanup succeeds. |
| B → C | The same verification passes. Review reports no remaining findings. |

The defect survives.

A mutation can also pass its verification. Removing the exact-reference filter makes the named test fail.

[FORMAT:189](../../docs/criterion-format.md#L189) explicitly acknowledges the limitation.

> The script checks form, not meaning.

**Smallest improvement**

Require the plan challenge to identify distinct execution paths, boundaries, and meaningful input combinations.

Require a recorded answer for each challenge. Record which check detects the proposed incorrect implementation.

The developer must see every unresolved challenge before approval.

### 2. The verifier proves the wrong observation

**Probability estimate — high.**

Consider this criterion.

> The payment error is visible below the card number field.

The implementation renders the text inside a hidden element. It may also display the correct text elsewhere on the page.

The verifier uses this command.

```text
expect-text "css=#card-error" "Card number is invalid"
```

[BROWSER:767](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L767) reads the element's text.

```javascript
const actual = normalizeText(await loc.textContent({ timeout: 10_000 }));
```

[BROWSER:568](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L568) waits for attachment.

```javascript
{ state: "attached", timeout: 10_000 }
```

Attachment does not establish visibility.

The driver has a separate visibility assertion at [BROWSER:731–741](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L731).

**I verified this with an in-memory driver test.** The simulated element returned `false` for visibility. The text assertion returned the following result.

```text
{ ok: true, expected: 'Saved', actual: 'Saved', mode: 'exact' }
```

Both A and B can choose the same insufficient assertion. Review can see matching evidence and still miss the rendering defect.

The approved check did not change. Its effective meaning changed.

**Smallest improvement**

Require a binding to list each observable property and the exact assertion that proves it.

For this example, require all three properties.

- The target is the correct field's error.
- The target is visible.
- The target contains the required text.

A later verifier must reuse the binding or explain why it is invalid.

### 3. The verifier checks the previous version

**Probability estimate — high for browser work.**

T1 passes. T2 passes. T3 passes. The first complete gate passes.

D changes a component and breaks T2.

The application still serves the previous static build.

The second gate opens the same URL. It sees T2 working correctly.

[BROWSER:267–273](../../dev-pipeline/skills/execute-qa/qa-browser.mjs#L267) verifies the checkout and base URL.

```javascript
if (cwdSame && baseSame) return { ok: true };
```

That is a useful protection. It does not identify the application revision.

The same problem applies to mutation verification. A new daemon can point to the original application while the mutation exists in another worktree.

**Smallest improvement**

Require the verifier to establish all of the following before each run.

1. Identify the exact source snapshot.
2. Start or rebuild the application from that snapshot.
3. Confirm that the running service belongs to that snapshot.
4. Reset the approved fixtures.
5. Record the application identity and evidence.

When it cannot establish these facts, return `UNKNOWN`.

## 4. Paper run and machine gaps

### 4.1 Example feature

I used a small configuration feature for a local delivery-label service.

The existing service reads configuration files in priority order. The first matching rule determines the label.

The developer wants three delivery codes.

| Code | Label |
|---|---|
| `A` | `Air` |
| `B` | `Boat` |
| `C` | `Car` |

Lowercase codes and longer lookalike codes must return `None`.

This is deliberately a configuration change. It tests a verification mode that does not require new unit tests.

The following artifacts are illustrative. They exist only in this report.

#### Phase 1 — Requirements

The criterion table follows [FORMAT:35–52](../../docs/criterion-format.md#L35). It uses the same headings as the example at [FORMAT:202–225](../../docs/criterion-format.md#L202).

```markdown
## Functional Requirements

| ID | Requirement |
| --- | --- |
| R1 | Show Air only for delivery code A. |
| R2 | Show Boat only for delivery code B. |
| R3 | Show Car only for delivery code C. |

## Edge Cases & Failure Modes

| ID | Scenario | Decision | Rationale |
| --- | --- | --- | --- |
| E1 | Code A0 is supplied | Show None | A0 is not A |
| E2 | Code B0 is supplied | Show None | B0 is not B |
| E3 | Code C0 is supplied | Show None | C0 is not C |

## Criteria

| ID | Source | Tier | Observable result | Pass rule |
| --- | --- | --- | --- | --- |
| R1.1 | R1 | assert | Code A returns the label Air | — |
| R1.2 | R1 | assert | Code a returns the label None | — |
| R2.1 | R2 | assert | Code B returns the label Boat | — |
| R2.2 | R2 | assert | Code b returns the label None | — |
| R3.1 | R3 | assert | Code C returns the label Car | — |
| R3.2 | R3 | assert | Code c returns the label None | — |
| E1.1 | E1 | assert | Code A0 returns the label None | — |
| E2.1 | E2 | assert | Code B0 returns the label None | — |
| E3.1 | E3 | assert | Code C0 returns the label None | — |
```

**Cold read**

| Criterion | Passing result | Failing result |
|---|---|---|
| R1.1 | `A → Air` | `A → None` |
| R1.2 | `a → None` | `a → Air` |
| R2.1 | `B → Boat` | `B → None` |
| R2.2 | `b → None` | `b → Boat` |
| R3.1 | `C → Car` | `C → None` |
| R3.2 | `c → None` | `c → Car` |
| E1.1 | `A0 → None` | `A0 → Air` |
| E2.1 | `B0 → None` | `B0 → Boat` |
| E3.1 | `C0 → None` | `C0 → Car` |

**Gap P1.** The cold reader can agree with all nine examples and still miss other invalid codes.

For example, `AA` might return `Air`.

[ARCH:198](../architecture/ARCH-57-unattended-implementation-criteria.md#L198) asks for “one result that passes and one that fails”. It does not require the reader to identify missing input categories.

For the paper run, I assume the developer consciously accepts this limited set of examples.

#### Phase 2 — Architecture

The footprint follows the [existing architecture template:78–104](../../dev-pipeline/skills/plan-architecture/artifact-template.md#L78).

```markdown
## Change Footprint

### Modified files / modules

| Path | What changes here |
| --- | --- |
| `config/air.json` | Define the exact A rule |
| `config/boat.json` | Define the exact B rule |
| `config/car.json` | Define the exact C rule |

### Touched but not changed (silent-regression hotspots)

| Path | Why it matters |
| --- | --- |
| `src/resolve-label.js` | Selects the first matching rule |

## Verification Access

- Start the local service with its existing test configuration.
- Read the delivery label for the supplied code.
- Use the local test service only.
- Test data: A, a, A0, B, b, B0, C, c, C0.
- Operator steps: none.
- Approved irreversible steps: none.
```

**Gap P2.** [ARCH:185](../architecture/ARCH-57-unattended-implementation-criteria.md#L185) requires “Verification Access”. The design does not specify its machine-readable format.

I invented the bullet format above. A script cannot reliably validate this section without additional rules.

**Gap P3.** There is no stable identifier for a footprint row.

The footprint uses file paths. [FORMAT:92](../../docs/criterion-format.md#L92) asks for “the ARCH Change Footprint rows that this task owns”.

I used the paths as references.

#### Phase 3 — Tasks

The following task blocks use [FORMAT:88–117](../../docs/criterion-format.md#L88) and the [current checklist template:95–115](../../dev-pipeline/skills/generate-tasks/artifact-template.md#L95).

I omit unrelated descriptive sections to keep the paper run readable.

```markdown
# Tasks

> **Date:** 2026-12-23
> **Issue:** #101

## Task T1: Configure the Air label

> **Status:** not started
> **Verification:** checklist
> **Effort:** xs
> **Priority:** high
> **Depends on:** None
> **Satisfies:** R1.1, R1.2, E1.1
> **Footprint slice:** Modified: config/air.json; Touched but not changed: src/resolve-label.js
> **High-risk areas touched:** None

### Verification Checklist

- **Read the label for A** — expected: Air _(verifies R1.1)_
  - Input: A
- **Read the label for a** — expected: None _(verifies R1.2)_
  - Input: a
- **Read the label for A0** — expected: None _(verifies E1.1)_
  - Input: A0
- **Read an existing delivery label** — expected: X returns Express _(guards ARCH backward-regression risk for `src/resolve-label.js`)_

### Evidence

| # | Checklist item | Observed result / command output | Screenshot | Date |
|---|----------------|----------------------------------|------------|------|

### Files Expected

**Modified files:**
- `config/air.json` (define the exact A rule)

**Must NOT modify:**
- `src/resolve-label.js`

## Task T2: Configure the Boat label

> **Status:** not started
> **Verification:** checklist
> **Effort:** xs
> **Priority:** high
> **Depends on:** T1
> **Satisfies:** R2.1, R2.2, E2.1
> **Footprint slice:** Modified: config/boat.json
> **High-risk areas touched:** None

### Verification Checklist

- **Read the label for B** — expected: Boat _(verifies R2.1)_
  - Input: B
- **Read the label for b** — expected: None _(verifies R2.2)_
  - Input: b
- **Read the label for B0** — expected: None _(verifies E2.1)_
  - Input: B0

### Evidence

| # | Checklist item | Observed result / command output | Screenshot | Date |
|---|----------------|----------------------------------|------------|------|

### Files Expected

**Modified files:**
- `config/boat.json` (define the exact B rule)

## Task T3: Configure the Car label

> **Status:** not started
> **Verification:** checklist
> **Effort:** xs
> **Priority:** high
> **Depends on:** T2
> **Satisfies:** R3.1, R3.2, E3.1
> **Footprint slice:** Modified: config/car.json
> **High-risk areas touched:** None

### Verification Checklist

- **Read the label for C** — expected: Car _(verifies R3.1)_
  - Input: C
- **Read the label for c** — expected: None _(verifies R3.2)_
  - Input: c
- **Read the label for C0** — expected: None _(verifies E3.1)_
  - Input: C0

### Evidence

| # | Checklist item | Observed result / command output | Screenshot | Date |
|---|----------------|----------------------------------|------------|------|

### Files Expected

**Modified files:**
- `config/car.json` (define the exact C rule)

## Decisions
```

**Gap P4.** The regression guard for `X` needs no criterion under [FORMAT:117](../../docs/criterion-format.md#L117). Consequently, the approved task checks can omit it.

The task implementer checks `X` during T1. A later change can break `X` without a mandatory check at B.

**Gap P5.** [FORMAT:181](../../docs/criterion-format.md#L181) requires every footprint row to belong to a task. [COMPLETE:22](../../dev-pipeline/skills/review/sub-skills/task-completion.md#L22) requires every owned row to appear in the diff.

[COMPLETE:23](../../dev-pipeline/skills/review/sub-skills/task-completion.md#L23) also says “No file in "Must NOT modify" was touched”.

The example at [COMPLETE:52](../../dev-pipeline/skills/review/sub-skills/task-completion.md#L52) correctly accepts an untouched file. The general rule needs the same exception.

#### Phase 4 — Task checks

The following checks use [FORMAT:127–151](../../docs/criterion-format.md#L127).

```markdown
> **Approved:** 2026-12-23

## T1: Configure the Air label

### C1.1: Only the approved Air code returns Air

- Verifies: R1.1, R1.2, E1.1
- Input: A, a, A0
- Steps:
  1. Request the delivery label for A.
  2. Request the delivery label for a.
  3. Request the delivery label for A0.
- Expected:
  - R1.1: The label for A is Air.
  - R1.2: The label for a is None.
  - E1.1: The label for A0 is None.

## T2: Configure the Boat label

### C2.1: Only the approved Boat code returns Boat

- Verifies: R2.1, R2.2, E2.1
- Input: B, b, B0
- Steps:
  1. Request the delivery label for B.
  2. Request the delivery label for b.
  3. Request the delivery label for B0.
- Expected:
  - R2.1: The label for B is Boat.
  - R2.2: The label for b is None.
  - E2.1: The label for B0 is None.

## T3: Configure the Car label

### C3.1: Only the approved Car code returns Car

- Verifies: R3.1, R3.2, E3.1
- Input: C, c, C0
- Steps:
  1. Request the delivery label for C.
  2. Request the delivery label for c.
  3. Request the delivery label for C0.
- Expected:
  - R3.1: The label for C is Car.
  - R3.2: The label for c is None.
  - E3.1: The label for C0 is None.
```

**Plan challenge**

| Check | Incorrect implementation that can pass |
|---|---|
| C1.1 | Accepts `AA` as Air. |
| C2.1 | Accepts ` B` as Boat. |
| C3.1 | Returns Car for both `C` and `A`. |

The combined gate detects the last error.

The first two require additional input coverage or a stronger verification method.

**Gap P6.** [ARCH:202](../architecture/ARCH-57-unattended-implementation-criteria.md#L202) says “You resolve each answer in the walkthrough.” No artifact records the answer or verifies that the resolution happened.

For this demonstration, I assume the developer resolves outstanding scope questions and approves the listed examples.

#### Approval

The controller must create `chore(101): approve plan`.

**Gap P7.** The four newly written artifacts make the tree dirty. The design gives no exception for these artifacts.

I assume approval permits exactly these files.

**Gap P8.** [ARCH:229](../architecture/ARCH-57-unattended-implementation-criteria.md#L229) grants “one commit for each verified task and review fix”. It does not explicitly mention the approval commit itself.

I assume the developer also permits that commit.

#### Station A — Initial implementation

The last configuration has the highest priority.

| Attempt | Work | Verification | Result |
|---|---|---|---|
| A1 | Configure T1 | `A → Air`, `a → None`, `A0 → None` | PASS. Commit T1. |
| A2 | Configure T2 | `B → Boat`, `b → None`, `B0 → None` | PASS. Commit T2. |
| A3 | Configure T3 incorrectly. It accepts both `A` and `C`. | `C → Car`, `c → None`, `C0 → None` | PASS. Commit T3. |

T3 has broken T1. Its own checks still pass.

This is a legitimate reason for the full gate.

**Gap P9.** These tasks use `checklist` mode. They have no new automated test files.

[ARCH:309](../architecture/ARCH-57-unattended-implementation-criteria.md#L309) requires the following action.

> Break each tested behavior in a temporary worktree that has the current changes. Its test must fail.

Which test?

The [checklist mode:3](../../dev-pipeline/skills/implement/modes/checklist.md#L3) explicitly describes work whose result comes from “command outcomes, not tests”.

I assume a repeatable, independently bound command assertion counts as a test.

**Gap P10.** A executes verification before the commit. A normal Git worktree starts from committed content.

[Git's worktree documentation](https://git-scm.com/docs/git-worktree) specifies that `add` checks out a commit into the new worktree.

The design must explain how the verifier transfers the current uncommitted implementation, including new files, into the mutation worktree.

#### Station B — First gate

| Check | Criterion | Expected | Actual | Result |
|---|---|---|---|---|
| C1.1 | R1.1 | Air | Car | **FAIL** |
| C1.1 | R1.2 | None | None | PASS |
| C1.1 | E1.1 | None | None | PASS |
| C2.1 | All three | Boat, None, None | Boat, None, None | PASS |
| C3.1 | All three | Car, None, None | Car, None, None | PASS |

The controller returns **T1** to A.

Consecutive gate returns = 1.

This transition is correct.

**Gap P11.** Mutation verification of the already failing `R1.1` has no valid passing baseline.

I assume the verifier skips mutation for that failed row and records why.

#### Station A — Repair T1

The implementer receives these inputs.

- T1.
- Failed check `C1.1 / R1.1`.
- Actual label `Car`.
- The difference since T1 passed.

The implementer finds the cause in `config/car.json`.

T1 owns `config/air.json`.

**Gap P12.** T1 cannot repair the cause within its original footprint.

| Action | Consequence |
|---|---|
| Change T1's priority | Conceals the defective T3 rule. |
| Change T3's configuration | Exceeds T1's original footprint. |
| Block the run | A repairable defect needs developer intervention. |

I selected the second action. It preserves the intended behavior.

The implementer corrects `config/car.json` and records the reason in `## Decisions`.

The fresh verifier executes C1.1 again. All three rows pass.

The controller commits the repair.

**Gap P13.** The design does not specify whether this commit belongs to T1, T3, or both.

The distinction matters for the next “diff since the task passed” calculation.

#### Station B — Second gate

All nine criterion results pass.

Consecutive gate returns = 0.

The controller starts C.

#### Station C — First review

The configuration review finds a development-only setting in `config/boat.json`.

The [configuration review:27–31](../../dev-pipeline/skills/review/sub-skills/config-dependencies.md#L27) explicitly checks “No dev-only settings leaked to production config”.

Assume the reviewer classifies this as Medium.

C sends the finding to D.

**Gap P14.** [REVIEW:192](../../dev-pipeline/skills/review/SKILL.md#L192) permits `PASS WITH FINDINGS` for a Medium finding. [ARCH:18](../architecture/ARCH-57-unattended-implementation-criteria.md#L18) requires the loop to fix Medium findings.

I used the architecture's rule.

#### Station D — First review fix

The implementer removes the development-only setting.

By mistake, it also removes the active Boat rule.

The controller commits the review fix.

Review fix rounds = 1.

D returns to B.

**Gap P15.** [ARCH:328](../architecture/ARCH-57-unattended-implementation-criteria.md#L328) says “Both stations use the task modes.”

The current procedure at [PROC:42–47](../../dev-pipeline/skills/implement/task-procedure.md#L42) requires verification before committing. [ARCH:270](../architecture/ARCH-57-unattended-implementation-criteria.md#L270) permits a review-fix commit with a failed check.

The design needs a separate D completion rule.

For this run, I assume the local verification misses the removed rule. The full gate catches it.

#### Station B — Third gate

| Check | Expected | Actual | Result |
|---|---|---|---|
| C1.1 | Air, None, None | Air, None, None | PASS |
| C2.1 | Boat, None, None | None, None, None | **FAIL** |
| C3.1 | Car, None, None | Car, None, None | PASS |

The controller returns **T2** to A.

Consecutive gate returns = 1.

#### Station A — Repair T2

The implementer restores the Boat rule without restoring the development-only setting.

The verifier executes C2.1. All three rows pass.

The controller commits the T2 repair.

**Gap P16.** The implementer may have to decide whether a previous review fix remains valid.

[ARCH:256](../architecture/ARCH-57-unattended-implementation-criteria.md#L256) says “It must not undo that work to make the check pass.”

There is no rule for checking whether the repair actually preserved the review fix.

#### Station B — Fourth gate

All nine rows pass.

Consecutive gate returns = 0.

#### Station C — Second review

The reviewer must examine the following items.

- The original finding.
- D's change.
- The subsequent T2 repair.
- Any new defect introduced during either change.

**Gap P17.** [ARCH:264](../architecture/ARCH-57-unattended-implementation-criteria.md#L264) explicitly names “the old findings and the new code of the fix”.

It does not explicitly include the subsequent A repair.

I assume C reviews the entire current change set again.

The development-only setting is absent. The Boat rule works. No new findings remain.

#### Final report

| Item | Value |
|---|---|
| Final verdict | PASS |
| Initial task commits | 3 |
| Task repair commits | 2 |
| Review fix commits | 1 |
| Approval commits | 1 |
| Complete gate runs | 4 |
| Review rounds | 2 |
| Review fix rounds | 1 |
| Unresolved findings | 0 |
| Pending operator steps | 0 |

The normal path works under the assumptions above.

I independently calculated the example's outputs in memory. The first defect affected only T1's approved checks. The review fix affected only T2's approved checks.

**Gap P18.** The design does not specify who commits the final report and the final verification results.

[ARCH:334](../architecture/ARCH-57-unattended-implementation-criteria.md#L334) requires the report. [ARCH:229](../architecture/ARCH-57-unattended-implementation-criteria.md#L229) grants task and review-fix commits. [AGENTS.md:32](../../AGENTS.md#L32) requires GitHub issue artifacts to remain in the PR.

The final report can remain untracked and never reach the PR.

### 4.2 Complete station transition review

The happy path is clear. The exceptional paths need more work.

| Station | Result | Current instruction | Missing rule |
|---|---|---|---|
| A | PASS | Commit and continue. [ARCH:252](../architecture/ARCH-57-unattended-implementation-criteria.md#L252) | Identify the exact verified source before committing. |
| A | FAIL | Repair with a fresh verifier. [ARCH:251](../architecture/ARCH-57-unattended-implementation-criteria.md#L251) | Count internal attempts and external repairs separately. |
| A | UNKNOWN | Retry once. [ARCH:282](../architecture/ARCH-57-unattended-implementation-criteria.md#L282) | Define whether to retry the row, check, or task. |
| A | Persistent UNKNOWN | Stop. [ARCH:282](../architecture/ARCH-57-unattended-implementation-criteria.md#L282) | Define dirty-file ownership and resumption. |
| A | PENDING-OPERATOR | Continue. [ARCH:283](../architecture/ARCH-57-unattended-implementation-criteria.md#L283) | Define commit eligibility and dependent-task eligibility. |
| A | blocked | Stop and report. [ARCH:276](../architecture/ARCH-57-unattended-implementation-criteria.md#L276) | Define how the user authorizes and resumes the repair. |
| B | PASS | Start C. [ARCH:260](../architecture/ARCH-57-unattended-implementation-criteria.md#L260) | Bind the complete gate result to the current revision. |
| B | FAIL | Return failed task numbers. [ARCH:254](../architecture/ARCH-57-unattended-implementation-criteria.md#L254) | Define repair scope when the defect belongs to another task. |
| B | UNKNOWN | Retry once. [ARCH:282](../architecture/ARCH-57-unattended-implementation-criteria.md#L282) | Define handling when other checks already failed. |
| B | Persistent UNKNOWN | Stop. [ARCH:282](../architecture/ARCH-57-unattended-implementation-criteria.md#L282) | Preserve completed results without treating an incomplete gate as valid. |
| B | PENDING-OPERATOR | Continue. [ARCH:283](../architecture/ARCH-57-unattended-implementation-criteria.md#L283) | No valid next station exists under the full-pass rule. |
| B | Environment failure | INCOMPLETE. [ARCH:405](../architecture/ARCH-57-unattended-implementation-criteria.md#L405) | Distinguish an environment failure from a product startup regression. |
| C | No findings | Produce the report. [ARCH:243](../architecture/ARCH-57-unattended-implementation-criteria.md#L243) | Require a complete set of applicable review reports. |
| C | Low only | Add to the report. [ARCH:264](../architecture/ARCH-57-unattended-implementation-criteria.md#L264) | Define the final verdict name. |
| C | Medium | Start D. [ARCH:18](../architecture/ARCH-57-unattended-implementation-criteria.md#L18) | Override the existing `PASS WITH FINDINGS` behavior. |
| C | Critical or High | Start D. [ARCH:244](../architecture/ARCH-57-unattended-implementation-criteria.md#L244) | Preserve unresolved findings across subsequent reviews. |
| C | Manual | Current review recognizes Manual. [REVIEW:47](../../dev-pipeline/skills/review/SKILL.md#L47) | No automatic transition exists. |
| C | Missing result | Retry once, then INCOMPLETE. [ARCH:406](../architecture/ARCH-57-unattended-implementation-criteria.md#L406) | Define required versus optional checks in automatic mode. |
| D | Fix succeeds | Commit and return to B. [ARCH:270](../architecture/ARCH-57-unattended-implementation-criteria.md#L270) | Define completion checks for the fix itself. |
| D | Fix fails | Unspecified | Define whether the agent retries, blocks, or reports. |
| D | `won't-fix` | Record a reason. [ARCH:330](../architecture/ARCH-57-unattended-implementation-criteria.md#L330) | Define Medium handling and the next station. |
| D | `defer` | Allowed. [ARCH:330](../architecture/ARCH-57-unattended-implementation-criteria.md#L330) | Define the verdict for every severity. |
| D | No code changes | Unspecified | Define whether a round counts and whether a commit is required. |
| D | blocked or UNKNOWN | Unspecified | Define the terminal state and recovery procedure. |

#### The counter problem

[ARCH:276–278](../architecture/ARCH-57-unattended-implementation-criteria.md#L276) defines three limits. [FLOW:109–112](../architecture/ARCH-57-flow.svg#L109) clarifies the gate limit.

The diagram says “B: the gate sent work back 2 times in a row, and fails again”.

I interpret this as follows.

| Event | Gate return counter | Action |
|---|---:|---|
| First failed gate | 1 | Repair |
| Second consecutive failed gate | 2 | Repair |
| Third consecutive failed gate | 2 | Stop |
| Full pass | 0 | Review |

That interpretation is reasonable.

The other counters remain ambiguous.

| Question | Example |
|---|---|
| Does the task counter reset after a pass? | T1 uses both repair rounds. T3 breaks T1 later. |
| Does a gate-requested repair consume a round immediately? | B returns T1. The first repair attempt succeeds. |
| Does a failed mutation consume a repair round? | The product works, but the test is weak. |
| Does an environment failure consume a round? | The local server stops unexpectedly. |
| Does a deferred finding consume a review round? | D records `defer` and changes nothing. |
| Does resumption preserve all counters? | A new session starts after the second attempted fix. |

I could not prove that the intended normal loop is infinite. The three limits can bound it.

I also could not prove termination for the undefined paths.

For example, repeatedly deferring the same finding can continue indefinitely if the controller counts only commits as review-fix rounds.

#### What happens when a session stops?

| Interruption | What remains | What the design cannot determine safely |
|---|---|---|
| A, during implementation | Dirty files and `in progress` | Which edits belong to the current attempt? |
| A, after implementation | Dirty files and possibly `done` | Has independent verification started or completed? |
| A, after verification | Passing rows and dirty files | Are the current bytes identical to the verified bytes? |
| A, after commit | Commit and earlier results | Did the controller record the successful transition? |
| B, halfway through | Some new rows and older complete runs | Which rows belong to the current gate? |
| B, after a failure | Failed rows | Has the return counter already increased? |
| C, during dispatch | Some check reports | Which checks remain outstanding or need retries? |
| C, after compilation | Possibly a partial report | Is the report complete and associated with this gate? |
| D, during repair | Dirty files | Which findings were fixed? Which edits are unfinished? |
| D, after commit | New commit and possibly an incomplete Resolution section | Must the controller resume D or start B? |
| Final report, during writing | Partial RUN file | Did the run reach a terminal verdict? |

[ARCH:404](../architecture/ARCH-57-unattended-implementation-criteria.md#L404) promises “`/build-feature` again. `chain.sh next` finds the step”.

That promise requires considerably more recorded state.

**My recommendation** is to keep Markdown as the human-readable contract. Add a small machine-readable execution record.

The record needs at least these fields.

```text
run ID
approval revision
base revision
station
attempt ID
task IDs
candidate source identity
attempt status
expected result IDs
completed result IDs
repair counters
review report identity
open finding IDs
commit identity
next station
```

The record must distinguish an operation that started from an operation that completed.

### 4.3 Enforcement audit

The architecture says the scripts will perform these checks. The scripts do not exist yet.

| Rule | Proposed enforcement | Assessment |
|---|---|---|
| Every source has criteria | `check-criteria.sh` | Script can enforce the structure. |
| Every criterion has tasks and checks | `check-criteria.sh` | Script can enforce the structure. |
| Every task has a footprint | `check-criteria.sh` | Script can check presence. Exact ownership needs stable references. |
| Every tagged case has input | `check-criteria.sh` | Script can check presence. |
| Input reaches the intended branch | Plan challenge | **Critical prose-only rule.** |
| Negative criteria cover meaningful failures | Cold read | **Critical prose-only rule.** |
| Approved checks prove the full requirement | Developer and plan challenge | **Critical human and agent judgment.** |
| Developer approved the actual content | Approval date and Git commit | Insufficient without content identity at approval. |
| Implementer cannot edit criteria | `chain.sh check` | Detects a persistent change after it occurs. |
| Verifier cannot weaken bindings | Instructions | **Critical prose-only rule.** |
| Tests remain strong during repair | Instructions and review | **Critical prose-only rule.** |
| Every verification used a fresh agent | `chain.sh check` claim | Cannot establish this from Git and Markdown alone. |
| Each task has a separate commit | Git inspection | Detectable with task and attempt metadata. |
| The verified code equals the committed code | No specified mechanism | **Missing.** |
| B executed all checks on the current code | Result presence checks | Insufficient without candidate and attempt identity. |
| Review started after B passed | `chain.sh check` | Detectable only with ordered, durable events. |
| D returned to B | Controller instructions | Needs an explicit recorded transition. |
| Review agents remain read-only | Review instructions | Prose unless the harness limits write access. |
| No remote action occurs | Controller instructions | **Critical prose-only rule.** |
| Correct mutation failure | Verifier instructions | **Critical prose-only rule.** |
| Report exists | `save-report.sh`, `chain.sh check` | Script can detect absence. It still needs a completion check. |
| Agent continues after compaction | Controller instructions | Explicitly unenforced at [ARCH:227](../architecture/ARCH-57-unattended-implementation-criteria.md#L227). |

The most important distinction is between **checking a record** and **establishing that the recorded event occurred**.

A script can establish that a row says `PASS`. It cannot establish that the agent independently performed the verification simply by reading that row.

### 4.4 Strict links and real work

I tried to disprove the concern that strict links make non-feature work impossible.

Architecture criteria solve many of these cases. They do not solve all of them.

| Work | Legitimate purpose | Where the current rules fail |
|---|---|---|
| Refactor a shared parser | Preserve existing behavior and remove duplicate implementations. | A structural criterion can prove removal. The requirement table still needs a meaningful preservation criterion and representative baseline cases. |
| Database migration | Prepare storage for a later release. | [FORMAT:60](../../docs/criterion-format.md#L60) combines migration and rollback. A production-only migration cannot receive a complete local PASS. |
| Dependency update | Replace an unsupported package version. | A version criterion is possible. The current dependency review also asks for maintenance history, known vulnerabilities, and release notes. These can require unavailable remote information. |
| Documentation correction | Correct an installation command. | A checklist can verify the command. Mandatory application preflight and universal mutation requirements can block the task. |
| Remove an unused internal helper | Reduce maintenance cost. | No direct product behavior changes. The design needs a legitimate maintenance requirement and a structural verification method. |
| Add shared infrastructure for a later task | Enable a future product behavior. | The final behavior needs multiple tasks. [FORMAT:149](../../docs/criterion-format.md#L149) puts its check in the last task. Earlier tasks still require independent checks. |
| Add a regression guard for unchanged code | Preserve an existing contract. | [FORMAT:117](../../docs/criterion-format.md#L117) exempts it from the normal criterion link. It can disappear from the full gate. |

The dependency concern is concrete. The [configuration review:35–46](../../dev-pipeline/skills/review/sub-skills/config-dependencies.md#L35) asks for “Last release date?”, “Known CVEs”, and release notes.

**I would keep the strict links.**

I would explicitly permit three kinds of requirement purpose.

- Product behavior.
- Preservation of existing behavior.
- Maintenance or structural improvement.

Each still needs an observable result. Combine a task that has no independently observable result with the task that enables verification.

### 4.5 Developer effort for 20 tasks

[TASKS:147](../../dev-pipeline/skills/generate-tasks/SKILL.md#L147) recommends “3–8 verification scenarios/items”.

For 20 tasks, this produces the following workload.

| Item | Minimum | Maximum under the existing sizing guidance |
|---|---:|---:|
| Task cases | 60 | 160 |
| Task checks | 20 | Unspecified |
| Plan-challenge answers | 80 | At least 180 when using 160 cases and 20 checks |
| Walkthrough groups | 20 | 20 |

[ARCH:202](../architecture/ARCH-57-unattended-implementation-criteria.md#L202) requires a challenge for “each case and each check”.

[ARCH:204](../architecture/ARCH-57-unattended-implementation-criteria.md#L204) requires the developer to work through the checks “one group of checks at a time”.

**My judgment is that this process encourages approval fatigue.** The developer must also make decisions during the requirements, architecture, and task phases.

The likely failure point is the second half of the walkthrough. A developer has already accepted similar scenarios during Phase 3.

The following differences become easy to miss.

- A different input that no longer reaches the intended branch.
- A missing negative assertion.
- An incorrect state or account.
- A weaker expected result.
- A case that depends on another case's data.
- An unresolved plan-challenge answer.

I would preserve one final approval. I would change what the developer sees.

| Show first | Show second |
|---|---|
| Incorrect implementations that could still pass | Complete check groups |
| Unresolved decisions | Repeated happy paths |
| High-risk operations | Routine configuration checks |
| Negative and boundary cases | Evidence-format details |
| Shared state and cross-task behavior | Repeated requirement text |

The complete approved list must remain available. The walkthrough should concentrate attention on decisions and differences.

### 4.6 Behavior lost when QA skills are removed

[ARCH:357](../architecture/ARCH-57-unattended-implementation-criteria.md#L357) deletes both existing QA skills. [ARCH:300–316](../architecture/ARCH-57-unattended-implementation-criteria.md#L300) replaces them with a much shorter execution contract.

Some losses are intentional. Others have no stated replacement.

| Existing behavior | Source and quotation | Consequence if omitted |
|---|---|---|
| Changed-file coverage map | [PLAN:129–135](../../dev-pipeline/skills/plan-qa/SKILL.md#L129) — “Every file in the diff must appear” | An implementation introduces a new code path that no approved case exercises. |
| Step-specific guards | [PLAN:139](../../dev-pipeline/skills/plan-qa/SKILL.md#L139) — “on the exact step that needs it” | The verifier checks raw HTML when only the rendered DOM proves the result. |
| Identity separation | [QA plan template:47–54](../../dev-pipeline/skills/plan-qa/artifact-template.md#L47) — “One identity per driver” | A second login invalidates the first session. Correct code fails. |
| Environment reset | [PLAN:116](../../dev-pipeline/skills/plan-qa/SKILL.md#L116) — “what must be cleaned between cases” | A previous run creates a record. The next run incorrectly passes a duplicate test. |
| Explicit preconditions | [EXEC:23](../../dev-pipeline/skills/execute-qa/SKILL.md#L23) — “stop if any fails” | The application is reachable, but the required data is absent. |
| Production-data protection | [EXEC:70–71](../../dev-pipeline/skills/execute-qa/SKILL.md#L70) — “never run against production or any environment sharing production data stores” | A local application uses a shared data store. |
| Exact driver migration | [EXEC:84–95](../../dev-pipeline/skills/execute-qa/SKILL.md#L84) — “ask the developer to approve the migration” | An old substring assertion silently becomes an exact assertion or the reverse. |
| Execution order and isolation | [EXEC:25–33](../../dev-pipeline/skills/execute-qa/SKILL.md#L25) — “Execute cases in plan order” | A later case depends on undeclared state from a previous case. |
| Browser case markers | [EXEC:163–179](../../dev-pipeline/skills/execute-qa/SKILL.md#L163) — “scopes network assertions” | A previous request satisfies the current assertion. |
| Screenshot inspection | [EXEC:316–322](../../dev-pipeline/skills/execute-qa/SKILL.md#L316) — “open and view the screenshot” | The verifier records an image path without examining the image. |
| Failure evidence | [EXEC:273–274](../../dev-pipeline/skills/execute-qa/SKILL.md#L273) — “auto-captures a screenshot” | The repair receives an incomplete explanation of a browser failure. |
| Log correlation | [EXEC:299–305](../../dev-pipeline/skills/execute-qa/SKILL.md#L299) — “assert only on the new slice” | An earlier log entry satisfies a later check. |
| Browser installation and version checks | [EXEC:108–121](../../dev-pipeline/skills/execute-qa/SKILL.md#L108) — “get approval before replacing it” | The unattended run encounters missing or outdated drivers. |
| Operator continuation | [EXEC:35–39](../../dev-pipeline/skills/execute-qa/SKILL.md#L35) — “continue with the next step” | A step in the middle of a case becomes permanently unfinished. |
| Multiple QA plans per issue | [PLAN:223](../../dev-pipeline/skills/plan-qa/SKILL.md#L223) — “Never overwrite the first plan” | A separate bug investigation replaces an approved feature plan. |
| Standalone bug regression scope | [PLAN:63–67](../../dev-pipeline/skills/plan-qa/SKILL.md#L63) — “Regression smoke” | A reproduction passes while a neighboring behavior breaks. |
| Separate judged confidence | [EXEC:329–334](../../dev-pipeline/skills/execute-qa/SKILL.md#L329) — “PASS (judged)” | The final report cannot distinguish a mechanical result from an agent's visual judgment. |

The removal of parallel QA lanes is explicit. [ARCH:304](../architecture/ARCH-57-unattended-implementation-criteria.md#L304) specifies “one lane”. I do not consider this a defect.

Serial execution does not solve shared-state contamination between checks.

### 4.7 Missing change footprint and step order

Additional active files need attention.

| File | Evidence | Required consideration |
|---|---|---|
| [AGENTS.md:16](../../AGENTS.md#L16) | `node --test dev-pipeline/skills/execute-qa/qa.test.mjs` | Update the test path in Step 3. |
| [start-task/SKILL.md:156–159](../../dev-pipeline/skills/start-task/SKILL.md#L156) | “`/implement` — start coding” | Update the handoff to include task generation and approval. |
| [move-to-worktree/SKILL.md:10,51–55](../../dev-pipeline/skills/move-to-worktree/SKILL.md#L10) | “parallel Phase 4 lanes”, “`/implement` → `/review`” | Update phase numbers and automatic workflow guidance. |
| [.gitignore:25–28](../../.gitignore#L25) | “QA runtime artifacts (execute-qa / qa-browser)” | Update the old reference. Decide how local verification evidence stays outside commits. |
| [scripts/sync-skills.sh:307–313](../../scripts/sync-skills.sh#L307) | `for src in "$REPO_SKILLS_DIR"/*/` | A normal sync visits existing source directories. It does not retire deleted skill copies. |
| [scripts/sync-skills.sh:219–228](../../scripts/sync-skills.sh#L219) | “recreated ... did not exist in repo” | A later pull can restore deleted QA skills from old installed copies. |
| [implement/modes/checklist.md:7,18](../../dev-pipeline/skills/implement/modes/checklist.md#L7) | “tighten it with the developer first”, “stop and discuss re-scoping” | Define unattended handling for these stops. |
| [implement/modes/test-after.md:21](../../dev-pipeline/skills/implement/modes/test-after.md#L21) | “stop and discuss” | Define how the controller converts this into a blocked result. |

The manifest descriptions also need changes before their version update.

[Plugin manifest:3](../../dev-pipeline/.claude-plugin/plugin.json#L3) and [marketplace manifest:12](../../.claude-plugin/marketplace.json#L12) both describe “an optional QA gate (plan-qa + execute-qa)”.

[ARCH:374](../architecture/ARCH-57-unattended-implementation-criteria.md#L374) places manifest changes in Step 5. [ARCH:44](../architecture/ARCH-57-unattended-implementation-criteria.md#L44) requires old skill names to disappear in Step 3.

The history must remain intact. [release-notes/SKILL.md:116](../../dev-pipeline/skills/release-notes/SKILL.md#L116) explicitly prohibits rewriting existing changelog entries.

#### Does each step leave the skills usable?

| Step | Assessment | Reason |
|---|---|---|
| 0. Architecture | Usable as a proposal | The normal workflow is understandable. The exceptional paths remain incomplete. |
| 1. Criterion format | **Needs corrections** | Architecture IDs collide. Mutation rules, result identity, and footprint references remain incomplete. |
| 2. Four planning phases | **Partially broken** | New TASKS uses `Satisfies`. Existing task-completion review still expects `Satisfies REQs`. The new QA format has no compatible executor yet. |
| 3. Replace QA | **High migration risk** | Current browser and clip contracts reject the new IDs. Legacy execution and standalone execution need adapters. |
| 4. Unattended implementation and review | **Incomplete integration** | Automatic implementation and review need the controller. The controller skill arrives in Step 5. |
| 5. Full chain and release | **Insufficient acceptance test** | [ARCH:46](../architecture/ARCH-57-unattended-implementation-criteria.md#L46) requires only that “a run on a disposable example ends with a report”. A failed or incorrectly verified run can satisfy that condition. |

I recommend this adjustment.

1. Complete the state and verification contracts in Step 1.
2. Update all readers of changed artifact formats in Step 2.
3. Preserve the old QA commands until replacement compatibility tests pass.
4. Build the controller and its state tests before enabling unattended behavior.
5. Test the complete machine, including interruption and failure paths, before release.

The one-branch, one-PR decision can remain unchanged.

### 4.8 Text and diagram consistency

The principal arrows are correct.

| Path | Evidence | Assessment |
|---|---|---|
| A → B | [FLOW:79–80](../architecture/ARCH-57-flow.svg#L79), “all tasks done” | Correct |
| B → A | [FLOW:81–82](../architecture/ARCH-57-flow.svg#L81), “only the failed task numbers” | Correct |
| B → C | [FLOW:83–84](../architecture/ARCH-57-flow.svg#L83), “pass” | Correct |
| C → D | [FLOW:90–92](../architecture/ARCH-57-flow.svg#L90), “Critical, High, Medium” | Correct |
| D → B | [FLOW:98–99](../architecture/ARCH-57-flow.svg#L98), “always back to the gate” | Correct |
| C → report | [FLOW:100–101](../architecture/ARCH-57-flow.svg#L100), “no findings to fix” | Clearer than the architecture's “none” |

The overview also preserves both loops at [OVERVIEW:28–38](../architecture/ARCH-57-overview.svg#L28).

The detailed diagram does not explain pending operator behavior. [FLOW:108–112](../architecture/ARCH-57-flow.svg#L108) lists four stop conditions but omits `PENDING-OPERATOR`, environmental failure, and missing review results.

[FLOW:104–105](../architecture/ARCH-57-flow.svg#L104) says “Read the verdict and do the operator steps.” and “You open the pull request and merge it.”

That sequence needs an explicit condition. The developer must obtain a valid final verification result after completing required operator steps.

[RETRO:77](../context/retro-review-gates.md#L77) already states “The report must say that the work is not ready to merge”.

The new design should preserve that warning.

I excluded the obsolete GitHub issue copy from the findings. [CONTEXT:74](../context/57.md#L74) explicitly says that the architecture replaces its step order and child-issue rule.

### 4.9 Anthropic source verification

I opened all four pages cited in Section 12. I also checked the additional Anthropic article about JSON and the current Codex hook documentation.

| ARCH location and claim | Assessment |
|---|---|
| [ARCH:424](../architecture/ARCH-57-unattended-implementation-criteria.md#L424) — “Two experts must reach the same verdict” | **Supported.** Anthropic describes independent agreement between domain experts as a characteristic of a good evaluation task. [Demystifying evals](https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents) |
| [ARCH:425](../architecture/ARCH-57-unattended-implementation-criteria.md#L425) — “where it must not” | **Supported.** The article recommends balanced positive and negative cases. [Demystifying evals](https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents) |
| [ARCH:426](../architecture/ARCH-57-unattended-implementation-criteria.md#L426) — “One judge for each dimension” | **Supported, but only partly implemented here.** Anthropic recommends isolated graders for separate dimensions. [ARCH:305](../architecture/ARCH-57-unattended-implementation-criteria.md#L305) specifies judging rows sequentially. These provide different levels of isolation. [Demystifying evals](https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents) |
| [ARCH:426](../architecture/ARCH-57-unattended-implementation-criteria.md#L426) — “Unknown” | **Supported.** The article recommends allowing insufficient information as a grading outcome. [Demystifying evals](https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents) |
| [ARCH:427](../architecture/ARCH-57-unattended-implementation-criteria.md#L427) — “An evaluator finds a real problem, then excuses it” | **Supported.** The author observed legitimate problems being dismissed during early evaluation runs. [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps) |
| [ARCH:428](../architecture/ARCH-57-unattended-implementation-criteria.md#L428) — “Examples with scores calibrate an evaluator” | **Supported.** The experiment used scored examples and detailed breakdowns. Binary examples in this design are a simpler adaptation. [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps) |
| [ARCH:429–430](../architecture/ARCH-57-unattended-implementation-criteria.md#L429) — evidence and interviewing | **Supported.** Both recommendations appear in the current documentation. [Claude Code best practices](https://code.claude.com/docs/en/best-practices) |
| [ARCH:431](../architecture/ARCH-57-unattended-implementation-criteria.md#L431) — “The bottleneck moves” | **Supported.** The playbook discusses planning, verification, review, and deployment delays. [AI-native SDLC playbook](https://claude.com/resources/articles/the-ai-native-sdlc-playbook) |
| [ARCH:432](../architecture/ARCH-57-unattended-implementation-criteria.md#L432) — “Each incident becomes a permanent check” | **Supported directly.** The playbook recommends retaining production-incident evaluations as regression tests. Its “second-hand” label can now be updated. [AI-native SDLC playbook](https://claude.com/resources/articles/the-ai-native-sdlc-playbook) |
| [ARCH:436](../architecture/ARCH-57-unattended-implementation-criteria.md#L436) — generator and evaluator agree before each sprint | **Supported.** The harness experiment used negotiated sprint contracts. [Harness design](https://www.anthropic.com/engineering/harness-design-long-running-apps) |
| [ARCH:437](../architecture/ARCH-57-unattended-implementation-criteria.md#L437) — JSON is changed less often | **Supported by a different article.** This was an experimental observation about a particular workflow. [Effective harnesses](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents) |
| [ARCH:438](../architecture/ARCH-57-unattended-implementation-criteria.md#L438) — “3 fix rounds” | **Unverified as a general recommendation.** The playbook discusses two or three visual improvement rounds. I found no general three-round repair limit in the cited sources. |
| [ARCH:439](../architecture/ARCH-57-unattended-implementation-criteria.md#L439) — Stop hooks work only in Claude Code | **Incorrect.** Codex also supports a Stop hook that can request continuation. [Codex hooks](https://developers.openai.com/codex/hooks/) |

One relevant recommendation is missing from the architecture.

The [playbook's build section](https://claude.com/resources/articles/the-ai-native-sdlc-playbook) recommends protecting tests during repairs, either through hooks or through explicit review of test changes.

That directly supports F04.

## 5. Decisions the developer must make

### Decision 1 — What guarantee should the controller provide?

| Option | Consequence |
|---|---|
| A. Markdown and Git only | Simple and portable. Several important guarantees remain procedural. |
| **B. Markdown, Git, and a structured execution record** | Reliable recovery and stronger result validation. Independent execution still needs trusted evidence. |
| C. Harness-controlled execution | Stronger enforcement. More implementation work and harness-specific behavior. |

**I recommend B.** Add harness capabilities for the critical rules where available.

Do not claim that a script proves independent execution without trusted execution evidence.

### Decision 2 — Who controls the executable verification method?

| Option | Consequence |
|---|---|
| A. Every verifier binds each check independently | Flexible. Different runs can prove different things. |
| **B. First verifier creates a binding. An independent agent validates it. Later runs reuse it.** | Preserves the developer's product-level approval and improves repeatability. |
| C. Developer approves every concrete binding after implementation | Strong control. Requires another interactive phase. |

**I recommend B.** If a later verifier cannot use an approved binding, record `UNKNOWN`. Do not silently select a weaker observation.

### Decision 3 — What happens to operator steps?

| Option | Consequence |
|---|---|
| A. Stop at the first required operator step | Simple and strict. One blocked task can stop unrelated work. |
| **B. Complete independent work and stop before review with `INCOMPLETE`.** | Preserves the strict review gate. Requires dependency handling. |
| C. Review provisionally with pending checks | Provides earlier feedback. Violates the stated full-pass rule. |

**I recommend B.** After the operator finishes, verify the outstanding results and repeat the complete gate.

### Decision 4 — Which task owns a repair?

| Option | Consequence |
|---|---|
| A. Only the failed task can change files | Simple. Cross-task defects can become impossible to repair correctly. |
| **B. The failed task owns the repair request. The repair can change the actual cause.** | Preserves task-number routing and supports shared-code defects. |
| C. Return every affected task to A | More coverage. More repeated implementation work. |

**I recommend B.** Record the failed task, causal task, changed files, and affected checks separately.

### Decision 5 — What happens when Medium findings remain?

| Option | Consequence |
|---|---|
| **A. All unresolved Critical, High, and Medium findings prevent PASS.** | Consistent with Q3 and the quality priority. |
| B. Medium findings can remain with an explicit verdict | Similar to the existing review policy. |
| C. Let the repair agent decide | A repair agent can effectively lower the acceptance standard. |

**I recommend A.** Allow the developer to accept a remaining finding after the unattended run ends.

### Decision 6 — How should mutation verification work?

| Option | Consequence |
|---|---|
| A. Mutate every criterion with a conventional automated test | Blocks documentation, visual, and some configuration tasks. |
| **B. Require an appropriate negative control for each verification method.** | Preserves the quality objective across different task types. |
| C. Make mutation optional | Reduces effort. Restores the original weak-test risk. |

**I recommend B.**

| Verification method | Suitable negative control |
|---|---|
| Automated assertion | Introduce the specific defect. Confirm that the intended assertion fails. |
| Configuration | Change the setting to a known incorrect value. Repeat the command assertion. |
| Visual judgment | Present a known failing rendering and verify that the judge rejects it. |
| Documentation | Substitute an incorrect command or expected output. Repeat the validation. |
| Operator-only step | Require explicit operator evidence. Preserve `INCOMPLETE` until available. |

### Decision 7 — How much can the agent change after approval?

| Option | Consequence |
|---|---|
| A. Freeze every implementation detail | Frequent stops for harmless corrections. |
| **B. Freeze product behavior, verification expectations, protected files, and risk permissions.** | Allows implementation flexibility within defined boundaries. |
| C. Let the agent decide and record all deviations | Decisions can silently expand approved scope. |

**I recommend B.** Ordinary implementation decisions can remain in `## Decisions`. An agent cannot use that section to change an approved outcome.

### Decision 8 — What must Step 5 demonstrate?

| Option | Consequence |
|---|---|
| A. One disposable example produces a report | Demonstrates the happy path only. |
| **B. A small acceptance suite covers normal, failure, repair, and recovery paths.** | Demonstrates the machine's principal guarantees. |
| C. Release first and test through real feature work | Transfers design failures to consumer projects. |

**I recommend B.** The acceptance suite should contain these cases.

| Case | Required outcome |
|---|---|
| Three successful tasks | PASS |
| T3 breaks T1 | B returns T1 |
| D breaks T2 | B returns T2 |
| Missing approved check | Refuse to start |
| Edited approved criterion | Stop |
| Weakened existing test | Stop or require independent validation |
| Old passing results after new commit | Reject |
| Interrupted gate | Never start C |
| Incorrect application revision | UNKNOWN |
| Invalid mutation environment | UNKNOWN |
| Operator-only check | INCOMPLETE |
| Persistent verification failure | Blocked report |
| Repeated gate failure | Stop at the specified limit |
| Missing review check | Retry, then INCOMPLETE |
| Unresolved blocking finding | FAIL |
| Cyclic task dependency | Reject before implementation |
| Legacy QA plan | Execute through the compatibility path |
| Documentation-only task | Complete without an application preflight |

### My assessment of the developer's intent

I agree with the five stated intentions.

I disagree with one possible interpretation of the strict task-link rule.

A task number should identify the result that failed. It should not restrict the repair to the original task's files.

That distinction is necessary for the T3-breaks-T1 example.

I also recommend retaining one final approval. The design can keep that approval meaningful by showing unresolved risks and verification weaknesses first.

## 6. What I did not check

- I did not run `/build-feature`, `chain.sh`, or `check-criteria.sh`. They do not exist in this checkout.
- I did not run the repository test suites. The original review prohibited file creation. The QA tests create temporary files at [qa.test.mjs:14–17](../../dev-pipeline/skills/execute-qa/qa.test.mjs#L14).
- I did not start a browser, application, database, or development server.
- I did not perform a real mutation, create a worktree, or interrupt an actual implementation session.
- I did not inspect the private consumer project. The supplied retro was my source for its failures.
- I did not independently verify GitHub issues #44, #50, #51, or #57.
- I inspected both complete SVG source files and their connections. I did not test their visual rendering.
- I did not verify installation behavior in every supported agent harness.

### Verification performed during the original review

| Check | Exit code | Result |
|---|---:|---|
| `git --no-optional-locks status --short --branch` | 0 | Correct branch. Clean working tree. |
| `git rev-parse --short HEAD` | 0 | `24ed9de` |
| `node --input-type=module -e '<in-memory driver probe>'` | 0 | Confirmed rejected dotted IDs, hidden-text acceptance, and console-error transfer between cases. |
| In-memory paper-run calculation | Successful | Confirmed the two required regressions and their repairs. |
| `git --no-optional-locks status --porcelain=v1` | 0 | No changes. |

The driver probe used a simulated browser page. It exercised the actual exported driver runtime.

### Independent review agents

| Model | Assignment | Reason |
|---|---|---|
| `gpt-6.3-astra` | State machine and recovery | Architecture and costly design decisions. |
| `gpt-6.2-sol` | QA drivers and execution compatibility | Scoped technical diagnosis. |
| `gpt-6.1-terra` | Missing footprint references | Repository file search. |

I checked the reported findings against the source files. I independently verified the principal driver findings with the in-memory probe.

**Keep the architecture's overall structure. Correct the approval, executable verification, result identity, and recovery contracts before Step 2.**

The original review was read-only. I saved this report later at the developer's request. I made no commits or pushes. Step 2 has not started.
