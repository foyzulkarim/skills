#!/usr/bin/env bash
# move-to-worktree — after /start-task: park the current feature branch in its
# own worktree and return the primary checkout to the default branch, freeing
# it to start the next parallel lane.
#
# Usage: move-to-worktree.sh   (no args — operates on the current branch)
set -euo pipefail

# Run from the top level: from a subdirectory, --git-dir and --git-common-dir
# print different text for the same directory, and the check below fails.
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

# ── Must run in the primary checkout, not a linked worktree ──────────────────
if [[ "$(git rev-parse --git-dir)" != "$(git rev-parse --git-common-dir)" ]]; then
  echo "Error: run this from the primary checkout, not from a worktree." >&2
  exit 1
fi

# ── Preconditions: task branch, clean tree, upstream set ─────────────────────
BRANCH="$(git branch --show-current)"
if [[ ! "$BRANCH" =~ ^[a-z][a-z0-9-]*/([0-9]+)/ ]]; then
  echo "Error: current branch '$BRANCH' is not a task branch ({type}/{issue}/{slug})." >&2
  echo "Run /start-task first." >&2
  exit 1
fi
ISSUE_NUM="${BASH_REMATCH[1]}"

# detect_default_branch — the default branch of origin: the local origin/HEAD
# first (no network), then `git remote show origin`. The value must name an
# existing refs/remotes/origin/<branch>; "(unknown)" or no value stops the script.
# No hard-coded 'main': on a 'master' repo it would check out the wrong branch.
# The same function is in start-task-lib.sh and finish-worktree.sh (a skill
# cannot source another skill's file); tests/contracts-d.test.sh keeps them equal.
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

# The remedy for a missing ignore rule. The rule must be on the default branch:
# the primary checkout ends there, so a rule that exists only on the feature
# branch does not protect it.
print_ignore_remedy() {
  echo "Add '.worktrees/' to .gitignore on the default branch (${DEFAULT_BRANCH}), push it, pull it, then re-run." >&2
  echo "If the rule is already on origin/${DEFAULT_BRANCH}, pull ${DEFAULT_BRANCH} first." >&2
  echo "For a local-only rule: echo '.worktrees/' >> .git/info/exclude" >&2
}

# The worktree is nested inside the repo, so it must be ignored — otherwise
# `git add -A` in the primary checkout stages it as an embedded 160000 gitlink
# and commits this lane's HEAD. This is a fast check before any mutation. It reads
# the .gitignore of the current (feature) branch, so it is not enough: the check
# is repeated on the default branch after the checkout below.
if ! git check-ignore -q ".worktrees/${ISSUE_NUM}"; then
  echo "Error: '.worktrees/' is not ignored by this repository." >&2
  echo "A worktree nested there would be committed as an embedded git repository." >&2
  print_ignore_remedy
  exit 1
fi

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Error: working tree is not clean. Commit your changes first." >&2
  git status --short >&2
  exit 1
fi

if ! UPSTREAM="$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)"; then
  echo "Error: '$BRANCH' has no upstream. Push it first: git push -u origin $BRANCH" >&2
  exit 1
fi
if [[ "$UPSTREAM" != "origin/$BRANCH" ]]; then
  echo "Error: '$BRANCH' must track 'origin/$BRANCH' (currently '$UPSTREAM')." >&2
  exit 1
fi

# The behind-check reads the *local* origin/<branch> ref, so refresh it first: a
# stale ref reports "not behind" and parks a branch that is genuinely behind, or
# lets the push below fail non-fast-forward halfway through. Not fatal when
# offline — the check then honestly reflects the last known state. But when
# origin answers and has no such branch (deleted, for example after a merge),
# stop: the push below would create it again.
if ! FETCH_ERR="$(git fetch --quiet origin "$BRANCH" 2>&1)"; then
  LS_CODE=0
  git ls-remote --exit-code origin "refs/heads/${BRANCH}" >/dev/null 2>&1 || LS_CODE=$?
  if [[ "$LS_CODE" == 2 ]]; then
    echo "Error: origin has no branch '${BRANCH}' (it was deleted)." >&2
    echo "If its PR has merged, use /finish-worktree. Else push it again: git push -u origin ${BRANCH}" >&2
    exit 1
  fi
  echo "Warning: could not reach origin; the up-to-date check below uses the last fetched state." >&2
  [[ -z "$FETCH_ERR" ]] || printf '%s\n' "$FETCH_ERR" >&2
fi

read -r BEHIND AHEAD < <(git rev-list --left-right --count '@{u}...HEAD')
if (( BEHIND > 0 )); then
  echo "Error: '$BRANCH' is behind '$UPSTREAM'. Synchronize it before moving." >&2
  exit 1
fi
if (( AHEAD > 0 )); then
  echo "Pushing ${AHEAD} local commit(s) before moving the branch..."
  git push origin "$BRANCH"
fi

WORKTREE_DIR="$ROOT/.worktrees/${ISSUE_NUM}"
if [[ -e "$WORKTREE_DIR" ]]; then
  echo "Error: $WORKTREE_DIR already exists." >&2
  exit 1
fi

# ── Free the branch, then check it out in its own worktree ───────────────────
# git refuses to check out one branch in two places, so the primary must leave
# the feature branch first. That makes this the only window where a failure can
# strand the primary off the branch with no worktree to show for it — so the
# worktree is created immediately after, and anything that can fail without
# costing the lane (the default-branch fast-forward) is deferred past it.
WORKTREES_PARENT="$(dirname "$WORKTREE_DIR")"
CREATED_PARENT=no
[[ -d "$WORKTREES_PARENT" ]] || CREATED_PARENT=yes
mkdir -p "$WORKTREES_PARENT"
if ! CHECKOUT_ERR="$(git checkout "$DEFAULT_BRANCH" --quiet 2>&1)"; then
  echo "Error: could not check out '${DEFAULT_BRANCH}' — nothing was moved." >&2
  printf '%s\n' "$CHECKOUT_ERR" >&2
  if [[ "$CREATED_PARENT" == yes ]]; then
    rmdir "$WORKTREES_PARENT" 2>/dev/null || true
  fi
  exit 1
fi

# The primary checkout is now on the default branch, whose .gitignore is the one
# that protects it. Repeat the ignore check here, before the worktree exists.
if ! git check-ignore -q ".worktrees/${ISSUE_NUM}"; then
  echo "Error: '.worktrees/' is not ignored on the default branch '${DEFAULT_BRANCH}'." >&2
  echo "A worktree nested there would be committed as an embedded git repository." >&2
  echo "Returning the primary checkout to '${BRANCH}' — nothing was moved." >&2
  git checkout "$BRANCH" --quiet || \
    echo "Warning: could not return to '${BRANCH}'; run 'git checkout ${BRANCH}' yourself." >&2
  # rmdir only: it removes an empty directory that this script made, nothing else.
  if [[ "$CREATED_PARENT" == yes ]]; then
    rmdir "$WORKTREES_PARENT" 2>/dev/null || true
  fi
  print_ignore_remedy
  exit 1
fi

if ! git worktree add "$WORKTREE_DIR" "$BRANCH"; then
  echo "Error: could not create the worktree at ${WORKTREE_DIR}." >&2
  echo "Returning the primary checkout to '${BRANCH}' — nothing was moved." >&2
  git checkout "$BRANCH" --quiet || \
    echo "Warning: could not return to '${BRANCH}'; run 'git checkout ${BRANCH}' yourself." >&2
  exit 1
fi

# Non-critical: the lane is already parked. A stale default branch is a one-command
# fix, so a failure here must not read as "the move failed".
if ! git pull --ff-only origin "$DEFAULT_BRANCH" --quiet; then
  echo "Warning: worktree created, but ${DEFAULT_BRANCH} could not be fast-forwarded." >&2
  echo "Run 'git pull --ff-only origin ${DEFAULT_BRANCH}' when convenient." >&2
fi

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
echo "Worktree: $WORKTREE_DIR"
echo "Branch:   $BRANCH (issue #${ISSUE_NUM})"
echo "Primary checkout is back on ${DEFAULT_BRANCH}."
echo ""
echo "Next: prepare the worktree as your project requires (install dependencies,"
echo "configure ports, etc.), then open a new agent session there and continue"
echo "the pipeline."
