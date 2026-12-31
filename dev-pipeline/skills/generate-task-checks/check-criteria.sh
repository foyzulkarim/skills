#!/usr/bin/env bash
# check-criteria.sh: check the links between the criteria, tasks, cases, task
# checks and challenge log of one plan.
#
# Usage:
#   check-criteria.sh [--tasks-only | --no-challenge-log | --hash] <ARCH path>
#
#   (no option)          Check all rules. Phase 5 (challenge-plan) uses this.
#   --tasks-only         Omit the rules for task checks. Phase 3 uses this.
#   --no-challenge-log   Omit the two rules for the challenge log. Phase 4 uses this.
#   --hash               Print the plan hash, and check nothing.
#
# The ARCH header names the other files:
#   > **Requirements source:** specs/requirements/REQ-<N>-<slug>.md   (optional)
#   > **Tasks:** specs/tasks/TASKS-<N>-<slug>.md
# The QA file is specs/qa/QA-<N>-<slug>.md. It has the stem of the ARCH file name.
# Paths are relative to the folder that contains specs/.
#
# Side effects: none. The script reads the plan files and prints to stdout.
#
# Exit codes:
#   0  the plan passes (or, with --hash, the hash is printed)
#   1  one or more rules fail; each failure is one line with the file and the ID
#   2  wrong usage, or a plan file is missing
#
# The script checks form, not meaning. The copies of this file in other skill
# folders must be identical: tests/check-criteria.test.sh compares them.
set -euo pipefail

usage() {
  sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'
}

die() {
  echo "check-criteria: $*" >&2
  exit 2
}

mode=all
arch=
while [ $# -gt 0 ]; do
  case "$1" in
    --tasks-only) mode=tasks ;;
    --no-challenge-log) mode=nolog ;;
    --hash) mode=hash ;;
    -h | --help) usage; exit 0 ;;
    -*) die "unknown option: $1 (see --help)" ;;
    *)
      [ -z "$arch" ] || die "give one ARCH path (see --help)"
      arch=$1
      ;;
  esac
  shift
done
[ -n "$arch" ] || die "give the ARCH path (see --help)"
[ -f "$arch" ] || die "the ARCH file does not exist: $arch"

root=$(cd "$(dirname "$arch")/../.." && pwd)

# Print the first path with the given prefix in one header row of the ARCH.
header_path() { # $1 = row name, $2 = file name prefix
  { grep -m 1 "^> \*\*$1:\*\*" "$arch" || true; } |
    { grep -oE "[^ \`]*$2-[^ \`]*\.md" || true; } | head -n 1
}

# Print a plan path as given if it exists, or below the root of the plan.
resolve() {
  case "$1" in
    /*) printf '%s\n' "$1" ;;
    *) if [ -f "$1" ]; then printf '%s\n' "$1"; else printf '%s\n' "$root/$1"; fi ;;
  esac
}

req=$(header_path 'Requirements source' REQ)
if [ -n "$req" ]; then
  req=$(resolve "$req")
  [ -f "$req" ] || die "the REQ file of the 'Requirements source' row does not exist: $req"
fi

tasks=$(header_path 'Tasks' TASKS)
[ -n "$tasks" ] || die "the ARCH has no '> **Tasks:**' row with a TASKS path"
tasks=$(resolve "$tasks")
[ -f "$tasks" ] || die "the TASKS file of the 'Tasks' row does not exist: $tasks"

qa=
if [ "$mode" != tasks ]; then
  stem=$(basename "$arch" .md)
  qa="$root/specs/qa/QA-${stem#ARCH-}.md"
  [ -f "$qa" ] || die "the QA file does not exist: $qa"
fi

if [ "$mode" = hash ]; then
  # The hash covers REQ, ARCH, TASKS and the QA file, in that order. The
  # Approved line is not part of it, so the approval does not change the hash.
  {
    if [ -n "$req" ]; then cat "$req"; fi
    cat "$arch" "$tasks"
    grep -v '^> \*\*Approved:\*\*' "$qa" || true
  } | {
    if command -v sha256sum > /dev/null 2>&1; then sha256sum; else shasum -a 256; fi
  } | cut -c 1-12
  exit 0
fi

files=()
if [ -n "$req" ]; then files+=("$req"); fi
files+=("$arch" "$tasks")
if [ -n "$qa" ]; then files+=("$qa"); fi

# POSIX awk only: no gawk functions, no interval expressions.
awk -v MODE="$mode" -v REQ="$req" -v ARCH="$arch" -v TASKS="$tasks" -v QA="$qa" '
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function norm(s) { gsub(/[ \t]+/, " ", s); return trim(s) }
function base(p) { sub(/^.*\//, "", p); return p }
function short(s) { return length(s) > 70 ? substr(s, 1, 70) "..." : s }
function err(f, id, msg) { nerr++; printf "check-criteria: %s: %s: %s\n", f, id, msg }
function is_sep(line) { return line ~ /^\|[ :|-]+$/ }

# Fill CELL[1..n] from one table row. "\|" is a pipe inside a cell.
function cells(line,   n, i) {
  gsub(/\\\|/, PIPE, line)
  line = trim(line)
  sub(/^\|/, "", line); sub(/\|$/, "", line)
  n = split(line, CELL, "|")
  for (i = 1; i <= n; i++) { gsub(PIPE, "|", CELL[i]); CELL[i] = trim(CELL[i]) }
  return n
}

# Fill TICK[1..n] with each text between two backticks.
function ticks(s,   n, i, j) {
  n = 0
  while ((i = index(s, "`")) > 0) {
    s = substr(s, i + 1)
    j = index(s, "`")
    if (j == 0) break
    TICK[++n] = substr(s, 1, j - 1)
    s = substr(s, j + 1)
  }
  return n
}

# A negative row states its result with one of these words.
function has_negation(s) {
  s = tolower(s)
  gsub(/[^a-z]/, " ", s)
  s = " " s " "
  return index(s, " no ") || index(s, " not ") || index(s, " never ") || index(s, " cannot ")
}

function read_spec(line,   n, id, p, k) {
  if (line ~ /^No negative row:/) {
    id = line
    sub(/^No negative row:[ \t]*/, "", id)
    sub(/[^A-Za-z0-9].*$/, "", id)
    if (id ~ SRC_RE) noneg[id] = 1
    else err(file, "No negative row", "the line does not name a source ID")
    return
  }
  if (line !~ /^\|/ || is_sep(line)) return
  n = cells(line)
  if (h2 ~ /^(Functional Requirements|Non-Functional Requirements|Edge Cases|Inferred Requirements)/) {
    if (CELL[1] ~ SRC_RE && !(CELL[1] in src)) {
      src[CELL[1]] = 1; srclist[++nsrc] = CELL[1]; src_file[CELL[1]] = file
    }
    return
  }
  if (h2 == "Criteria" || h2 == "Architecture Criteria") {
    if (!((file, h2) in hdr_done)) {
      hdr_done[file, h2] = 1
      if (n != 5 || CELL[1] != "ID" || CELL[2] != "Source" || CELL[3] != "Tier" \
          || CELL[4] != "Observable result" || CELL[5] != "Pass rule") {
        err(file, h2, "the columns of the table are not: ID | Source | Tier | Observable result | Pass rule")
        fatal = 1
      }
      return
    }
    ncrit++
    c_id[ncrit] = CELL[1]; c_src[ncrit] = CELL[2]; c_tier[ncrit] = CELL[3]
    c_res[ncrit] = CELL[4]; c_rule[ncrit] = CELL[5]; c_file[ncrit] = file
    cseen[CELL[1]]++
    return
  }
  if (kind == "arch" && h2 == "Change Footprint") {
    if (h3 ~ /^New files/) k = "New"
    else if (h3 ~ /^Modified files/) k = "Modified"
    else if (h3 ~ /^Deleted/) k = "Deleted"
    else return
    if (CELL[1] == "Path") return
    p = (ticks(CELL[1]) > 0) ? TICK[1] : CELL[1]
    if (p != "" && !(p in fp)) { fp[p] = k; fplist[++nfp] = p }
  }
}

function flush_case(   i, j, tag, id, c, n, e, valid, label) {
  if (!item_open) return
  item_open = 0
  i = index(item, "_(verifies ")
  if (i == 0) return
  tag = substr(item, i + 11)
  j = index(tag, ")_")
  if (j == 0) { err(file, "T" item_task, "a `verifies` tag has no end: " short(item)); return }
  tag = substr(tag, 1, j - 1)

  id = ""
  if (match(item, /^- \*\*T[0-9]+\.[0-9]+/)) {
    c = substr(item, RLENGTH + 1, 1)
    if (c == " " || c == "*") id = substr(item, 5, RLENGTH - 4)
  }
  label = (id != "") ? id : "T" item_task
  if (id == "") {
    err(file, "T" item_task, "a case with a `verifies` tag has no ID such as T" item_task ".1. The item starts with `- **T" item_task ".1 `: " short(item))
  } else {
    n = id; sub(/^T/, "", n); sub(/\..*$/, "", n)
    if (n + 0 != item_task) err(file, id, "the case ID does not have the number of its task T" item_task)
    if (id in case_task) err(file, id, "the case ID is duplicated")
    else case_task[id] = item_task
  }
  if (!item_has_input || item_input == "")
    err(file, label, "the case has no `Input:` line, or the line is empty")

  valid = ""
  n = split(tag, PART, ",")
  for (i = 1; i <= n; i++) {
    e = trim(PART[i])
    if (e ~ CRIT_RE) valid = valid (valid == "" ? "" : ",") e
    else if (e ~ /[0-9][ \t]*(-|–|—|to)[ \t]*[A-Z]*[0-9]/)
      err(file, label, "the tag uses a range (`" e "`). Name each criterion")
    else err(file, label, "the tag names `" e "`, which is not a criterion ID")
  }
  ncase++
  cs_label[ncase] = label; cs_id[ncase] = id; cs_task[ncase] = item_task; cs_tag[ncase] = valid
}

function read_tasks(line,   v) {
  if (line ~ /^## /) {
    flush_case(); in_also = 0
    if (line ~ /^## Task T[0-9]+/) {
      v = line; sub(/^## Task T/, "", v); sub(/[^0-9].*$/, "", v)
      curtask = v + 0
      if (curtask in tseen) err(file, "T" curtask, "the task number is duplicated")
      else { tseen[curtask] = 1; tlist[++nt] = curtask }
    } else curtask = ""
    return
  }
  if (curtask == "") return
  if (line ~ /^> \*\*Satisfies:\*\*/) { v = line; sub(/^> \*\*Satisfies:\*\*[ \t]*/, "", v); tsat[curtask] = v; return }
  if (line ~ /^> \*\*Footprint slice:\*\*/) { v = line; sub(/^> \*\*Footprint slice:\*\*[ \t]*/, "", v); tslice[curtask] = v; return }
  if (line ~ /^> \*\*Depends on:\*\*/) { v = line; sub(/^> \*\*Depends on:\*\*[ \t]*/, "", v); tdep[curtask] = v; return }
  if (line ~ /^\*\*Also touches:\*\*/) { flush_case(); in_also = 1; return }
  if (in_also) {
    if (line ~ /^- /) { also_line[++nalso] = line; also_task[nalso] = curtask; return }
    if (line ~ /^[ \t]*$/) return
    in_also = 0
  }
  if (line ~ /^- /) {
    flush_case()
    item = line; item_open = 1; item_task = curtask; item_has_input = 0; item_input = ""
    return
  }
  if (item_open) {
    if (line ~ /^[ \t]+- Input:/) {
      v = line; sub(/^[ \t]+- Input:[ \t]*/, "", v)
      item_has_input = 1; item_input = trim(v)
      return
    }
    if (line ~ /^[ \t]+- /) return
    if (line ~ /^[ \t]+[^ \t]/) { item = item " " trim(line); return }
    flush_case()
  }
  if (index(line, "_(verifies ") > 0)
    err(file, "T" curtask, "a `verifies` tag is not in a list item. A case starts with `- **T" curtask ".1 `: " short(line))
}

function read_qa(line,   v, n, i, head) {
  if (line ~ /^## /) {
    curchk = ""; part = ""; grp = ""
    if (line ~ /^## T[0-9]+(:|[ \t]*$)/) {
      v = line; sub(/^## T/, "", v); sub(/[^0-9].*$/, "", v)
      grp = v + 0
      if (!(grp in gseen)) { gseen[grp] = 1; glist[++ng] = grp }
    }
    return
  }
  if (h2 == "Challenge log") {
    if (line !~ /^\|/ || is_sep(line)) return
    n = cells(line)
    if (CELL[1] == "#") return
    nlog++
    log_n[nlog] = CELL[1]; log_src[nlog] = CELL[2]; log_res[nlog] = (n >= 5) ? CELL[5] : ""
    return
  }
  if (grp == "") return
  if (line ~ /^### /) {
    part = ""; curchk = ""
    if (match(line, /^### C[0-9]+\.[0-9]+/)) {
      nchk++; curchk = nchk
      chk_id[nchk] = substr(line, 5, RLENGTH - 4); chk_grp[nchk] = grp
      gcount[grp]++; idcount[chk_id[nchk]]++
    } else err(file, "T" grp, "a heading in the group is not a check ID such as C" grp ".1: " short(line))
    return
  }
  if (curchk == "") return
  if (line ~ /^- Verifies:/) { v = line; sub(/^- Verifies:[ \t]*/, "", v); chk_ver[curchk] = v; part = ""; return }
  if (line ~ /^- Covers:/) { v = line; sub(/^- Covers:[ \t]*/, "", v); chk_cov[curchk] = v; part = ""; return }
  if (line ~ /^- Needs:/) { part = ""; return }
  if (line ~ /^- Input:/) { v = line; sub(/^- Input:[ \t]*/, "", v); chk_inp[curchk] = trim(v); part = ""; return }
  if (line ~ /^- Steps:/) { part = "steps"; return }
  if (line ~ /^- Expected:/) { part = "exp"; return }
  if (part == "steps" && line ~ /^[ \t]+[0-9]+\.[ \t]/) {
    v = line; sub(/^[ \t]+[0-9]+\.[ \t]+/, "", v)
    nstep[curchk]++
    step_op[curchk, nstep[curchk]] = (v ~ /^\[operator\]/) ? 1 : 0
    return
  }
  if (part == "exp" && line ~ /^[ \t]+- /) {
    v = line; sub(/^[ \t]+- /, "", v)
    i = index(v, ":")
    if (i == 0) { err(file, chk_id[curchk], "an `Expected` line has no criterion ID and colon: " short(v)); return }
    head = trim(substr(v, 1, i - 1))
    n = ++nexp[curchk]
    exp_op[curchk, n] = 0
    if (head ~ /\[operator\]$/) { exp_op[curchk, n] = 1; sub(/[ \t]*\[operator\]$/, "", head) }
    exp_id[curchk, n] = head
    exp_text[curchk, n] = trim(substr(v, i + 1))
  }
}

BEGIN {
  PIPE = "\001"
  CRIT_RE = "^((R|N|E)[0-9]+\\.[0-9]+|AC[0-9]+)$"
  SRC_RE = "^(R|N|E)[0-9]+$"
  if (REQ != "") KIND[REQ] = "req"
  KIND[ARCH] = "arch"; KIND[TASKS] = "tasks"
  if (QA != "") KIND[QA] = "qa"
}

{
  line = $0
  sub(/\r$/, "", line)
  if (FNR == 1) {
    flush_case()
    kind = KIND[FILENAME]; file = base(FILENAME)
    h2 = ""; h3 = ""; fence = 0; curtask = ""; in_also = 0; grp = ""; curchk = ""; part = ""
  }
  if (line ~ /^```/) { fence = !fence; next }
  if (fence) next
  if (line ~ /^## /) { h2 = trim(substr(line, 4)); h3 = "" }
  else if (line ~ /^### /) h3 = trim(substr(line, 5))
  if (kind == "req" || kind == "arch") read_spec(line)
  else if (kind == "tasks") read_tasks(line)
  else if (kind == "qa") read_qa(line)
}

END {
  flush_case()
  f_spec = base(REQ != "" ? REQ : ARCH); f_arch = base(ARCH); f_tasks = base(TASKS); f_qa = base(QA)

  # ---- Criteria
  if (!fatal && ncrit == 0) { err(f_spec, "Criteria", "there is no Criteria table with a row"); fatal = 1 }
  if (fatal) { printf "check-criteria: FAIL, %d problem(s). Correct the table first, then run again\n", nerr; exit 1 }

  for (i = 1; i <= ncrit; i++) {
    id = c_id[i]; f = c_file[i]; s = c_src[i]; t = c_tier[i]
    if (id !~ CRIT_RE) { err(f, id, "the ID does not have the form R1.1, N1.1, E1.1 or AC1"); continue }
    if (cseen[id] > 1) {
      if (!(id in dup_done)) { dup_done[id] = 1; err(f, id, "the criterion ID is duplicated") }
      if (id in crit) continue
    }
    crit[id] = i
    if (id !~ /^AC/) {
      p = id; sub(/\.[0-9]+$/, "", p)
      if (p != s) err(f, id, "the ID does not start with its source ID `" s "`")
    }
    if (!(s in src)) err(f, id, "the source `" s "` is not a row of a requirement table or of the edge case table")
    else { src_row[s] = 1; if (has_negation(c_res[i])) src_neg[s] = 1 }
    if (t != "assert" && t != "judge" && t != "judge-visual")
      err(f, id, "the tier `" t "` is not assert, judge or judge-visual")
    else if (t != "assert" && (index(c_rule[i], "Pass if") == 0 || index(c_rule[i], "Fail if") == 0))
      err(f, id, "a `" t "` row needs a pass rule with `Pass if` and `Fail if`")
  }
  for (i = 1; i <= nsrc; i++) {
    s = srclist[i]
    if (!(s in src_row)) err(src_file[s], s, "the source has no row in a Criteria table")
    else if (s ~ /^R/ && !(s in src_neg) && !(s in noneg))
      err(src_file[s], s, "the source has no negative row (a result with no, not, never or cannot) and no `No negative row:` line")
  }

  # ---- Tasks: Satisfies and footprint
  if (nt == 0) err(f_tasks, "TASKS", "there is no `## Task T<n>` section")
  for (i = 1; i <= nt; i++) {
    n = tlist[i]; T = "T" n
    tcn[n] = 0
    if (!(n in tsat) || trim(tsat[n]) == "") err(f_tasks, T, "the task has no `Satisfies` criteria")
    else {
      k = split(tsat[n], PART, ",")
      for (j = 1; j <= k; j++) {
        e = trim(PART[j])
        if (e == "" || (n, e) in tcrit) continue
        if (!(e in crit)) { err(f_tasks, T, "`Satisfies` names `" e "`, which is not a criterion"); continue }
        tcrit[n, e] = 1; tcl[n, ++tcn[n]] = e; crit_task[e] = 1
      }
    }
    k = (n in tslice) ? ticks(tslice[n]) : 0
    if (k == 0) err(f_tasks, T, "the task has no footprint slice with a path in backticks")
    for (j = 1; j <= k; j++) {
      p = TICK[j]
      if (!(p in fp)) err(f_tasks, T, "the footprint slice has `" p "`, which is not a New, Modified or Deleted row of the ARCH Change Footprint")
      else if ((p in owner) && owner[p] != n) err(f_tasks, T, "the footprint path `" p "` is also in the slice of T" owner[p] ". One task owns a path")
      else owner[p] = n
    }
  }
  for (i = 1; i <= nfp; i++)
    if (!(fplist[i] in owner)) err(f_arch, fplist[i], "the " fp[fplist[i]] " row of the Change Footprint belongs to no task")
  for (i = 1; i <= nalso; i++) {
    n = also_task[i]; T = "T" n
    if (ticks(also_line[i]) == 0) { err(f_tasks, T, "an `Also touches` line has no path in backticks: " short(also_line[i])); continue }
    p = TICK[1]
    if (!(p in fp)) { err(f_tasks, T, "`Also touches` names `" p "`, which is not a row of the Change Footprint"); continue }
    o = ""
    if (match(also_line[i], /\(owner T[0-9]+/)) o = substr(also_line[i], RSTART + 8, RLENGTH - 8) + 0
    if (o == "" || o == n || !(p in owner) || owner[p] != o)
      err(f_tasks, T, "`Also touches` for `" p "` does not name the task that owns the path, as in `(owner T1: ...)`")
  }
  for (i = 1; i <= ncrit; i++) {
    id = c_id[i]
    if ((id in crit) && crit[id] == i && !(id in crit_task)) err(c_file[i], id, "the criterion is in no task")
  }

  # ---- Tasks: dependencies
  for (i = 1; i <= nt; i++) {
    n = tlist[i]; nd[n] = 0
    v = (n in tdep) ? tdep[n] : ""
    while (match(v, /T[0-9]+/)) {
      x = substr(v, RSTART + 1, RLENGTH - 1) + 0
      v = substr(v, RSTART + RLENGTH)
      if (!(x in tseen)) err(f_tasks, "T" n, "the task depends on T" x ", which does not exist")
      else dep[n, ++nd[n]] = x
    }
  }
  left = nt; changed = 1
  while (changed) {
    changed = 0
    for (i = 1; i <= nt; i++) {
      n = tlist[i]
      if (n in done) continue
      ok = 1
      for (j = 1; j <= nd[n]; j++) if (!(dep[n, j] in done)) ok = 0
      if (ok) { done[n] = 1; changed = 1; left-- }
    }
  }
  if (left > 0) {
    v = ""
    for (i = 1; i <= nt; i++) if (!(tlist[i] in done)) v = v (v == "" ? "" : ", ") "T" tlist[i]
    err(f_tasks, v, "the task dependencies have a cycle")
  }

  # ---- Cases
  for (k = 1; k <= ncase; k++) {
    n = cs_task[k]
    m = split(cs_tag[k], PART, ",")
    for (j = 1; j <= m; j++) {
      e = PART[j]
      if (e == "") continue
      if (!((n, e) in tcrit)) err(f_tasks, cs_label[k], "the tag names `" e "`, which task T" n " does not name in `Satisfies`")
      else tcase[n, e] = 1
    }
  }
  for (i = 1; i <= nt; i++) {
    n = tlist[i]
    for (j = 1; j <= tcn[n]; j++)
      if (!((n, tcl[n, j]) in tcase)) err(f_tasks, "T" n, "the criterion `" tcl[n, j] "` has no case with a `verifies` tag in the task")
  }

  # ---- Task checks
  if (MODE != "tasks") {
    for (i = 1; i <= ng; i++)
      if (!(glist[i] in tseen)) err(f_qa, "T" glist[i], "the group in the list has no task in TASKS")
    for (i = 1; i <= nt; i++)
      if (!(tlist[i] in gcount)) err(f_qa, "T" tlist[i], "the task has no task check")

    for (k = 1; k <= nchk; k++) {
      id = chk_id[k]; g = chk_grp[k]
      if (idcount[id] > 1 && !(id in chk_dup)) { chk_dup[id] = 1; err(f_qa, id, "the check ID is duplicated") }
      n = id; sub(/^C/, "", n); sub(/\..*$/, "", n)
      if (n + 0 != g) err(f_qa, id, "the check ID does not have the number of its task T" g)

      v = ""
      if (!(k in chk_cov) || trim(chk_cov[k]) == "") v = v " `Covers:`"
      if (!(k in chk_inp) || chk_inp[k] == "") v = v " `Input:`"
      if (nstep[k] + 0 == 0) v = v " `Steps:`"
      if (nexp[k] + 0 == 0) v = v " `Expected:`"
      if (v != "") err(f_qa, id, "the check has no part:" v)

      nv = split((k in chk_ver) ? chk_ver[k] : "", PART, ",")
      nver = 0
      for (j = 1; j <= nv; j++) {
        e = trim(PART[j])
        if (e == "" || (k, e) in ver) continue
        ver[k, e] = 1; verl[++nver] = e
        if (!(e in crit)) err(f_qa, id, "`Verifies:` names `" e "`, which is not a criterion")
        else if (!((g, e) in tcrit)) err(f_qa, id, "the check names `" e "`, which task T" g " does not name in `Satisfies`")
        else chk_crit[g, e] = 1
      }
      if (nver == 0) err(f_qa, id, "the check has no `Verifies:` criteria")

      mark = 0
      for (j = 1; j <= nexp[k] + 0; j++) {
        e = exp_id[k, j]
        if (exp_op[k, j]) mark = 1
        if ((k, e) in expd) { err(f_qa, id, "`Expected` has two lines for `" e "`"); continue }
        expd[k, e] = 1
        if (!((k, e) in ver)) { err(f_qa, id, "`Expected` has a line for `" e "`, which `Verifies:` does not name"); continue }
        if ((e in crit) && c_tier[crit[e]] != "assert" && norm(exp_text[k, j]) != norm(c_rule[crit[e]]))
          err(f_qa, id, "the pass rule of `" e "` in `Expected` is not the same as in the Criteria table")
      }
      for (j = 1; j <= nver; j++)
        if (!((k, verl[j]) in expd)) err(f_qa, id, "`Verifies:` names `" verl[j] "`, and `Expected` has no line for it")

      nc = split((k in chk_cov) ? chk_cov[k] : "", PART, ",")
      for (j = 1; j <= nc; j++) {
        e = trim(PART[j])
        if (e == "") continue
        if (!(e in case_task)) err(f_qa, id, "`Covers:` names `" e "`, which is not a case with a `verifies` tag")
        else if (case_task[e] != g) err(f_qa, id, "`Covers:` names `" e "`, a case of another task (T" case_task[e] ")")
        else covered[e] = 1
      }

      op = 0
      for (j = 1; j <= nstep[k] + 0; j++)
        if (step_op[k, j]) {
          op = 1
          if (j != nstep[k]) err(f_qa, id, "an `[operator]` step is not the last step of the check")
        }
      if (op && !mark) err(f_qa, id, "the check has an `[operator]` step and no `Expected` line with the `[operator]` mark")
      if (!op && mark) err(f_qa, id, "an `Expected` line has the `[operator]` mark, and the check has no `[operator]` step")
    }

    for (i = 1; i <= nt; i++) {
      n = tlist[i]
      if (!(n in gcount)) continue
      for (j = 1; j <= tcn[n]; j++)
        if (!((n, tcl[n, j]) in chk_crit)) err(f_qa, "T" n, "the criterion `" tcl[n, j] "` has no check in the group of the task")
    }
    for (k = 1; k <= ncase; k++)
      if (cs_id[k] != "" && !(cs_id[k] in covered)) err(f_qa, cs_id[k], "the case has a `verifies` tag and is in no check")
  }

  # ---- Challenge log
  if (MODE == "all") {
    for (k = 1; k <= nlog; k++) {
      r = log_res[k]
      if (log_src[k] != "") log_has[log_src[k]] = 1
      if (r == "" || r == "—" || r == "-" || r ~ /^\[/)
        err(f_qa, "challenge log row " log_n[k], "the row has no resolution")
      else if (r !~ /^(covered by C[0-9]+\.[0-9]+|added C[0-9]+\.[0-9]+|corrected [A-Z]|accepted: .)/)
        err(f_qa, "challenge log row " log_n[k], "the resolution is not one of: `covered by C1.1`, `added C1.1`, `corrected R1.1`, `accepted: <reason>`")
      else if (r ~ /^(covered by|added) / && match(r, /C[0-9]+\.[0-9]+/) && !(substr(r, RSTART, RLENGTH) in idcount))
        err(f_qa, "challenge log row " log_n[k], "the resolution names `" substr(r, RSTART, RLENGTH) "`, which is not a check of the list")
    }
    for (i = 1; i <= nsrc; i++) {
      s = srclist[i]
      if (s ~ /^(R|N)/ && !(s in log_has)) err(f_qa, s, "the source has no row in the challenge log")
    }
  }

  if (nerr > 0) { printf "check-criteria: FAIL, %d problem(s)\n", nerr; exit 1 }
  if (MODE == "tasks") printf "check-criteria: OK (%d criteria, %d tasks, %d cases)\n", ncrit, nt, ncase
  else printf "check-criteria: OK (%d criteria, %d tasks, %d cases, %d checks, %d challenge log rows)\n", ncrit, nt, ncase, nchk, nlog
}
' "${files[@]}"
