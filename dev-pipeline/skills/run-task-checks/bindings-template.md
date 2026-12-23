# Bindings: [Feature / Bugfix Name]

> **Task checks:** [QA-<N>-<slug>.md](./QA-<N>-<slug>.md)
> **Issue:** [#123 for a GitHub issue, XYZ-123 for a Jira key] _(omit this row entirely when there is no linked issue)_
> **Architecture:** specs/architecture/ARCH-<N>-<slug>.md

_A binding is the exact method that proves one row. The verifier writes it one time. A fresh agent audits it. After that, each run uses the same binding._

## Run setup

_Write this section one time, when you create the file. Each value comes from "Verification Access" in the ARCH. Do not invent a command: if Verification Access does not give it, the rows that need it are `UNKNOWN`, plan._

### Start

- Start: `[the command that starts the app from this checkout]` _(or "none" for a plan with no running surface)_
- Running revision: `[how to read it, if the project can show it]` _(omit the line if it cannot)_

### Shell setup

_The helpers that the steps call, as Bash functions that you can run two times with the same result. Quote each variable. Shell state does not stay between two shell calls: name the lines that each call starts with. A command that needs more than one line is a helper here, and a step calls it by its name._

```bash
[helper functions]
```

### Preconditions

_P0 is always the environment check. Do not list the unit or integration suite here._

| ID | Check | Command | Expected |
|----|-------|---------|----------|
| P0 | The base URL answers | `curl -sf -o /dev/null "$QA_BASE_URL"` | Exit 0 |
| P1 | [the data or the state that the checks need] | `[command]` | [result] |

### Identities

_One identity for each driver. A second sign-in with the same identity on another driver can end the first session._

| Identity | Driver | Env names | Used for |
|----------|--------|-----------|----------|
| `[test account]` | browser | `QA_USER_<ROLE>`, `QA_PASS_<ROLE>` | C1.1, C2.1 |

## C1.1

> **Bound at:** [commit] · **Audit:** pending

| Row         | Steps | Assertion | Negative control |
|-------------|-------|-----------|------------------|
| C1.1 / R1.1 | 1. [bash] `[command]`<br>2. [browser] `[driver command]`  Guard: [what to do, not the simple thing] — [why] | [what the output must be, with the exact values of the `Expected` line] | [the change that breaks the behavior, and the result that must fail] |
| C1.1 / R1.2 | 1. [browser] `viewport 1280 720`<br>2. [browser] `screenshot "$QA_EVIDENCE/screens/C1.1-R1.2.png"` | Pass rule of R1.2 | none: judged |

## C2.1

> **Bound at:** [commit] · **Audit:** pending

| Row                    | Steps | Assertion | Negative control |
|------------------------|-------|-----------|------------------|
| C2.1 / R2.2 [operator] | 1. [browser] `[driver command]`<br>2. [operator] [the step of the check, word for word]<br>3. [bash] `[command]` | [what the output must be] | none: operator |

---

_Rules for the bindings. The audit agent checks them._

1. _**One section for each check, one row for each `Expected` line.** The section heading is the check ID. The row ID is the check and the criterion: `C3.1 / R1.1`. An operator row keeps its `[operator]` mark. Keep the order of the QA file._
2. _**Observe the product:** the running app, a command, or stored data. A test that the implementer wrote is not sufficient as the only evidence._
3. _**One assertion for each property of the `Expected` line.** "The error is visible below the field" needs the correct element, its visibility and its text. `expect-text` does not prove that an element is visible: add `assert-visible`._
4. _**Use the exact values of the `Expected` line.** An assertion must not be weaker than the line. Add `--contains` only when the line says "contains"._
5. _**Steps.** Tag each step `[bash]`, `[browser]` or `[operator]`. A `[browser]` step is one `qa-browser.mjs` command line, with a relative URL (`goto /settings`). Write a secret as `env:NAME` in a browser command and as a quoted variable in Bash, never as a value. In a table cell, write `\|` for a `|` in a command, and `<br>` between two steps._
6. _**Keep each step of the approved check.** A step of the check becomes one or more bound steps. Do not drop a step, an input or an `Expected` line. Use the Input of the check, with its exact data._
7. _**Guards.** If the simple step misleads in this project, write `Guard: <what to do> — <why>` on that step. Example: assert in the rendered page, not in the raw HTML, when the server sends the text in parts. A guard comes from "Observe" in Verification Access or from the code._
8. _**Reset and order.** A check must not depend on state that an earlier check made, unless the QA file says so in its `Needs:` line. Use the Reset column of the `## Setup` table._
9. _**A step that can run only where the process is local** (a log file, a direct database read) has the tag `[bash local-only]`. Against a remote base, its row is `UNKNOWN`, environment, unless its `Guard:` names a remote command._
10. _**Negative control, for each `assert` row.** Break the behavior in a temporary worktree of the commit under test: `git worktree add --detach <temporary folder> <commit>`, make the change there, start the app from that folder on another port, and run the steps of the row against it with `--base`. The assertion must fail there. Remove the worktree after the control. When that is not practical, use an input or a state that must fail. Write the change and the result that must fail._
11. _**Run the control at the first `PASS` of the row.** Record the baseline pass and the control failure in the evidence. A control that does not fail rejects the binding. A control that fails for another reason, such as an app that does not start, is not valid: the row is `UNKNOWN`, environment._
12. _**Judged rows** (`judge`, `judge-visual`) have no negative control: write `none: judged`. Their steps collect the evidence, and the pass rule is the assertion. A `judge-visual` row sets the viewport that its pass rule names, then takes the screenshot into `"$QA_EVIDENCE/screens/<check>-<criterion>.png"`._
13. _**Operator rows.** The steps contain the `[operator]` step. If the control needs the operator step, write `none: operator`._
14. _**Audit field.** Write `pending`. Only the audit agent replaces it, with `PASS, YYYY-MM-DD` or `REJECTED, YYYY-MM-DD — <reason>`._
15. _**Do not change a binding after its audit.** If it no longer resolves, only the verifier can write it again, one time. Add `> **Rebound:** [commit] — [reason]` below the `Bound at` line, and set `Audit:` to `pending` again._
