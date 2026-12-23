# Requirements: [Feature / Bugfix Name]

> **Date:** [today's date]
> **Issue:** [#123 for a GitHub issue, XYZ-123 for a Jira key] _(omit this row entirely when there is no linked issue — never `#none` or empty)_
> **Type:** [feature | bugfix | refactor | migration | infrastructure]
> **Source:** [verbal brief | PRD path | ticket key | RCA doc]
> **Phase:** 1 of 5 (Requirement Engineering)

## Summary

[2–3 sentences: what we're building or fixing, and why. A reader who has never
seen this project should understand the *what* and *why* from this section alone.]

## Problem & Motivation

[Why this work matters. Trigger (customer ask, incident, strategic bet).
Who benefits and how. What happens if we don't do it.]

## Root Cause

_(bugfix only — omit this section for every other type. Only "Cause" and "Evidence" may name files and functions; the rest stays in product terms.)_

**Symptom:** [what the user sees, and who sees it]

**Reproduction steps:**
1. [numbered steps from a known starting state]

**Expected behavior:** [one sentence, product terms]

**Actual behavior:** [one sentence, product terms]

**Cause:** [where and why the behavior is wrong — may name files and functions]

**Evidence:** [`file:line` citations, log lines, or a failing reproduction that the user confirmed]

## Users & Consumers

- [User type / consuming service] — [what they need from this]

## Functional Requirements

Each requirement is specific, testable, and assigned an ID for traceability. Its verifiable results are rows of the `## Criteria` table below.

| ID  | Requirement                                  |
|-----|----------------------------------------------|
| R1  | [specific behavior]                          |
| R2  | [specific behavior]                          |

## Non-Functional Requirements

| ID  | Requirement                                  |
|-----|----------------------------------------------|
| N1  | [performance / security / reliability]       |

## Behaviors & Domain Rules

[Organized by area, with subheadings if useful.]

**Why these rules matter:**
- [Explain the *why* behind each non-obvious rule — what it prevents or enables]
- [Note downstream impact — how this affects other features or parts of the system]

**Common mistakes:**
- [What a developer would likely get wrong on a first attempt]

## Edge Cases & Failure Modes

| ID  | Scenario                              | Decision                          | Rationale                          |
|-----|---------------------------------------|-----------------------------------|------------------------------------|
| E1  | [edge case description]               | [what should happen]              | [why]                              |
| E2  | [failure mode]                        | [how it should be handled]        | [why]                              |

## Criteria

_One observable result in each row. `/generate-tasks` and `/generate-task-checks` copy these rows, and a script checks the links. The rules:_

- _**ID:** `<source ID>.<n>`, such as `R1.2`. **Source:** one ID of the tables above (`R1`, `N1`, `E1`). Each source gets one or more rows._
- _**One result in one row.** "Returns 409 and names the field" is two rows._
- _**Exact.** Name the exact element, value or message. "Is rejected" is not sufficient if the result is status 409._
- _**Negative row.** Each `R` source gets a result that must not happen, stated with `no`, `not`, `never` or `cannot`. If there is none, write a `No negative row:` line below the table._
- _**Tier:** `assert` when a command or a test can decide the result (the default); `judge` for a quality of text or behavior; `judge-visual` for a result that is visible only in the rendered page. Do not use `judge` when `assert` is possible._
- _**Pass rule:** `—` for `assert`. For `judge` and `judge-visual`: `Pass if … Fail if …`, with one property, one example that passes and one that fails. Two readers must give the same verdict. For `judge-visual`, name the viewport, and the design file if one exists._
- _Write `\|` for a `|` in a cell. Do not change, reuse or renumber an ID after the plan is approved._

| ID   | Source | Tier   | Observable result                                    | Pass rule |
|------|--------|--------|------------------------------------------------------|-----------|
| R1.1 | R1     | assert | [one result, with the exact element, value or message] | —       |
| R1.2 | R1     | assert | [a result that must not happen]                      | —         |
| N1.1 | N1     | judge  | [one quality of text or behavior]                    | Pass if [one property, with an example]. Fail if [an example that fails] |
| E1.1 | E1     | assert | [the decision of the edge case, as one result]       | —         |

No negative row: [source ID] — [reason] _(one line for each `R` source with no negative row; omit when each has one)_

## Decisions Log

| #   | Decision                          | Alternatives Considered            | Chosen Because                     |
|-----|-----------------------------------|------------------------------------|------------------------------------|
| 1   | [decision]                        | [alternatives]                     | [reasoning]                        |

## Scope Boundaries

### In Scope
- [explicit inclusion]

### Out of Scope
- [explicit exclusion] (reason: [why deferred])

## Open Questions

- [Question that wasn't resolved in this session]
  - **Impact if unresolved:** [what happens if we guess]
  - **Suggested default:** [reasonable assumption to revisit later]

---
_This requirements document is the input for the **plan-architecture** skill (for a bugfix: the **generate-tasks** skill)._
_Next step: `/plan-architecture from: specs/requirements/REQ-<N>-<slug>.md`_
_Next step (bugfix only — replace the line above): `/generate-tasks from: specs/requirements/REQ-<N>-<slug>.md`_
