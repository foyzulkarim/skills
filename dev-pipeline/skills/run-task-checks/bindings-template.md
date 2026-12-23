# Bindings: [Feature / Bugfix Name]

> **Task checks:** [QA-<N>-<slug>.md](./QA-<N>-<slug>.md)
> **Issue:** [#123 for a GitHub issue, XYZ-123 for a Jira key] _(omit this row entirely when there is no linked issue)_
> **Architecture:** specs/architecture/ARCH-<N>-<slug>.md

_A binding is the exact method that proves one row. The verifier writes it one time. A fresh agent audits it. After that, each run uses the same binding._

## Run setup

_Write this section one time, when you create the file. Each value comes from "Verification Access" in the ARCH: write the exact command from what it gives, such as the method, the path and the body of a request. If Verification Access gives no way to reach something, do not invent one: the rows that need it are `UNKNOWN`, plan._

### Start

- Start: `[the command that starts the app from this checkout]` _(or "none" for a plan with no running surface)_
- Running revision: `[how to read it, if the project can show it]` _(omit the line if it cannot)_

### Shell setup

_The helpers that the steps call, as Bash functions that you can run two times with the same result. Quote each variable. Shell state does not stay between two shell calls: name the lines that each call starts with. A command that needs more than one line is a helper here, and a step calls it by its name._

```bash
[helper functions]
```

### Preconditions

_A precondition checks the environment: the app answers, a tool exists. It does not check a state that the Setup states table makes. P0 is always the base URL. Do not list the unit or integration suite here._

| ID | Check | Command | Expected |
|----|-------|---------|----------|
| P0 | The base URL answers | `curl -sf -o /dev/null "$QA_BASE_URL"` | Exit 0 |
| P1 | [a tool or a service that the checks need] | `[command]` | [result] |

### Identities

_One identity for each driver. A second sign-in with the same identity on another driver can end the first session. Omit the table if no check signs in._

| Identity | Driver | Env names | Sign-in | Used for |
|----------|--------|-----------|---------|----------|
| `[test account]` | browser | `QA_USER_<ROLE>`, `QA_PASS_<ROLE>` | [the helper or the steps that sign in, from Verification Access] | C1.1, C2.1 |

### Setup states

_One row for each row of the `## Setup` table of the QA file, with the exact commands. Write "None" if that table has no row._

| State | Make | Reset |
|-------|------|-------|
| [name of the state, as in the QA file] | `[command]` | `[command]` |

## C1.1

> **Bound at:** [commit] · **Audit:** pending

| Row         | Steps | Assertion | Negative control |
|-------------|-------|-----------|------------------|
| C1.1 / R1.1 | 1. [bash] `[command] > "$QA_EVIDENCE/C1.1-before"`<br>2. [bash] `test "$([command])" = 409`  Guard: [what to do, not the simple thing] — [why] | Step 2 exits 0: the status is `409` | Worktree control: [the smallest change that breaks this row]. Step 2 exits 1 |
| C1.1 / R1.2 | 3. [bash] `test "$([command])" = "$(cat "$QA_EVIDENCE/C1.1-before")"` | Step 3 exits 0: the value equals the value of step 1 | The same worktree control: step 3 exits 1 |

## C2.1

> **Bound at:** [commit] · **Audit:** pending

| Row                    | Steps | Assertion | Negative control |
|------------------------|-------|-----------|------------------|
| C2.1 / R2.1            | 1. [browser] `goto /[path]`<br>2. [browser] `[driver command]`<br>3. [browser] `assert-visible "css=[selector]"`<br>4. [browser] `get-text "css=[selector]"` | Pass rule of R2.1, on the text of step 4 | none: judged |
| C2.1 / R2.2            | 5. [browser] `viewport 1280 720`<br>6. [browser] `screenshot "$QA_EVIDENCE/screens/C2.1-R2.2.png"` | Pass rule of R2.2, on the screenshot of step 6 | none: judged |
| C2.1 / R2.3 [operator] | 7. [browser] `console-errors`<br>8. [operator] [the step of the check, word for word]<br>9. [bash] `[command]` | Step 9 exits 0: [what the output must be] | none: operator |

---

_Rules for the bindings. The audit agent checks them._

1. _**One section for each check, one row for each `Expected` line.** The section heading is the check ID. The row ID is the check and the criterion: `C3.1 / R1.1`. An operator row keeps its `[operator]` mark. Keep the order of the QA file._
2. _**The rows of one check are one sequence.** Number the steps through the check. Write each step one time, in the first row that needs it. An assertion can name a step of an earlier row._
3. _**Observe the product:** the running app, a command, or stored data. A test that the implementer wrote is not sufficient as the only evidence._
4. _**One assertion for each property of the `Expected` line.** "The error is visible below the field" needs the correct element, its visibility and its text. `expect-text` and `get-text` do not prove that an element is visible: add `assert-visible`._
5. _**Use the exact values of the `Expected` line.** An assertion must not be weaker than the line. Add `--contains` only when the line says "contains"._
6. _**Steps.** Tag each step `[bash]`, `[browser]` or `[operator]`._
   - _A `[bash]` step passes when it exits 0. Write the comparison in the command, such as `test "$(…)" = 409`. Each `[bash]` step runs in its own shell call, so that the exit code of each step is known. A value that a later step needs goes into a file: `… > "$QA_EVIDENCE/<check>-<name>"`._
   - _A `[browser]` step is one driver command with its arguments, without the `node scripts/qa-browser.mjs` prefix, and with a relative URL (`goto /settings`)._
   - _Write a secret as `env:NAME` in a browser command and as a quoted variable in Bash, never as a value._
   - _In a table cell, write `\|` for a `|` in a command, and `<br>` between two steps._
7. _**Keep each step of the approved check.** A step of the check becomes one or more bound steps. Do not drop a step, an input or an `Expected` line. Use the Input of the check, with its exact data._
8. _**Guards.** If the simple step misleads in this project, write `Guard: <what to do> — <why>` on that step. Example: assert in the rendered page, not in the raw HTML, when the server sends the text in parts. A guard comes from "Observe" in Verification Access or from the code._
9. _**State.** A check must not depend on state that an earlier check made, unless the QA file says so in its `Needs:` line. The run makes and resets the states of the Setup states table. If a check can make other data, such as a new account, its last steps remove that data. This includes data that exists only when the product is wrong._
10. _**A step that can run only where the process is local** (a log file, a direct database read) has the tag `[bash local-only]`. Against a remote base, its row is `UNKNOWN`, environment, unless its `Guard:` names a remote command._
11. _**A `ui` task.** For a check of a task with `Verification: ui` in TASKS, and with a browser step: add `console-errors` as the last browser step, before an `[operator]` step. An error there fails each row of the check that ran._
12. _**Negative control, for each `assert` row.** The control proves that the assertion fails when the behavior is broken. Break only the behavior of that row, with the smallest change. One control can serve more than one row of a check, if it breaks each of them: name it in each row._
    - _**Worktree control, the first choice:** break the behavior in a temporary copy of the commit under test. `git worktree add --detach <temporary folder outside the repository> <commit>`, make the change there, start the app from that folder on another port, and run the steps of the row against it: `--base <url>` for the `exec` wrapper, and a second daemon with `--port` and `--base` for browser steps. Then stop that app, reset the data that the control changed, and remove the copy with `git worktree remove --force <folder>`. Never commit the change._
    - _**Input control, when a worktree control is not practical:** an input or a state for which the assertion must fail. A new worktree has no installed dependencies and no untracked config. The worktree control is not practical when the app cannot run two times, or when neither Verification Access nor the project shows how to prepare a second checkout and how to set its port. Example: for "an email in use returns 409", send an email that is not in use: the status is not `409`. Remove the data that the control made. Write why the worktree control was not practical._
13. _**Run the control at the first `PASS` of the row.** Record the baseline pass and the control failure in the evidence. A control that does not fail rejects the binding. A control that fails for another reason, such as an app that does not start, is not valid: the row is `UNKNOWN`, environment._
14. _**Judged rows** (`judge`, `judge-visual`) have no negative control: write `none: judged`. Their steps collect the evidence, and the pass rule is the assertion. A `judge` row reads its text with `get-text`. A `judge-visual` row sets the viewport that its criterion names, in the pass rule or in the observable result, then takes the screenshot into `"$QA_EVIDENCE/screens/<check>-<criterion>.png"`._
15. _**Operator rows.** The steps contain the `[operator]` step, word for word. If the control needs the operator step, write `none: operator`._
16. _**Audit field.** Write `pending`. Only the audit agent replaces it, with `PASS, YYYY-MM-DD` or `REJECTED, YYYY-MM-DD — <reason>`._
17. _**Do not change a binding after its audit.** If it no longer resolves, only the verifier can write it again, one time. Add `> **Rebound:** [commit] — [reason]` below the `Bound at` line, and set `Audit:` to `pending` again._
