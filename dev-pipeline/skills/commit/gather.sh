#!/usr/bin/env bash
set -euo pipefail

# gather.sh — collect commit context ADAPTIVELY, in one shot.
#
# ALL selection/trimming happens here in deterministic bash — no LLM is
# involved in the adaptation. The model is invoked exactly once, afterward,
# to draft the message from this curated output. Read-only: mutates nothing.
#
# Strategy:
#   - The full --stat is ALWAYS included (cheap, complete shape).
#   - Small change (<= THRESHOLD lines): emit the WHOLE diff — zero quality loss.
#   - Large change: drop known-noise paths (lockfiles, generated, vendored) and
#     cap each remaining file to PER_FILE_CAP lines so breadth is preserved and
#     no single file can crowd out the signal.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=sensitive.sh
. "$SCRIPT_DIR/sensitive.sh"

# Every path below is repo-root-relative: run from the root, whatever the caller's cwd.
cd "$(git rev-parse --show-toplevel)"

THRESHOLD="${COMMIT_GATHER_THRESHOLD:-500}"   # total changed lines at/under which we send the full diff
PER_FILE_CAP="${COMMIT_GATHER_PER_FILE_CAP:-80}"  # lines shown per file when trimming a large change

# Glob patterns treated as noise: excluded from CONTENT (still in the --stat).
is_noise() {
  case "$1" in
    *.lock|*package-lock.json|*yarn.lock|*pnpm-lock.yaml|*go.sum|*Cargo.lock|\
    *composer.lock|*.min.js|*.min.css|*.map|*.snap|\
    */dist/*|*/build/*|*/vendor/*|*/node_modules/*) return 0 ;;
    *) return 1 ;;
  esac
}

# Cap stdin to N lines using awk (reads all input — no SIGPIPE under pipefail).
cap() { awk -v n="$1" 'NR<=n'; }

# Numeric line count of piped text, without wc's leading whitespace.
# For a file, use `wc -l < "$f" | tr -d ' '`: piping wc's own output here counts 1.
line_count() { wc -l | tr -d ' '; }

# Printed under a sensitive path's header instead of its content.
sensitive_placeholder() { echo "----- $1 -----"; echo "[sensitive — content not shown]"; }

# A merge, rebase, cherry-pick or revert in progress, or any unmerged entry.
# Same rule as commit.sh, which stops in that state. Read-only.
OP=""
git_has() { [ -e "$(git rev-parse --git-path "$1")" ]; }
if git_has MERGE_HEAD; then OP="merge"
elif git_has rebase-merge; then OP="rebase"
elif git_has rebase-apply; then OP="rebase or am"
elif git_has CHERRY_PICK_HEAD; then OP="cherry-pick"
elif git_has REVERT_HEAD; then OP="revert"
fi
HAS_UNMERGED=""
[ -z "$(git ls-files -u)" ] || HAS_UNMERGED=1

# An operation in progress is never "nothing to commit": the IN_PROGRESS section must show.
if [ -z "$(git status --porcelain)" ] && [ -z "$OP" ] && [ -z "$HAS_UNMERGED" ]; then
  echo "NOTHING_TO_COMMIT"
  exit 0
fi

BRANCH="$(git branch --show-current)"

echo "=== BRANCH ==="
echo "$BRANCH"

echo
echo "=== TASK_NUMBER ==="
if [[ "$BRANCH" =~ ([A-Z]+-[0-9]+) ]]; then
  echo "${BASH_REMATCH[1]}"
elif [[ "$BRANCH" =~ (^|[/-])([0-9]+)([/-]|$) ]]; then
  echo "${BASH_REMATCH[2]}"
else
  echo "NONE"
fi

echo
echo "=== STATUS ==="
git status --short

if [ -n "$OP" ] || [ -n "$HAS_UNMERGED" ]; then
  echo
  echo "=== IN_PROGRESS ==="
  echo "operation: ${OP:-none (unmerged paths only)}"
  echo "unmerged paths:"
  n_unmerged=0
  while IFS= read -r -d '' f; do
    printf '%s\n' "$f"; n_unmerged=$((n_unmerged + 1))
  done < <(git diff --name-only --diff-filter=U -z)
  [ "$n_unmerged" -gt 0 ] || echo "none"
fi

# Path lists, read NUL-separated (-z) so no path comes back quoted. Together they
# are the paths `git add -A` stages in commit.sh.
TRACKED=()
while IFS= read -r -d '' f; do TRACKED+=("$f"); done < <(git diff --no-renames --name-only -z HEAD || true)
UNTRACKED=()
while IFS= read -r -d '' f; do UNTRACKED+=("$f"); done < <(git ls-files --others --exclude-standard -z)

# Check the index as well as the working tree. An unstaged edit can hide a
# staged rename from rename detection in the combined diff.
sensitive_list="$(mktemp)"
trap 'rm -f "$sensitive_list"' EXIT
git diff --cached --name-status --find-renames -z | sensitive_diff_paths > "$sensitive_list"
if git rev-parse --verify --quiet HEAD >/dev/null; then
  git diff --name-status --find-renames -z HEAD | sensitive_diff_paths >> "$sensitive_list"
fi
SENSITIVE_TRACKED=()
while IFS= read -r -d '' f; do SENSITIVE_TRACKED+=("$f"); done < "$sensitive_list"
is_sensitive_preview() {
  local path
  if is_sensitive "$1"; then return 0; fi
  for path in ${SENSITIVE_TRACKED[@]+"${SENSITIVE_TRACKED[@]}"}; do
    if [ "$path" = "$1" ]; then return 0; fi
  done
  return 1
}

echo
echo "=== SENSITIVE (auto-excluded by commit.sh) ==="
n_sensitive=0
for f in ${TRACKED[@]+"${TRACKED[@]}"} ${UNTRACKED[@]+"${UNTRACKED[@]}"}; do
  if is_sensitive_preview "$f"; then printf '%s\n' "$f"; n_sensitive=$((n_sensitive + 1)); fi
done
[ "$n_sensitive" -gt 0 ] || echo "none"

echo
echo "=== DIFFSTAT (full — every tracked file, always) ==="
git diff --stat HEAD || true
if [ "${#UNTRACKED[@]}" -gt 0 ]; then
  echo "-- untracked (new) --"
  for f in "${UNTRACKED[@]}"; do
    if [ -L "$f" ]; then
      printf ' %s | symbolic link\n' "$f"
      continue
    fi
    [ -f "$f" ] || continue
    printf ' %s | %s lines\n' "$f" "$(wc -l < "$f" 2>/dev/null | tr -d ' ')"
  done
fi

echo
echo "=== RECENT_COMMITS (style, last 3) ==="
git log --oneline -3 || true

# --- Decide full vs trimmed, in bash ---
# NOTE: this counts diff blob lines (context + headers + markers), not actual insertions+deletions.
TRACKED_LINES=$(git diff HEAD | line_count)
UNTRACKED_LINES=0
if [ "${#UNTRACKED[@]}" -gt 0 ]; then
  for f in "${UNTRACKED[@]}"; do
    [[ -f "$f" && ! -L "$f" ]] || continue
    n=$(wc -l < "$f" 2>/dev/null | tr -d ' ')
    UNTRACKED_LINES=$((UNTRACKED_LINES + ${n:-0}))
  done
fi
TOTAL=$((TRACKED_LINES + UNTRACKED_LINES))

echo
if [ "$TOTAL" -le "$THRESHOLD" ]; then
  echo "=== DIFF: FULL (total ${TOTAL} lines <= ${THRESHOLD}) ==="
  echo "--- tracked changes ---"
  # Per file, so a sensitive file's diff is never printed.
  if [ "${#TRACKED[@]}" -gt 0 ]; then
    for f in "${TRACKED[@]}"; do
      is_sensitive_preview "$f" && { sensitive_placeholder "$f"; continue; }
      git --no-pager --literal-pathspecs diff --no-color HEAD -- "$f" || true
    done
  fi
  if [ "${#UNTRACKED[@]}" -gt 0 ]; then
    echo "--- new file content ---"
    for f in "${UNTRACKED[@]}"; do
      is_sensitive_preview "$f" && { sensitive_placeholder "$f"; continue; }
      if [ -L "$f" ]; then printf '%s [symbolic link]\n' "$f"; continue; fi
      [ -f "$f" ] || continue
      git --no-pager diff --no-color --no-index -- /dev/null "$f" 2>/dev/null || true
    done
  fi
else
  echo "=== DIFF: TRIMMED (total ${TOTAL} lines > ${THRESHOLD}; noise dropped, ${PER_FILE_CAP} lines/file) ==="
  # Tracked changes, per-file capped, noise skipped.
  for f in ${TRACKED[@]+"${TRACKED[@]}"}; do
    is_sensitive_preview "$f" && { sensitive_placeholder "$f"; continue; }
    is_noise "$f" && { echo "----- $f -----"; echo "[noise — see --stat]"; continue; }
    d=$(git --no-pager --literal-pathspecs diff --no-color HEAD -- "$f" || true)
    nf=$(printf '%s\n' "$d" | line_count)
    echo "----- $f -----"
    printf '%s\n' "$d" | cap "$PER_FILE_CAP"
    [ "${nf:-0}" -gt "$PER_FILE_CAP" ] && echo "... [truncated: ${nf} diff lines, showing first ${PER_FILE_CAP}]"
  done
  # New files, per-file capped, noise skipped.
  if [ "${#UNTRACKED[@]}" -gt 0 ]; then
    echo "--- new file content (capped ${PER_FILE_CAP} lines/file) ---"
    for f in "${UNTRACKED[@]}"; do
      is_sensitive_preview "$f" && { sensitive_placeholder "$f"; continue; }
      if [ -L "$f" ]; then printf '%s [symbolic link]\n' "$f"; continue; fi
      [ -f "$f" ] || continue
      is_noise "$f" && { echo "----- $f -----"; echo "[noise — see --stat]"; continue; }
      n=$(wc -l < "$f" 2>/dev/null | tr -d ' ')
      echo "----- $f -----"
      cap "$PER_FILE_CAP" < "$f"
      [ "${n:-0}" -gt "$PER_FILE_CAP" ] && echo "... [truncated: ${n} lines, showing first ${PER_FILE_CAP}]"
    done
  fi
fi
echo "=== END ==="
