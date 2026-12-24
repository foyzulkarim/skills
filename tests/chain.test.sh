#!/usr/bin/env bash
# Tests for build-feature/chain.sh, from ARCH-57 sections 5 to 7 and step 4.
# The test plays the agents. An implementer is a git commit of a code file. A
# verifier appends a results section and a binding. The base repository has one
# approved plan: three tasks, T3 also touches the file of T1, and T2 has one
# operator row. Each test copies a snapshot of that repository into a disposable
# folder, runs in its own subshell, and checks the exit code, the output and the
# state record. A failed test does not stop the other tests. The tests run in
# groups of JOBS processes. The output keeps the order of the file.
set -euo pipefail

skills="$(cd "$(dirname "$0")/../dev-pipeline/skills" && pwd)"
skill="$skills/build-feature"
chain="$skill/chain.sh"
tmp="$(mktemp -d)"
tmp="$(cd "$tmp" && pwd -P)"
trap 'rm -rf -- "$tmp"' EXIT
fail() { echo "FAIL: ${name:-setup}: $*" >&2; exit 1; }

# The tests must not read the git config of the developer, or the project of a
# Claude Code session.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset CLAUDE_PROJECT_DIR

REQ=specs/requirements/REQ-9-dup.md
ARCH=specs/architecture/ARCH-9-dup.md
TASKS=specs/tasks/TASKS-9-dup.md
QA=specs/qa/QA-9-dup.md
RES=specs/qa/QA-RESULTS-9-dup.md
BIND=specs/qa/QA-BINDINGS-9-dup.md
STATE=specs/reviews/RUN-9-dup.state.json
SETTINGS=.claude/settings.local.json
SRC1=src/services/registration.ts
SRC2=src/pages/register/form.tsx
SRC3=src/services/audit.ts
name=setup
count=0
failed=0
out=""
rc=0

JOBS=8
pids=()
names=()

t() { # $1 = name of the rule, $2 = function
  name=$1
  count=$((count + 1))
  (
    set -e
    w="$tmp/t$count"
    mkdir -p "$w"
    cd "$w"
    "$2"
  ) > "$tmp/log$count" 2>&1 &
  pids[${#pids[@]}]=$!
  names[${#names[@]}]=$name
  if [ "${#pids[@]}" -ge "$JOBS" ]; then flush; fi
}

flush() { # wait for the group, and print the output of each test
  local i n first
  n=${#pids[@]}
  first=$((count - n + 1))
  i=0
  while [ "$i" -lt "$n" ]; do
    rc=0
    wait "${pids[$i]}" || rc=$?
    cat "$tmp/log$((first + i))"
    if [ "$rc" != 0 ]; then
      failed=$((failed + 1))
      echo "FAILED TEST: ${names[$i]}" >&2
    fi
    i=$((i + 1))
  done
  pids=()
  names=()
}

# ---------------------------------------------------------------- assertions

run() { # chain.sh with the given arguments. Sets out and rc.
  rc=0
  out=$(bash "$chain" "$@" 2>&1) || rc=$?
}
ok() {
  run "$@"
  [ "$rc" = 0 ] || fail "'$*' exits $rc, not 0. Output: $out"
}
refuses() { # $1 = a part of the message, then the arguments
  local msg=$1
  shift
  run "$@"
  [ "$rc" = 1 ] || fail "'$*' exits $rc, not 1. Output: $out"
  has "$msg"
}
has() { printf '%s\n' "$out" | grep -qF -- "$1" || fail "no '$1' in the output: $out"; }
line() { printf '%s\n' "$out" | grep -qxF -- "$1" || fail "no line '$1' in the output: $out"; }
q() { jq -r "$1" "$STATE"; }
is() { # $1 = jq filter on the state record, $2 = expected value
  local v
  v=$(q "$1")
  [ "$v" = "$2" ] || fail "state $1 is '$v', not '$2'"
}
status_of() { awk -v T="$1:" '/^## / { on = ($2 == "Task" && $3 == T) } on && /^> \*\*Status:\*\*/ { sub(/^> \*\*Status:\*\* /, ""); print }' "$TASKS"; }
status_is() {
  local v
  v=$(status_of "$1")
  [ "$v" = "$2" ] || fail "$1 has the status '$v', not '$2'"
}

# ---------------------------------------------------------------- simulated agents

use() { cp -R "$tmp/$1/." .; }

code() { # $1 = file, $2 = text. One implementer commit.
  mkdir -p "$(dirname "$1")"
  echo "// $2" >> "$1"
  git add -- "$1"
  git commit -q -m "feat(9): $2"
}

bind() { # $@ = check IDs
  local c
  [ -f "$BIND" ] || echo '# Bindings' > "$BIND"
  for c in "$@"; do
    if grep -qx "## $c" "$BIND"; then continue; fi
    printf '\n## %s\n\n> **Bound at:** %s · **Audit:** PASS, 2026-12-23\n\n| Row | Steps | Assertion | Negative control |\n| --- | --- | --- | --- |\n' \
      "$c" "$(git rev-parse --short HEAD)" >> "$BIND"
  done
}

section() { # $1 = station, then "row=STATUS" ...
  local station=$1 id r
  shift
  id=$(q .attempt.id)
  [ -f "$RES" ] || echo '# QA Results' > "$RES"
  printf '\n## Run %s · station %s · commit %s\n\n| Row | Evidence | Status |\n| --- | --- | --- |\n' \
    "$id" "$station" "$(git rev-parse --short HEAD)" >> "$RES"
  for r in "$@"; do printf '| %s | evidence | %s |\n' "${r%%=*}" "${r#*=}" >> "$RES"; done
}

R11='C1.1 / R1.1'
R12='C1.1 / R1.2'
R21='C2.1 / R2.1'
R22='C2.2 / R2.2'
R31='C3.1 / R3.1'
R32='C3.1 / R3.2'

op_row() { # the row of C2.2 with the status that an agent can give
  if grep -q 'R2.2 \[operator\]' "$QA"; then
    echo "$R22 [operator]=PENDING-OPERATOR"
  else
    echo "$R22=PASS"
  fi
}

gate_section() { # the variables build, suite, r11, r21 and r31 change a status
  section B "build=${build:-PASS}" "suite=${suite:-PASS}" "$R11=${r11:-PASS}" "$R12=PASS" \
    "$R21=${r21:-PASS}" "$(op_row)" "$R31=${r31:-PASS}" "$R32=PASS"
}

start() { ok record "$ARCH" start; }
end() { ok record "$ARCH" end; }

task1() {
  start
  code "$SRC1" 'reject a duplicate'
  bind C1.1
  section A "$R11=PASS" "$R12=PASS"
  end
}
task2() {
  start
  code "$SRC2" 'show the error'
  bind C2.1 C2.2
  section A "$R21=PASS" "$(op_row)"
  end
}
task3() {
  start
  code "$SRC3" 'write the audit line'
  bind C3.1
  section A "$R31=PASS" "$R32=PASS"
  end
}
gate() {
  start
  gate_section
  end
}
gate_build_fails() {
  start
  section B "build=FAIL"
  end
}
suite_repair() {
  start
  code "$SRC1" "repair the build $(q .attempt.id)"
  end
}
review() { # $1 = open findings, or none. $2 = --unusable (optional)
  local rf
  start
  rf="specs/reviews/REVIEW-9-dup-$(q .attempt.id).md"
  echo '# Review' > "$rf"
  ok record "$ARCH" end --report "$rf" --open "$1" ${2:+"$2"}
}
fix() {
  start
  code "$SRC3" "fix the finding $(q .attempt.id)"
  end
}
close_run() { # write the report of the run, and close the run
  printf '# Run report\n\n**Verdict:** %s\n' "$(q .verdict)" > "specs/reviews/RUN-9-dup-$(q .run.id).md"
  end
}

set_hash() { # approve the plan as it is now: write its hash in the Approved row
  local h
  h=$(bash "$skill/check-criteria.sh" --hash "$ARCH")
  awk -v h="$h" '/^> \*\*Approved:\*\*/ { next } { print } /^> \*\*Issue:\*\*/ { print "> **Approved:** 2026-12-23 · plan hash `" h "`" }' "$QA" > "$PWD.qa"
  cp "$PWD.qa" "$QA"
}
edit() { # $1 = file, $2 = awk program
  awk "$2" "$1" > "$PWD.edit"
  cp "$PWD.edit" "$1"
}

# ---------------------------------------------------------------- base repository

make_plan() { # in the current folder
  mkdir -p specs/requirements specs/architecture specs/tasks specs/qa src/services src/pages/register tests
  git init -q -b main .
  git config user.email test@example.com
  git config user.name Test
  echo 'export const register = () => 201' > "$SRC1"
  echo 'export const form = () => null' > "$SRC2"
  echo 'test("old", () => {})' > tests/old.test.ts
  printf '.qa-evidence/\n.claude/settings.local.json\n' > .gitignore
  git add -A
  git commit -q -m 'chore: base'
  git checkout -q -b feat/9/dup

  cat > "$REQ" << 'EOF'
# Requirements: Reject a duplicate email

> **Date:** 2026-12-23
> **Issue:** #9
> **Type:** feature

## Functional Requirements

| ID | Requirement |
| --- | --- |
| R1 | A person cannot register an email that is in use |
| R2 | The duplicate email error helps the person continue |
| R3 | A rejected registration is in the audit log |

## Criteria

| ID | Source | Tier | Observable result | Pass rule |
| --- | --- | --- | --- | --- |
| R1.1 | R1 | assert | Registration with an email in use returns status 409 | — |
| R1.2 | R1 | assert | The rejected registration creates no account | — |
| R2.1 | R2 | judge | The error below the email field gives a next step | Pass if it names one next action, such as "Sign in instead". Fail if it only states the problem, such as "Invalid email" |
| R2.2 | R2 | assert | The sign-in link of the error opens the sign-in page on the developer's phone | — |
| R3.1 | R3 | assert | A rejected registration writes one `duplicate_email` line to the log | — |
| R3.2 | R3 | assert | The log line does not contain the password | — |

No negative row: R2 — it only defines the text and the link of an error.
EOF

  cat > "$ARCH" << 'EOF'
# Architecture: Reject a duplicate email

> **Date:** 2026-12-23
> **Issue:** #9
> **Requirements source:** specs/requirements/REQ-9-dup.md
> **Tasks:** specs/tasks/TASKS-9-dup.md
> **Type:** feature

## Change Footprint

### New files / modules

| Path | Purpose | Pattern reference |
| --- | --- | --- |
| `src/services/audit.ts` | Write the audit line | `src/services/registration.ts` |

### Modified files / modules

| Path | What changes here |
| --- | --- |
| `src/services/registration.ts` | Reject an email in use |
| `src/pages/register/form.tsx` | Show the error below the email field |

## Architecture Decisions Log

| # | Decision | Alternatives | Chosen Because | Satisfies REQs |
| --- | --- | --- | --- | --- |
| A1 | Compare emails in lower case | A database collation | No migration | R1 |
EOF

  cat > "$TASKS" << 'EOF'
# Tasks

> **Date:** 2026-12-23
> **Issue:** #9

## Task T1: Reject a duplicate email

> **Status:** not started
> **Verification:** tdd
> **Depends on:** None
> **Satisfies:** R1.1, R1.2
> **Footprint slice:** Modified: `src/services/registration.ts`

### Test Plan

- **T1.1 rejects an email in use** — GIVEN an account with the email WHEN a person registers with it THEN the response is 409 and the number of accounts does not change _(verifies R1.1, R1.2)_
  - Input: existing `ana@example.com`; new `ana@example.com`

## Task T2: Show a helpful duplicate error

> **Status:** not started
> **Verification:** ui
> **Depends on:** T1
> **Satisfies:** R2.1, R2.2
> **Footprint slice:** Modified: `src/pages/register/form.tsx`

### Verification Checklist

- **T2.1 the error below the email field** — expected: the text names one next action _(verifies R2.1)_
  - Input: existing `ana@example.com`; new `ana@example.com`
- **T2.2 the sign-in link** — expected: the link opens the sign-in page on a phone _(verifies R2.2)_
  - Input: none

## Task T3: Write the audit line

> **Status:** not started
> **Verification:** tdd
> **Depends on:** T1
> **Satisfies:** R3.1, R3.2
> **Footprint slice:** New: `src/services/audit.ts`

**Also touches:**
- `src/services/registration.ts` (owner T1: the call of the audit function)

### Test Plan

- **T3.1 writes the audit line** — GIVEN an account with the email WHEN a person registers with it THEN the log has one `duplicate_email` line, and the line does not contain the password _(verifies R3.1, R3.2)_
  - Input: existing `ana@example.com`; new `ana@example.com`, password `s3cret-value`

## Decisions

None.
EOF

  cat > "$QA" << 'EOF'
# Task checks: Reject a duplicate email

> **Date:** 2026-12-23
> **Issue:** #9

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

### C2.2: The sign-in link opens on a phone

- Verifies: R2.2
- Covers: T2.2
- Input: none
- Steps:
  1. Open the registration page and register with the email in use.
  2. [operator] Open the sign-in link of the error on your phone.
- Expected:
  - R2.2 [operator]: the sign-in page opens on the phone

## T3: Write the audit line

### C3.1: The audit line is written

- Verifies: R3.1, R3.2
- Covers: T3.1
- Needs: Account `ana@example.com`
- Input: existing `ana@example.com`; new `ana@example.com`, password `s3cret-value`
- Steps:
  1. Send a registration with the new email.
  2. Read the new part of the log.
- Expected:
  - R3.1: the log has one `duplicate_email` line
  - R3.2: the line does not contain `s3cret-value`

## Challenge log

| # | Source | Check | Wrong code that passes, or gap | Resolution |
| --- | --- | --- | --- | --- |
| 1 | R1 | C1.1 | Code that rejects only an email with no space at the end | accepted: the form removes spaces before it sends |
| 2 | R2 | — | No gap found. C2.1 and C2.2 run the full path | covered by C2.1 |
| 3 | R3 | C3.1 | No gap found | covered by C3.1 |
EOF
  set_hash
}

snapshot() { # $1 = new snapshot, $2 = source snapshot, then the function that changes it
  local new=$1 src=$2
  shift 2
  mkdir -p "$tmp/$new"
  (
    set -e
    cd "$tmp/$new"
    use "$src"
    "$@"
  ) || fail "cannot make the snapshot '$new'"
}
approve_plan() { ok approve "$ARCH"; }
build_tasks() {
  task1
  task2
  task3
}
remove_operator_mark() {
  edit "$QA" '{ gsub(/ \[operator\]/, ""); print }'
  set_hash
}

mkdir -p "$tmp/plan"
(cd "$tmp/plan" && make_plan) > /dev/null || fail "cannot make the base plan"
bash "$skill/check-criteria.sh" "$tmp/plan/$ARCH" > /dev/null || fail "the base plan does not pass check-criteria.sh"
snapshot appr plan approve_plan        # next: A, T1
snapshot built appr build_tasks        # next: B
snapshot gated built gate              # next: C
snapshot plan_np plan remove_operator_mark # the same plan with no operator row
snapshot appr_np plan_np approve_plan
snapshot built_np appr_np build_tasks
snapshot gated_np built_np gate

# ---------------------------------------------------------------- A. step 4 rows

refused_approve() { # $1 = a part of the message
  set_hash
  refuses 'does not pass check-criteria.sh' approve "$ARCH"
  has "$1"
  [ ! -f "$STATE" ] || fail "the refused approval made a state record"
}

a_missing_check() {
  use plan
  edit "$QA" '/^## T3:/ { skip = 1 } /^## Challenge log/ { skip = 0 } !skip'
  refused_approve 'T3'
}
t 'A: approve refuses a plan with a missing check' a_missing_check

a_missing_criterion() {
  use plan
  edit "$QA" '!/^  - R1\.2:/'
  refused_approve 'R1.2'
}
t 'A: approve refuses a plan with a criterion that has no check' a_missing_criterion

a_plan_changed() {
  use plan
  echo 'A late change.' >> "$REQ"
  refuses 'the plan changed after the approval' approve "$ARCH"
  [ ! -f "$STATE" ] || fail "the refused approval made a state record"
}
t 'A: approve refuses a plan that changed after the approval' a_plan_changed

a_frozen() {
  use appr
  start
  echo 'An agent edit.' >> "$REQ"
  refuses "$REQ" check "$ARCH"
  is .verdict FAIL
  ok next "$ARCH"
  line 'station: report'
  line 'verdict: FAIL'
  has "$REQ"
}
t 'A: a frozen file that changed fails the check, with the verdict FAIL' a_frozen

a_old_pass_check() {
  use gated
  code "$SRC1" 'a late change'
  refuses 'gate pass belongs to another commit' check "$ARCH"
  ok next "$ARCH"
  line 'station: B'
}
t 'A: an old PASS after a new code commit fails the check, and next gives B' a_old_pass_check

a_old_pass_next() {
  use gated
  code "$SRC1" 'a late change'
  ok next "$ARCH"
  line 'station: B'
}
t 'A: next gives B after a new code commit, also with no check before' a_old_pass_next

a_gate_stopped() {
  use built
  start
  section B 'build=PASS' 'suite=PASS' "$R11=PASS" "$R12=PASS"
  ok next "$ARCH"
  line 'station: B'
  refuses 'the section has no row for' record "$ARCH" end
  start
  line 'station: B'
  ok next "$ARCH"
  line 'station: B'
}
t 'A: a gate that stopped in the middle gives B again, never C' a_gate_stopped

a_third_gate() {
  use built
  gate_build_fails
  suite_repair
  gate_build_fails
  suite_repair
  is .counters.gate_failures 2
  gate_build_fails
  line 'station: report'
  line 'verdict: FAIL'
}
t 'A: the third gate failure in a row gives the verdict FAIL' a_third_gate

a_operator_incomplete() {
  use gated
  review none
  line 'station: report'
  line 'verdict: INCOMPLETE'
  has "$R22"
}
t 'A: an open operator row gives the verdict INCOMPLETE' a_operator_incomplete

a_blocking() {
  use gated_np
  review F1
  line 'station: D'
  fix
  gate
  review F1
  line 'station: D'
  fix
  gate
  review F1
  line 'station: report'
  line 'verdict: FAIL'
  is .counters.review_fix_rounds 2
}
t 'A: a blocking finding after 2 review fix rounds gives the verdict FAIL' a_blocking

a_cycle() {
  use plan
  edit "$TASKS" '/^## Task/ { n = $3 } n == "T1:" && /Depends on/ { print "> **Depends on:** T2"; next } { print }'
  refused_approve 'cycle'
}
t 'A: a cycle in the task dependencies makes approve refuse' a_cycle

a_no_log_row() {
  use plan
  edit "$QA" '!/^\| 3 \| R3 /'
  refused_approve 'no row in the challenge log'
}
t 'A: a requirement with no row in the challenge log makes approve refuse' a_no_log_row

hook() { # $1 = command text. Sets out and rc.
  rc=0
  out=$(jq -n --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}' | bash "$chain" hook-push 2>&1) || rc=$?
  [ "$rc" = 0 ] || fail "hook-push exits $rc for '$1': $out"
}
denied() {
  hook "$1"
  [ "$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision' 2> /dev/null)" = deny ] ||
    fail "the hook does not deny '$1'. Output: $out"
}
allowed() {
  hook "$1"
  [ -z "$out" ] || fail "the hook does not permit '$1'. Output: $out"
}

a_push_form() {
  denied 'git -C /some/repo push origin main'
}
t 'A: the hook blocks a push in the form git -C <path> push' a_push_form

a_push_space_path() {
  denied 'git -C "/some/my repo" push origin main'
  denied 'git -c user.name="A B" push'
}
t 'A: the hook blocks a push with a quoted path that has a space' a_push_space_path

a_push_wrapped() {
  denied 'sudo -u bob git push'
  denied 'xargs -n 1 git push'
  denied 'echo "$(git push)"'
  denied 'GIT_DIR=x /usr/bin/git --no-pager push'
}
t 'A: the hook blocks a push behind a wrapper, a substitution or an env assignment' a_push_wrapped

a_push_text_only() {
  allowed 'git commit -m "docs: explain git push"'
  allowed 'grep -r "git push" docs'
}
t 'A: the hook permits a command that only has the text git push in an argument' a_push_text_only

a_suite_and_row() {
  use built
  suite=FAIL r31=FAIL gate
  line 'station: A'
  line 'kind: repair'
  line 'tasks: T3'
  line "failed rows: $R31"
  has 'suite: the full suite also failed'
}
t 'A: a failed suite with a FAIL row gives a repair of the task of the row' a_suite_and_row

a_suite_only() {
  use built
  suite=FAIL gate
  line 'station: A'
  line 'kind: suite'
  line 'tasks: none'
}
t 'A: a failed suite with no FAIL row gives a repair with no task number' a_suite_only

a_ping_pong() {
  use appr
  task1
  task2
  # T3 changes the file of T1. A check of T1 fails.
  start
  code "$SRC1" 'call the audit'
  code "$SRC3" 'audit'
  bind C3.1
  section A "$R31=PASS" "$R32=PASS" "$R11=FAIL" "$R12=PASS"
  end
  line 'tasks: T1'
  is .counters.repair_rounds.T1 1
  for round in 1 2; do
    start # repair of T1 fails a check of T3
    code "$SRC1" "repair T1 round $round"
    section A "$R11=PASS" "$R12=PASS" "$R31=FAIL" "$R32=PASS"
    end
    line 'tasks: T3'
    is .counters.repair_rounds.T3 "$round"
    is .counters.repair_rounds.T1 "$round"
    start # repair of T3 fails a check of T1
    code "$SRC1" "repair T3 round $round"
    section A "$R31=PASS" "$R32=PASS" "$R11=FAIL" "$R12=PASS"
    end
    is .counters.repair_rounds.T3 "$round"
    if [ "$round" = 1 ]; then
      line 'tasks: T1'
      is .counters.repair_rounds.T1 2
    fi
  done
  line 'station: report'
  line 'verdict: FAIL'
  status_is T1 blocked
}
t 'A: repairs that break each other keep their counters, and the third repair gives FAIL' a_ping_pong

operator_run() { # from gated: end with INCOMPLETE, start again, pass the operator step
  review none
  close_run
  ok approve "$ARCH"
  line 'station: operator'
  start
  section operator "$R22 [operator]=PASS"
  end
  line 'station: B'
}

a_operator_again() {
  use gated
  operator_run
  code "$SRC1" 'a change after the operator step'
  gate
  review none
  line 'verdict: INCOMPLETE'
  has "operator rows are open: $R22"
}
t 'A: a code commit after an operator PASS makes the row open again' a_operator_again

a_check_operator() {
  use gated
  review none
  close_run
  ok approve "$ARCH"
  line 'station: operator'
  ok check "$ARCH"
}
t 'A: check permits a stop when the next station is operator' a_check_operator

a_second_start() {
  use gated
  review F1
  fix
  gate
  review none
  close_run
  cp "$BIND" "$PWD.bindings.before"
  ok approve "$ARCH"
  is .run.id r2
  is .counters.gate_failures 0
  is .counters.review_fix_rounds 0
  is .counters.env_retries 0
  is '.counters.repair_rounds | length' 0
  is .verdict null
  cmp -s "$BIND" "$PWD.bindings.before" || fail "the bindings changed"
}
t 'A: a second start after a final verdict has a new run ID, counters 0, and the same bindings' a_second_start

a_no_second_review() {
  use gated_np
  review none
  line 'verdict: PASS'
  close_run
  ok approve "$ARCH"
  line 'station: B'
  gate
  line 'station: report'
  line 'verdict: PASS'
}
t 'A: a gate pass with no code change and no open finding gives the report, not C' a_no_second_review

add_test_in_t1() {
  start
  code "$SRC1" 'reject a duplicate'
  code tests/dup.test.ts 'the test of T1'
  bind C1.1
  section A "$R11=PASS" "$R12=PASS"
  end
}
report_lists() { # $1 = path
  printf '%s\n' "$out" | grep '^data: changed tests and fixtures:' | grep -qF "$1" ||
    fail "the report data does not list $1: $out"
}

a_changed_test() {
  use appr_np
  add_test_in_t1
  task2
  start
  code "$SRC3" 'audit'
  code tests/dup.test.ts 'a weaker test'
  code tests/old.test.ts 'a weaker old test'
  bind C3.1
  section A "$R31=PASS" "$R32=PASS"
  end
  gate
  review none
  report_lists tests/dup.test.ts
  report_lists tests/old.test.ts
}
t 'A: the report data lists a changed test that a done task added' a_changed_test

a_changed_test_after_gate() {
  use appr_np
  add_test_in_t1
  task2
  task3
  r11=FAIL r21=FAIL r31=FAIL gate # the gate sends each task back
  start
  code "$SRC1" 'repair T1'
  code tests/dup.test.ts 'a weaker test'
  section A "$R11=PASS" "$R12=PASS"
  end
  start
  code "$SRC2" 'repair T2'
  section A "$R21=PASS" "$(op_row)"
  end
  start
  code "$SRC3" 'repair T3'
  section A "$R31=PASS" "$R32=PASS"
  end
  gate
  review none
  report_lists tests/dup.test.ts
}
t 'A: a change of a test after its task was done is listed, also after a gate failure' a_changed_test_after_gate

# ---------------------------------------------------------------- B. transitions

b_approval() {
  use appr
  ok next "$ARCH"
  line 'station: A'
  line 'tasks: T1'
  is '.queue | join(" ")' 'T1 T2 T3'
  line 'counters: repair rounds none (limit 2) · gate failures 0 (limit 2) · review fix rounds 0 (limit 2)'
  [ "$(git log -1 --format=%s HEAD~1)" = 'chore(9): approve plan' ] || fail "no approval commit: $(git log --format=%s)"
  [ -z "$(git status --porcelain)" ] || fail "uncommitted files after approve: $(git status --porcelain)"
  is .run.base_ref main
}
t 'B: an approval commits the plan and gives station A with all tasks and counters 0' b_approval

b_next_task() {
  use appr
  task1
  line 'station: A'
  line 'kind: task'
  line 'tasks: T2'
  status_is T1 done
  [ -z "$(git status --porcelain)" ] || fail "the record files are not committed: $(git status --porcelain)"
}
t 'B: a task with each row PASS is done, and the next task starts' b_next_task

b_repair() {
  use appr
  start
  status_is T1 'in progress'
  code "$SRC1" 'wrong'
  bind C1.1
  section A "$R11=FAIL" "$R12=PASS"
  end
  line 'station: A'
  line 'kind: repair'
  line 'tasks: T1'
  line "failed rows: $R11"
  is .counters.repair_rounds.T1 1
  status_is T1 'in progress'
}
t 'B: a FAIL row gives a repair of its task, and one repair round' b_repair

fail_t1() {
  start
  code "$SRC1" "wrong $(q .attempt.id)"
  bind C1.1
  section A "$R11=FAIL" "$R12=PASS"
  end
}
b_two_repairs() {
  use appr
  fail_t1
  fail_t1
  line 'station: A'
  fail_t1
  line 'station: report'
  line 'verdict: FAIL'
  status_is T1 blocked
}
t 'B: a FAIL row after 2 repair rounds blocks the task, with the verdict FAIL' b_two_repairs

b_blocked() {
  use appr
  start
  edit "$TASKS" '/^## Task/ { n = $3 } n == "T1:" && /Status:/ { print "> **Status:** blocked"; print "> **Blocked:** no seed data"; next } { print }'
  end
  line 'station: report'
  line 'verdict: FAIL'
}
t 'B: a task that the implementer sets to blocked gives the verdict FAIL' b_blocked

b_all_done() {
  use built
  ok next "$ARCH"
  line 'station: B'
  status_is T1 done
  status_is T2 done
  status_is T3 done
}
t 'B: when each task is done, the next station is B' b_all_done

env_a() {
  start
  section A "$R11=UNKNOWN, environment" "$R12=UNKNOWN, environment"
  end
}
b_env_a() {
  use appr
  code "$SRC1" 'code'
  env_a
  line 'station: A'
  line 'tasks: T1'
  env_a
  line 'station: report'
  line 'verdict: INCOMPLETE'
}
t 'B: an environment UNKNOWN in station A gets one more try, then INCOMPLETE' b_env_a

b_env_b() {
  use built
  r11='UNKNOWN, environment' gate
  line 'station: B'
  r11='UNKNOWN, environment' gate
  line 'station: report'
  line 'verdict: INCOMPLETE'
}
t 'B: an environment UNKNOWN at the gate gets one more try, then INCOMPLETE' b_env_b

b_plan_a() {
  use appr
  start
  code "$SRC1" 'code'
  section A "$R11=UNKNOWN, plan" "$R12=PASS"
  bind C1.1
  end
  line 'station: report'
  line 'verdict: INCOMPLETE'
}
t 'B: a plan UNKNOWN in station A gives the verdict INCOMPLETE' b_plan_a

b_plan_b() {
  use built
  r31='UNKNOWN, plan' gate
  line 'station: report'
  line 'verdict: INCOMPLETE'
}
t 'B: a plan UNKNOWN at the gate gives the verdict INCOMPLETE' b_plan_b

b_frozen_gate() {
  use built
  start
  gate_section
  edit "$TASKS" '{ sub(/the response is 409 and/, "the response is 200 and"); print }'
  run record "$ARCH" end
  is .verdict FAIL
  ok next "$ARCH"
  has "$TASKS"
}
t 'B: a changed test plan in TASKS at the gate gives the verdict FAIL and names the file' b_frozen_gate

b_tasks_free_parts() {
  use appr
  edit "$TASKS" '{ print } /^## Decisions/ { print "A new decision." }'
  ok check "$ARCH"
}
t 'B: a change of Decisions in TASKS is not a frozen change' b_tasks_free_parts

b_frozen_after_verdict() {
  use gated_np
  review none
  line 'verdict: PASS'
  echo 'An agent edit.' >> "$QA"
  printf '**Verdict:** PASS\n' > specs/reviews/RUN-9-dup-r1.md
  run record "$ARCH" end
  [ "$(q .verdict)" = FAIL ] || fail "a frozen file changed before the report, and the verdict is $(q .verdict), not FAIL. record end exits $rc: $out"
}
t 'B: a frozen file that changed at the report station gives the verdict FAIL' b_frozen_after_verdict

b_code_after_verdict() {
  use gated_np
  review none
  line 'verdict: PASS'
  code "$SRC1" 'a change that no gate verified'
  printf '**Verdict:** PASS\n' > specs/reviews/RUN-9-dup-r1.md
  run check "$ARCH"
  [ "$rc" = 1 ] || fail "check exits $rc after a code commit that follows the gate pass: $out"
}
t 'B: check fails when code changed after the gate pass of a PASS run' b_code_after_verdict

b_build_fails() {
  use built
  gate_build_fails
  line 'station: A'
  line 'kind: suite'
  line 'tasks: none'
  is .counters.gate_failures 1
  is '.counters.repair_rounds | length' 0
  suite_repair
  line 'station: B'
  is '.counters.repair_rounds | length' 0
}
t 'B: a failed build gives a repair with no task number, then B' b_build_fails

b_gate_row_fails() {
  use appr
  fail_t1
  start
  code "$SRC1" 'repair'
  section A "$R11=PASS" "$R12=PASS"
  end
  task2
  task3
  is .counters.repair_rounds.T1 1
  r11=FAIL r31=FAIL gate
  line 'station: A'
  line 'kind: repair'
  line 'tasks: T1'
  is .counters.gate_failures 1
  is .counters.repair_rounds.T1 0
  is .counters.repair_rounds.T3 0
  is '.queue | join(" ")' 'T1 T3'
}
t 'B: a FAIL row at the gate sends its tasks to A, with repair rounds 0' b_gate_row_fails

b_gate_pass() {
  use built
  gate_build_fails
  suite_repair
  gate
  line 'station: C'
  is .counters.gate_failures 0
}
t 'B: a gate pass gives C, and the gate failures are 0 again' b_gate_pass

b_to_d() {
  use gated
  review 'F1 F3'
  line 'station: D'
  line 'findings: F1 F3'
}
t 'B: a blocking finding gives station D' b_to_d

b_unusable() {
  use gated_np
  review none --unusable
  line 'station: report'
  line 'verdict: INCOMPLETE'
}
t 'B: a review check with no usable report gives the verdict INCOMPLETE' b_unusable

b_pass() {
  use gated_np
  review none
  line 'station: report'
  line 'verdict: PASS'
  close_run
  is .final true
  ok check "$ARCH"
  ok next "$ARCH"
  line 'station: none'
  [ -z "$(git status --porcelain)" ] || fail "the report is not committed: $(git status --porcelain)"
}
t 'B: a review with nothing to fix gives the verdict PASS' b_pass

b_fix_no_change() {
  use gated
  review F1
  start
  end
  line 'station: B'
  is .counters.review_fix_rounds 1
}
t 'B: a review fix round with no code change counts, and gives B' b_fix_no_change

b_operator() {
  use gated
  operator_run
  is .run.id r2
  is .counters.gate_failures 0
  is .counters.review_fix_rounds 0
  gate
  line 'station: report'
  line 'verdict: PASS'
}
t 'B: a second start with an open operator row gives operator, then B, then the report' b_operator

b_a_first() {
  use appr
  task1
  task2
  start
  edit "$TASKS" '/^## Task/ { n = $3 } n == "T3:" && /Status:/ { print "> **Status:** blocked"; next } { print }'
  end
  line 'verdict: FAIL'
  close_run
  ok approve "$ARCH"
  line 'station: A'
  line 'tasks: T3'
}
t 'B: a second start gives A before operator when a task is not done' b_a_first

b_resume_same_run() {
  use appr
  fail_t1
  ok approve "$ARCH"
  has 'resume: the run r1'
  line 'tasks: T1'
  is .run.id r1
  is .counters.repair_rounds.T1 1
}
t 'B: a second start with no final verdict resumes the run with its counters' b_resume_same_run

b_resume_a() {
  use appr
  start
  echo '// half of the work' >> "$SRC1"
  ok next "$ARCH"
  line 'station: A'
  line "note: the attempt is open. Complete the station, then run: record $ARCH end. After an interruption: a new implementer continues from the files"
  start
  line 'station: A'
  grep -q 'half of the work' "$SRC1" || fail "the uncommitted work is lost"
}
t 'B: a resume of station A with uncommitted files continues from the files' b_resume_a

b_resume_c() {
  use gated
  start
  ok next "$ARCH"
  line 'station: C'
  line "note: the attempt is open. Complete the station, then run: record $ARCH end. After an interruption: run the station again from its start, with: record $ARCH start"
  start
  line 'station: C'
}
t 'B: a resume of a started review runs station C again' b_resume_c

review_lines() { # $@ = lines of the review report. Starts station C. Sets rf.
  start
  rf="specs/reviews/REVIEW-9-dup-$(q .attempt.id).md"
  printf '%s\n' '# Review' '' "$@" > "$rf"
}
OPEN='**Open blocking findings:**'
UNUSABLE='**Required checks with no usable report:**'

b_report_ids() {
  use gated
  review_lines "$OPEN F1 F3" "$UNUSABLE none"
  ok record "$ARCH" end --report "$rf"
  line 'station: D'
  line 'findings: F1 F3'
  is .review.unusable false
}
t 'B: the finding IDs of the review report give station D' b_report_ids

b_report_commas() {
  use gated
  review_lines "$OPEN F1, F3,F4"
  ok record "$ARCH" end --report "$rf" --open 'F4 F1 F3'
  line 'findings: F1 F3 F4'
}
t 'B: a report line with commas is accepted, and --open can have another order' b_report_commas

b_report_none() {
  use gated_np
  review_lines "$OPEN none" "$UNUSABLE none"
  ok record "$ARCH" end --report "$rf"
  line 'station: report'
  line 'verdict: PASS'
  line "data: review reports: $rf"
  line 'data: bindings with a Rebound line: 0'
  line 'data: bindings that an audit rejected: 0'
}
t 'B: a report line with none and no unusable check gives the verdict PASS' b_report_none

b_report_unusable() {
  use gated_np
  review_lines "$OPEN none" "$UNUSABLE security, code-quality"
  ok record "$ARCH" end --report "$rf"
  line 'station: report'
  line 'verdict: INCOMPLETE'
  is .review.unusable true
}
t 'B: a check name in the report line of unusable checks gives INCOMPLETE' b_report_unusable

c_next_lines() {
  local base first
  use gated
  base=$(q .run.base_commit | cut -c 1-7)
  ok next "$ARCH"
  line "diff: git diff $base...HEAD"
  line 'changed tests: none'
  if printf '%s\n' "$out" | grep -q '^review report:'; then fail "the first review has a report: $out"; fi
  review F1
  first=$(q .review.commit | cut -c 1-7)
  start
  code tests/old.test.ts 'change a protected test'
  end
  gate
  line 'station: C'
  line "diff: git diff $first..HEAD"
  line "review report: $(q .review.report)"
  line 'changed tests: tests/old.test.ts'
}
t 'B: next of station C gives the diff, the last report and the changed tests' c_next_lines

f_report_no_line() {
  use gated
  review_lines 'No findings line.'
  refuses "no '**Open blocking findings:**' line" record "$ARCH" end --report "$rf"
  has '--open'
}
t 'F: a report with no findings line and no --open makes record end refuse' f_report_no_line

f_report_differs() {
  use gated
  review_lines "$OPEN F1 F3"
  refuses "--open has 'F1', and the report has 'F1 F3'" record "$ARCH" end --report "$rf" --open F1
  refuses "--open has 'none'" record "$ARCH" end --report "$rf" --open none
}
t 'F: --open that differs from the report makes record end refuse' f_report_differs

f_report_bad_word() {
  use gated
  review_lines "$OPEN F1 and F3"
  refuses 'must have finding IDs' record "$ARCH" end --report "$rf"
  printf '%s\n' "$OPEN" > "$rf"
  refuses 'must have finding IDs' record "$ARCH" end --report "$rf"
}
t 'F: a findings line with another word or no value makes record end refuse' f_report_bad_word

reject() { # $1 = check ID. An audit rejects the binding that is bound at HEAD.
  edit "$BIND" "/^## / { on = (\$2 == \"$1\") } on && /Audit:/ { print \"> **Bound at:** $(git rev-parse --short HEAD) · **Audit:** REJECTED, 2026-12-24 — reason\"; next } { print }"
}

b_rejected_once() {
  use appr
  start
  code "$SRC1" 'code'
  bind C1.1
  reject C1.1
  start
  is '.audit_rejected["C1.1"]' 1
  ok next "$ARCH"
  start
  is '.audit_rejected["C1.1"]' 1
  reject C1.1 # a new binding, rejected again
  start
  is '.audit_rejected["C1.1"]' 2
}
t 'B: each rejected binding is counted one time, and a second rejection counts again' b_rejected_once

b_rejected_refused_end() {
  use appr
  start
  code "$SRC1" 'code'
  bind C1.1
  reject C1.1
  section A "$R11=PASS" "$R12=PASS"
  refuses 'Audit: REJECTED' record "$ARCH" end
  is '.audit_rejected["C1.1"]' 1
}
t 'B: a record end that refuses also counts the rejection' b_rejected_refused_end

b_rejected_report() {
  use appr
  start
  bind C2.1 C1.1
  reject C2.1
  reject C1.1
  start
  reject C1.1
  edit "$TASKS" '/^## Task/ { n = $3 } n == "T1:" && /Status:/ { print "> **Status:** blocked"; next } { print }'
  end
  line 'station: report'
  line 'data: bindings that an audit rejected: 3 (C1.1 C2.1)'
  close_run
  ok approve "$ARCH"
  start
  is '.audit_rejected | tojson' '{}' # the text of the last run is not counted again
}
t 'B: the report data lists the rejected bindings, and a new run starts from zero' b_rejected_report

# ---------------------------------------------------------------- C. push hook

c_deny() {
  denied 'git push'
  denied 'git push origin main'
  denied 'git -C . push origin main'
  denied 'git -c a=b push'
  denied 'cd x && git push'
  denied 'bash -c "git push"'
}
t 'C: the hook denies each form of a push' c_deny

c_allow() {
  allowed 'git status'
  allowed 'git stash push'
  allowed 'git log --grep push'
  allowed 'echo push'
}
t 'C: the hook permits commands that do not push' c_allow

c_deny_pr() {
  denied 'gh pr create'
  denied 'gh pr create --fill'
  denied 'gh pr new'
  denied 'gh -R o/r pr create'
  denied 'gh --repo o/r pr create'
  denied 'gh --repo=o/r pr create'
  denied 'gh pr -R o/r create'
  denied 'cd x && gh pr create'
  denied 'sudo gh pr create'
  denied 'bash -c "gh pr create --fill"'
  denied '/opt/homebrew/bin/gh pr create'
  has 'does not open a pull request'
}
t 'C: the hook denies each form of gh pr create' c_deny_pr

c_allow_gh() {
  allowed 'gh pr view 59'
  allowed 'gh pr list'
  allowed 'gh pr diff'
  allowed 'gh issue create'
  allowed 'gh pr; create'
  allowed 'echo gh pr create'
  allowed 'git status'
}
t 'C: the hook permits gh commands that do not open a pull request' c_allow_gh

# ---------------------------------------------------------------- D. Stop hook

stop() { # $1 = exit code, $2 = the input (optional). Runs in the current folder.
  local input=${2:-}
  [ -n "$input" ] || input='{}'
  rc=0
  out=$(printf '%s' "$input" | bash "$chain" hook-stop 2>&1) || rc=$?
  [ "$rc" = "$1" ] || fail "hook-stop exits $rc, not $1: $out"
}

d_open() {
  use appr
  stop 2
  has 'no final verdict'
  start
  stop 2
  mkdir "$PWD.gated"
  cd "$PWD.gated"
  use gated
  stop 2
}
t 'D: the Stop hook prevents a stop while the run has no final verdict' d_open

tasks_input() { # $1 = type, $2 = status of the one background task
  jq -n --arg t "$1" --arg s "$2" '{background_tasks: [{id: "b1", type: $t, status: $s, description: "d"}]}'
}

d_subagent() {
  use appr
  stop 0 "$(tasks_input subagent running)"
  stop 0 '{"background_tasks":[{"type":"shell","status":"running"},{"type":"subagent","status":"running"}]}'
}
t 'D: the Stop hook permits a stop while a subagent runs' d_subagent

d_no_subagent() {
  use appr
  stop 2 '{"background_tasks":[]}'
  stop 2 '{}'
  stop 2 "$(tasks_input shell running)"
  stop 2 "$(tasks_input subagent completed)"
  stop 2 '{"background_tasks":{"a":{"type":"subagent","status":"running"}}}'
  stop 2 'not JSON'
  has 'no final verdict'
}
t 'D: the Stop hook prevents a stop with no running subagent in its input' d_no_subagent

d_report_not_written() {
  use gated_np
  review none
  stop 2
}
t 'D: the Stop hook prevents a stop before the report closes the run' d_report_not_written

d_operator() {
  use gated
  review none
  close_run
  ok approve "$ARCH"
  stop 0
  start
  stop 0
}
t 'D: the Stop hook permits a stop when the next station is operator' d_operator

d_final() {
  use gated_np
  review none
  close_run
  stop 0
}
t 'D: the Stop hook permits a stop after the final verdict' d_final

d_no_state() {
  git init -q .
  stop 0
}
t 'D: the Stop hook permits a stop in a repository with no state record' d_no_state

d_from_cwd() {
  use appr
  local dir=$PWD
  cd "$tmp"
  rc=0
  out=$(jq -n --arg c "$dir" '{cwd: $c}' | bash "$chain" hook-stop 2>&1) || rc=$?
  [ "$rc" = 2 ] || fail "hook-stop with the cwd of the input exits $rc: $out"
}
t 'D: the Stop hook finds the repository from the cwd of its input' d_from_cwd

# ---------------------------------------------------------------- E. enforcement

deny_count() { jq --arg e "$1" '[.permissions.deny // [] | .[] | select(. == $e)] | length' "$SETTINGS"; }
rules_once() {
  local f
  for f in "$REQ" "$ARCH" "$QA"; do
    [ "$(deny_count "Edit(/$f)")" = 1 ] || fail "not one deny rule for $f: $(cat "$SETTINGS")"
  done
}

e_on() {
  use appr
  ok enforce on "$ARCH"
  rules_once
  [ "$(jq '.permissions.deny | length' "$SETTINGS")" = 3 ] || fail "not 3 deny rules"
  [ "$(jq -r '.hooks.PreToolUse[0].matcher' "$SETTINGS")" = Bash ] || fail "the push hook has no Bash matcher"
  local push stop_cmd
  push=$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$SETTINGS")
  stop_cmd=$(jq -r '.hooks.Stop[0].hooks[0].command' "$SETTINGS")
  out=$(echo '{"tool_input":{"command":"git push"}}' | bash -c "$push")
  has '"deny"'
  rc=0
  echo '{}' | bash -c "$stop_cmd" > /dev/null 2>&1 || rc=$?
  [ "$rc" = 2 ] || fail "the installed Stop hook exits $rc, not 2"
}
t 'E: enforce on adds the three deny rules and two hooks that run' e_on

e_off_created() {
  use appr
  ok enforce on "$ARCH"
  ok enforce off
  [ ! -f "$SETTINGS" ] || fail "the settings file stays: $(cat "$SETTINGS")"
}
t 'E: enforce off removes the settings file that enforce on created' e_off_created

e_keeps() {
  use appr
  mkdir -p .claude
  jq -n --arg e "Edit(/$REQ)" '{model: "x", permissions: {deny: ["Read(./.env)", $e], allow: ["Bash(ls:*)"]},
    hooks: {Stop: [{hooks: [{type: "command", command: "echo mine"}]}]}}' > "$SETTINGS"
  jq -S . "$SETTINGS" > "$PWD.settings.before"
  ok enforce on "$ARCH"
  rules_once
  [ "$(jq '.hooks.Stop | length' "$SETTINGS")" = 2 ] || fail "the Stop hook of the developer is not kept"
  ok enforce on "$ARCH"
  ok enforce off
  jq -S . "$SETTINGS" > "$PWD.settings.after"
  cmp -s "$PWD.settings.before" "$PWD.settings.after" ||
    fail "off does not give the file from before: $(diff "$PWD.settings.before" "$PWD.settings.after" || true)"
}
t 'E: entries that were in the settings file before stay after enforce off' e_keeps

e_twice() {
  use appr
  ok enforce on "$ARCH"
  ok enforce on "$ARCH"
  rules_once
  [ "$(jq '.hooks.PreToolUse | length' "$SETTINGS")" = 1 ] || fail "two push hooks"
  [ "$(jq '.hooks.Stop | length' "$SETTINGS")" = 1 ] || fail "two Stop hooks"
  ok enforce off
  [ ! -f "$SETTINGS" ] || fail "the settings file stays after two times on"
}
t 'E: enforce on two times does not duplicate an entry' e_twice

SIDE=build-feature.enforcement

e_side_file() {
  use appr
  ok enforce on "$ARCH"
  [ -f ".git/$SIDE" ] || fail "no side file in the git directory"
  out=$(git status --porcelain --untracked-files=all)
  case "$out" in *"$SIDE"*) fail "the side file is in the working tree: $out" ;; esac
  ok enforce off
  [ ! -f ".git/$SIDE" ] || fail "the side file stays after off"
}
t 'E: the side file is in the git directory, and enforce off removes it' e_side_file

e_side_worktree() {
  use appr
  git worktree add -q --detach "$PWD.wt"
  cd "$PWD.wt"
  local side
  side="$(git rev-parse --git-dir)/$SIDE"
  ok enforce on "$ARCH"
  [ -f "$side" ] || fail "no side file in the git directory of the worktree: $side"
  out=$(git status --porcelain --untracked-files=all)
  case "$out" in *"$SIDE"*) fail "the side file is in the working tree: $out" ;; esac
  ok enforce off
  [ ! -f "$side" ] || fail "the side file stays after off"
  [ ! -f "$SETTINGS" ] || fail "the settings file stays"
}
t 'E: enforce on and off work in a linked worktree' e_side_worktree

# ---------------------------------------------------------------- F. other rules

f_pending() {
  use appr
  start
  code "$SRC1" 'code'
  bind C1.1
  section A "$R11=pending" "$R12=PASS"
  refuses "is 'pending'" record "$ARCH" end
}
t 'F: a pending row makes record end refuse' f_pending

f_no_audit() {
  use appr
  start
  code "$SRC1" 'code'
  section A "$R11=PASS" "$R12=PASS"
  refuses "Audit: none" record "$ARCH" end
  bind C1.1
  edit "$BIND" '{ sub(/Audit:\*\* PASS/, "Audit:** REJECTED"); print }'
  refuses "Audit: REJECTED" record "$ARCH" end
}
t 'F: a binding with no Audit PASS makes record end refuse' f_no_audit

f_other_commit() {
  use appr
  start
  code "$SRC1" 'code'
  bind C1.1
  section A "$R11=PASS" "$R12=PASS"
  code "$SRC1" 'code after the verifier'
  refuses 'HEAD has other code' record "$ARCH" end
}
t 'F: results for another commit make record end refuse' f_other_commit

f_dirty() {
  use appr
  start
  code "$SRC1" 'code'
  bind C1.1
  section A "$R11=PASS" "$R12=PASS"
  echo 'new' > src/new-file.ts
  refuses 'uncommitted files' record "$ARCH" end
}
t 'F: uncommitted code makes record end refuse' f_dirty

f_no_section() {
  use appr
  start
  refuses 'no section' record "$ARCH" end
  section B "$R11=PASS"
  refuses "has the station 'B'" record "$ARCH" end
}
t 'F: record end refuses with no results section for the attempt and station' f_no_section

f_operator_mark() {
  use appr
  start
  code "$SRC1" 'code'
  bind C1.1
  section A "$R11=PENDING-OPERATOR" "$R12=PASS"
  refuses 'no [operator] mark' record "$ARCH" end
}
t 'F: PENDING-OPERATOR on a row with no operator mark makes record end refuse' f_operator_mark

f_gate_rows() {
  use built
  start
  section B "$R11=PASS"
  refuses "no 'build' row" record "$ARCH" end
  start
  section B 'build=PASS' "$R11=PASS"
  refuses "no 'suite' row" record "$ARCH" end
}
t 'F: a gate section needs the build row and the suite row' f_gate_rows

f_shared_file() {
  use appr
  task1
  task2
  start
  code "$SRC1" 'call the audit'
  bind C3.1
  section A "$R31=PASS" "$R32=PASS"
  ok next "$ARCH"
  line 'checks to run: T3 T1'
  refuses "no row for: $R11" record "$ARCH" end
}
t 'F: a change of a shared file makes the checks of the done owner run again' f_shared_file

f_review_invalid() {
  use gated
  start
  code "$SRC1" 'a change during the review'
  refuses 'review started without a valid gate pass' check "$ARCH"
  ok next "$ARCH"
  line 'station: B'
}
t 'F: a review with no valid gate pass fails the check, and B is next' f_review_invalid

f_review_args() {
  use gated
  start
  refuses 'give the review report' record "$ARCH" end --open none
  refuses 'does not exist' record "$ARCH" end --report specs/reviews/none.md --open none
  refuses 'must be in specs/reviews/' record "$ARCH" end --report "$REQ" --open none
  echo '# Review' > specs/reviews/R.md
  refuses 'give the open' record "$ARCH" end --report specs/reviews/R.md
}
t 'F: the end of a review needs a report in specs/reviews and the open findings' f_review_args

f_done_by_hand() {
  use appr
  edit "$TASKS" '/^## Task/ { n = $3 } n == "T2:" && /Status:/ { print "> **Status:** done"; next } { print }'
  refuses "T2 has the status 'done'" check "$ARCH"
}
t 'F: check fails for a done task that no result proves' f_done_by_hand

f_run_report() {
  use gated_np
  review none
  refuses 'the report of the run is missing' record "$ARCH" end
  printf '**Verdict:** FAIL\n' > specs/reviews/RUN-9-dup-r1.md
  refuses "no 'Verdict:' line with PASS" record "$ARCH" end
  is .final false
  close_run
  rm -f specs/reviews/RUN-9-dup-r1.md
  refuses 'the report of the run is missing' check "$ARCH"
}
t 'F: the run closes only with its report, and check needs the report' f_run_report

f_review_report_gone() {
  use gated
  review F1
  rm -f specs/reviews/REVIEW-9-dup-*.md
  refuses 'the review report is missing' check "$ARCH"
}
t 'F: check fails when the review report is missing' f_review_report_gone

f_dirty_approve() {
  use plan
  echo 'new' > src/new-file.ts
  refuses 'only the plan files can be uncommitted' approve "$ARCH"
}
t 'F: approve refuses an uncommitted file that is not a plan file' f_dirty_approve

f_no_approved_row() {
  use plan
  edit "$QA" '!/^> \*\*Approved:\*\*/'
  refuses 'no Approved row' approve "$ARCH"
}
t 'F: approve refuses a QA file with no Approved row' f_no_approved_row

amend() { # T1 is done, T2 ends the run with a plan UNKNOWN, then the plan of T2 changes
  use appr
  task1
  start
  code "$SRC2" 'error'
  bind C2.1 C2.2
  section A "$R21=UNKNOWN, plan" "$(op_row)"
  end
  close_run
  edit "$QA" '{ sub(/Open the registration page\.$/, "Open the page of the registration."); print }'
  set_hash
  ok approve "$ARCH"
}

f_amend_bindings() {
  amend
  has 'amended: T2'
  if grep -q '^## C2\.' "$BIND"; then fail "the bindings of T2 stay"; fi
  grep -qx '## C1.1' "$BIND" || fail "the binding of T1 is removed"
  status_is T1 done
  status_is T2 'not started'
  is .run.id r2
  line 'tasks: T2'
  [ -z "$(git status --porcelain)" ] || fail "uncommitted files: $(git status --porcelain)"
}
t 'F: a new approval after an amendment removes the bindings of the changed task only' f_amend_bindings

f_amend_results() {
  amend
  grep -qF "| $R11 |" "$RES" || fail "the results of T1 are removed"
  grep -qF "| $R21 |" "$RES" || fail "an earlier results section changed"
  is '.done_at.T2 // "none"' none
  is '.done_at.T1 | length > 0' true
}
t 'F: a new approval after an amendment keeps each earlier results section, and the changed task has no valid result' f_amend_results

f_repair_diff() {
  use appr
  start
  base=$(git rev-parse --short=7 HEAD~1)
  code "$SRC1" 'reject a duplicate'
  bind C1.1
  section A "$R11=FAIL" "$R12=PASS"
  end
  line 'kind: repair'
  line "diff: git diff $base..HEAD"
  is '.attempt.commit | length' 40
}
t 'F: a repair gets the diff since the start of the first attempt of its task, and the record has the candidate commit' f_repair_diff

f_other_records() {
  use appr
  mkdir -p specs/reviews
  echo '# Another feature' > specs/reviews/RUN-8-other-r1.md
  task1
  git status --porcelain | grep -qF '?? specs/reviews/RUN-8-other-r1.md' || fail "a record commit took the file of another plan: $(git status --porcelain)"
}
t 'F: a record commit has only the record files of its own plan' f_other_records

f_a_then_operator() { # T1 is done, T2 is blocked with an open operator row: the second start
  use appr
  task1
  start
  awk '/^## Task T2:/ { t2 = 1 } t2 && /^> \*\*Status:\*\*/ { print "> **Status:** blocked"; print "> **Blocked:** the test"; t2 = 0; next } { print }' "$TASKS" > "$PWD.t"
  cp "$PWD.t" "$TASKS"
  end
  line 'verdict: FAIL'
  close_run
  ok approve "$ARCH"
  line 'station: A'
  line 'tasks: T2'
  task2
  task3
  gate
  review none
  line 'verdict: INCOMPLETE'
  has "operator rows are open: $R22"
  close_run
  ok approve "$ARCH"
  line 'station: operator'
  start
  section operator "$R22 [operator]=PASS"
  bind C2.2
  end
  line 'station: B'
}
t 'F: a task that is not done goes first, and the next start gives operator when each task is done' f_a_then_operator

f_second_repo() {
  use plan
  edit "$TASKS" '{ sub(/New: `src\/services\/audit\.ts`/, "New: `api:src/services/audit.ts`"); print }'
  refuses 'second repository' approve "$ARCH"
}
t 'F: approve refuses a plan with a footprint path in a second repository' f_second_repo

f_usage() {
  use appr
  run nothing
  [ "$rc" = 2 ] || fail "an unknown command exits $rc"
  run record "$ARCH" middle
  [ "$rc" = 2 ] || fail "an unknown record action exits $rc"
  run next missing.md
  [ "$rc" = 2 ] || fail "a missing ARCH exits $rc"
}
t 'F: wrong usage or a missing file exits 2' f_usage

if [ "${#pids[@]}" -gt 0 ]; then flush; fi
name=end
if [ "$failed" != 0 ]; then
  echo "FAIL: chain.sh, $failed of $count tests" >&2
  exit 1
fi
echo "PASS: chain.sh, $count tests"
