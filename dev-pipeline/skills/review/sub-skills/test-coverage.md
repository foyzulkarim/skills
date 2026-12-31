# Test Coverage & Quality Check

_Read `_protocol.md` first._

**Scope:** test files and the production files they should cover.
**Report section title:** `Test Coverage & Quality`

## Severity Calibration

- 🔴 Critical: No tests for critical path / security-sensitive logic
- 🟠 High: Missing error scenario tests, untested public API
- 🟡 Medium: Missing edge case, flaky pattern, weak assertion
- 💭 Low: Naming inconsistency, minor structural improvement
- ⚠️ Manual: Cannot verify from code — developer must check manually

**This check owns test presence, test names, and assertion quality.** The code-quality check does not flag them. **Owned by other checks — do not flag them here:** in pipeline mode, a weak assertion in a test that proves a REQ criterion (requirement-coverage).

## Focus Areas

- Presence of unit tests for new/modified production code
- Edge case coverage (null, empty, boundary values, unexpected input)
- Error and exception scenario testing (what happens when things go wrong)
- Test isolation and independence (no shared mutable state, no order dependencies)
- Test names clearly describe the behavior being tested (not the implementation)
- Tests use the public interface, not internal helpers
- Arrange-Act-Assert pattern followed
- Mock appropriateness — mock at boundaries (external services, DB), not the thing being tested; assert outcomes, not the order of mock calls
- No flaky patterns (hardcoded timeouts, race conditions, external network dependencies)
- Assertions are specific, not just "expect result to exist" or `expect(true).toBe(true)`
- Regression test coverage for bug fixes — is there a test that would have caught the original bug?
- For each untested function or code path, provide a concrete example of what a test would look like

## In an `auto` run

This check always runs. Read each file of the `Changed tests:` line. It is a test or fixture that existed at the approval commit, or that a task added and that changed after the task was `done`. Use its history (`git log -p -- <path>`) when the Diff does not show the earlier content.

For each file, answer: did the change weaken or delete an assertion, a case or a fixture value to make a check pass?

- A weakened or deleted assertion, case or fixture value is 🟠 High. A row of `## Decisions` in TASKS does not change this: an implementer must not weaken a test to make a check pass. The developer decides after the run.
- A change that does not weaken the test is not a finding, such as a renamed selector, or an expected value that the plan states. Write it in the table, with the row of `## Decisions` that gives the reason, if there is one.

Write this table before the Findings Table, with one row for each file. With `Changed tests: none`, write "Changed tests: none".

| Changed test or fixture | Change | Result | Reason |
|-------------------------|--------|--------|--------|
| `tests/auth.test.ts` | status 409 → 422 | ✅ Not weaker | The value of criterion R1.2. Decision 2 in TASKS |

## Check-Specific Rules

- False-positive additions: an untested path may be covered by an integration test not visible in the diff; CLAUDE.md may intentionally skip unit tests for certain layers. In pipeline mode, tasks with `ui`/`checklist` verification modes only owe tests for their listed testable seams — don't demand full unit coverage the task spec never required.
- When suggesting a missing test, be concrete: provide the test name, the scenario, and the key assertion. Not "add tests for error handling" — but "add a test for `createUser` that verifies it throws `UserAlreadyExistsError` when the email is already registered."
- Checklist protocol addition: for each changed production file, identify the changed functions and check each has corresponding coverage.

## Comment Guidance

- Be specific: name the function, the scenario, and the missing assertion; provide a test stub where helpful.
