#!/usr/bin/env bash
# Tests for check-criteria.sh. Each test copies one valid plan into a disposable
# folder, changes one thing, and checks the exit code and the message.
# The valid plan is the example of docs/criterion-format.md.
set -euo pipefail

skills="$(cd "$(dirname "$0")/../dev-pipeline/skills" && pwd)"
script="$skills/generate-task-checks/check-criteria.sh"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

REQ=specs/requirements/REQ-7-reject-duplicate.md
ARCH=specs/architecture/ARCH-7-reject-duplicate.md
TASKS=specs/tasks/TASKS-7-reject-duplicate.md
QA=specs/qa/QA-7-reject-duplicate.md
name=setup
count=0

# ---- The copies of the script are identical
for copy in generate-tasks challenge-plan; do
  cmp -s "$script" "$skills/$copy/check-criteria.sh" || fail "$copy/check-criteria.sh differs from generate-task-checks/check-criteria.sh"
done
if [ -f "$skills/build-feature/check-criteria.sh" ]; then
  cmp -s "$script" "$skills/build-feature/check-criteria.sh" || fail 'build-feature/check-criteria.sh differs'
fi

# ---- The valid plan
mkdir -p "$tmp/base/specs/requirements" "$tmp/base/specs/architecture" "$tmp/base/specs/tasks" "$tmp/base/specs/qa"

cat > "$tmp/base/$REQ" << 'EOF'
# Requirements: Reject a duplicate email

> **Date:** 2026-12-23
> **Issue:** #7
> **Type:** feature

## Functional Requirements

| ID | Requirement |
| --- | --- |
| R1 | A person cannot register an email that is in use |
| R2 | The duplicate email error helps the person continue |

## Edge Cases & Failure Modes

| ID | Scenario | Decision | Rationale |
| --- | --- | --- | --- |
| E1 | The email differs only in letter case | Treat as duplicate | It is one mailbox |

## Criteria

| ID | Source | Tier | Observable result | Pass rule |
| --- | --- | --- | --- | --- |
| R1.1 | R1 | assert | Registration with an email in use returns status 409 | — |
| R1.2 | R1 | assert | The rejected registration creates no account | — |
| R2.1 | R2 | judge | The error below the email field gives a next step | Pass if it names one next action, such as "Sign in instead". Fail if it only states the problem, such as "Invalid email" |
| E1.1 | E1 | assert | Registration with an email that differs only in letter case returns status 409 | — |

No negative row: R2 — it only defines the text of an error.
EOF

cat > "$tmp/base/$ARCH" << 'EOF'
# Architecture: Reject a duplicate email

> **Date:** 2026-12-23
> **Issue:** #7
> **Requirements source:** specs/requirements/REQ-7-reject-duplicate.md
> **Tasks:** specs/tasks/TASKS-7-reject-duplicate.md
> **Type:** feature

## Change Footprint

### New files / modules

| Path | Purpose | Pattern reference |
| --- | --- | --- |

### Modified files / modules

| Path | What changes here |
| --- | --- |
| `src/services/registration.ts` | Reject an email in use |
| `src/pages/register/form.tsx` | Show the error below the email field |

### Touched but not changed (silent-regression hotspots)

| Path | Why it matters |
| --- | --- |
| `src/services/login.ts` | It reads the same account table |

## Architecture Decisions Log

| # | Decision | Alternatives | Chosen Because | Satisfies REQs |
| --- | --- | --- | --- | --- |
| A1 | Compare emails in lower case | A database collation | No migration | R1 |
EOF

cat > "$tmp/base/$TASKS" << 'EOF'
# Tasks

> **Date:** 2026-12-23
> **Issue:** #7

## Task T1: Reject a duplicate email

> **Status:** not started
> **Verification:** tdd
> **Depends on:** None
> **Satisfies:** R1.1, R1.2, E1.1
> **Footprint slice:** Modified: `src/services/registration.ts`

### Test Plan

#### Test Scenarios

- **T1.1 rejects an email in use** — GIVEN an account with the email WHEN a person registers with it THEN the response is 409 and the number of accounts does not change _(verifies R1.1, R1.2)_
  - Input: existing `ana@example.com`; new `ana@example.com`
- **T1.2 ignores letter case** — GIVEN an account with the email WHEN a person registers with a different letter case THEN the response is 409 _(verifies E1.1)_
  - Input: existing `ana@example.com`; new `Ana@Example.com`

### Files Expected

**Modified files:**
- `src/services/registration.ts` (reject an email in use)

**Must NOT modify:**
- `src/services/login.ts` (silent-regression hotspot)

## Task T2: Show a helpful duplicate error

> **Status:** not started
> **Verification:** ui
> **Depends on:** T1
> **Satisfies:** R2.1
> **Footprint slice:** Modified: `src/pages/register/form.tsx`

### Verification Checklist

- **T2.1 the error below the email field** — expected: the text names one next action _(verifies R2.1)_
  - Input: existing `ana@example.com`; new `ana@example.com`

### Files Expected

**Modified files:**
- `src/pages/register/form.tsx` (show the error)

## Decisions

None.
EOF

cat > "$tmp/base/$QA" << 'EOF'
# Task checks: Reject a duplicate email

> **Date:** 2026-12-23
> **Issue:** #7

## Setup

| State | How to make it | Reset |
| --- | --- | --- |
| Account `ana@example.com` | The seed command in Verification Access | Delete the account |

## T1: Reject a duplicate email

### C1.1: A duplicate email is rejected

- Verifies: R1.1, R1.2
- Covers: T1.1
- Needs: Account `ana@example.com`
- Input: existing `ana@example.com`; new `ana@example.com`
- Steps:
  1. Count the accounts.
  2. Send a registration with the new email.
  3. Count the accounts again.
- Expected:
  - R1.1: the response status is 409
  - R1.2: the two counts are the same

### C1.2: Letter case does not make a new email

- Verifies: E1.1
- Covers: T1.2
- Needs: Account `ana@example.com`
- Input: existing `ana@example.com`; new `Ana@Example.com`
- Steps:
  1. Send a registration with the new email.
- Expected:
  - E1.1: the response status is 409

## T2: Show a helpful duplicate error

### C2.1: The error helps the person continue

- Verifies: R2.1
- Covers: T2.1
- Needs: Account `ana@example.com`
- Input: existing `ana@example.com`; new `ana@example.com`
- Steps:
  1. Open the registration page.
  2. Register with the new email.
  3. Read the error below the email field.
- Expected:
  - R2.1: Pass if it names one next action, such as "Sign in instead". Fail if it only states the problem, such as "Invalid email"

## Challenge log

| # | Source | Check | Wrong code that passes, or gap | Resolution |
| --- | --- | --- | --- | --- |
| 1 | R1 | C1.1 | Code that rejects only an email with no space at the end | accepted: the form removes spaces before it sends |
| 2 | R2 | C2.1 | An error text in a hidden element | corrected R2.1: "below the email field" means visible there |
| 3 | R2 | — | No gap found. C2.1 runs the full path | covered by C2.1 |
EOF

# ---- Helpers
t() { # Start one test with a new copy of the valid plan.
  name=$1
  count=$((count + 1))
  rm -rf "$tmp/case"
  cp -R "$tmp/base" "$tmp/case"
}
edit() { # $1 = file, $2 = text (must be in exactly one line), $3 = new text
  OLD=$2 NEW=$3 awk '
    (i = index($0, ENVIRON["OLD"])) { $0 = substr($0, 1, i - 1) ENVIRON["NEW"] substr($0, i + length(ENVIRON["OLD"])); n++ }
    { print }
    END { exit n == 1 ? 0 : 1 }' "$tmp/case/$1" > "$tmp/edit" || fail "$name: the fixture edit did not match one line: $2"
  mv "$tmp/edit" "$tmp/case/$1"
}
drop() { # $1 = file, $2 = text (must be in exactly one line). Delete that line.
  OLD=$2 awk '
    index($0, ENVIRON["OLD"]) { n++; next }
    { print }
    END { exit n == 1 ? 0 : 1 }' "$tmp/case/$1" > "$tmp/edit" || fail "$name: the fixture drop did not match one line: $2"
  mv "$tmp/edit" "$tmp/case/$1"
}
check() { # $1 = expected exit code, then the options of the script
  local want=$1 got=0
  shift
  (cd "$tmp/case" && bash "$script" "$@" "$ARCH") > "$tmp/out" 2>&1 || got=$?
  [ "$got" -eq "$want" ] || { cat "$tmp/out" >&2; fail "$name: exit code $got, expected $want"; }
}
says() { grep -Fq -- "$1" "$tmp/out" || { cat "$tmp/out" >&2; fail "$name: the output does not have: $1"; }; }

# ---- The valid plan passes in each mode
t 'valid plan'
check 0; says 'OK (4 criteria, 2 tasks, 3 cases, 3 checks, 3 challenge log rows)'
check 0 --no-challenge-log
check 0 --tasks-only; says 'OK (4 criteria, 2 tasks, 3 cases)'

t 'tasks-only needs no QA file'
rm "$tmp/case/$QA"
check 0 --tasks-only
check 2; says 'the QA file does not exist'

t 'usage errors'
check 2 --unknown; says 'unknown option'
(cd "$tmp/case" && bash "$script" specs/architecture/ARCH-missing.md) > "$tmp/out" 2>&1 && fail 'a missing ARCH passed'
says 'the ARCH file does not exist'
drop "$ARCH" '> **Tasks:**'
check 2; says "no '> **Tasks:**' row"

# ---- Criteria table
t 'no Criteria table'
edit "$REQ" '## Criteria' '## Other'
check 1 --tasks-only; says 'there is no Criteria table'

t 'different columns'
edit "$REQ" '| Observable result | Pass rule |' '| Observable result | Rule |'
check 1 --tasks-only; says 'the columns of the table are not'

t 'duplicated criterion ID'
edit "$REQ" '| E1.1 | E1 |' '| R1.1 | R1 |'
check 1 --tasks-only; says 'R1.1: the criterion ID is duplicated'

t 'wrong form of a criterion ID'
edit "$REQ" '| E1.1 | E1 |' '| E1-1 | E1 |'
check 1 --tasks-only; says 'E1-1: the ID does not have the form'

t 'ID does not start with its source'
edit "$REQ" '| R1.2 | R1 |' '| R1.2 | R2 |'
check 1 --tasks-only; says 'R1.2: the ID does not start with its source ID `R2`'

t 'source with no row'
edit "$REQ" '| R2 | The duplicate email error helps the person continue |' $'| R2 | The duplicate email error helps the person continue |\n| R3 | A person can sign in after a rejection |'
check 1 --tasks-only; says 'R3: the source has no row in a Criteria table'

t 'row with an unknown source'
edit "$REQ" '| E1 | The email differs only in letter case' '| E2 | The email differs only in letter case'
check 1 --tasks-only; says 'E1.1: the source `E1` is not a row'

t 'R source with no negative row and no line'
drop "$REQ" 'No negative row: R2'
check 1 --tasks-only; says 'R2: the source has no negative row'

t 'negative row needs a negation word'
edit "$REQ" 'The rejected registration creates no account' 'The rejected registration keeps the number of accounts'
check 1 --tasks-only; says 'R1: the source has no negative row'

t 'unknown tier'
edit "$REQ" '| R1.1 | R1 | assert |' '| R1.1 | R1 | guess |'
check 1 --tasks-only; says 'R1.1: the tier `guess` is not'

t 'judge row with no Fail if'
edit "$REQ" ' Fail if it only states the problem, such as "Invalid email" |' ' |'
check 1 --tasks-only; says 'R2.1: a `judge` row needs a pass rule'

t 'architecture criterion'
printf '\n## Architecture Criteria\n\n| ID | Source | Tier | Observable result | Pass rule |\n| --- | --- | --- | --- | --- |\n| AC1 | R1 | assert | The existing tests in `tests/login/` pass | — |\n' >> "$tmp/case/$ARCH"
edit "$TASKS" '> **Satisfies:** R1.1, R1.2, E1.1' '> **Satisfies:** R1.1, R1.2, E1.1, AC1'
edit "$TASKS" '- **T1.2 ignores letter case**' $'- **T1.3 keeps the login tests** — expected: the tests in `tests/login/` pass _(verifies AC1)_\n  - Input: none\n- **T1.2 ignores letter case**'
check 0 --tasks-only; says 'OK (5 criteria, 2 tasks, 4 cases)'
edit "$ARCH" '| AC1 | R1 |' '| AC1 | R9 |'
check 1 --tasks-only; says 'AC1: the source `R9` is not a row'

t 'no REQ: the criteria are in the ARCH'
{
  printf '\n## Inferred Requirements (if Mode B / no REQ)\n\n| ID | Inferred Requirement | Source |\n| --- | --- | --- |\n'
  printf '| R1 | A person cannot register an email that is in use | brief |\n| R2 | The error helps the person continue | brief |\n| E1 | Letter case | brief |\n'
  sed -n '/^## Criteria$/,$p' "$tmp/case/$REQ"
} >> "$tmp/case/$ARCH"
rm "$tmp/case/$REQ"
edit "$ARCH" '> **Requirements source:** specs/requirements/REQ-7-reject-duplicate.md' '> **Requirements source:** Standalone brief — see Inferred Requirements'
check 0; says 'OK (4 criteria'

# ---- Tasks
t 'task with no Satisfies line'
drop "$TASKS" '> **Satisfies:** R2.1'
check 1 --tasks-only; says 'T2: the task has no `Satisfies` criteria'

t 'old Satisfies REQs line does not count'
edit "$TASKS" '> **Satisfies:** R2.1' '> **Satisfies REQs:** R2'
check 1 --tasks-only; says 'T2: the task has no `Satisfies` criteria'

t 'Satisfies names an unknown criterion'
edit "$TASKS" '> **Satisfies:** R2.1' '> **Satisfies:** R2.1, R9.9'
check 1 --tasks-only; says 'T2: `Satisfies` names `R9.9`, which is not a criterion'

t 'task with no footprint slice'
drop "$TASKS" '> **Footprint slice:** Modified: `src/pages/register/form.tsx`'
check 1 --tasks-only; says 'T2: the task has no footprint slice'

t 'footprint slice with a description only'
edit "$TASKS" '> **Footprint slice:** Modified: `src/pages/register/form.tsx`' '> **Footprint slice:** Modified: the registration form'
check 1 --tasks-only; says 'T2: the task has no footprint slice'

t 'slice path that is not a footprint row'
edit "$TASKS" '> **Footprint slice:** Modified: `src/pages/register/form.tsx`' '> **Footprint slice:** Modified: `src/pages/register/other.tsx`'
check 1 --tasks-only
says 'T2: the footprint slice has `src/pages/register/other.tsx`, which is not a New, Modified or Deleted row'
says 'src/pages/register/form.tsx: the Modified row of the Change Footprint belongs to no task'

t 'a Touched but not changed row is not a slice path'
edit "$TASKS" '> **Footprint slice:** Modified: `src/pages/register/form.tsx`' '> **Footprint slice:** Modified: `src/pages/register/form.tsx`, `src/services/login.ts`'
check 1 --tasks-only; says 'T2: the footprint slice has `src/services/login.ts`'

t 'one path in two slices'
edit "$TASKS" '> **Footprint slice:** Modified: `src/pages/register/form.tsx`' '> **Footprint slice:** Modified: `src/pages/register/form.tsx`, `src/services/registration.ts`'
check 1 --tasks-only; says 'T2: the footprint path `src/services/registration.ts` is also in the slice of T1'

t 'Also touches with the owner'
edit "$TASKS" '- `src/pages/register/form.tsx` (show the error)' $'- `src/pages/register/form.tsx` (show the error)\n\n**Also touches:**\n- `src/services/registration.ts` (owner T1: the error text)'
check 0 --tasks-only
edit "$TASKS" '(owner T1: the error text)' '(owner T2: the error text)'
check 1 --tasks-only; says 'T2: `Also touches` for `src/services/registration.ts` does not name the task that owns the path'
edit "$TASKS" '- `src/services/registration.ts` (owner T2: the error text)' '- `src/services/unknown.ts` (owner T1: the error text)'
check 1 --tasks-only; says 'T2: `Also touches` names `src/services/unknown.ts`, which is not a row of the Change Footprint'

t 'dependency on a task that does not exist'
edit "$TASKS" '> **Depends on:** T1' '> **Depends on:** T9'
check 1 --tasks-only; says 'T2: the task depends on T9, which does not exist'

t 'cycle in the dependencies'
edit "$TASKS" '> **Depends on:** None' '> **Depends on:** T2'
check 1 --tasks-only; says 'T1, T2: the task dependencies have a cycle'

t 'criterion in no task'
edit "$TASKS" '> **Satisfies:** R1.1, R1.2, E1.1' '> **Satisfies:** R1.1, R1.2'
check 1 --tasks-only
says 'E1.1: the criterion is in no task'
says 'T1.2: the tag names `E1.1`, which task T1 does not name in `Satisfies`'

# ---- Cases
t 'an ID in the Satisfies line alone is not a case'
edit "$TASKS" ' THEN the response is 409 _(verifies E1.1)_' ' THEN the response is 409'
check 1 --tasks-only; says 'T1: the criterion `E1.1` has no case with a `verifies` tag in the task'

t 'range in a tag, with an en dash'
edit "$TASKS" '_(verifies R1.1, R1.2)_' '_(verifies R1.1–R1.2)_'
check 1 --tasks-only; says 'T1.1: the tag uses a range (`R1.1–R1.2`)'

t 'range in a tag, with a hyphen'
edit "$TASKS" '_(verifies R1.1, R1.2)_' '_(verifies R1.1-R1.2)_'
check 1 --tasks-only; says 'T1.1: the tag uses a range (`R1.1-R1.2`)'

t 'old edge case tag'
edit "$TASKS" '_(verifies E1.1)_' '_(verifies REQ edge case)_'
check 1 --tasks-only; says 'T1.2: the tag names `REQ edge case`, which is not a criterion ID'

t 'case with a tag and no ID'
edit "$TASKS" '- **T1.2 ignores letter case**' '- **ignores letter case**'
check 1 --tasks-only; says 'T1: a case with a `verifies` tag has no ID such as T1.1'

t 'checklist item with no list marker'
edit "$TASKS" '- **T2.1 the error below the email field**' '**T2.1 the error below the email field**'
check 1 --tasks-only; says 'T2: a `verifies` tag is not in a list item. A case starts with `- **T2.1 `'

t 'duplicated case ID'
edit "$TASKS" '- **T1.2 ignores letter case**' '- **T1.1 ignores letter case**'
check 1 --tasks-only; says 'T1.1: the case ID is duplicated'

t 'case ID with the number of another task'
edit "$TASKS" '- **T2.1 the error below the email field**' '- **T1.9 the error below the email field**'
check 1 --tasks-only; says 'T1.9: the case ID does not have the number of its task T2'

t 'case with no Input line'
drop "$TASKS" '  - Input: existing `ana@example.com`; new `Ana@Example.com`'
check 1 --tasks-only; says 'T1.2: the case has no `Input:` line, or the line is empty'

t 'case with an empty Input line'
edit "$TASKS" '  - Input: existing `ana@example.com`; new `Ana@Example.com`' '  - Input:'
check 1 --tasks-only; says 'T1.2: the case has no `Input:` line, or the line is empty'

t 'guard case needs no ID and no Input line'
edit "$TASKS" '- **T1.2 ignores letter case**' $'- **login still works** — GIVEN an account WHEN the person signs in THEN the session starts _(guards ARCH backward-regression risk for `src/services/login.ts`)_\n- **T1.2 ignores letter case**'
check 0 --tasks-only; says 'OK (4 criteria, 2 tasks, 3 cases)'

t 'case on more than one line'
edit "$TASKS" ' THEN the response is 409 _(verifies E1.1)_' $'\n  THEN the response is 409 _(verifies E1.1)_'
check 0 --tasks-only; says 'OK (4 criteria, 2 tasks, 3 cases)'

t 'tag names a criterion of another task'
edit "$TASKS" '_(verifies R2.1)_' '_(verifies R1.1)_'
check 1 --tasks-only; says 'T2.1: the tag names `R1.1`, which task T2 does not name in `Satisfies`'

# ---- Task checks
t 'the task-check rules do not run with --tasks-only'
edit "$QA" '### C1.2: Letter case' '### C1.1: Letter case'
check 0 --tasks-only
check 1 --no-challenge-log; says 'C1.1: the check ID is duplicated'

t 'task with no check, and a group with no task'
edit "$QA" '## T2: Show a helpful duplicate error' '## T9: Show a helpful duplicate error'
check 1
says 'T9: the group in the list has no task in TASKS'
says 'T2: the task has no task check'

t 'criterion with no check in the group of its task'
edit "$QA" '- Verifies: E1.1' '- Verifies: R1.1'
edit "$QA" '  - E1.1: the response status is 409' '  - R1.1: the response status is 409'
check 1; says 'T1: the criterion `E1.1` has no check in the group of the task'

t 'check names a criterion of another task'
edit "$QA" '- Verifies: R2.1' '- Verifies: R1.1'
check 1; says 'C2.1: the check names `R1.1`, which task T2 does not name in `Satisfies`'

t 'check ID with the number of another task'
edit "$QA" '### C2.1: The error helps' '### C1.9: The error helps'
check 1; says 'C1.9: the check ID does not have the number of its task T2'

t 'check with no Covers line'
drop "$QA" '- Covers: T1.2'
check 1
says 'C1.2: the check has no part: `Covers:`'
says 'T1.2: the case has a `verifies` tag and is in no check'

t 'check with no Input line'
drop "$QA" '- Input: existing `ana@example.com`; new `Ana@Example.com`'
check 1; says 'C1.2: the check has no part: `Input:`'

t 'check with no steps and no expected lines'
drop "$QA" '  1. Send a registration with the new email.'
drop "$QA" '  - E1.1: the response status is 409'
check 1; says 'C1.2: the check has no part: `Steps:` `Expected:`'

t 'Covers names a case of another task'
edit "$QA" '- Covers: T2.1' '- Covers: T2.1, T1.1'
check 1; says 'C2.1: `Covers:` names `T1.1`, a case of another task (T1)'

t 'Covers names an unknown case'
edit "$QA" '- Covers: T2.1' '- Covers: T2.1, T2.7'
check 1; says 'C2.1: `Covers:` names `T2.7`, which is not a case'

t 'Verifies and Expected are not the same'
drop "$QA" '  - R1.2: the two counts are the same'
check 1; says 'C1.1: `Verifies:` names `R1.2`, and `Expected` has no line for it'

t 'Expected line for a criterion that Verifies does not name'
edit "$QA" '- Verifies: R1.1, R1.2' '- Verifies: R1.1'
check 1; says 'C1.1: `Expected` has a line for `R1.2`, which `Verifies:` does not name'

t 'pass rule differs from the Criteria table'
edit "$QA" '  - R2.1: Pass if it names one next action' '  - R2.1: Pass if it names a next action'
check 1; says 'C2.1: the pass rule of `R2.1` in `Expected` is not the same as in the Criteria table'

t 'operator step that is not the last step'
edit "$QA" '  1. Open the registration page.' '  1. [operator] Open the registration page.'
check 1; says 'C2.1: an `[operator]` step is not the last step of the check'

t 'operator step with no marked Expected line'
edit "$QA" '  3. Read the error below the email field.' '  3. [operator] Read the error in the real mailbox.'
check 1; says 'C2.1: the check has an `[operator]` step and no `Expected` line with the `[operator]` mark'

t 'operator step with a marked Expected line'
edit "$QA" '  3. Read the error below the email field.' '  3. [operator] Read the error in the real mailbox.'
edit "$QA" '  - R2.1: Pass if' '  - R2.1 [operator]: Pass if'
check 0

t 'marked Expected line with no operator step'
edit "$QA" '  - R2.1: Pass if' '  - R2.1 [operator]: Pass if'
check 1; says 'C2.1: an `Expected` line has the `[operator]` mark, and the check has no `[operator]` step'

# ---- Challenge log
t 'challenge log row with no resolution'
edit "$QA" '| covered by C2.1 |' '| — |'
check 1; says 'challenge log row 3: the row has no resolution'
check 0 --no-challenge-log

t 'resolution that is not one of the four'
edit "$QA" '| covered by C2.1 |' '| looks fine |'
check 1; says 'challenge log row 3: the resolution is not one of'

t 'resolution names a check that is not in the list'
edit "$QA" '| covered by C2.1 |' '| covered by C9.9 |'
check 1; says 'challenge log row 3: the resolution names `C9.9`, which is not a check of the list'

t 'requirement with no row in the challenge log'
drop "$QA" '| 1 | R1 | C1.1 |'
check 1; says 'R1: the source has no row in the challenge log'
check 0 --no-challenge-log

# ---- Plan hash
t 'plan hash'
check 0 --hash
hash=$(cat "$tmp/out")
[[ "$hash" =~ ^[0-9a-f]{12}$ ]] || fail "the hash is not 12 hex characters: $hash"
edit "$QA" '> **Issue:** #7' $'> **Issue:** #7\n> **Approved:** 2026-12-23 · plan hash `'"$hash"'`'
check 0 --hash
[ "$(cat "$tmp/out")" = "$hash" ] || fail 'the Approved line changed the hash'
check 0
edit "$TASKS" '> **Depends on:** T1' '> **Depends on:** None'
check 0 --hash
[ "$(cat "$tmp/out")" != "$hash" ] || fail 'a TASKS change did not change the hash'

echo "PASS: check-criteria.sh, $count tests"
