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

Each requirement is specific, testable, and assigned an ID for traceability.

| ID  | Requirement                                  | Acceptance Criterion                              |
|-----|----------------------------------------------|---------------------------------------------------|
| R1  | [specific behavior]                          | [verifiable done signal]                          |
| R2  | [specific behavior]                          | [verifiable done signal]                          |

## Non-Functional Requirements

| ID  | Requirement                                  | Acceptance Criterion                              |
|-----|----------------------------------------------|---------------------------------------------------|
| N1  | [performance / security / reliability]       | [verifiable measurement]                          |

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
