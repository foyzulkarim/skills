# Retro: why a pipeline review failed, and what prevents it

> **Date:** 2026-12-23
> **Issue:** #57
> **Status:** input for the architecture. The first plan (gates in version 7.1.0) is replaced by `ARCH-57-unattended-implementation-criteria.md`.
> **Source:** one feature run in a private consumer project. Names, paths and domain details are removed. The numbers are from that run.

**Goal:** no product defect and no untested requirement at review time. "The review never fails" is not the goal.

## What happened

- The run had 23 tasks in one pull request.
- The review verdict was **FAIL**: 0 Critical, 5 High, 9 Medium, 9 Low, 3 Manual.
- No High finding was a confirmed product defect. No finding came from a wrong architecture decision.
- An earlier review in the same project also failed with no production defect.

## Where the 14 High and Medium findings started

This table is a judgment, not a measurement.

| Origin                        | Count | Type of finding                                                                    |
| ----------------------------- | ----- | ---------------------------------------------------------------------------------- |
| Implementation and its checks | 7     | A duplicate UI key, a wrong filter, a wrong order, 4 duplication or double reads   |
| Task spec                     | 5     | A false statement about existing data, weak or missing edge case tests, test data that did not reach a branch |
| Requirement wording           | 1     | The text did not say which element gets the colour                                 |
| Pipeline order                | 1     | A visual check needs a push before it can pass                                     |

## Root causes

| #   | Cause                                                | Evidence                                                                     | Answer in the architecture                           |
| --- | ---------------------------------------------------- | ---------------------------------------------------------------------------- | ---------------------------------------------------- |
| 1   | The author of the code chose its own mutation checks | It ran 29. The review still found 2 untested lines                           | `run-task-checks` chooses them                       |
| 2   | A test existed but was weak                          | An edge case test asserted only that the last step works                     | One row for each result, plan challenge              |
| 3   | A criterion became a weaker proxy                    | "No sample content in the product" became a search for 2 fixed names         | Plan challenge: "Which wrong code would pass?"       |
| 4   | No quality pass during implementation                | 4 duplication or double-read findings                                        | The review quality check, then the fix loop          |
| 5   | The requirement was ambiguous                        | A style rule that two readers can apply to two elements                      | Cold read, exact element in each row                 |
| 6   | The run did not follow the `implement` skill         | 0 subagents, and 1 commit for 23 tasks                                       | The approval grants both. `chain.sh check` finds a skip |
| 7   | The pipeline order made a High finding certain       | Visual baselines need a push                                                 | An operator step in the report                       |

**Cause 6 is probable, not proven.** Three instructions conflicted with "one subagent and one commit for each task":

- The run started with a goal that said not to pause.
- The user instructions did not permit commits without a request.
- The harness told the model not to start agents unless the user asks.

## The four gates

| Gate | Content                                               | Result                                                              |
| ---- | ----------------------------------------------------- | ------------------------------------------------------------------- |
| 1    | A script checks that each requirement ID has a case   | Kept, for each criterion row (step 2)                               |
| 2    | Console errors fail the tests and the `ui` check      | `ui` cases assert `console-errors`. Test setup stays in the project |
| 3    | A statement about existing code cites `file:line`     | Kept, as a rule. No script can check that the statement is true     |
| 4    | A pending operator step is not a High finding         | Kept, as `PENDING-OPERATOR`                                         |

An analysis showed that these gates alone prevent 2 of the 14 findings. The other findings need better criteria.

### Gate 1: a tag is not an assertion

The result of the ID check depends on what counts as cover:

| Rule                                      | IDs with no cover |
| ----------------------------------------- | ----------------- |
| A tag, or an ID in the task's header line | 7                 |
| Only a `(verifies …)` tag on a case       | 9                 |

- Use the second rule. A header line is not a case.
- One edge case passed both rules, but its test was weak. A script cannot find this.

### Gate 2: passing tests can hide errors

- Before the fix, 963 tests passed, and 28 of them wrote to stderr. The default test output hid this.
- The project then made each test fail on `console.error`. With the defect restored, 21 tests failed. With the fix, all 584 tests in that scope passed.
- A warning does not fail this gate. Tests outside the UI setup are not covered.

### Gate 4: do not hide a red build

If a pending step is not High, a review can pass while a CI job is red. The report must say that the work is not ready to merge, and list the steps.

## Use in the next steps

| Step | Item                                                                                                       |
| ---- | ---------------------------------------------------------------------------------------------------------- |
| 2    | Test that `check-criteria.sh` rejects a range in a tag, such as `R1.1–R1.3`                                |
| 2    | Test that an ID in the `Satisfies REQs` line alone does not count as a case                                |
| 3    | A custom browser script must collect console errors, not only page errors                                  |
| 3    | Find out if a static component build hides development warnings (not verified)                             |
| 4    | `task-completion.md` and `requirement-coverage.md`: use the same rule for a pending operator step          |
| 4    | Keep High for missing code, a missing test, or missing evidence that the agent can produce                 |
| 4    | Tell each review check to read only. One check ran mutations without a request for 14 minutes, and its first results were wrong |

## Limits of this retro

- It covers one run. Only one earlier review was compared.
- The session logs of the requirements and architecture phases were not read.
- The effect of the model is not known, because there is no comparable run.
- Cost of the review: 8 checks used about 1.35 million subagent tokens.
