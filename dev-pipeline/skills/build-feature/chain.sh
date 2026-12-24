#!/usr/bin/env bash
# chain.sh: keep the state of one /build-feature run, and decide the next station.
#
# Usage:
#   chain.sh approve <ARCH path> [--base <ref>]
#   chain.sh next <ARCH path>
#   chain.sh record <ARCH path> start
#   chain.sh record <ARCH path> end [--report <path>] [--open <IDs>] [--unusable]
#   chain.sh check <ARCH path>
#   chain.sh enforce on <ARCH path>
#   chain.sh enforce off
#   chain.sh hook-push        (PreToolUse hook: the JSON of the tool call is on stdin)
#   chain.sh hook-stop        (Stop hook: the JSON of the stop is on stdin)
#
#   approve   Check the plan hash and the coverage, commit the plan files as
#             "chore(<N>): approve plan", and start the state record. With a
#             state record that has no final verdict, it resumes that run. After a
#             final verdict, it starts a new run.
#   next      Print the next station, its input and the counters.
#   record    start: start the attempt that "next" gives, and set the task status.
#             end: read the results of the attempt, set the task status, write
#             "complete" or "stopped" in the results section, decide the next
#             station, and commit the record files. For station C, give the review
#             report, and the IDs of the open Critical, High and Medium findings
#             (--open "F1 F3", or --open none). --unusable: a required review
#             check gave no usable report after one retry. At the station
#             "report", end closes the run.
#             At station C, the report can give the findings in a line
#             "**Open blocking findings:** F1 F3" (or none). Then --open is not
#             necessary, and when you give it, the two must have the same IDs. A
#             line "**Required checks with no usable report:** <names>" with a value
#             other than none is the same as --unusable.
#   check     Fail if a frozen file changed, a result is missing or belongs to
#             another commit, a review started without a valid gate pass, or a
#             report is missing.
#   enforce   on: add the deny rules and the two hooks to .claude/settings.local.json.
#             off: remove them.
#   hook-push Deny a command that pushes (git push) or that opens a pull request
#             (gh pr create).
#
# Files (paths are relative to the root of the repository):
#   specs/reviews/RUN-<N>-<slug>.state.json   the state record. Only this script writes it.
#   specs/qa/QA-RESULTS-<N>-<slug>.md         read. "record" adds the completion word.
#   specs/qa/QA-BINDINGS-<N>-<slug>.md        read. "approve" removes the bindings of a
#                                             task that an amendment changed.
#   specs/tasks/TASKS-<N>-<slug>.md           "record" and "approve" write Status and Blocked.
#
# Side effects:
#   approve   one commit of the plan files, one commit of the record files
#   record    one commit of the record files of this plan: TASKS, the results, the
#             bindings, the state record, the review reports and the report of the run
#   next, check   can write the verdict FAIL into the state record when a frozen file changed
#   enforce   writes .claude/settings.local.json, and build-feature.enforcement in
#             the git directory
#   The script never pushes, and never contacts a remote.
#
# Exit codes:
#   0  done
#   1  a rule fails. The message says what to do
#   2  wrong usage, or a missing file or tool. For hook-stop: the stop is not permitted
#
# Needs: git, jq, and check-criteria.sh in the folder of this script.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
self="$here/$(basename "$0")"
MARK='# build-feature'
REPAIR_LIMIT=2
GATE_LIMIT=2
REVIEW_FIX_LIMIT=2

usage() { awk 'NR > 1 && /^set -euo/ { exit } NR > 1 { sub(/^# ?/, ""); print }' "$0"; }
die() { echo "chain: $*" >&2; exit 2; }
fail() { echo "chain: $*" >&2; exit 1; }

tmpd=$(mktemp -d)
trap 'rm -rf -- "$tmpd"' EXIT

# ---------------------------------------------------------------- plan files

# Print the first path with the given prefix in one header row of the ARCH.
header_path() { # $1 = row name, $2 = file name prefix
  { grep -m 1 "^> \*\*$1:\*\*" "$arch" || true; } |
    { grep -oE "[^ \`]*$2-[^ \`]*\.md" || true; } | head -n 1
}

load_plan() { # $1 = ARCH path. Sets the plan variables, and goes to the root.
  local arg=$1 dir
  [ -n "$arg" ] || die "give the ARCH path (see --help)"
  [ -f "$arg" ] || die "the ARCH file does not exist: $arg"
  command -v jq > /dev/null 2>&1 || die "jq is necessary"
  dir=$(cd "$(dirname "$arg")/../.." && pwd -P)
  cd "$dir"
  root=$(git rev-parse --show-toplevel 2> /dev/null) || die "the plan is not in a git repository"
  root=$(cd "$root" && pwd -P)
  [ "$root" = "$dir" ] || die "the folder that contains specs/ must be the root of the git repository"
  arch="specs/architecture/$(basename "$arg")"
  [ -f "$arch" ] || die "the ARCH file must be in specs/architecture/: $arg"
  stem=$(basename "$arch" .md)
  stem=${stem#ARCH-}
  req=$(header_path 'Requirements source' REQ)
  tasks=$(header_path 'Tasks' TASKS)
  [ -n "$tasks" ] || die "the ARCH has no '> **Tasks:**' row with a TASKS path"
  [ -f "$tasks" ] || die "the TASKS file does not exist: $tasks"
  if [ -n "$req" ] && [ ! -f "$req" ]; then die "the REQ file does not exist: $req"; fi
  qa="specs/qa/QA-$stem.md"
  [ -f "$qa" ] || die "the QA file does not exist: $qa"
  results="specs/qa/QA-RESULTS-$stem.md"
  bindings="specs/qa/QA-BINDINGS-$stem.md"
  state="specs/reviews/RUN-$stem.state.json"
  case "$stem" in
    [A-Z]*-[0-9]*) issue=$(printf '%s' "$stem" | sed -E 's/^([A-Z][A-Z0-9]*-[0-9]+).*/\1/') ;;
    *) issue=${stem%%-*} ;;
  esac
  excl=(":(exclude)$tasks" ":(exclude)$results" ":(exclude)$bindings" ":(exclude)specs/reviews" ":(exclude)specs/tasks/evidence")
}

need_state() { [ -f "$state" ] || fail "no state record: $state. Run: chain.sh approve $arch"; }

# ---------------------------------------------------------------- state record

jget() { jq -r "$1" "$state"; }
jset() { # $1 = filter, then jq options
  local f=$1
  shift
  jq "$@" "$f" "$state" > "$state.tmp"
  mv "$state.tmp" "$state"
}

# ---------------------------------------------------------------- parsers

# TASKS: one line for each task: ID, status, dependencies.
task_info() {
  awk '
    function out() { if (id != "") printf "%s\t%s\t%s\n", id, status, deps }
    /^## Task T[0-9]+/ { out(); id = $3; sub(/:.*/, "", id); status = ""; deps = ""; next }
    /^## / { out(); id = "" }
    id != "" && /^> \*\*Status:\*\*/ { s = $0; sub(/^> \*\*Status:\*\*[ \t]*/, "", s); sub(/[ \t]+$/, "", s); status = s }
    id != "" && /^> \*\*Depends on:\*\*/ {
      s = $0
      while (match(s, /T[0-9]+/)) { deps = deps (deps == "" ? "" : ",") substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH) }
    }
    END { out() }
  ' "$tasks"
}

# TASKS: one line for each path that a task owns or also touches: ID, path.
task_paths() {
  awk '
    function ticks(s, all) {
      while (match(s, /`[^`]+`/)) {
        printf "%s\t%s\n", id, substr(s, RSTART + 1, RLENGTH - 2)
        s = substr(s, RSTART + RLENGTH)
        if (!all) break
      }
    }
    /^## Task T[0-9]+/ { id = $3; sub(/:.*/, "", id); also = 0; next }
    /^## / { id = ""; also = 0 }
    id != "" && /^> \*\*Footprint slice:\*\*/ { ticks($0, 1); next }
    id != "" && /^\*\*Also touches:\*\*/ { also = 1; next }
    id != "" && also && /^- / { ticks($0, 0); next }
    id != "" && also && !/^[ \t]*$/ { also = 0 }
  ' "$tasks"
}

task_status() { task_info | awk -F'\t' -v t="$1" '$1 == t { print $2 }'; }

set_status() { # $1 = task, $2 = status, $3 = reason for a Blocked line (optional)
  awk -v T="$1" -v S="$2" -v B="${3:-}" '
    /^## Task T[0-9]+/ { cur = $3; sub(/:.*/, "", cur) }
    /^## / && !/^## Task T[0-9]+/ { cur = "" }
    cur == T && /^> \*\*Status:\*\*/ { print "> **Status:** " S; if (B != "") print "> **Blocked:** " B; next }
    cur == T && /^> \*\*Blocked:\*\*/ { next }
    { print }
  ' "$tasks" > "$tmpd/tasks.new"
  cat "$tmpd/tasks.new" > "$tasks"
}

# TASKS without the parts that can change during a run.
norm_tasks() {
  awk '
    /^## Decisions/ { skip = 2; next }
    /^## / { skip = 0 }
    /^### Evidence/ { if (skip != 2) skip = 1; next }
    /^### / { if (skip == 1) skip = 0 }
    skip { next }
    /^> \*\*Status:\*\*/ || /^> \*\*Blocked:\*\*/ { next }
    { print }
  '
}

# QA file: one line for each row: "C3.1 / R1.1", then "op" for an operator row.
qa_rows() {
  awk '
    /^### C[0-9]+\.[0-9]+/ { c = $2; sub(/:.*/, "", c); inexp = 0; next }
    /^## / { c = ""; inexp = 0 }
    c != "" && /^- Expected:/ { inexp = 1; next }
    c != "" && inexp && /^[ \t]+- / {
      line = $0; sub(/^[ \t]+- /, "", line)
      id = line; sub(/[ :].*/, "", id)
      printf "%s / %s\t%s\n", c, id, (line ~ /^[^:]*\[operator\]/ ? "op" : "-")
      next
    }
    c != "" && inexp && /^- / { inexp = 0 }
  ' "$qa"
}

# Results: "H, attempt, station, commit, word" for each section, and
# "R, attempt, row, status" for each row of a check, of the build or of the suite.
res_all() {
  [ -f "$results" ] || return 0
  awk '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    /^## Run / {
      h = $0; sub(/^## Run /, "", h)
      n = split(h, P, " · ")
      id = trim(P[1]); station = ""; commit = ""; word = ""
      for (i = 2; i <= n; i++) {
        p = trim(P[i])
        if (p ~ /^station /) { station = p; sub(/^station /, "", station) }
        else if (p ~ /^commit /) { commit = p; sub(/^commit /, "", commit) }
        else if (p == "complete" || p == "stopped") word = p
      }
      printf "H\t%s\t%s\t%s\t%s\n", id, station, commit, word
      next
    }
    /^## / { id = "" }
    id != "" && /^\|/ {
      line = $0
      gsub(/\\\|/, "\001", line)
      sub(/^\|[ \t]*/, "", line); sub(/[ \t]*\|[ \t]*$/, "", line)
      n = split(line, C, "|")
      row = trim(C[1]); st = trim(C[n])
      sub(/[ \t]*\[operator\]$/, "", row)
      if (row ~ /^C[0-9]+\.[0-9]+ \/ [A-Z]+[0-9]+(\.[0-9]+)?$/ || row == "build" || row == "suite")
        printf "R\t%s\t%s\t%s\n", id, row, st
    }
  ' "$results"
}

# Add the completion word to the header of one results section.
mark_section() { # $1 = attempt ID, $2 = complete or stopped
  [ -f "$results" ] || return 0
  awk -v ID="$1" -v W="$2" '
    /^## Run / {
      h = $0; sub(/^## Run /, "", h); split(h, P, " · ")
      id = P[1]; sub(/[ \t]+$/, "", id)
      if (id == ID && $0 !~ / · (complete|stopped)[ \t]*$/) { sub(/[ \t]+$/, ""); print $0 " · " W; next }
    }
    { print }
  ' "$results" > "$tmpd/results.new"
  cat "$tmpd/results.new" > "$results"
}

# Bindings: one line for each check: ID, the first word of its Audit field, and
# the whole line that has the field.
audits() {
  [ -f "$bindings" ] || return 0
  awk '
    /^## C[0-9]+\.[0-9]+[ \t]*$/ { c = $2; next }
    /^## / { c = "" }
    c != "" && /\*\*Audit:\*\*/ {
      a = $0; sub(/.*\*\*Audit:\*\*[ \t]*/, "", a); sub(/[ ,].*/, "", a)
      printf "%s\t%s\t%s\n", c, a, $0; c = ""
    }
  ' "$bindings"
}

# Count each REJECTED binding one time. A rebind removes the text, so the count is
# in the state record. audit_seen keeps the last counted line of each check (it has
# "Bound at" and the Audit field): the same line is not a new rejection.
count_rejections() {
  local c a text
  audits | awk -F'\t' '$2 ~ /^REJECTED/' > "$tmpd/rejected"
  while IFS=$'\t' read -r c a text; do
    jset 'if .audit_seen[$c] == $t then . else .audit_seen[$c] = $t | .audit_rejected[$c] = ((.audit_rejected[$c] // 0) + 1) end' \
      --arg c "$c" --arg t "$text"
  done < "$tmpd/rejected"
}

row_task() { printf '%s' "$1" | sed -E 's/^C([0-9]+)\..*/T\1/'; }

# ---------------------------------------------------------------- git

# True if HEAD has the same code as the given commit. Record files do not count.
code_equal() {
  [ -n "$1" ] && [ "$1" != null ] || return 1
  git cat-file -e "$1^{commit}" 2> /dev/null || return 1
  git diff --quiet "$1" HEAD -- . "${excl[@]}"
}

# Print each uncommitted file that is not a record file.
dirty_code() {
  git status --porcelain --untracked-files=all | sed -e 's/^...//' -e 's/.* -> //' -e 's/^"//' -e 's/"$//' |
    while IFS= read -r p; do
      case "$p" in
        "$tasks" | "$results" | "$bindings" | specs/reviews/* | specs/tasks/evidence/*) ;;
        .claude/settings.local.json) ;;
        scripts/qa-browser.mjs | scripts/qa-clips.mjs) ;;
        *) printf '%s\n' "$p" ;;
      esac
    done
}

commit_records() { # $1 = message
  local p paths
  paths=()
  for p in "$tasks" "$results" "$bindings" "$state" "specs/tasks/evidence/$stem" specs/reviews/RUN-"$stem"-*.md; do
    if [ -e "$p" ]; then paths+=("$p"); fi
  done
  while IFS= read -r p; do
    if [ -n "$p" ] && [ -e "$p" ]; then paths+=("$p"); fi
  done << EOF
$(jq -r '.review.reports // [] | .[]' "$state" 2> /dev/null || true)
EOF
  git add -- "${paths[@]}"
  if ! git diff --cached --quiet -- "${paths[@]}"; then
    git commit -q -m "chore($issue): $1" -- "${paths[@]}"
  fi
}

# Print the first frozen file that differs from the approval commit.
frozen_changed() {
  local ac f
  ac=$(jget .run.approval_commit)
  for f in "$req" "$arch" "$qa"; do
    [ -n "$f" ] || continue
    if ! git diff --quiet "$ac" -- "$f" 2> /dev/null; then
      printf '%s\n' "$f"
      return 0
    fi
  done
  if [ "$(git show "$ac:$tasks" 2> /dev/null | norm_tasks)" != "$(norm_tasks < "$tasks")" ]; then
    printf '%s\n' "$tasks"
  fi
}

gate_valid() { code_equal "$(jget '.gate.commit // ""')" && [ -z "$(dirty_code)" ]; }

# Print each operator row that has no PASS for the code of HEAD.
open_operator_rows() {
  local id commit
  qa_rows | awk -F'\t' '$2 == "op" { print $1 }' > "$tmpd/ops"
  [ -s "$tmpd/ops" ] || return 0
  res_all > "$tmpd/all"
  : > "$tmpd/oppass"
  awk -F'\t' '$1 == "H" && $3 == "operator" && $5 == "complete" { print $2 "\t" $4 }' "$tmpd/all" |
    while IFS=$'\t' read -r id commit; do
      if code_equal "$commit"; then
        awk -F'\t' -v id="$id" '$1 == "R" && $2 == id && $4 == "PASS" { print $3 }' "$tmpd/all" >> "$tmpd/oppass"
      fi
    done
  grep -vxFf "$tmpd/oppass" "$tmpd/ops" || true
}

# Print each test or fixture file that changed after it was protected.
changed_tests() {
  local c
  {
    jget '.run.approval_commit'
    jget '.protected_at // [] | .[]'
  } | sort -u | while IFS= read -r c; do
    git cat-file -e "$c^{commit}" 2> /dev/null || continue
    git diff --name-status "$c" HEAD | awk -F'\t' '$1 !~ /^A/ { print $NF }'
  done | sort -u | grep -Ev '^specs/' |
    grep -E '(^|/)(tests?|__tests__|spec|e2e|fixtures?|__fixtures__|__snapshots__|testdata)/|\.(test|spec)\.[A-Za-z0-9]+$|_test\.[A-Za-z0-9]+$|(^|/)test_[^/]*\.py$' || true
}

# ---------------------------------------------------------------- transitions

set_next() { # $1 = station, $2 = kind, $3 = task numbers, $4 = note
  jset '.next = {station: $s, kind: $k, tasks: ($t | split(" ") | map(select(length > 0))), note: $n}' \
    --arg s "$1" --arg k "${2:-}" --arg t "${3:-}" --arg n "${4:-}"
}

set_verdict() { # $1 = verdict, $2 = reason
  jset '.verdict = $v | .reason = $r | .verdict_gate = false | .next = {station: "report", kind: "", tasks: [], note: ""}' \
    --arg v "$1" --arg r "$2"
}

end_verdict() { # the review has nothing to fix
  local open
  open=$(open_operator_rows | tr '\n' ';')
  if [ -n "$open" ]; then
    set_verdict INCOMPLETE "operator rows are open: $open"
  else
    set_verdict PASS "the gate passed for HEAD, and the review has nothing to fix"
  fi
  jset '.verdict_gate = true'
}

# Select the next task of station A from the queue.
schedule_a() {
  local q t deps d ok pick="" rows rounds
  q=$(jget '.queue | join(" ")')
  if [ -z "$q" ]; then
    set_next B "" "" ""
    return 0
  fi
  for t in $q; do
    deps=$(task_info | awk -F'\t' -v t="$t" '$1 == t { print $3 }' | tr ',' ' ')
    ok=1
    for d in $deps; do
      if [ "$(task_status "$d")" != done ]; then ok=0; fi
    done
    if [ "$ok" = 1 ]; then pick=$t; break; fi
  done
  if [ -z "$pick" ]; then pick=${q%% *}; fi
  rows=$(jq -r --arg t "$pick" '.failed[$t] // [] | join("; ")' "$state")
  if [ -n "$rows" ]; then
    rounds=$(jq -r --arg t "$pick" '.counters.repair_rounds[$t] // 0' "$state")
    # A repair after a failed row in station A counts. A repair that the gate sends does not.
    if [ "$(jq -r --arg t "$pick" '.count[$t] // false' "$state")" = true ]; then
      if [ "$rounds" -ge "$REPAIR_LIMIT" ]; then
        set_status "$pick" blocked "$REPAIR_LIMIT repair rounds did not correct: $rows"
        set_verdict FAIL "$pick is blocked: $REPAIR_LIMIT repair rounds did not correct $rows"
        return 0
      fi
      jset '.counters.repair_rounds[$t] = ((.counters.repair_rounds[$t] // 0) + 1) | del(.count[$t])' --arg t "$pick"
    fi
    set_next A repair "$pick" ""
  else
    set_next A task "$pick" ""
  fi
}

# Apply the rules that need no agent result.
refresh() {
  local f
  [ "$(jget .final)" = true ] && return 0
  f=$(frozen_changed)
  if [ -n "$f" ]; then
    case "$(jget '.reason // ""')" in
      *"the frozen file"*) ;;
      *)
        close_attempt stopped
        set_verdict FAIL "an agent changed the frozen file $f. Restore it from the approval commit $(jget .run.approval_commit | cut -c 1-7), then run /build-feature again"
        ;;
    esac
    return 0
  fi
  if [ "$(jget '.verdict // ""')" != "" ]; then
    if [ "$(jget '.verdict_gate // false')" = true ] && ! gate_valid; then
      jset '.verdict = null | .reason = null | .verdict_gate = false'
      set_next B "" "" "the gate pass belongs to another commit"
    fi
    return 0
  fi
  if [ "$(jget '.attempt.state // ""')" = started ]; then
    if [ "$(jget .attempt.station)" = C ] && ! gate_valid; then
      close_attempt stopped
      set_next B "" "" "the review started without a valid gate pass for HEAD"
    fi
  elif [ "$(jget .next.station)" = C ] && ! gate_valid; then
    set_next B "" "" "the gate pass belongs to another commit"
  fi
}

close_attempt() { # $1 = complete or stopped
  local id
  id=$(jget '.attempt.id // ""')
  [ -n "$id" ] || return 0
  [ "$(jget '.attempt.state')" = started ] || return 0
  mark_section "$id" "$1"
  jset '.attempt.state = "completed"'
}

counters_line() {
  jq -r --arg rl "$REPAIR_LIMIT" --arg gl "$GATE_LIMIT" --arg fl "$REVIEW_FIX_LIMIT" '
    "repair rounds " + ((.counters.repair_rounds | to_entries | map(.key + "=" + (.value | tostring)) | join(" ")) | if . == "" then "none" else . end)
    + " (limit " + $rl + ") · gate failures " + (.counters.gate_failures | tostring) + " (limit " + $gl + ")"
    + " · review fix rounds " + (.counters.review_fix_rounds | tostring) + " (limit " + $fl + ")"' "$state"
}

# The tasks whose checks station A must run: the task of the attempt, and each
# done task that owns or also touches a file that changed since the attempt started.
checks_to_run() {
  local t start
  t=$(jget '.attempt.tasks | join(" ")')
  start=$(jget '.attempt.start_commit')
  {
    printf '%s\n' $t
    git diff --name-only "$start" HEAD -- . "${excl[@]}" > "$tmpd/changed"
    task_paths | while IFS=$'\t' read -r id p; do
      if grep -qxF "$p" "$tmpd/changed" && [ "$(task_status "$id")" = done ]; then printf '%s\n' "$id"; fi
    done
  } | awk 'NF && !seen[$0]++' | tr '\n' ' ' | sed 's/ $//'
}

print_next() {
  local st kind t started id tests
  if [ "$(jget .final)" = true ]; then
    echo "station: none"
    echo "run: $(jget .run.id) ended with the verdict $(jget .verdict)"
    echo "report: specs/reviews/RUN-$stem-$(jget .run.id).md"
    echo "note: to start a new run, run: chain.sh approve $arch"
    return 0
  fi
  st=$(jget .next.station)
  started=""
  if [ "$(jget '.attempt.state // ""')" = started ]; then
    started=1
    st=$(jget .attempt.station)
  fi
  echo "station: $st"
  echo "run: $(jget .run.id)"
  echo "head: $(git rev-parse --short HEAD)"
  if [ -n "$started" ]; then
    id=$(jget .attempt.id)
    echo "attempt: $id started"
    case "$st" in
      A | D) echo "note: the attempt is open. Complete the station, then run: record $arch end. After an interruption: a new implementer continues from the files" ;;
      *) echo "note: the attempt is open. Complete the station, then run: record $arch end. After an interruption: run the station again from its start, with: record $arch start" ;;
    esac
    kind=$(jget .attempt.kind)
    t=$(jget '.attempt.tasks | join(" ")')
  else
    if [ "$st" != report ]; then echo "attempt: none. Run: record $arch start"; fi
    kind=$(jget '.next.kind // ""')
    t=$(jget '.next.tasks // [] | join(" ")')
  fi
  case "$st" in
    A)
      echo "kind: $kind"
      echo "tasks: ${t:-none}"
      if [ "$kind" = repair ]; then
        echo "failed rows: $(jq -r --arg t "$t" '.failed[$t] // [] | join("; ")' "$state")"
        echo "diff: git diff $(jq -r --arg t "$t" '.task_base[$t] // .run.approval_commit' "$state" | cut -c 1-7)..HEAD"
      fi
      if [ "$kind" = suite ]; then
        echo "repair: the build or the full suite failed at the gate, and no row is FAIL. Give the implementer the output, and the diff since $(jget '.gate.commit // .run.approval_commit' | cut -c 1-7)"
      elif [ -n "$started" ]; then
        echo "checks to run: $(checks_to_run)"
      fi
      if [ "$(jget '.gate.suite_failed // false')" = true ]; then
        echo "suite: the full suite also failed at the last gate. Give its output to each repair"
      fi
      ;;
    B) echo "gate: the build, the full suite, and each binding, on HEAD" ;;
    C)
      if [ "$(jget '.review.commit // ""')" = "" ]; then
        echo "review: the first review. The change set is the branch against $(jget .run.base_ref) ($(jget .run.base_commit | cut -c 1-7))"
        echo "diff: git diff $(jget .run.base_commit | cut -c 1-7)...HEAD"
      else
        echo "review: the open findings ($(jget '.review.open | join(" ") | if . == "" then "none" else . end')), and each change since $(jget .review.commit | cut -c 1-7)"
        echo "diff: git diff $(jget .review.commit | cut -c 1-7)..HEAD"
        echo "review report: $(jget .review.report)"
      fi
      tests=$(changed_tests | tr '\n' ' ' | sed 's/ $//')
      echo "changed tests: ${tests:-none}"
      ;;
    D)
      echo "findings: $(jget '.review.open | join(" ")')"
      echo "review report: $(jget .review.report)"
      ;;
    operator) echo "rows: $(open_operator_rows | tr '\n' ';' | sed 's/;$//; s/;/; /g')" ;;
    report)
      echo "verdict: $(jget .verdict)"
      echo "reason: $(jget .reason)"
      echo "report file: specs/reviews/RUN-$stem-$(jget .run.id).md"
      echo "data: gate runs $(jget '.gate.runs // 0') · attempts $(jget .attempt_seq)"
      echo "data: open operator rows: $(open_operator_rows | tr '\n' ';' | sed 's/;$//; s/;/; /g')"
      echo "data: bindings with a Rebound line: $( { grep -c '^> \*\*Rebound:\*\*' "$bindings" 2> /dev/null || true; } | head -n 1)"
      echo "data: bindings that an audit rejected: $(jq -r '(.audit_rejected // {}) | if length == 0 then "0" else "\([.[]] | add) (\(keys | join(" ")))" end' "$state")"
      echo "data: changed tests and fixtures: $(changed_tests | tr '\n' ' ')"
      echo "data: review reports: $(jget '.review.reports // [] | join(" ") | if . == "" then "none" else . end')"
      echo "note: write the report file with a '**Verdict:** $(jget .verdict)' line, then run: record $arch end"
      ;;
  esac
  local note
  note=$(jget '.next.note // ""')
  if [ -n "$note" ] && [ -z "$started" ]; then echo "note: $note"; fi
  echo "counters: $(counters_line)"
}

# ---------------------------------------------------------------- approve

plan_uncommitted_ok() { # fail if a file other than a plan file is uncommitted
  local other
  other=$(dirty_code | grep -vxF -e "$arch" -e "$qa" -e "${req:-$arch}" || true)
  [ -z "$other" ] || fail "only the plan files can be uncommitted at the approval. Commit or remove: $(printf '%s' "$other" | tr '\n' ' ')"
}

new_run() { # $1 = approval commit, $2 = plan hash, $3 = base ref, $4 = base commit, $5 = first, later (the same plan) or amended
  local seq aseq queue t
  mkdir -p specs/reviews
  if [ -f "$state" ]; then
    seq=$(($(jget '.run.seq') + 1))
    aseq=$(jget '.attempt_seq')
  else
    seq=1
    aseq=0
    echo '{}' > "$state"
  fi
  if [ "$5" = first ]; then
    queue=$(task_info | awk -F'\t' '{ print $1 }' | tr '\n' ' ')
    for t in $queue; do
      if [ "$(task_status "$t")" != "not started" ]; then set_status "$t" "not started"; fi
    done
  else
    queue=$(task_info | awk -F'\t' '$2 != "done" { print $1 }' | tr '\n' ' ')
  fi
  jset '
    .arch = $arch
    | .run = {id: ("r" + $seq), seq: ($seq | tonumber), approval_commit: $ac, plan_hash: $hash, base_ref: $bref, base_commit: $bcommit}
    | .attempt_seq = ($aseq | tonumber)
    | .attempt = null
    | .queue = ($queue | split(" ") | map(select(length > 0)))
    | .failed = {} | .count = {} | .task_base = (.task_base // {})
    | .audit_rejected = {} | .audit_seen = (.audit_seen // {})
    | .counters = {repair_rounds: {}, gate_failures: 0, review_fix_rounds: 0, env_retries: 0}
    | .gate = {commit: (.gate.commit // null), runs: 0, suite_failed: false}
    | .review = (.review // {commit: null, report: null, open: [], unusable: false})
    | .done_at = ((.done_at // {}) | with_entries(select(.key as $k | ($queue | split(" ") | index($k)) | not)))
    | .verdict = null | .reason = null | .verdict_gate = false | .final = false
  ' --arg arch "$arch" --arg seq "$seq" --arg ac "$1" --arg hash "$2" --arg bref "$3" --arg bcommit "$4" \
    --arg aseq "$aseq" --arg queue "$queue"
  # An operator result is valid for one commit, so each task must be done first.
  if [ "$5" = later ] && [ -z "$queue" ] && [ -n "$(open_operator_rows)" ]; then
    set_next operator "" "" "each open check runs from its first step, and waits for the developer at the [operator] step"
  else
    schedule_a
  fi
}

# After an amendment: print each task whose plan changed since the old approval.
changed_tasks() { # $1 = old approval commit
  local old=$1 t n f
  for f in "$req" "$arch"; do
    [ -n "$f" ] || continue
    if ! git diff --quiet "$old" -- "$f" 2> /dev/null; then
      task_info | awk -F'\t' '{ print $1 }'
      return 0
    fi
  done
  for t in $(task_info | awk -F'\t' '{ print $1 }'); do
    n=${t#T}
    if [ "$(git show "$old:$tasks" 2> /dev/null | norm_tasks | sect "^## Task $t:")" != "$(norm_tasks < "$tasks" | sect "^## Task $t:")" ] ||
      [ "$(git show "$old:$qa" 2> /dev/null | sect "^## T$n:")" != "$(sect "^## T$n:" < "$qa")" ]; then
      printf '%s\n' "$t"
    fi
  done
}

sect() { # print one level-2 section. $1 = the pattern of its heading
  awk -v P="$1" '$0 ~ P { on = 1; print; next } /^## / { on = 0 } on { print }'
}

drop_bindings() { # $1 = task. Remove the bindings of its checks.
  [ -f "$bindings" ] || return 0
  awk -v N="${1#T}" '
    /^## / { drop = ($0 ~ ("^## C" N "\\.[0-9]+[ \t]*$")) }
    !drop { print }
  ' "$bindings" > "$tmpd/bindings.new"
  cat "$tmpd/bindings.new" > "$bindings"
}

cmd_approve() {
  local arg="" base="" approved hash bcommit ac old t amended=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --base)
        [ $# -ge 2 ] || die "--base needs a ref"
        base=$2
        shift
        ;;
      -*) die "unknown option: $1 (see --help)" ;;
      *) arg=$1 ;;
    esac
    shift
  done
  load_plan "$arg"
  if task_paths | awk -F'\t' '$2 ~ /^[A-Za-z0-9_-]+:[^\/]/ { found = 1 } END { exit !found }'; then
    fail "a footprint path names a second repository. This version of chain.sh runs one repository"
  fi
  if [ -f "$state" ]; then
    if [ "$(jget .final)" != true ]; then
      echo "resume: the run $(jget .run.id) has no final verdict"
      refresh
      print_next
      return 0
    fi
    if [ -z "$(frozen_changed)" ]; then
      [ -z "$(dirty_code)" ] || fail "uncommitted files: $(dirty_code | tr '\n' ' '). Commit or remove them before a new run"
      new_run "$(jget .run.approval_commit)" "$(jget .run.plan_hash)" "$(jget .run.base_ref)" "$(jget .run.base_commit)" later
      commit_records "record the start of the run $(jget .run.id)"
      echo "approved: a new run, $(jget .run.id). The plan did not change"
      print_next
      return 0
    fi
    amended=1
  fi
  approved=$({ grep -m 1 '^> \*\*Approved:\*\*' "$qa" || true; } | { grep -oE 'plan hash `[0-9a-f]{12}`' || true; } | { grep -oE '[0-9a-f]{12}' || true; })
  [ -n "$approved" ] || fail "the QA file has no Approved row with a plan hash. Run /challenge-plan first"
  hash=$(bash "$here/check-criteria.sh" --hash "$arch") || fail "check-criteria.sh cannot calculate the plan hash"
  [ "$hash" = "$approved" ] || fail "the plan changed after the approval: the plan hash is $hash, and the Approved row has $approved. Run /challenge-plan again"
  bash "$here/check-criteria.sh" "$arch" || fail "the plan does not pass check-criteria.sh"
  plan_uncommitted_ok
  if [ -n "$amended" ]; then
    base=${base:-$(jget .run.base_ref)}
  fi
  if [ -z "$base" ]; then
    if base=$(git symbolic-ref -q --short refs/remotes/origin/HEAD); then
      :
    elif git show-ref -q --verify refs/heads/main; then
      base=main
    elif git show-ref -q --verify refs/heads/master; then
      base=master
    else
      fail "the default branch is not known. Give it: approve $arch --base <ref>"
    fi
  fi
  bcommit=$(git rev-parse -q --verify "$base^{commit}") || fail "the base ref does not exist: $base"
  if [ -n "$amended" ]; then
    old=$(jget .run.approval_commit)
    for t in $(changed_tasks "$old"); do
      drop_bindings "$t"
      set_status "$t" "not started"
      echo "amended: $t. Its bindings are removed, and its status is 'not started'"
    done
  fi
  git add -- "$arch" "$tasks" "$qa"
  if [ -n "$req" ]; then git add -- "$req"; fi
  if ! git diff --cached --quiet; then
    git commit -q -m "chore($issue): approve plan"
  fi
  ac=$(git rev-parse HEAD)
  if [ -n "$amended" ]; then
    new_run "$ac" "$hash" "$base" "$bcommit" amended
  else
    new_run "$ac" "$hash" "$base" "$bcommit" first
  fi
  commit_records "record the start of the run $(jget .run.id)"
  echo "approved: the run $(jget .run.id), approval commit $(printf '%s' "$ac" | cut -c 1-7), plan hash $hash"
  print_next
}

# ---------------------------------------------------------------- next, check

cmd_next() {
  load_plan "${1:-}"
  need_state
  refresh
  print_next
}

cmd_check() {
  local bad=0 f t rf
  load_plan "${1:-}"
  need_state
  if [ "$(jget .final)" = true ]; then
    rf="specs/reviews/RUN-$stem-$(jget .run.id).md"
    [ -f "$rf" ] || { echo "chain: check: the report of the run is missing: $rf" >&2; bad=1; }
    [ "$bad" = 0 ] && echo "check: ok. The run $(jget .run.id) ended with the verdict $(jget .verdict)"
    return "$bad"
  fi
  f=$(frozen_changed)
  if [ -n "$f" ]; then
    echo "chain: check: the frozen file $f changed after the approval" >&2
    bad=1
  elif [ "$(jget '.verdict_gate // false')" = true ] && ! gate_valid; then
    echo "chain: check: the verdict $(jget .verdict) belongs to another commit: the code changed after the gate pass. The next station is B" >&2
    bad=1
  elif [ "$(jget '.verdict // ""')" = "" ] && ! gate_valid; then
    if [ "$(jget '.attempt.state // ""')" = started ]; then
      if [ "$(jget .attempt.station)" = C ]; then
        echo "chain: check: the review started without a valid gate pass for HEAD. The next station is B" >&2
        bad=1
      fi
    elif [ "$(jget .next.station)" = C ]; then
      echo "chain: check: the gate pass belongs to another commit. The next station is B" >&2
      bad=1
    fi
  fi
  refresh
  if [ "$(jget '.verdict // ""')" = "" ]; then
    for t in $(task_info | awk -F'\t' '$2 == "done" { print $1 }'); do
      if [ "$(jq -r --arg t "$t" '.done_at[$t] // ""' "$state")" = "" ]; then
        echo "chain: check: $t has the status 'done', but no result of this record proves it. Only 'chain.sh record' sets 'done'" >&2
        bad=1
      fi
    done
    if [ "$(jget '.done_at | length')" -gt 0 ] && [ ! -f "$results" ]; then
      echo "chain: check: the results file is missing: $results" >&2
      bad=1
    fi
  fi
  rf=$(jget '.review.report // ""')
  if [ -n "$rf" ] && [ ! -f "$rf" ]; then
    echo "chain: check: the review report is missing: $rf" >&2
    bad=1
  fi
  [ "$bad" = 0 ] && echo "check: ok"
  return "$bad"
}

# ---------------------------------------------------------------- record

cmd_record_start() {
  local st kind t id start prev_station prev_tasks
  count_rejections
  refresh
  [ "$(jget '.verdict // ""')" = "" ] || fail "the run has the verdict $(jget .verdict). Write the report, then run: record $arch end"
  prev_station=""
  prev_tasks=""
  start=$(git rev-parse HEAD)
  if [ "$(jget '.attempt.state // ""')" = started ]; then
    prev_station=$(jget .attempt.station)
    prev_tasks=$(jget '.attempt.tasks | join(" ")')
    st=$prev_station
    kind=$(jget .attempt.kind)
    t=$prev_tasks
    start=$(jget .attempt.start_commit)
    close_attempt stopped
  else
    st=$(jget .next.station)
    kind=$(jget '.next.kind // ""')
    t=$(jget '.next.tasks // [] | join(" ")')
  fi
  case "$st" in
    A)
      for x in $t; do
        set_status "$x" "in progress"
        jset 'del(.done_at[$t]) | .task_base[$t] = (.task_base[$t] // $c)' --arg t "$x" --arg c "$start"
      done
      ;;
    C) gate_valid || fail "the review cannot start: no gate pass is valid for HEAD. Run: next $arch" ;;
    B | D | operator) ;;
    *) fail "the station '$st' has no attempt" ;;
  esac
  id=$(printf 'a-%04d' $(($(jget .attempt_seq) + 1)))
  jset '.attempt_seq += 1 | .attempt = {id: $id, station: $s, kind: $k, tasks: ($t | split(" ") | map(select(length > 0))), start_commit: $c, state: "started"}' \
    --arg id "$id" --arg s "$st" --arg k "$kind" --arg t "$t" --arg c "$start"
  commit_records "record the start of $id, station $st${t:+ $t}"
  echo "attempt: $id"
  echo "station: $st"
  [ -z "$t" ] || echo "tasks: $t"
  echo "commit: $(git rev-parse --short HEAD)"
}

# Read the results section of the attempt into $tmpd/rows (row, status).
load_section() { # $1 = attempt ID, $2 = station
  local id=$1 hdr commit station dirty
  res_all > "$tmpd/all"
  hdr=$(awk -F'\t' -v id="$id" '$1 == "H" && $2 == id' "$tmpd/all" | tail -n 1)
  [ -n "$hdr" ] || fail "the results file has no section '## Run $id'. Run the verifier with this attempt ID, then run this command again"
  station=$(printf '%s' "$hdr" | cut -f 3)
  commit=$(printf '%s' "$hdr" | cut -f 4)
  [ "$station" = "$2" ] || fail "the section of $id has the station '$station', not '$2'"
  dirty=$(dirty_code | tr '\n' ' ')
  [ -z "$dirty" ] || fail "uncommitted files: $dirty. Only committed work is verified. Commit, then run the checks again with a new attempt: record $arch start"
  code_equal "$commit" || fail "the results of $id belong to the commit '$commit', and HEAD has other code. Run the checks again with a new attempt: record $arch start"
  awk -F'\t' -v id="$id" '$1 == "R" && $2 == id { print $3 "\t" $4 }' "$tmpd/all" > "$tmpd/rows"
  jset '.attempt.commit = $c' --arg c "$(git rev-parse "$commit^{commit}")"
}

# Check the rows of the section. $1 = the tasks whose rows must be present, or "all".
check_rows() {
  local need=$1 row st op c a bad
  qa_rows > "$tmpd/qarows"
  audits > "$tmpd/audits"
  while IFS=$'\t' read -r row st; do
    case "$st" in
      PASS | FAIL | "UNKNOWN, environment" | "UNKNOWN, plan") ;;
      PENDING-OPERATOR)
        op=$(awk -F'\t' -v r="$row" '$1 == r { print $2 }' "$tmpd/qarows")
        [ "$op" = op ] || fail "the row '$row' is PENDING-OPERATOR, but its Expected line has no [operator] mark"
        ;;
      pending) fail "the row '$row' is 'pending'. Start its judge, then run this command again" ;;
      *) fail "the row '$row' has the status '$st'. Use PASS, FAIL, 'UNKNOWN, environment', 'UNKNOWN, plan' or PENDING-OPERATOR" ;;
    esac
    case "$row" in build | suite) continue ;; esac
    case "$st" in
      PASS | FAIL | PENDING-OPERATOR)
        c=${row%% /*}
        a=$(awk -F'\t' -v c="$c" '$1 == c { print $2 }' "$tmpd/audits" | tail -n 1)
        [ "$a" = PASS ] || fail "the binding of $c has 'Audit: ${a:-none}'. Its rows do not count. Start the audit agent. After a rejection, bind again with a new attempt: record $arch start"
        ;;
    esac
  done < "$tmpd/rows"
  [ -n "$need" ] || return 0
  bad=""
  while IFS=$'\t' read -r row op; do
    if [ "$need" != all ]; then
      case " $need " in *" $(row_task "$row") "*) ;; *) continue ;; esac
    fi
    if ! awk -F'\t' -v r="$row" '$1 == r { f = 1 } END { exit !f }' "$tmpd/rows"; then bad="$bad$row; "; fi
  done < "$tmpd/qarows"
  [ -z "$bad" ] || fail "the section has no row for: $bad. Run these checks, then run this command again"
}

has_status() { awk -F'\t' -v s="$1" '$2 == s { f = 1 } END { exit !f }' "$tmpd/rows"; }

# Return 0 if the caller must stop: an UNKNOWN row decided the next station.
unknown_rows() { # $1 = attempt ID
  local rows
  if has_status "UNKNOWN, plan"; then
    rows=$(awk -F'\t' '$2 == "UNKNOWN, plan" { print $1 }' "$tmpd/rows" | tr '\n' ';')
    close_attempt complete
    set_verdict INCOMPLETE "the plan needs an amendment. UNKNOWN, plan: $rows"
    return 0
  fi
  if has_status "UNKNOWN, environment"; then
    rows=$(awk -F'\t' '$2 == "UNKNOWN, environment" { print $1 }' "$tmpd/rows" | tr '\n' ';')
    close_attempt stopped
    if [ "$(jget .counters.env_retries)" -ge 1 ]; then
      set_verdict INCOMPLETE "the environment failed two times. UNKNOWN, environment: $rows"
    else
      jset '.counters.env_retries += 1 | .next.note = $n' --arg n "one more try: the environment failed for $rows"
    fi
    return 0
  fi
  return 1
}

# Record the failed rows of each task, and print the task numbers.
failed_tasks() { # $1 = true if a repair of these rows counts as a repair round
  local row t
  awk -F'\t' '$1 != "build" && $1 != "suite" { print $1 }' "$tmpd/rows" |
    while IFS= read -r row; do
      jset 'del(.failed[$t]) | del(.count[$t])' --arg t "$(row_task "$row")"
    done
  awk -F'\t' '$2 == "FAIL" && $1 != "build" && $1 != "suite" { print $1 }' "$tmpd/rows" |
    while IFS= read -r row; do
      t=$(row_task "$row")
      jset '.failed[$t] = ((.failed[$t] // []) + [$r]) | .count[$t] = $c' --arg t "$t" --arg r "$row" --argjson c "$1"
      set_status "$t" "in progress"
      printf '%s\n' "$t"
    done | awk '!seen[$0]++' | tr '\n' ' ' | sed 's/ $//'
}

gate_failure() { # $1 = reason. Return 0 if the limit is reached.
  jset '.counters.gate_failures += 1'
  if [ "$(jget .counters.gate_failures)" -gt "$GATE_LIMIT" ]; then
    set_verdict FAIL "the gate failed $(jget .counters.gate_failures) times in a row. The last failure: $1"
    return 0
  fi
  return 1
}

end_a() {
  local id kind t ft x q
  id=$(jget .attempt.id)
  kind=$(jget .attempt.kind)
  t=$(jget '.attempt.tasks | join(" ")')
  if [ "$kind" = suite ]; then
    [ -z "$(dirty_code)" ] || fail "uncommitted files: $(dirty_code | tr '\n' ' '). Commit the repair first"
    close_attempt complete
    set_next B "" "" ""
    return 0
  fi
  if [ "$(task_status "$t")" = blocked ]; then
    close_attempt stopped
    set_verdict FAIL "the implementer set $t to 'blocked'. The Blocked line in TASKS has the reason"
    return 0
  fi
  load_section "$id" A
  check_rows "$(checks_to_run)"
  if unknown_rows "$id"; then return 0; fi
  jset '.counters.env_retries = 0'
  ft=$(failed_tasks true)
  close_attempt complete
  case " $ft " in
    *" $t "*) ;;
    *)
      set_status "$t" done
      jset '.done_at[$t] = $c | .task_base[$t] = $c | .protected_at = (((.protected_at // []) + [$c]) | unique) | .queue -= [$t]' \
        --arg t "$t" --arg c "$(git rev-parse HEAD)"
      ;;
  esac
  if [ -n "$ft" ]; then
    # The failed tasks go first: the task of this attempt, then the others.
    q=""
    case " $ft " in *" $t "*) q="$t" ;; esac
    for x in $ft; do
      [ "$x" = "$t" ] || q="$q $x"
      jset 'del(.done_at[$t])' --arg t "$x"
    done
    jset '.queue = (($f | split(" ") | map(select(length > 0))) + (.queue - ($f | split(" "))))' --arg f "$q"
  fi
  schedule_a
}

end_b() {
  local id ft build suite x
  id=$(jget .attempt.id)
  load_section "$id" B
  build=$(awk -F'\t' '$1 == "build" { print $2 }' "$tmpd/rows" | tail -n 1)
  suite=$(awk -F'\t' '$1 == "suite" { print $2 }' "$tmpd/rows" | tail -n 1)
  [ -n "$build" ] || fail "the gate section has no 'build' row. The gate runs the build and the full suite first"
  jset '.gate.runs += 1 | .gate.suite_failed = false'
  if [ "$build" != PASS ]; then
    check_rows ""
    if unknown_rows "$id"; then return 0; fi
    close_attempt complete
    if gate_failure "the build failed"; then return 0; fi
    jset '.failed = {} | .count = {} | .queue = []'
    set_next A suite "" "the build failed"
    return 0
  fi
  [ -n "$suite" ] || fail "the gate section has no 'suite' row. The gate runs the build and the full suite first"
  check_rows all
  if unknown_rows "$id"; then return 0; fi
  jset '.counters.env_retries = 0'
  ft=$(failed_tasks false)
  close_attempt complete
  if [ -n "$ft" ]; then
    if gate_failure "FAIL rows of $ft"; then return 0; fi
    for x in $ft; do
      jset '.counters.repair_rounds[$t] = 0 | del(.done_at[$t])' --arg t "$x"
    done
    jset '.queue = ($f | split(" ")) | .gate.suite_failed = $s' --arg f "$ft" --argjson s "$([ "$suite" = FAIL ] && echo true || echo false)"
    schedule_a
    return 0
  fi
  if [ "$suite" = FAIL ]; then
    if gate_failure "the full suite failed, and no row is FAIL"; then return 0; fi
    jset '.failed = {} | .count = {} | .queue = []'
    set_next A suite "" "the full suite failed, and no row is FAIL"
    return 0
  fi
  jset '.counters.gate_failures = 0 | .gate.commit = $c' --arg c "$(git rev-parse HEAD)"
  if code_equal "$(jget '.review.commit // ""')" && [ "$(jget '.review.open | length')" = 0 ] && [ "$(jget .review.unusable)" != true ]; then
    end_verdict
  else
    set_next C "" "" ""
  fi
}

# Print the value of the first line "**<label>:** <value>". Return 1 with no such line.
report_line() { # $1 = report path, $2 = label
  awk -v L="**$2:**" '
    index($0, L) == 1 { v = substr($0, length(L) + 1); gsub(/\r/, "", v); sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); print v; found = 1; exit }
    END { exit !found }
  ' "$1"
}

# Print each word of a list with spaces or commas one time, one word on a line.
words() { printf '%s\n' "$1" | tr ', \t' '\n\n\n' | awk 'NF && !seen[$0]++'; }

end_c() { # $1 = report path, $2 = open IDs, $3 = unusable
  local report=$1 open=$2 unusable=$3 value ids bad given
  [ -n "$report" ] || fail "give the review report: record $arch end --report <path>"
  [ -f "$report" ] || fail "the review report does not exist: $report"
  case "$report" in specs/reviews/*) ;; *) fail "the review report must be in specs/reviews/: $report" ;; esac
  if value=$(report_line "$report" 'Open blocking findings'); then
    ids=""
    if [ "$value" != none ]; then
      ids=$(words "$value" | tr '\n' ' ' | sed 's/ $//')
      bad=$(words "$value" | grep -Ev '^F[0-9]+$' | tr '\n' ' ' | sed 's/ $//' || true)
      if [ -z "$ids" ] || [ -n "$bad" ]; then
        fail "the '**Open blocking findings:**' line of $report must have finding IDs such as F1, or none. It has: '$value'"
      fi
    fi
    if [ -n "$open" ]; then
      given=$open
      [ "$given" != none ] || given=""
      [ "$(words "$given" | sort)" = "$(words "$ids" | sort)" ] ||
        fail "--open and the review report are different: --open has '$open', and the report has '$value'. Correct the report, or do not give --open"
    fi
    open=${ids:-none}
  fi
  [ -n "$open" ] || fail "the review report has no '**Open blocking findings:**' line: $report. Add the line to the report, or give the open Critical, High and Medium findings: --open <IDs>, or --open none"
  if value=$(report_line "$report" 'Required checks with no usable report') && [ "$value" != none ]; then
    unusable=true
  fi
  [ "$open" != none ] || open=""
  gate_valid || fail "the code changed during the review. No gate pass is valid for HEAD. Run: next $arch"
  close_attempt complete
  jset '.review = {commit: $c, report: $r, reports: (((.review.reports // []) + [$r]) | unique), open: ($o | split(" ") | map(select(length > 0))), unusable: ($u == "true")}' \
    --arg c "$(git rev-parse HEAD)" --arg r "$report" --arg o "$open" --arg u "$unusable"
  if [ -n "$open" ]; then
    if [ "$(jget .counters.review_fix_rounds)" -ge "$REVIEW_FIX_LIMIT" ]; then
      set_verdict FAIL "blocking findings are open after $REVIEW_FIX_LIMIT review fix rounds: $open"
    else
      set_next D "" "" ""
    fi
  elif [ "$unusable" = true ]; then
    set_verdict INCOMPLETE "a required review check gave no usable report after one retry"
  else
    end_verdict
  fi
}

end_report() {
  local rf v
  rf="specs/reviews/RUN-$stem-$(jget .run.id).md"
  v=$(jget .verdict)
  [ -f "$rf" ] || fail "the report of the run is missing: $rf. Write it from the data of 'next', then run this command again"
  grep -q "Verdict:.*$v" "$rf" || fail "the report $rf has no 'Verdict:' line with $v"
  jset '.final = true | .next = {station: "none", kind: "", tasks: [], note: ""}'
  commit_records "record the end of the run $(jget .run.id), verdict $v"
  echo "run: $(jget .run.id) ended with the verdict $v"
  echo "report: $rf"
  echo "note: remove the enforcement: chain.sh enforce off"
}

cmd_record() {
  local arg=${1:-} action=${2:-} report="" open="" unusable=false st
  [ $# -ge 2 ] || die "usage: record <ARCH path> start|end (see --help)"
  shift 2
  while [ $# -gt 0 ]; do
    case "$1" in
      --report)
        [ $# -ge 2 ] || die "--report needs a path"
        report=$2
        shift
        ;;
      --open)
        [ $# -ge 2 ] || die "--open needs the IDs, or none"
        open=$2
        shift
        ;;
      --unusable) unusable=true ;;
      *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
  done
  load_plan "$arg"
  need_state
  [ "$(jget .final)" != true ] || fail "the run $(jget .run.id) ended. To start a new run, run: approve $arch"
  case "$action" in
    start) cmd_record_start ;;
    end)
      count_rejections # before each refusal, so that a refused end also counts
      refresh
      if [ "$(jget '.verdict // ""')" != "" ]; then
        end_report
        return 0
      fi
      [ "$(jget '.attempt.state // ""')" = started ] || fail "no attempt is started. Run: record $arch start"
      st=$(jget .attempt.station)
      case "$st" in
        A) end_a ;;
        B) end_b ;;
        C) end_c "$report" "$open" "$unusable" ;;
        D)
          [ -z "$(dirty_code)" ] || fail "uncommitted files: $(dirty_code | tr '\n' ' '). Commit the review fix first"
          close_attempt complete
          jset '.counters.review_fix_rounds += 1'
          set_next B "" "" ""
          ;;
        operator)
          load_section "$(jget .attempt.id)" operator
          check_rows ""
          close_attempt complete
          schedule_a
          ;;
      esac
      commit_records "record the end of $(jget .attempt.id), station $st"
      print_next
      ;;
    *) die "usage: record <ARCH path> start|end (see --help)" ;;
  esac
}

# ---------------------------------------------------------------- enforcement

cmd_enforce() {
  local action=${1:-} settings=.claude/settings.local.json side
  local deny created push stop f have old
  case "$action" in
    on)
      load_plan "${2:-}"
      side="$(git rev-parse --git-dir)/build-feature.enforcement"
      mkdir -p .claude
      created=false
      if [ ! -f "$settings" ]; then
        echo '{}' > "$settings"
        created=true
      fi
      jq -e . "$settings" > /dev/null 2>&1 || die "$settings is not valid JSON"
      if [ -f "$side" ]; then
        created=$(jq -r .created "$side")
      fi
      deny=$(
        for f in "$req" "$arch" "$qa"; do
          [ -n "$f" ] && printf 'Edit(/%s)\n' "$f"
        done | jq -R . | jq -s .
      )
      push="bash \"$self\" hook-push $MARK"
      stop="bash \"$self\" hook-stop $MARK"
      have=$(jq '.permissions.deny // []' "$settings")
      old='[]'
      if [ -f "$side" ]; then old=$(jq '.deny // []' "$side"); fi
      jq -n --argjson deny "$deny" --argjson have "$have" --argjson old "$old" --argjson created "$created" \
        '{created: $created, deny: ($old + ($deny - $have) | unique)}' > "$tmpd/side"
      jq --argjson deny "$deny" --arg push "$push" --arg stop "$stop" --arg mark "$MARK" '
        def unmarked: map(select(((.hooks // []) | any((.command // "") | contains($mark))) | not));
        .permissions.deny = ((.permissions.deny // []) + ($deny - (.permissions.deny // [])))
        | .hooks.PreToolUse = (((.hooks.PreToolUse // []) | unmarked) + [{matcher: "Bash", hooks: [{type: "command", command: $push}]}])
        | .hooks.Stop = (((.hooks.Stop // []) | unmarked) + [{hooks: [{type: "command", command: $stop}]}])
      ' "$settings" > "$tmpd/settings"
      cat "$tmpd/settings" > "$settings"
      cat "$tmpd/side" > "$side"
      echo "enforce: on. $settings has the deny rules for the frozen files, the hook for a push or a pull request, and the Stop hook"
      git check-ignore -q "$settings" || echo "enforce: warning: git does not ignore $settings. Do not commit it"
      ;;
    off)
      root=$(git rev-parse --show-toplevel 2> /dev/null) || die "not in a git repository"
      cd "$root"
      side="$(git rev-parse --git-dir)/build-feature.enforcement"
      command -v jq > /dev/null 2>&1 || die "jq is necessary"
      if [ ! -f "$settings" ]; then
        echo "enforce: off. No settings file"
        if [ -f "$side" ]; then rm -- "$side"; fi
        return 0
      fi
      deny='[]'
      created=false
      if [ -f "$side" ]; then
        deny=$(jq '.deny // []' "$side")
        created=$(jq -r '.created // false' "$side")
      fi
      jq --argjson deny "$deny" --arg mark "$MARK" '
        def unmarked: map(select(((.hooks // []) | any((.command // "") | contains($mark))) | not));
        if .permissions.deny then .permissions.deny -= $deny else . end
        | if .hooks.PreToolUse then .hooks.PreToolUse |= unmarked else . end
        | if .hooks.Stop then .hooks.Stop |= unmarked else . end
        | if .hooks.PreToolUse == [] then del(.hooks.PreToolUse) else . end
        | if .hooks.Stop == [] then del(.hooks.Stop) else . end
        | if .hooks == {} then del(.hooks) else . end
        | if .permissions.deny == [] then del(.permissions.deny) else . end
        | if .permissions == {} then del(.permissions) else . end
      ' "$settings" > "$tmpd/settings"
      if [ "$created" = true ] && [ "$(jq -c . "$tmpd/settings")" = '{}' ]; then
        rm -- "$settings"
      else
        cat "$tmpd/settings" > "$settings"
      fi
      if [ -f "$side" ]; then rm -- "$side"; fi
      echo "enforce: off. The deny rules and the hooks of /build-feature are removed"
      ;;
    *) die "usage: enforce on <ARCH path> | enforce off (see --help)" ;;
  esac
}

# True if the command text runs git with the subcommand push, or gh with the
# subcommand pr create (alias: pr new). The text is read
# as a shell reads it: quotes, command separators, wrappers such as sudo and
# xargs, and a command string of bash -c or eval. A command inside a script
# file, or through a git or gh alias, is not visible.
is_push() {
  printf '%s' "$1" | awk -v SQ="'" '
    function base(x) { sub(/^.*\//, "", x); return x }
    function flush_tok() { if (have) tok[++nt] = cur; cur = ""; have = 0 }
    # The index of the next word of gh that is not a flag or the value of -R.
    function gh_word(j) {
      while (j <= nt && tok[j] ~ /^-/) j += (tok[j] == "-R" || tok[j] == "--repo") ? 2 : 1
      return j
    }
    function end_seg(   i, j, b) {
      flush_tok()
      i = 1
      while (i <= nt) {
        while (i <= nt && tok[i] ~ /^[A-Za-z_][A-Za-z0-9_]*=/) i++
        if (i > nt) break
        b = base(tok[i])
        if (b == "git") {
          j = i + 1
          while (j <= nt && tok[j] ~ /^-/) {
            if (tok[j] == "-C" || tok[j] == "-c" || tok[j] == "--git-dir" || tok[j] == "--work-tree" || tok[j] == "--namespace" || tok[j] == "--super-prefix" || tok[j] == "--config-env") j += 2
            else j++
          }
          if (j <= nt && tok[j] == "push") found = 1
          break
        }
        if (b == "gh") {
          j = gh_word(i + 1)
          if (j <= nt && tok[j] == "pr") {
            j = gh_word(j + 1)
            if (j <= nt && (tok[j] == "create" || tok[j] == "new")) found = 1
          }
          break
        }
        if (b ~ /^(bash|sh|zsh|dash|ksh|eval)$/) {
          for (j = i + 1; j <= nt; j++) if (tok[j] !~ /^-/) queue[++qn] = tok[j]
          break
        }
        if (b ~ /^(sudo|env|command|builtin|exec|nohup|time|xargs|nice|timeout|stdbuf|if|then|else|elif|do|while|until|!)$/) {
          i++
          while (i <= nt && base(tok[i]) !~ /^(git|gh|bash|sh|zsh|dash|ksh|eval)$/) i++
          continue
        }
        break
      }
      nt = 0
    }
    function lex(t,   n, k, ch, state) {
      n = length(t); state = 0; cur = ""; have = 0; nt = 0
      for (k = 1; k <= n; k++) {
        ch = substr(t, k, 1)
        if (state == 1) { if (ch == SQ) state = 0; else cur = cur ch; continue }
        if (state == 2) {
          if (ch == "\"") { state = 0; continue }
          if (ch == "\\" && k < n) { k++; cur = cur substr(t, k, 1); continue }
          if (ch == "`" || (ch == "$" && substr(t, k + 1, 1) == "(")) queue[++qn] = substr(t, k + 1)
          cur = cur ch
          continue
        }
        if (ch == "\\" && k < n) { k++; ch = substr(t, k, 1); if (ch != "\n") { cur = cur ch; have = 1 } continue }
        if (ch == SQ) { state = 1; have = 1; continue }
        if (ch == "\"") { state = 2; have = 1; continue }
        if (ch == " " || ch == "\t" || ch == "<" || ch == ">") { flush_tok(); continue }
        if (ch == ";" || ch == "|" || ch == "&" || ch == "(" || ch == ")" || ch == "{" || ch == "}" || ch == "\n" || ch == "`") { end_seg(); continue }
        cur = cur ch; have = 1
      }
      end_seg()
    }
    { text = text (NR > 1 ? "\n" : "") $0 }
    END {
      queue[1] = text; qn = 1
      for (qi = 1; qi <= qn && qi <= 200; qi++) lex(queue[qi])
      exit !found
    }
  '
}

cmd_hook_push() {
  local input cmd
  input=$(cat)
  cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // ""' 2> /dev/null) || cmd=""
  if is_push "$cmd"; then
    jq -n '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: "A /build-feature run does not push and does not open a pull request. The developer does that after the run."}}'
  fi
  exit 0
}

cmd_hook_stop() {
  local input dir f st busy
  input=$(cat || true)
  dir=${CLAUDE_PROJECT_DIR:-}
  if [ -z "$dir" ]; then dir=$(printf '%s' "$input" | jq -r '.cwd // ""' 2> /dev/null || true); fi
  if [ -n "$dir" ] && [ -d "$dir" ]; then cd "$dir"; fi
  dir=$(git rev-parse --show-toplevel 2> /dev/null) || exit 0
  cd "$dir"
  for f in specs/reviews/RUN-*.state.json; do
    [ -f "$f" ] || continue
    [ "$(jq -r '.final' "$f")" = true ] && continue
    st=$(jq -r 'if (.attempt.state // "") == "started" then .attempt.station else .next.station end' "$f")
    [ "$st" = operator ] && continue
    # A running subagent starts the agent again with its result, so the stop is
    # permitted. Input field: code.claude.com/docs/en/hooks, "Stop", read 2026-12-24.
    if busy=$(printf '%s' "$input" | jq -r '(.background_tasks | type) == "array" and any(.background_tasks[]; .type == "subagent" and .status == "running")' 2> /dev/null) &&
      [ "$busy" = true ]; then
      exit 0
    fi
    echo "The /build-feature run $(jq -r .run.id "$f") has no final verdict. The next station is $st. Run: bash \"$self\" next $(jq -r .arch "$f") — then continue the run. Only the developer can stop the run: bash \"$self\" enforce off" >&2
    exit 2
  done
  exit 0
}

# ---------------------------------------------------------------- main

cmd=${1:-}
[ $# -gt 0 ] && shift
case "$cmd" in
  approve) cmd_approve "$@" ;;
  next) cmd_next "$@" ;;
  record) cmd_record "$@" ;;
  check) cmd_check "$@" ;;
  enforce) cmd_enforce "$@" ;;
  hook-push) cmd_hook_push ;;
  hook-stop) cmd_hook_stop ;;
  -h | --help | help) usage ;;
  *) die "unknown command: '${cmd}' (see --help)" ;;
esac
