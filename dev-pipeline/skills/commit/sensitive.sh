# sensitive.sh — the one sensitive-path rule for commit.sh and gather.sh.
# Sourced, not executed. commit.sh drops each matching path from the commit;
# gather.sh lists the same paths and never prints their content.

# Case-insensitive extended regex, matched against a repo-root-relative path.
SENSITIVE_PATTERN='(^|/)\.env|secret|credential|token|api-key|private-key|secret-key|gpg-key|ssh-key|access-key|password'

# is_sensitive <path> — exit 0 when the path matches SENSITIVE_PATTERN.
# A here-string, not a pipe: no SIGPIPE can turn a match into a miss under pipefail.
is_sensitive() {
  grep -qiE "$SENSITIVE_PATTERN" <<< "$1"
}

# Read git diff --name-status -z and emit the sensitive paths, NUL-separated.
# A rename is excluded as a unit when either endpoint is sensitive.
sensitive_diff_paths() {
  local status old new
  while IFS= read -r -d '' status && IFS= read -r -d '' old; do
    case "$status" in
      R*|C*)
        IFS= read -r -d '' new || return 1
        if is_sensitive "$old" || is_sensitive "$new"; then
          printf '%s\0' "$old" "$new"
        fi
        ;;
      *)
        if is_sensitive "$old"; then printf '%s\0' "$old"; fi
        ;;
    esac
  done
}
