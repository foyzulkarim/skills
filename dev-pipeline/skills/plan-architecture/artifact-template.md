# Architecture: [Feature / System Name]

> **Date:** [today's date]
> **Issue:** [#123 for a GitHub issue, XYZ-123 for a Jira key] _(omit this row entirely when there is no linked issue — never `#none` or empty)_
> **Phase:** 2 of 5 (System Architecture)
> **Requirements source:** [path to REQ-*.md, or "Standalone brief — see Inferred Requirements"]
> **Tasks:** specs/tasks/TASKS-<N>-<slug>.md _(use `specs/tasks/TASKS-<slug>.md` when there is no linked issue — never omit this row; it is how implement and review resolve the task specs)_
> **Type:** [feature | bugfix | refactor | migration | infrastructure]

## Architecture Summary

[3–5 sentences: the shape of the solution. A reader who has the REQ in hand
should understand the *how* from this section alone.]

## Inferred Requirements (if Mode B / no REQ)

[Only present when no REQ-*.md exists. Capture the requirements implicit in
the brief so downstream skills have something to trace tasks against.]

| ID  | Inferred Requirement              | Source                              |
|-----|-----------------------------------|-------------------------------------|
| R1  | [requirement]                     | [brief paragraph / ticket / etc.]   |

## Criteria

_Only present when no REQ-*.md exists. With a REQ, the Criteria table is in the REQ: do not copy it here. One observable result in each row. The rules:_

- _**ID:** `<source ID>.<n>`, such as `R1.2`. **Source:** one ID of the Inferred Requirements table. Each source gets one or more rows._
- _**One result in one row.** "Returns 409 and names the field" is two rows._
- _**Exact.** Name the exact element, value or message._
- _**Negative row.** Each `R` source gets a result that must not happen, stated with `no`, `not`, `never` or `cannot`. If there is none, write a `No negative row:` line below the table._
- _**Tier:** `assert` when a command or a test can decide the result (the default); `judge` for a quality of text or behavior; `judge-visual` for a result that is visible only in the rendered page._
- _**Pass rule:** `—` for `assert`. For `judge` and `judge-visual`: `Pass if … Fail if …`, with one property, one example that passes and one that fails. For `judge-visual`, name the viewport._
- _Write `\|` for a `|` in a cell. Do not change, reuse or renumber an ID after the plan is approved._

| ID   | Source | Tier   | Observable result                                    | Pass rule |
|------|--------|--------|------------------------------------------------------|-----------|
| R1.1 | R1     | assert | [one result, with the exact element, value or message] | —       |
| R1.2 | R1     | assert | [a result that must not happen]                      | —         |

No negative row: [source ID] — [reason] _(one line for each `R` source with no negative row; omit when each has one)_

## High-Level Structure

[ASCII diagram or text description: layers, services, data flow, what's added
vs modified in the existing system.]

## Tech Choices

| Area           | Decision                | Alternatives Considered    | Rationale                         |
|----------------|-------------------------|----------------------------|-----------------------------------|
| [framework]    | [choice]                | [alternatives]             | [why]                             |
| [storage]      | [choice]                | [alternatives]             | [why]                             |

## Patterns & Conventions

- **[Pattern]** — applied because [reason]; affects [which parts]
- **[Convention]** — from CLAUDE.md / existing code; followed throughout

## Data Models

### [Entity Name]

**Purpose:** [what it represents]

**Key fields:**
| Field          | Type / Constraint           | Notes                              |
|----------------|-----------------------------|------------------------------------|
| [field]        | [type, required/optional]   | [why it matters]                   |

**Relationships:**
- [related entity] — [cardinality, FK direction]

**Lifecycle:**
- [created when] → [transitions] → [archived / deleted when]

## API Contracts / Interfaces

### [Component / Service / Module Name]

**Boundary:** [HTTP API | library API | internal module | event producer/consumer]

**Operations:**

| Method/Op   | Path / Signature           | Purpose            | Errors / Returns                  |
|-------------|----------------------------|--------------------|-----------------------------------|
| [op]        | [signature]                | [what it does]     | [success + error cases]           |

**Auth requirements:** [who can call this]

## Module Boundaries

| Module / Package         | Responsibility                       | Allowed Dependencies              |
|--------------------------|--------------------------------------|-----------------------------------|
| [name]                   | [what it owns]                       | [what it can import]              |

## Change Footprint

_The concrete answer to "where does this land in the codebase?" — produced during the Phase D2 walk. Write one exact path in backticks in each row: each task names the New, Modified and Deleted paths in its footprint slice, and a script compares them. Leave a table with no file empty, or omit the "Deleted / replaced" table: do not write a "None" row, because the script reads each row as a path. A path in another repository starts with the name of that repository, such as `api:src/routes/profile.ts`. Each statement about existing code cites `file:line`._

### New files / modules

| Path                                | Purpose                              | Pattern reference                  |
|-------------------------------------|--------------------------------------|------------------------------------|
| `src/...`                           | [what it owns]                       | [existing file to mirror]          |

### Modified files / modules

| Path                                | What changes here                                      |
|-------------------------------------|--------------------------------------------------------|
| `src/...`                           | [one-line description of the change]                   |

### Deleted / replaced

| Path                                | Reason                                                 |
|-------------------------------------|--------------------------------------------------------|
| `src/...`                           | [why it goes away / what replaces it]                  |

### Touched but not changed (silent-regression hotspots)

| Path                                | Why it matters                                         |
|-------------------------------------|--------------------------------------------------------|
| `src/...`                           | [what behavior it depends on that's shifting]          |

## Areas of Impact

_Broader-than-files impact — modules, services, teams, contracts, cross-cutting effects._

| Area                                | Impact                                | Risk (L/M/H) | Why                       |
|-------------------------------------|---------------------------------------|--------------|---------------------------|
| [module / service / team / system]  | [what changes for them]               | [L/M/H]      | [one-line rationale]      |

**Contract changes:** [list any external/public contract that shifts — API responses, event payloads, public types — and which consumers depend on it.]

**Cross-cutting ripples:** [auth, telemetry, migrations, feature flags, build/deploy — anything that this change reaches into outside the primary modules.]

## Cross-Cutting Concerns

- **Errors:** [propagation, retry, surfacing strategy]
- **Logging & metrics:** [what, level, fields]
- **Auth / authz:** [check location, mechanism]
- **Performance:** [budgets, caching, query patterns]
- **Security:** [validation boundaries, data classification, secrets]
- **Migrations / rollout:** [deployment plan, backward-compat]

## Verification Access

_How an independent agent observes each criterion, with no developer at the screen. Each criterion needs a way to observe it. Never write a secret value: write the env name._

| Part                 | Content                                                                                              |
|----------------------|------------------------------------------------------------------------------------------------------|
| Start                | [the command that starts the app from a checkout, and how to read the running revision — or "none" when the plan has no running surface] |
| Suite                | [the commands for the build and the full test suite]                                                 |
| Observe              | [how to observe each kind of result: routes, pages, logs, database reads; stable hooks such as test IDs, if the project has a convention] |
| Data                 | [test data, accounts and identities, with env names]                                                 |
| Reset                | [what to clean between checks]                                                                       |
| Environment          | [the environments that a check can use — never production, and never one that shares production data] |
| Approved risky steps | [each irreversible or H-risk step that the developer approves for an unattended run, or "None"]      |
| Operator steps       | [each step that only the developer can do, or "None" — replace it with test access when that is possible] |
| Repositories         | [each other repository that a task changes, by name, or "None"]                                      |

## Architecture Criteria

_Omit this section when a criterion of the requirements can prove each task. Use it for a task with no result that a user can see, such as a migration. Use it also for work that must preserve behavior (a refactor, a dependency update, a docs change): name the tests that prove it. The columns and the rules are those of the Criteria table. The ID is `AC1`, `AC2`. The Source is the requirement that the row serves or protects._

| ID  | Source | Tier   | Observable result                                                             | Pass rule |
|-----|--------|--------|-------------------------------------------------------------------------------|-----------|
| AC1 | R1     | assert | [the migration applies to the current schema]                                 | —         |
| AC2 | R2     | assert | [the existing tests in `tests/parser/` pass, and the task changes none of them] | —       |

## Architecture Decisions Log

| #   | Decision                          | Alternatives                     | Chosen Because                  | Satisfies REQs |
|-----|-----------------------------------|----------------------------------|---------------------------------|----------------|
| A1  | [decision]                        | [alternatives]                   | [reasoning]                     | R1, R3         |
| A2  | [decision]                        | [alternatives]                   | [reasoning]                     | R2             |

## Risk & Stress-Test Scenarios

### Forward — runtime failure scenarios

| Scenario                              | How the Design Handles It                            |
|---------------------------------------|------------------------------------------------------|
| [failure / edge / scale scenario]     | [response, or "GAP — see Open Questions"]            |

### Backward — regression risk per touched area (brownfield only)

| Touched area (from Change Footprint)  | What could regress                | How we'd know / mitigation         |
|---------------------------------------|-----------------------------------|------------------------------------|
| [path or module]                      | [existing behavior at risk]       | [test, monitor, or design choice]  |

## Open Questions

- [Question that wasn't resolved in this session]
  - **Impact if unresolved:** [what happens if we guess]
  - **Suggested default:** [reasonable assumption to revisit]

## Out of Scope

- [explicit exclusion] (reason: [why deferred])

