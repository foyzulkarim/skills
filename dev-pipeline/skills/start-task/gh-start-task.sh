#!/usr/bin/env bash
# gh-start-task — zero-confirmation bootstrap: GitHub issue → feature branch + context file
# Usage:
#   gh-start-task <issue-number>
#   gh-start-task <issue-number> <branch-type>
#   gh-start-task <issue-number> <branch-type> <slug>
#   gh-start-task <issue-number> --context-only
#
# --context-only writes specs/context/<issue-number>.md on the current branch and
# stops: no clean-tree check, no checkout, no commit, no push.
#
# Examples:
#   gh-start-task 42
#   gh-start-task 42 feat
#   gh-start-task 42 fix payment-null-pointer
#   gh-start-task 42 --context-only

set -euo pipefail

CONTEXT_ONLY=false
ARGS=()
for arg in "$@"; do
  if [[ "$arg" == "--context-only" ]]; then
    CONTEXT_ONLY=true
  else
    ARGS+=("$arg")
  fi
done
set -- ${ARGS[@]+"${ARGS[@]}"}

ISSUE_NUM="${1:?Usage: gh-start-task <issue-number> [type] [slug] | <issue-number> --context-only}"
TYPE="${2:-feat}"
SLUG="${3:-}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/start-task-lib.sh"

# ── Validate the arguments: they go into a file path and a branch name ────────
if [[ ! "$ISSUE_NUM" =~ ^[0-9]+$ ]]; then
  echo "Error: invalid issue number '${ISSUE_NUM}' (digits only)." >&2
  exit 1
fi
validate_type "$TYPE"

# Paths below (specs/context/…) are relative to the repository root.
cd "$(git rev-parse --show-toplevel)"

# ── Validate gh is available ──────────────────────────────────────────────────
if ! command -v gh &>/dev/null; then
  echo "Error: gh CLI is not installed." >&2
  echo "Install it via: brew install gh" >&2
  exit 1
fi

# ── Fetch issue ───────────────────────────────────────────────────────────────
echo "Fetching GitHub issue #${ISSUE_NUM}..."
ISSUE_JSON=$(gh issue view "${ISSUE_NUM}" --json title,body,labels,state --jq '{title,body,labels:[.labels[].name],state}')

TITLE=$(echo "$ISSUE_JSON" | jq -r '.title')
BODY=$(echo "$ISSUE_JSON" | jq -r '.body')
LABELS=$(echo "$ISSUE_JSON" | jq -r '.labels | join(",")')
STATE=$(echo "$ISSUE_JSON" | jq -r '.state')

if [[ "$TITLE" == "null" ]] || [[ -z "$TITLE" ]]; then
  echo "Error: Issue #${ISSUE_NUM} not found or inaccessible." >&2
  echo "Check that you're authenticated: gh auth status" >&2
  exit 1
fi

echo "  Title: $TITLE"
echo "  Labels: ${LABELS:-none}"
echo "  State: $STATE"

# ── Derive type from labels if not provided ───────────────────────────────────
# Each label is compared as a whole word (no substring: 'wontfix' is not 'fix'),
# in the order of the TYPE table in SKILL.md; no match → feat.
if [[ -z "${2:-}" ]]; then
  LABEL_LINES="$(echo "$ISSUE_JSON" | jq -r '.labels[]')"
  has_label() { grep -qiE "^($1)\$" <<< "$LABEL_LINES"; }
  if has_label 'bug|fix|hotfix'; then
    TYPE="fix"
  elif has_label 'enhancement|feature'; then
    TYPE="feat"
  elif has_label 'refactor'; then
    TYPE="refactor"
  elif has_label 'docs|documentation'; then
    TYPE="docs"
  elif has_label 'test|tests'; then
    TYPE="test"
  elif has_label 'ci|github-actions'; then
    TYPE="ci"
  elif has_label 'chore|deps|dependencies'; then
    TYPE="chore"
  else
    TYPE="feat"
  fi
fi

# ── Context file ──────────────────────────────────────────────────────────────
CONTEXT_FILE="specs/context/${ISSUE_NUM}.md"

emit_context() {
  # Unquoted heredoc: each value is inserted once, verbatim — `|`, `&`, `\`, `$`
  # and backticks in the title or body are never re-expanded.
  cat << EOF
---
name: ${ISSUE_NUM}
description: $(yaml_title "$TITLE")
type: task
source: github
---

# Task ${ISSUE_NUM}: ${TITLE}

- **Type:** ${TYPE}
- **Source:** GitHub issue #${ISSUE_NUM}
- **State:** ${STATE}
- **Labels:** ${LABELS:-none}
- **Created:** $(date +%Y-%m-%d)

## Description

${BODY:-_No description provided._}

## Notes
${NOTES_MARKER}

<!-- Add your notes, acceptance criteria, and context here -->

EOF
}

write_context() {
  mkdir -p specs/context
  write_context_keeping_notes "$CONTEXT_FILE" emit_context
  echo "Context saved to: $CONTEXT_FILE"
}

if [[ "$CONTEXT_ONLY" == "true" ]]; then
  write_context
  echo "Context-only mode: no branch change, no commit, no push."
  exit 0
fi

# ── Branch name: <type>/<issue>/<slug> ────────────────────────────────────────
if [[ -z "$SLUG" ]]; then
  SLUG="$(derive_slug "$TITLE")"
fi
SLUG="$(sanitize_slug "$SLUG")"
BRANCH_NAME="${TYPE}/${ISSUE_NUM}/${SLUG}"

echo ""
echo "Branch: $BRANCH_NAME"
echo ""

# ── Git operations (shared steps in start-task-lib.sh) ────────────────────────
DEFAULT_BRANCH="$(detect_default_branch)"
checkout_task_branch "$BRANCH_NAME" "$DEFAULT_BRANCH"
write_context
commit_and_push_context "$ISSUE_NUM" "$CONTEXT_FILE" "$BRANCH_NAME"

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
echo "Done! Branch '$BRANCH_NAME' is ready."