#!/usr/bin/env bash
# finish-worktree — after the issue's PR has squash-merged on GitHub: sync main,
# remove the issue's worktree, and delete the local branch.
#
# Usage: finish-worktree.sh <issue-number> [--remove-ignored]
#   The option may come before or after the issue number.
#   Without --remove-ignored the script stops when the worktree holds ignored
#   files (.env, build output): `git worktree remove` deletes them.
set -euo pipefail

USAGE="Usage: finish-worktree.sh <issue-number> [--remove-ignored]"
ISSUE_NUM=""
REMOVE_IGNORED=0
for arg in "$@"; do
  case "$arg" in
    --remove-ignored) REMOVE_IGNORED=1 ;;
    -*)
      echo "Error: unknown option '${arg}'." >&2
      echo "$USAGE" >&2
      exit 1
      ;;
    *)
      if [[ -n "$ISSUE_NUM" ]]; then
        echo "Error: more than one issue number given." >&2
        echo "$USAGE" >&2
        exit 1
      fi
      ISSUE_NUM="$arg"
      ;;
  esac
done
if [[ -z "$ISSUE_NUM" ]]; then
  echo "$USAGE" >&2
  exit 1
fi

if [[ ! "$ISSUE_NUM" =~ ^[0-9]+$ ]]; then
  echo "Error: issue number must contain digits only." >&2
  exit 1
fi

# Run from the top level: from a subdirectory, --git-dir and --git-common-dir
# print different text for the same directory, and the check below fails.
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

# ── Must run in the clean primary checkout, on the default branch ────────────
if [[ "$(git rev-parse --git-dir)" != "$(git rev-parse --git-common-dir)" ]]; then
  echo "Error: run this from the primary checkout, not from a worktree." >&2
  exit 1
fi

# git's error text of a failed step, printed after the script's own message.
GIT_ERR="$(mktemp "${TMPDIR:-/tmp}/finish-worktree.XXXXXX")"
trap 'rm -f "$GIT_ERR"' EXIT

# detect_default_branch — the default branch of origin: the local origin/HEAD
# first (no network), then `git remote show origin`. The value must name an
# existing refs/remotes/origin/<branch>; "(unknown)" or no value stops the script.
# No hard-coded 'main': on a 'master' repo it would reject the primary checkout.
# The same function is in start-task-lib.sh and move-to-worktree.sh (a skill
# cannot source another skill's file); tests/tracker-git.test.sh checks their shared contract.
detect_default_branch() {
  local branch
  branch="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's@^origin/@@' || true)"
  if [[ -z "$branch" ]]; then
    branch="$(git remote show origin 2>/dev/null | sed -n 's/.*HEAD branch: //p' || true)"
  fi
  if [[ -z "$branch" || "$branch" == "(unknown)" ]] \
    || ! git show-ref --verify --quiet "refs/remotes/origin/${branch}"; then
    echo "Error: could not determine the default branch of 'origin'${branch:+ (got '${branch}')}." >&2
    echo "Run 'git remote set-head origin --auto' (and 'git fetch origin' if needed), then re-run." >&2
    exit 1
  fi
  echo "$branch"
}
DEFAULT_BRANCH="$(detect_default_branch)"

CURRENT="$(git branch --show-current)"
if [[ "$CURRENT" != "$DEFAULT_BRANCH" ]]; then
  echo "Error: primary checkout must be on ${DEFAULT_BRANCH} (currently on ${CURRENT})." >&2
  exit 1
fi

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Error: primary checkout must be clean before teardown." >&2
  git status --short >&2
  exit 1
fi

# ── Find exactly one issue branch and its expected worktree ──────────────────
BRANCHES="$(git for-each-ref --format='%(refname:short)' refs/heads | grep -E "^[a-z][a-z0-9-]*/${ISSUE_NUM}/" || true)"
BRANCH_COUNT="$(printf '%s\n' "$BRANCHES" | sed '/^$/d' | wc -l | tr -d ' ')"
if [[ "$BRANCH_COUNT" == "0" ]]; then
  echo "Error: no local branch found for issue #${ISSUE_NUM} ({type}/${ISSUE_NUM}/{slug})." >&2
  exit 1
fi
if [[ "$BRANCH_COUNT" != "1" ]]; then
  echo "Error: multiple local branches found for issue #${ISSUE_NUM}:" >&2
  printf '%s\n' "$BRANCHES" >&2
  exit 1
fi
BRANCH="$BRANCHES"

WORKTREE_DIR="$ROOT/.worktrees/${ISSUE_NUM}"

# worktree_status <args…> — `git -C <worktree> status <args…>`. When git fails, an
# empty output must not read as "clean": stop with git's own text.
worktree_status() {
  if ! git -C "$WORKTREE_DIR" status "$@" 2>"$GIT_ERR"; then
    echo "Error: could not read the state of the worktree at ${WORKTREE_DIR}:" >&2
    cat "$GIT_ERR" >&2
    echo "Nothing was changed. Repair the worktree (for example 'git worktree prune'), then re-run." >&2
    exit 1
  fi
}

if [[ -d "$WORKTREE_DIR" ]]; then
  WT_STATUS="$(worktree_status --porcelain)"
  if [[ -n "$WT_STATUS" ]]; then
    echo "Error: worktree at ${WORKTREE_DIR} has uncommitted work:" >&2
    git -C "$WORKTREE_DIR" status --short >&2
    exit 1
  fi
fi

# `git worktree remove` also deletes ignored files (.env, build output). The dirty
# check above does not see them, so list them and stop unless the developer opted in.
if [[ -d "$WORKTREE_DIR" && "$REMOVE_IGNORED" -eq 0 ]]; then
  IGNORED="$(worktree_status --porcelain --ignored | sed -n 's/^!! //p')"
  if [[ -n "$IGNORED" ]]; then
    echo "Error: worktree at ${WORKTREE_DIR} has ignored files. Removing the worktree deletes them:" >&2
    printf '%s\n' "$IGNORED" >&2
    echo "Save what you need, then re-run with --remove-ignored to delete them." >&2
    exit 1
  fi
fi

# ── Guard: the exact PR must be merged and the issue closed ──────────────────
if ! command -v gh >/dev/null 2>&1; then
  echo "Error: gh is required to verify the merged PR and closed issue." >&2
  exit 1
fi

MERGED_HEAD="$(gh pr list --head "$BRANCH" --state merged --limit 1 --json headRefOid --jq '.[0].headRefOid // empty')"
if [[ -z "$MERGED_HEAD" ]]; then
  echo "Error: GitHub has no merged PR whose head branch is '${BRANCH}'." >&2
  exit 1
fi

LOCAL_HEAD="$(git rev-parse "$BRANCH")"
if [[ "$LOCAL_HEAD" != "$MERGED_HEAD" ]]; then
  echo "Error: local '${BRANCH}' is not the exact head commit recorded on the merged PR." >&2
  echo "Local:  ${LOCAL_HEAD}" >&2
  echo "Merged: ${MERGED_HEAD}" >&2
  echo "Preserving the worktree and branch so no post-merge commits are lost." >&2
  exit 1
fi

ISSUE_STATE="$(gh issue view "$ISSUE_NUM" --json state --jq '.state')"
if [[ "$ISSUE_STATE" != "CLOSED" ]]; then
  echo "Error: issue #${ISSUE_NUM} is ${ISSUE_STATE:-unknown}, not CLOSED." >&2
  exit 1
fi

# A missing remote branch is not proof of merge, but a live one means automatic
# branch cleanup has not happened and local teardown should wait.
# The full ref name: `--heads origin <branch>` also matches 'backup/<branch>'.
if ! REMOTE_HEAD="$(git ls-remote origin "refs/heads/${BRANCH}")"; then
  echo "Error: could not query origin to verify remote branch deletion." >&2
  exit 1
fi
if [[ -n "$REMOTE_HEAD" ]]; then
  echo "Error: origin still has '${BRANCH}' — wait for remote branch deletion." >&2
  exit 1
fi

# ── Sync main and prune the stale tracking ref ───────────────────────────────
echo "Syncing ${DEFAULT_BRANCH}..."
if ! git fetch --prune --quiet origin 2>"$GIT_ERR"; then
  echo "Error: 'git fetch --prune origin' failed. Nothing was removed." >&2
  cat "$GIT_ERR" >&2
  exit 1
fi
if ! git pull --ff-only --quiet origin "$DEFAULT_BRANCH" 2>"$GIT_ERR"; then
  echo "Error: 'git pull --ff-only origin ${DEFAULT_BRANCH}' failed. Nothing was removed." >&2
  cat "$GIT_ERR" >&2
  exit 1
fi

# ── Remove the worktree (never --force: surface leftovers instead) ───────────
if [[ -d "$WORKTREE_DIR" ]]; then
  if ! git worktree remove "$WORKTREE_DIR" 2>"$GIT_ERR"; then
    echo "Error: could not safely remove worktree at ${WORKTREE_DIR}:" >&2
    cat "$GIT_ERR" >&2
    git -C "$WORKTREE_DIR" status --short >&2 || true
    echo "Resolve the reported state and re-run; do not force removal." >&2
    exit 1
  fi
  echo "Removed worktree: $WORKTREE_DIR"
else
  echo "No worktree at ${WORKTREE_DIR} — skipping removal."
fi

# ── Delete the local branch ──────────────────────────────────────────────────
# Squash-merge means git can't prove the branch merged, so -d always refuses;
# -D here is deliberate because the GitHub guards above verified it landed.
git branch -D "$BRANCH" >/dev/null
echo "Deleted local branch: $BRANCH"

echo ""
echo "Done. Next: /archive-issue ${ISSUE_NUM} to retire this issue's specs/ artifacts to the wiki."
