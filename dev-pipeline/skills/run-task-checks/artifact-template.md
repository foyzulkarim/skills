# QA Results: [Feature / Bugfix Name]

> **Task checks:** [QA-<N>-<slug>.md](./QA-<N>-<slug>.md) _(for a QA plan, name this row **Plan**)_
> **Issue:** [#123 for a GitHub issue, XYZ-123 for a Jira key] _(omit this row entirely when there is no linked issue)_

_The file is created on the first run. Each later run adds a new section at the end. Never change or remove an earlier section. If the file has `### Run <n>` sections of a version before 8.0.0, leave them as they are._

## Run [attempt ID] · station [A, B, operator or manual] · commit [ID]

> **Environment:** [env name] · [base URL]
> **Evidence:** `.qa-evidence/<attempt ID>/` _(local, not in git)_
> **Video:** manifest `[path]` · full `[path]` · clips: C1.1 `[path]` … _(only when the run recorded video)_

| Row                    | Evidence | Status |
|------------------------|----------|--------|
| C1.1 / R1.1            | `[bash] [command]` printed `409`. Control: with [the change], it printed `201` | PASS |
| C1.1 / R1.2            | judged — the message reads "Sign in instead". Screenshot `[path]`, viewport 1280x720 | PASS |
| C1.2 / E1.1            | `[browser] expect-text "css=#error" …`: expected `…`, actual `…`. Screenshot `[path]` | FAIL |
| C2.1 / R2.2 [operator] | Steps 1 and 2 ran. Step 3 needs the developer | PENDING-OPERATOR |
| C3.1 / R3.1            | `env-check`: `QA_PASS_ADMIN` is absent from `.env.qa.local` | UNKNOWN, environment |

**Run notes**

_Environment problems and how to correct them, each `warning` of the driver, a `Rebound:` and its reason, and suggestions for new checks. A suggestion does not change a status._

---

_Rules for the results._

1. _**Section header.** The attempt ID, the station and the commit under test. With a second repository, one commit for each repository: `commit 1a2b3c4 · api 5d6e7f8`. In a `/build-feature` run, the station is `A`, `B` or `operator`, and only `chain.sh record` adds ` · complete` or ` · stopped` at the end of the header. With no controller, the station is `manual`, and the coordinator adds the word. A section with no `complete` is not a pass._
2. _**One row for each check and criterion,** in the order of the QA file: `C3.1 / R1.1`. An operator row keeps its `[operator]` mark._
3. _**Evidence before status.** Write the command and its output, or the path of the screenshot. For a failed browser command, name the screenshot that the driver saved. Remove each secret._
4. _**Judged rows.** The verifier writes the evidence, starting with `judged —`, and the status `pending`. The judge writes what it saw, and replaces `pending`. A `judge-visual` row names the screenshot and its viewport._
5. _**Negative control.** At the first `PASS` of an `assert` row, the evidence also has the control: the change, and the result that failed._
6. _**Status.** One of `PASS`, `FAIL`, `UNKNOWN, environment`, `UNKNOWN, plan`, `PENDING-OPERATOR`. No other word, and no "minor" exception. Only a row with the `[operator]` mark can be `PENDING-OPERATOR`._
7. _**A result is valid only for the commit in its header.** This is also true for an operator row._

_For a QA plan (a file with no `## T<n>:` group), use the same section, with these differences._

- _One row for each case, in plan order: the Row cell has the case ID (`CASE-01`)._
- _A case is `FAIL` if one `Expected` line fails. It is `UNKNOWN` if a line has no clear result, if a step cannot run as written, or if the developer decides to skip the case: write the reason. Before version 8.0.0, these were `PARTIAL` and `SKIPPED`._
- _A case that passes with a judged line: the evidence starts with `judged —` and quotes what the judge saw. Before version 8.0.0, this was `PASS (judged)`._
- _Add the findings below the table. Each finding has a severity and a `file:line`._

**Findings** _(QA plan only)_

| ID  | Severity | Description | file:line |
|-----|----------|-------------|-----------|
| F-1 | 🟠 High  | [what is wrong and why] | `path/to/file.ext:123` |
