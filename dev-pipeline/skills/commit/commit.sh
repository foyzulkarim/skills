#!/usr/bin/env bash
set -euo pipefail

# commit.sh <message-file> [file ...]
# Stages changes (all by default, or only the listed files), drops anything
# sensitive or embedded, and commits with the given message file (hooks run
# normally). Does not push.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=sensitive.sh
. "$SCRIPT_DIR/sensitive.sh"

MSG_FILE="${1:?message file required}"
[ -f "$MSG_FILE" ] || { echo "message file not found: $MSG_FILE" >&2; exit 1; }
case "$MSG_FILE" in /*) ;; *) MSG_FILE="$PWD/$MSG_FILE" ;; esac
shift

# A merge, rebase, cherry-pick or revert in progress, or any unmerged entry: stop
# before `git add`. `git add -A` marks a conflicted file as resolved (conflict markers
# included) and a commit here would end or break the operation. This runs before the
# `cd` to the root, so `--git-path` (also right in a linked worktree) and the root-wide
# `ls-files -u` are used.
OP=""
OP_HELP=""
git_has() { [ -e "$(git rev-parse --git-path "$1")" ]; }
if git_has MERGE_HEAD; then
  OP="merge"; OP_HELP="git merge --continue (or git merge --abort)"
elif git_has rebase-merge; then
  OP="rebase"; OP_HELP="git rebase --continue (or git rebase --abort)"
elif git_has rebase-apply; then
  OP="rebase or am"; OP_HELP="git rebase --continue or git am --continue (or --abort)"
elif git_has CHERRY_PICK_HEAD; then
  OP="cherry-pick"; OP_HELP="git cherry-pick --continue (or git cherry-pick --abort)"
elif git_has REVERT_HEAD; then
  OP="revert"; OP_HELP="git revert --continue (or git revert --abort)"
fi
TOP="$(git rev-parse --show-toplevel)"
if [ -n "$OP" ] || [ -n "$(git -C "$TOP" ls-files -u)" ]; then
  {
    if [ -n "$OP" ]; then
      echo "ERROR: a $OP is in progress, nothing staged, nothing committed."
      echo "Finish it with: $OP_HELP"
    else
      echo "ERROR: unmerged paths in the index, nothing staged, nothing committed."
    fi
    while IFS= read -r -d '' f; do
      printf 'unmerged: %s\n' "$f"
    done < <(git -C "$TOP" diff --name-only --diff-filter=U -z)
  } >&2
  exit 1
fi

# File arguments are relative to the caller's directory: stage them from there.
if [ "$#" -gt 0 ]; then
  git add -- "$@"
else
  git add -A
fi

# Every path below is repo-root-relative (git diff --cached output, .gitmodules),
# so git reset must run from the root. Paths are read NUL-separated (-z): without
# it git quotes non-ASCII, '"', tab and backslash, and a quoted path matches nothing.
cd "$(git rev-parse --show-toplevel)"

EXCLUDED=()

SENSITIVE=()
sensitive_list="$(mktemp)"
trap 'rm -f "$sensitive_list"' EXIT
git diff --cached --name-status --find-renames -z | sensitive_diff_paths > "$sensitive_list"
while IFS= read -r -d '' f; do SENSITIVE+=("$f"); done < "$sensitive_list"
if [ "${#SENSITIVE[@]}" -gt 0 ]; then
  echo "→ Excluding sensitive files from this commit:"
  for f in "${SENSITIVE[@]}"; do
    printf '%s\n' "$f"
    git --literal-pathspecs reset --quiet -- "$f"
    EXCLUDED+=("$f")
  done
fi

# A git worktree or stray clone nested in the repo is staged by `git add -A` as a
# 160000 gitlink, silently committing another checkout's HEAD. Real submodules
# carry the same mode but are registered in .gitmodules — leave those alone.
SUBMODULES=()
NL=$'\n'
if [ -f .gitmodules ]; then
  # -z output: "<key>\n<value>\0" per entry.
  while IFS= read -r -d '' entry; do
    SUBMODULES+=("${entry#*"$NL"}")
  done < <(git config --file .gitmodules -z --get-regexp '\.path$' 2>/dev/null || true)
fi
is_submodule() {
  local s
  [ "${#SUBMODULES[@]}" -gt 0 ] || return 1
  for s in "${SUBMODULES[@]}"; do [ "$s" = "$1" ] && return 0; done
  return 1
}

EMBEDDED=()
# --raw -z record: ":<old-mode> <new-mode> <old-sha> <new-sha> <status>\0<path>\0"
# (--no-renames keeps it to one path per record).
while IFS= read -r -d '' meta && IFS= read -r -d '' path; do
  old_mode="${meta%% *}"
  rest="${meta#* }"
  new_mode="${rest%% *}"
  if [ "$old_mode" = ":160000" ] || [ "$new_mode" = "160000" ]; then
    is_submodule "$path" || EMBEDDED+=("$path")
  fi
done < <(git diff --cached --raw --no-renames -z)
if [ "${#EMBEDDED[@]}" -gt 0 ]; then
  echo "→ Excluding embedded git repositories from this commit:"
  for f in "${EMBEDDED[@]}"; do
    printf '%s\n' "$f"
    git --literal-pathspecs reset --quiet -- "$f"
    EXCLUDED+=("$f")
  done
fi

# Never trust a reset that exited 0: stop if any excluded path is still staged.
if [ "${#EXCLUDED[@]}" -gt 0 ]; then
  for f in "${EXCLUDED[@]}"; do
    if ! git --literal-pathspecs diff --cached --no-renames --quiet -- "$f"; then
      echo "ERROR: excluded path is still staged, nothing committed: $f" >&2
      exit 1
    fi
  done
fi

if git diff --cached --quiet; then
  echo "NOTHING_STAGED"
  exit 1
fi

git commit -F "$MSG_FILE"

echo "✓ Committed to $(git branch --show-current)"
