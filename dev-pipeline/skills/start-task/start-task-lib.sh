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

# Print a YAML single-quoted scalar for a tracker title.
yaml_title() {
  printf "'%s'" "$(sed "s/'/''/g" <<< "$1")"
}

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

# The marker separates tracker data from developer-owned text on every refresh.
NOTES_MARKER='<!-- dev-pipeline:start-task:notes -->'

write_context_keeping_notes() (
  local file="$1" generator="$2" new old_line new_line
  if [[ -L "$file" || ( -e "$file" && ! -f "$file" ) ]]; then
    echo "Error: context destination must be a regular file: $file" >&2
    exit 1
  fi
  context_temp="$(mktemp -d "$(dirname "$file")/.start-task.XXXXXX")"
  trap 'rm -rf -- "$context_temp"' EXIT
  trap 'exit 1' HUP INT TERM
  new="$context_temp/new"
  "$generator" > "$new" || exit 1
  # Blank means missing; multiple matching lines mean a marker collision.
  marker_lines() { awk -v marker="$NOTES_MARKER" '$0 == marker { print NR }' "$1"; }
  new_line="$(marker_lines "$new")"
  if [[ ! "$new_line" =~ ^[0-9]+$ ]]; then
    echo "Error: expected one notes marker in generated context for $file." >&2
    exit 1
  fi
  if [[ -f "$file" ]]; then
    cp -p "$file" "$context_temp/original"
    old_line="$(marker_lines "$context_temp/original")"
    if [[ -z "$old_line" ]]; then
      # Legacy files have no marker. Start at the earliest possible heading to
      # retain every developer note when the same heading occurs more than once.
      old_line="$(awk '/^## Notes[[:space:]]*$/ { print NR; exit }' "$context_temp/original")"
    elif [[ ! "$old_line" =~ ^[0-9]+$ ]]; then
      echo "Error: multiple notes markers in $file. Keep one at the start of your notes." >&2
      exit 1
    fi
    cp -p "$context_temp/original" "$context_temp/merged"
    head -n "$new_line" "$new" > "$context_temp/merged"
    if [[ -n "$old_line" ]]; then
      tail -n +"$((old_line + 1))" "$context_temp/original" >> "$context_temp/merged"
    else
      cat "$context_temp/original" >> "$context_temp/merged"
      echo "Kept the entire previous context under Notes in $file." >&2
    fi
    if ! cmp -s "$context_temp/original" "$file"; then
      echo "Error: $file changed during refresh. Run the refresh again." >&2
      exit 1
    fi
    new="$context_temp/merged"
  fi
  mv -f "$new" "$file"
)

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
