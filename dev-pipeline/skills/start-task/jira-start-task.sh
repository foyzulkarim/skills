#!/usr/bin/env bash
# jira-start-task — zero-confirmation bootstrap: Jira issue → feature branch + context file
# Usage:
#   jira-start-task <ISSUE-KEY>
#   jira-start-task <ISSUE-KEY> <branch-type>
#   jira-start-task <ISSUE-KEY> <branch-type> <slug>
#   jira-start-task <ISSUE-KEY> --context-only
#
# --context-only writes specs/context/<KEY>.md on the current branch and stops:
# no clean-tree check, no checkout, no commit, no push.
#
# Examples:
#   jira-start-task PROJ-123
#   jira-start-task PROJ-123 feat
#   jira-start-task PROJ-123 fix payment-null-pointer
#   jira-start-task PROJ-123 --context-only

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

KEY="${1:?Usage: jira-start-task <ISSUE-KEY> [type] [slug] | <ISSUE-KEY> --context-only}"
TYPE="${2:-feat}"
SLUG="${3:-}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/start-task-lib.sh"

# ── Validate the arguments: they go into a file path and a branch name ────────
# The key stays as Jira writes it (PROJ-42), in the file name and the branch.
if [[ ! "$KEY" =~ ^[A-Z][A-Z0-9_]*-[0-9]+$ ]]; then
  echo "Error: invalid Jira key '${KEY}' (expected the form PROJ-42)." >&2
  exit 1
fi
validate_type "$TYPE"

# Paths below (specs/context/…) are relative to the repository root.
cd "$(git rev-parse --show-toplevel)"

# ── Validate acli is available ────────────────────────────────────────────────
if ! command -v acli &>/dev/null; then
  echo "Error: acli is not installed." >&2
  echo "Install it via: brew install acli" >&2
  exit 1
fi

# ── Fetch issue ───────────────────────────────────────────────────────────────
echo "Fetching Jira issue ${KEY}..."
ISSUE_RAW=$(acli jira workitem view "$KEY" --fields '*all' 2>&1) || {
  echo "Error fetching issue ${KEY}:" >&2
  echo "$ISSUE_RAW" >&2
  exit 1
}

_jira_field() {
  awk -v prefix="$1:" 'index($0, prefix) == 1 { sub(/^[^:]*:[[:space:]]*/, ""); print; exit }' <<< "$ISSUE_RAW"
}

SUMMARY=$(_jira_field "Summary")
ISSUE_TYPE=$(_jira_field "Type")
STATUS=$(_jira_field "Status")
ASSIGNEE=$(_jira_field "Assignee")
REPORTER=$(_jira_field "Reporter")
PRIORITY=$(_jira_field "Priority")
LABELS=$(_jira_field "Labels")
URL=$(_jira_field "Url")

read_adf() {
  local field="$1" json
  shift
  json=$(acli jira workitem view "$KEY" --fields "$field" --json) || return 1
  python3 "$SCRIPT_DIR/adf-to-md.py" "$@" <<< "$json"
}

# Prefer the ADF JSON: the plain-text view drops list and table markup.
# Fall back to the plain text when python3, the JSON fetch, or the conversion fails.
if ! DESCRIPTION=$(read_adf description); then
  echo "Warning: using the plain-text description for ${KEY}." >&2
  if ! DESCRIPTION=$(awk '
    /^Description:/ && !found {
      found = 1
      sub(/^Description:[[:space:]]*/, "")
      if (length) print
      next
    }
    found && /^(Key|Summary|Type|Status|Assignee|Reporter|Priority|Labels|Url|URL|Created|Updated|Resolution|Comments):/ { exit }
    found { print }
    END { if (!found) exit 1 }
  ' <<< "$ISSUE_RAW"); then
    echo "Error: could not read the description for ${KEY}." >&2
    exit 1
  fi
fi

if [[ -z "$SUMMARY" ]]; then
  echo "Error: Issue ${KEY} not found or inaccessible." >&2
  echo "Check that acli is authenticated: acli jira workitem view ${KEY}" >&2
  exit 1
fi

# ── Fetch comments ────────────────────────────────────────────────────────────
# Prefer the ADF JSON: the plain-text comment list drops links, mentions, lists and tables.
# Fall back to the plain-text list when the JSON fetch or conversion fails.
if ! COMMENTS=$(read_adf comment --comments); then
  echo "Warning: using the plain-text comment list for ${KEY}." >&2
  COMMENTS_RAW=$(acli jira workitem comment list --key "$KEY") || {
    echo "Error: could not retrieve comments for ${KEY}." >&2
    exit 1
  }
  # Strip ANSI color sequences before recognizing or reading the table.
  COMMENTS_RAW=$(sed $'s/\033\\[[0-9;]*m//g' <<< "$COMMENTS_RAW")
  if grep -qiE '^[[:space:]]*no comments([[:space:]]+found)?[.!]?[[:space:]]*$' <<< "$COMMENTS_RAW"; then
    COMMENTS=""
  elif grep -q '│[[:space:]]*ID[[:space:]]*│' <<< "$COMMENTS_RAW"; then
    COMMENTS=$(awk -F '│' '
      /^│/ && NF >= 4 {
        id = $2; gsub(/^[ \t]+|[ \t]+$/, "", id)
        author = $3; gsub(/^[ \t]+|[ \t]+$/, "", author)
        body = $4; gsub(/^[ \t]+|[ \t]+$/, "", body)
        if (id == "ID") next
        if (id ~ /^[0-9]+$/) {
          if (current_id != "" && current_body != "") {
            print "### " current_author " (ID: " current_id ")"
            print ""
            print current_body
            print ""
          }
          current_id = id
          current_author = author
          current_body = body
        } else if (id == "" && current_id != "") {
          if (body != "") current_body = current_body "\n" body
        }
      }
      END {
        if (current_id != "" && current_body != "") {
          print "### " current_author " (ID: " current_id ")"
          print ""
          print current_body
          print ""
        }
      }
    ' <<< "$COMMENTS_RAW")
  else
    echo "Error: unrecognized Jira comment list for ${KEY}." >&2
    exit 1
  fi
fi

echo "  Summary: $SUMMARY"
echo "  Type: ${ISSUE_TYPE:-none}"
echo "  Status: ${STATUS:-none}"

# ── Context file ──────────────────────────────────────────────────────────────
CONTEXT_FILE="specs/context/${KEY}.md"

emit_context() {
  cat << EOF
---
name: ${KEY}
description: $(yaml_title "$SUMMARY")
type: task
source: jira
---

# Task ${KEY}: ${SUMMARY}

- **Type:** ${ISSUE_TYPE:-unknown}
- **Source:** Jira ${KEY}
- **Status:** ${STATUS:-unknown}
- **Assignee:** ${ASSIGNEE:-unassigned}
- **Reporter:** ${REPORTER:-unknown}
- **Priority:** ${PRIORITY:-unknown}
- **Labels:** ${LABELS:-none}
- **Created:** $(date +%Y-%m-%d)
- **URL:** ${URL:-}

## Description

${DESCRIPTION:-_No description provided._}

## Comments

${COMMENTS:-_No comments._}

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

# ── Derive type from issue type if not provided ───────────────────────────────
if [[ -z "${2:-}" ]]; then
  ISSUE_TYPE_LOWER=$(echo "$ISSUE_TYPE" | tr '[:upper:]' '[:lower:]')
  case "$ISSUE_TYPE_LOWER" in
    bug)                             TYPE="fix"      ;;
    refactor|improvement)            TYPE="refactor" ;;
    documentation|doc)               TYPE="docs"     ;;
    test|tests)                      TYPE="test"     ;;
    "technical debt"|chore|task)     TYPE="chore"    ;;
    *)                               TYPE="feat"     ;;
  esac
fi

# ── Branch name: <type>/<key>/<slug> ──────────────────────────────────────────
if [[ -z "$SLUG" ]]; then
  SLUG="$(derive_slug "$SUMMARY")"
fi
SLUG="$(sanitize_slug "$SLUG")"
BRANCH_NAME="${TYPE}/${KEY}/${SLUG}"

echo ""
echo "Branch: $BRANCH_NAME"
echo ""

# ── Git operations (shared steps in start-task-lib.sh) ────────────────────────
DEFAULT_BRANCH="$(detect_default_branch)"
checkout_task_branch "$BRANCH_NAME" "$DEFAULT_BRANCH"
write_context
commit_and_push_context "$KEY" "$CONTEXT_FILE" "$BRANCH_NAME"

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
echo "Done! Branch '$BRANCH_NAME' is ready."
