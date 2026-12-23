# Requirement Coverage Check

_Read `_protocol.md` first. This check uses the specialized output format below, not the generic findings table. It is static-only — assertions are read and audited, never executed._

**Scope:** the linked REQ (or ARCH's Inferred Requirements when no REQ exists), the Criteria table (in the REQ, or in the ARCH when no REQ exists) and the ARCH's Architecture Criteria, the TASKS verification plans, the task checks in `specs/qa/QA-<N>-<slug>.md` and their results in `specs/qa/QA-RESULTS-<N>-<slug>.md` when they exist, every test file covering changed production code (search the whole test tree, not just the diff), any `specs/qa/QA-*.md` plan's `Req` column, and the changed production files for orphan analysis. Pipeline mode only.
**Report section title:** `Requirement Coverage`

Code coverage measures whether lines execute; this check measures whether **the asserted behavior is the required behavior**. A suite can be green with every branch covered while an acceptance criterion has no test, a test asserts a weaker version of its criterion, or a test asserts what the code does rather than what the requirement says. Trace both directions: every requirement to the assertions that prove it, and every test back to the requirement it serves.

## Mechanical Pass (do this first, before reading any assertion)

Two traces that need no judgment — run them mechanically and report what they find:

- **Every criterion row is claimed** (`R1.1`, `N1.1`, `E1.1`, `AC1`) by ≥1 case tag `_(verifies R1.1)_` in TASKS, `Verifies:` line of a task check, automated test, or QA-case `Req` column entry. In TASKS, only a `(verifies …)` tag on a case is a claim: an ID in the `Satisfies` header line alone is not. An unclaimed row is 🔴 Uncovered even before assertion strength is considered — nothing anywhere answers for it. A plan from before 8.0.0 has no Criteria table: trace its requirement IDs (`R1`) the same way.
- **Every changed production file traces to ≥1 REQ-ID** via the specs (REQ/ARCH/TASKS) or the QA plan's Coverage Map. An untraceable changed file is possible scope creep — 🟡 with the file named and your best guess at which requirement it serves.

## Severity Calibration

- 🔴 Critical: acceptance criterion with no test that asserts it — nothing fails when the requirement is violated
- 🟠 High: weakly covered criterion — a test exists but its assertions prove less than the criterion states (REQ demands a 409 with an error body; the test asserts only the status)
- 🟡 Medium: decayed trace — a test tagged `_(verifies R5.1)_` whose assertions no longer match R5.1; orphan test cluster suggesting uncaptured scope
- 💭 Low: trace hygiene — test names or structure that obscure which requirement they verify
- ⚠️ Manual: criterion not verifiable by automated tests (visual, deploy-time, third-party surface) — route to the QA plan or manual verification

**This check owns the REQ-to-test trace** and, in pipeline mode, the assertion strength of a test that proves a REQ criterion. The task-completion and test-coverage checks do not flag them.

## Focus Areas

- **Assertions, not names or tags.** Judge coverage only by reading assertion bodies. Test titles and `_(verifies …)_` tags from the TASKS plan are claims to audit, never evidence.
- **Criterion semantics, fully.** A criterion is Covered only when every observable it states is asserted: status AND body, value AND format, effect AND side-effect. A partial assertion is Weak, with the missing observable named.
- **Edge-case rows are criteria too.** Every `E` row of the Criteria table traces exactly like an `R` row. So does every row of the ARCH's Architecture Criteria.
- **Task check results are evidence.** When `specs/qa/QA-RESULTS-<N>-<slug>.md` exists, read its last section that is `complete`. A row such as `C3.1 / R1.1` with `PASS` is evidence for R1.1: cite the row and its commit. It is the evidence of a `judge` or `judge-visual` criterion, which no test asserts. A `FAIL` or `UNKNOWN` row is 🟠 High: the criterion is not proven.
- **A pending operator step is not a finding.** A row with `PENDING-OPERATOR` waits for a step that only the developer can do. List it with the status `⏳ Pending operator`, and do not write a finding for it. 🟠 High stays for missing code, a missing test, and missing evidence that the agent can produce.
- **Static analysis only.** A criterion counts as ✅ Covered only if its test asserts it, and the assertion matches the criterion's full semantics. You do not run the suite; do not claim a test "passes" — claim a test "asserts X." Mark every runtime-dependent status "⚠️ static only" so the developer knows execution was not verified.
- **Orphans are signal, not sin.** Tests tracing to no requirement are either uncaptured inferred requirements (should flow back upstream) or scope creep — group them and say which you suspect, 🟡 at most.
- **Respect verification modes.** Task items routed to `ui`/`checklist` modes owe their own evidence type, not unit tests — trace those criteria to the task's `### Evidence` block in the TASKS file (read the rows, not the checklist items alone) or the QA plan instead of demanding assertions the spec never required. A criterion owned by a `ui`/`checklist` task whose `### Evidence` block is missing, or has no row for the item that proves it, and that no QA plan case owns, is 🟠 High — the criterion has no evidence.

## Check-Specific Rules

- Read the REQ fully before starting; build your checklist from every row of the Criteria table and of the Architecture Criteria, keeping their IDs. For a plan from before 8.0.0, build it from every acceptance criterion and edge-case row.
- False-positive mitigations: a criterion may be proven by an integration/e2e test outside the diff — search the whole test tree before declaring Uncovered; CLAUDE.md may intentionally scope certain layers out of unit testing; a `specs/qa/QA-*.md` plan may own visual or deploy-time criteria — check for one before flagging those as gaps.
- Never edit code, tests, or config — including to make a test pass or to add a missing test. Flag; don't fix.

## Output Format (specialized)

```
## Requirement Coverage

**Suite run:** *(not executed — static analysis only; tests audited for assertion content, not run)*

**Criteria:** X/Y covered · N weak · N uncovered · N manual · N pending operator

| Req | Criterion (abridged) | Test evidence | Run | Status |
|-----|----------------------|---------------|-----|--------|
| R1.1 | duplicate email → status 409 | `auth.test.ts:88` — asserts the status | 🛑 static only | ✅ Covered |
| R2.1 | resume restores values and step | `wizard.test.ts:41` — asserts values only | 🛑 static only | 🟠 Weak — current step not asserted |
| R3.1 | soft-deleted email reactivates | none found (whole test tree searched) | — | 🔴 Uncovered |
| E2.1 | dependency down 30s → retry | `client.test.ts:112` — mocks failure, asserts recovery | 🛑 static only | ✅ Covered |
| N1.1 | banner copy names one next action | result row `C4.1 / N1.1`: PASS, commit `1a2b3c4` | — | ✅ Covered — task check result |
| R4.1 | confirmation email arrives | result row `C5.2 / R4.1`: PENDING-OPERATOR | — | ⏳ Pending operator |
| N2.1 | banner copy reads correctly | QA plan case QA-7 | — | ⚠️ Manual — owned by QA plan |

**Orphan tests** (no requirement trace):
| Test | File:line | Likely intent |
|------|-----------|---------------|
| "caches lookups for 5 min" | `service.test.ts:203` | uncaptured inferred requirement — consider adding to REQ/ARCH |

**Orphan files** (changed, trace to no requirement):
| File | Likely intent |
|------|---------------|
| `src/legacy/cleanup.ts` | possible scope creep — no REQ-ID claims it |
```

Then write the counts line and the Findings Table of `_protocol.md`, with one row for each row above that is not ✅ or ⏳, and a severity from the Severity Calibration.

Zero-findings variant: the same header block with all criteria ✅, the counts line `**Counts:** 🔴 0 · 🟠 0 · 🟡 0 · 💭 0 · ⚠️ 0`, and `**Result:** ✅ Every criterion covered by an existing test with semantically matching assertions (static-only audit — tests were not executed).` The coverage checklist lists every criterion ID with its verdict and the suite-run line.
