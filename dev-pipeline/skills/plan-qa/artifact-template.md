# QA Plan: <Title>

> **Date:** YYYY-MM-DD
> **Issue:** #<N>                                  ← GitHub `#123`, Jira `XYZ-123` (no `#`); omit with no issue
> **Branch:** `<branch>`
> **Specs:** [REQ](…) · [ARCH](…) · [Review](…)   ← only links that exist (Review is optional — add only when /review has already produced a report)
> **Driver:** `qa-browser.mjs` (video on) + <shell tools>   ← fixed; never the Playwright MCP or another browser driver
> **Operator steps:** <count> — see §4
> **Results:** written by /execute-qa to `QA-RESULTS-<N>-<slug>.md`

## 0. Scope
One paragraph: what this plan covers and what it deliberately does not
(e.g. "covers the diff only — no full-site regression").

## 1. Shell Setup
The helpers agreed in Phase B, as runnable, idempotent commands for THIS
project's stack. The base URL is `QA_BASE_URL`; it comes from the run's env
file through `/execute-qa` — never set it here. Typical shapes: a database/state
query helper, a user-state setter per identity state, a state reader, an
HTTP login helper that writes a session/cookie jar, a browser login path.
Name them what the project would name them.

Write helpers for Bash. The executor passes them to `bash -s` with the env
file values already set.
- Define each command helper as a function. Quote variable expansions.
- Refer to shell credentials as `"$QA_USER_MEMBER"`. Use `env:QA_USER_MEMBER`
  only for a browser command that accepts an environment reference.
- Keep the browser run's file, base, and port out of the plan. The executor
  supplies them to the browser driver.
- Shell state does not persist between the executing agent's shell calls: say
  which setup lines each call must start with.
- A command that needs more than one line is a helper here; a case step calls
  it by its name (a table cell holds one line for each step).

## 2. Preconditions
Named P0, P1, … in priority order. P0 is always the environment check
(base URL answers, required env values resolve). Never list the
unit/integration suite here — CI gates it; QA does not re-run it.

| ID | Check | Command | Expected |
|---|---|---|---|
| P0 | Environment reachable | `curl -sf -o /dev/null "$QA_BASE_URL"` | Exit 0 |
| P1 | <env/config/server checks as agreed> | … | … |

A failed precondition stops the run. P0 red = the run does not begin.

## 3. Identities
One identity per driver — a second sign-in with the same identity on
another driver can invalidate the first session.

| Identity | Driver | Env names | Used for |
|---|---|---|---|
| `<test account>` | browser | `QA_USER_<ROLE>`, `QA_PASS_<ROLE>` | CASE-…, CASE-… |
| `<test account>` | bash | `<env names>` | CASE-…, CASE-… |

Use a name from the Env names column for each secret. Use `env:NAME` in a
browser command and a quoted Bash variable expansion in a shell command.

Any fixture commands to create them go here, before the first case.

## 4. Operator Handoffs
One row for each `[operator]` step. The instruction text is only in the step.

| Case | Step | Trigger |
|---|---|---|

## 4a. Lanes
One line per lane: lane → identity/identities → case IDs → why this lane is
separate. Lane 1 is the serial lane — the main agent runs it alone, before the
other lanes start; every operator-handoff and log-correlation case is pinned to it. A single-lane plan says so explicitly ("serial plan — one
lane") and executes without subagents or `--ctx`. No identity and no mutable
state may appear in more than one lane.

## 5–[N]. Cases by Area
One numbered section per logical area, each containing its case table:

| ID | Req | Driver | Operator | Steps | Expected |

- The **Req** column carries the REQ-ID(s) the case verifies — pipeline mode
  only; omit the column in general/bug mode.
- Case IDs are `CASE-NN` (`CASE-01`, `CASE-02`, …).
- Steps are tagged `[bash]`, `[browser]`, or `[operator]`; a step that can only run where the
  process is local (dev-log slicing, direct DB reads, seed scripts) is tagged
  `[bash local-only]` and gets a remote-equivalent `Guard:` when one exists.
- Browser steps are `qa-browser.mjs` commands with relative URLs (`goto /settings` —
  never a hardcoded host).
- In a cell, write `\|` for a `|` in a command and `<br>` between steps.
- Every Expected line is tagged with its tier: `[assert]`, `[judge]` with a
  written criterion, or `[judge-visual]` with a written criterion (the preceding
  step must capture the screenshot).

## N+1. Migration / Deploy Risk
Anything the test suite cannot reach: migration rehearsal, schema
changes, deployment ordering. Each step tagged [bash]. Same case table as
sections 5–[N]; the `CASE-NN` IDs continue the case numbers; every Expected line
is `[assert]`. No item → write "None".

| ID | Req | Driver | Operator | Steps | Expected |

## N+2. Regression Smoke
Touched-but-not-changed surfaces. One pass, no deep assertions: one `[assert]`
Expected line for each surface. Same case table; the `CASE-NN` IDs continue the
case numbers. No surface → write "None".

| ID | Req | Driver | Operator | Steps | Expected |

## N+3. Coverage Map
Every file in the diff, and the cases that cover it. A changed file with no
covering case is a gap: flag it — never leave it out.

| Changed in this PR | Covered by |
|---|---|
| `path/to/file.ext` | `CASE-NN`, `CASE-NN` |

## N+4. Out of Scope
What is deliberately skipped and why.
