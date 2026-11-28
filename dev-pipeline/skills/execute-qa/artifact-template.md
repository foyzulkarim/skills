# QA Results: <Title>

> **Plan:** [QA-<N>-<slug>.md](./QA-<N>-<slug>.md)
> **Issue:** #<N>                                  ← mirror the plan's row (GitHub `#123`, Jira `XYZ-123`); omit rows that do not apply

### Run <n> — YYYY-MM-DD, commit `<sha>`, environment <URL>

> **Video:** manifest `<path>`; full `<path>`; clips: CASE-01 `<path>` …     ← only when the run recorded video

| Case | Verdict | Evidence / Notes |
|---|---|---|
| CASE-01 | PASS | — |
| CASE-02 | PASS (judged) | Toast reads "Email notifications are now on" — names the setting, meets the criterion |
| CASE-03 | **FAIL** | Expected HTTP 403, got 404 — gate ordering regression |
| CASE-04 | PARTIAL | Criterion says "names the field"; message reads "Invalid input" — flagged for developer |

**Findings**

| ID | Severity | Description | file:line |
|---|---|---|---|
| F-1 | 🟠 High | <what broke and why> | `path/to/file.ext:123` |

**Run notes**
Plan errors found (not fixed), skipped-case reasons, environment quirks.
