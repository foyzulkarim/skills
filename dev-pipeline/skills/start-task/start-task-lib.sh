#!/usr/bin/env bash
# start-task-lib — the git and slug steps shared by every <platform>-start-task.sh.
#
# Source it; do not run it:
#   SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
#   source "$SCRIPT_DIR/start-task-lib.sh"
#
# Each function reads only its arguments and either prints one value or
# performs the named git step (exiting 1 with a message on failure, like the
# inline code it replaces). The platform scripts keep what differs per
# tracker: fetching the issue, mapping its type, and the context-file template.

# derive_slug <text> — lowercase, keep [a-z0-9-], words joined by '-', max 60 chars.
derive_slug() {
  echo "$1" \
    | tr '[:upper:]' '[:lower:]' \
    | sed 's/[^-a-z0-9 ]/ /g' \
    | tr -s ' ' \
    | tr ' ' '-' \
    | sed 's/^-//; s/-$//' \
    | cut -c1-60
}

# sanitize_slug <slug> — only [a-z0-9-], no leading or trailing dash.
sanitize_slug() {
  echo "$1" | sed 's/[^a-z0-9-]/-/g' | sed 's/-\+/-/g' | sed 's/^-//; s/-$//'
}

# detect_default_branch — the default branch of origin: the local origin/HEAD
# first (no network), then `git remote show origin`. The value must name an
# existing refs/remotes/origin/<branch>; "(unknown)" or no value stops the script.
# No hard-coded 'main': on a 'master' repo it would sync the wrong branch.
# The same function is in move-to-worktree.sh and finish-worktree.sh (a skill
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

# write_context_keeping_notes <file> <generator> — write the context file from
# <generator> (a function that prints the new file on stdout) and keep the
# developer's notes when <file> already exists.
#
# The notes are everything below the LAST "## Notes" line of the existing file
# (the template ends with that section, so a "## Notes" line inside an issue
# body is never the one that counts). The new file keeps its own text up to and
# including its last "## Notes" line; the old notes replace the placeholder
# below it. A rerun with no edits gives a byte-identical file.
#
# An existing file with no "## Notes" line is kept whole, under the new Notes
# heading, so a hand-written file is never lost. The message goes to stderr.
# With no existing file this is the same as writing the generator output.
write_context_keeping_notes() {
  local file="$1" generator="$2" new merged old_line new_line
  new="$(mktemp "${TMPDIR:-/tmp}/start-task-ctx.XXXXXX")"
  merged="$(mktemp "${TMPDIR:-/tmp}/start-task-ctx.XXXXXX")"
  "$generator" > "$new"

  if [[ ! -f "$file" ]]; then
    cat "$new" > "$file"
    rm -f "$new" "$merged"
    return 0
  fi

  new_line="$(grep -n '^## Notes[[:space:]]*$' "$new" | tail -n1 | cut -d: -f1 || true)"
  old_line="$(grep -n '^## Notes[[:space:]]*$' "$file" | tail -n1 | cut -d: -f1 || true)"

  if [[ -z "$new_line" ]]; then
    # The template has no Notes section: nothing to merge into.
    echo "Error: the new context text has no '## Notes' heading; the existing $file is not changed." >&2
    rm -f "$new" "$merged"
    exit 1
  fi

  head -n "$new_line" "$new" > "$merged"
  if [[ -n "$old_line" ]]; then
    tail -n +"$((old_line + 1))" "$file" >> "$merged"
    echo "Kept the notes below '## Notes' in the existing $file." >&2
  else
    {
      echo ""
      echo "<!-- Previous content of this file, kept because it had no '## Notes' heading -->"
      cat "$file"
    } >> "$merged"
    echo "The existing $file has no '## Notes' heading: its full content is kept under '## Notes'." >&2
  fi

  cat "$merged" > "$file"
  rm -f "$new" "$merged"
}

# validate_type <type> — a branch type is lower-case letters, digits and '-',
# starting with a letter (the same form the worktree scripts read). Exits 1 otherwise.
validate_type() {
  if [[ ! "$1" =~ ^[a-z][a-z0-9-]*$ ]]; then
    echo "Error: invalid type '$1' (lower-case letters, digits and '-', starting with a letter)." >&2
    exit 1
  fi
}

# return_to_branch <branch> — after a failed step, check out the branch the run
# started on, and say where the developer is now.
return_to_branch() {
  local start="$1"
  if [[ -n "$start" && "$(git branch --show-current)" != "$start" ]]; then
    if git checkout "$start" --quiet; then
      echo "Returned to '${start}'." >&2
    else
      echo "Warning: could not return to '${start}'; you are on '$(git branch --show-current)'." >&2
    fi
  fi
}

# checkout_task_branch <branch> <default-branch> — refuse a dirty tree, sync
# the default branch, then create <branch> or switch to it when it exists.
# Each failed git step prints the script's line, then git's own text. After a
# failure past the checkout of <default-branch>, the start branch is checked out again.
checkout_task_branch() {
  local branch="$1" default="$2" start err ahead

  # Tracked changes only (untracked files do not block the run).
  if ! git diff --quiet || ! git diff --cached --quiet; then
    echo "Error: You have uncommitted changes. Commit your changes first." >&2
    git status --short --untracked-files=no >&2
    exit 1
  fi
  start="$(git branch --show-current)"

  echo "Syncing with ${default}..."
  if ! err="$(git fetch origin "${default}" --quiet 2>&1)"; then
    echo "Warning: could not fetch '${default}' from origin; the last fetched state is used." >&2
    [[ -z "$err" ]] || printf '%s\n' "$err" >&2
  fi

  # Commits on the local default branch that origin does not have: a pull would
  # merge or rebase them, and the new branch would push them. Stop before the checkout.
  if git show-ref --verify --quiet "refs/heads/${default}"; then
    ahead="$(git rev-list --count "refs/remotes/origin/${default}..refs/heads/${default}")"
    if [[ "$ahead" != "0" ]]; then
      echo "Error: local '${default}' has ${ahead} commit(s) that origin/${default} does not have." >&2
      echo "Push them, or move them to another branch, then re-run. Nothing was changed." >&2
      exit 1
    fi
  fi

  if ! err="$(git checkout "${default}" --quiet 2>&1)"; then
    echo "Error: Failed to checkout '${default}'." >&2
    printf '%s\n' "$err" >&2
    exit 1
  fi
  if ! err="$(git pull --ff-only origin "${default}" --quiet 2>&1)"; then
    echo "Error: Failed to pull '${default}'." >&2
    printf '%s\n' "$err" >&2
    return_to_branch "$start"
    exit 1
  fi

  if git rev-parse --verify "$branch" &>/dev/null; then
    echo "Branch '$branch' already exists locally — switching to it."
    if ! err="$(git checkout "$branch" 2>&1)"; then
      echo "Error: Failed to switch to existing branch '$branch'." >&2
      printf '%s\n' "$err" >&2
      return_to_branch "$start"
      exit 1
    fi
  else
    if ! err="$(git checkout -b "$branch" 2>&1)"; then
      echo "Error: Failed to create branch '$branch'." >&2
      printf '%s\n' "$err" >&2
      return_to_branch "$start"
      exit 1
    fi
    echo "Created branch: $branch"
  fi
}

# commit_and_push_context <id> <context-file> <branch> — commit only the
# context file the caller just generated (never the developer's other
# changes), then push the branch.
commit_and_push_context() {
  local id="$1" file="$2" branch="$3"

  if [[ -n "$(git status --porcelain -- "$file")" ]]; then
    git add -- "$file"
    git commit --quiet -m "chore(${id}): add task context

Refs: ${id}" -- "$file" || {
      echo "Error: Failed to commit context file." >&2
      exit 1
    }
    echo "Committed context file on ${branch}."
  fi

  echo "Pushing to origin..."
  local err
  if ! err="$(git push -u origin "$branch" 2>&1)"; then
    echo "Error: Failed to push branch '${branch}'." >&2
    printf '%s\n' "$err" >&2
    echo "The branch '${branch}' and its commits exist locally; nothing was pushed." >&2
    exit 1
  fi
}
