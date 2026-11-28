#!/usr/bin/env bash
# Run against disposable repositories and a stub Jira CLI. All Git remotes are local.
set -euo pipefail

skills="$(cd "$(dirname "$0")/../dev-pipeline/skills" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_ALLOW_PROTOCOL=file
export GIT_AUTHOR_NAME=Fixture GIT_AUTHOR_EMAIL=fixture@example.invalid
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME" GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
mkdir "$tmp/bin"
export PATH="$tmp/bin:$PATH"
fail() { echo "FAIL: $*" >&2; exit 1; }
expect_failure() {
  if "$@" > "$tmp/failure.log" 2>&1; then fail "expected failure: $*"; fi
}

git init -q --bare "$tmp/origin.git"
git init -q "$tmp/repo"
cd "$tmp/repo"
git symbolic-ref HEAD refs/heads/trunk
printf '.worktrees/\n.secrets/\n' > .gitignore
printf 'metadata\n' > credential-sample
git add -- .gitignore credential-sample
git commit -qm base
git remote add origin "$tmp/origin.git"
git push -qu origin trunk
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/trunk

# A rename with a sensitive endpoint stays out of both the preview and the commit.
git mv credential-sample neutral
printf 'keep\n' > ordinary
printf 'test message\n' > "$tmp/message"
bash "$skills/commit/commit.sh" "$tmp/message" > "$tmp/commit.log"
[[ "$(git diff-tree --no-commit-id --name-only -r HEAD)" == ordinary ]] || fail 'included a sensitive rename'
[[ -z "$(git diff --cached --name-only)" ]] || fail 'sensitive rename remained staged'
git restore credential-sample
mv neutral "$tmp/neutral"
mkdir .secrets
printf 'private-fixture-text\n' > .secrets/document
ln -s .secrets/document preview-link
for threshold in 0 1000; do
  COMMIT_GATHER_THRESHOLD="$threshold" bash "$skills/commit/gather.sh" > "$tmp/preview"
  grep -Fq 'preview-link [symbolic link]' "$tmp/preview" || fail 'missing symlink metadata'
  if grep -Fq 'private-fixture-text' "$tmp/preview"; then fail 'preview followed a link'; fi
done
mv preview-link "$tmp/preview-link"

# Capped and unlimited searches must both find public matches and omit private content.
mkdir -p "$tmp/search/Credentials" "$tmp/search/public"
printf 'sampleword public data\n' > "$tmp/search/public/document"
printf 'sampleword private data\n' > "$tmp/search/Credentials/document"
for cap in 0 3; do
  SEARCH_DIR="$tmp/search" bash "$skills/plan-architecture/search-codebase.sh" -m "$cap" sampleword > "$tmp/matches"
  grep -q 'public data' "$tmp/matches" || fail 'missing public match'
  if grep -q 'private data' "$tmp/matches"; then fail 'searched a private directory'; fi
done

# The checked-out default branch gains the remote commit that removes the ignore rule.
git push -q origin trunk
git checkout -qb feat/7/sample
git push -qu origin HEAD
git clone -q -b trunk "$tmp/origin.git" "$tmp/update"
printf '.secrets/\n' > "$tmp/update/.gitignore"
git -C "$tmp/update" commit -qam 'remove worktree ignore'
git -C "$tmp/update" push -q origin trunk
expect_failure bash "$skills/move-to-worktree/move-to-worktree.sh"
grep -Fq 'is not ignored on the default branch' "$tmp/failure.log" || fail 'wrong move failure'
[[ "$(git branch --show-current)" == feat/7/sample && ! -e .worktrees/7 ]] || fail 'created an unignored worktree'
printf '.worktrees/\n' >> "$tmp/update/.gitignore"
git -C "$tmp/update" commit -qam 'restore worktree ignore'
git -C "$tmp/update" push -q origin trunk
bash "$skills/move-to-worktree/move-to-worktree.sh" > "$tmp/move.log"
mkdir -p .worktrees/7/.secrets
printf 'keep\n' > .worktrees/7/.secrets/keep
expect_failure bash "$skills/finish-worktree/finish-worktree.sh" 7
grep -Fq 'has ignored files' "$tmp/failure.log" || fail 'wrong teardown failure'
[[ -f .worktrees/7/.secrets/keep ]] || fail 'lost an ignored file'

cat > "$tmp/bin/acli" <<'ACLI'
#!/usr/bin/env bash
set -eu
case "$*" in
  *"--fields *all")
    if [[ "${JIRA_TEST:-}" == missing_description ]]; then echo "Summary: Fixture"; exit 0; fi
    printf '%s\n' "Summary: Team's \"quoted\" title" 'Description: first line' 'continuation line' 'Priority: Normal'
    ;;
  *'--fields description --json')
    if [[ "${JIRA_TEST:-}" == no_description ]]; then printf '%s\n' '{"fields":{"description":null}}'; exit 0; fi
    echo 'fixture: description JSON unavailable' >&2
    exit 1 ;;
  *'--fields comment --json')
    case "${JIRA_TEST:-}" in
      fail_comments|table) echo 'fixture: comment JSON unavailable' >&2; exit 1 ;;
      empty) printf '%s\n' '{"fields":{"comment":{"comments":[],"total":0}}}' ;;
      *) printf '%s\n' '{"fields":{"comment":{"comments":[{"id":"1","author":{"displayName":"User"},"body":{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"prior comment"}]}]}}],"total":1}}}' ;;
    esac ;;
  *'comment list --key'*)
    if [[ "${JIRA_TEST:-}" == table ]]; then
      printf '%s\n' '│ ID │ Author │ Body │' '│ 1 │ User │ fallback comment │' '│   │      │ continuation │'
      exit 0
    fi
    echo 'fixture: cannot list comments' >&2
    exit 1 ;;
  *) exit 2 ;;
esac
ACLI
chmod +x "$tmp/bin/acli"
refresh() { bash "$skills/start-task/jira-start-task.sh" DEMO-7 --context-only; }
file=specs/context/DEMO-7.md
refresh > "$tmp/refresh.log"
grep -Fxq 'first line' "$file" && grep -Fxq 'continuation line' "$file" || fail 'lost multiline description'
grep -Fxq "description: 'Team''s \"quoted\" title'" "$file" || fail 'invalid YAML title'
printf 'manual line\n## Notes\nsecond line\n' >> "$file"
cp "$file" "$tmp/context"
JIRA_TEST=fail_comments expect_failure refresh
grep -Fq 'fixture: cannot list comments' "$tmp/failure.log" || fail 'lost fallback error'
cmp "$tmp/context" "$file"
JIRA_TEST=missing_description expect_failure refresh
grep -Fq 'could not read the description' "$tmp/failure.log" || fail 'wrong missing-description error'
cmp "$tmp/context" "$file"
refresh > "$tmp/refresh.log"
cmp "$tmp/context" "$file"
JIRA_TEST=table refresh > "$tmp/refresh.log"
grep -Fxq 'fallback comment' "$file" && grep -Fxq 'continuation' "$file" || fail 'lost plain-text comment'
JIRA_TEST=empty refresh > "$tmp/refresh.log"
grep -Fxq '_No comments._' "$file" || fail 'missed confirmed empty comments'
JIRA_TEST=no_description refresh > "$tmp/refresh.log"
grep -Fxq '_No description provided._' "$file" || fail 'missed confirmed empty description'
printf 'old body\n## Notes\nfirst legacy note\n## Notes\nlast legacy note\n' > "$file"
refresh > "$tmp/refresh.log"
grep -Fxq 'first legacy note' "$file" && grep -Fxq 'last legacy note' "$file" || fail 'lost legacy notes'
cp "$file" "$tmp/context"
# A generator can fail after writing partial output. No destination bytes may change.
expect_failure bash -c 'set -eu; source "$1"; broken() { echo partial; return 9; }; write_context_keeping_notes "$2" broken' bash "$skills/start-task/start-task-lib.sh" "$file"
cmp "$tmp/context" "$file"
[[ -z "$(find specs/context -name '.start-task.*' -print)" ]] || fail 'temporary files remain'
# Wiki publication can survive as an ancestor even when its content is replaced.
mkdir -p "$tmp/wiki"
git -C "$tmp/wiki" init -q
printf 'approved text\n' > "$tmp/wiki/page.md"
expected=$(git -C "$tmp/wiki" hash-object --path=page.md -- page.md)
git -C "$tmp/wiki" add -- page.md
git -C "$tmp/wiki" commit -qm publish
published=$(git -C "$tmp/wiki" rev-parse HEAD)
[[ "$(git -C "$tmp/wiki" rev-parse --verify HEAD:page.md)" == "$expected" ]] || fail 'wrong published blob'
printf 'later edit\n' > "$tmp/wiki/page.md"
git -C "$tmp/wiki" commit -qam replace
git -C "$tmp/wiki" merge-base --is-ancestor "$published" HEAD
[[ "$(git -C "$tmp/wiki" rev-parse --verify HEAD:page.md)" != "$expected" ]] || fail 'missed remote replacement'

# The documented cleanup command commits only the approved tracked deletion.
printf 'keep staged\n' > "$tmp/wiki/unrelated"
git -C "$tmp/wiki" add -- unrelated
git -C "$tmp/wiki" --literal-pathspecs rm -q -- page.md
git -C "$tmp/wiki" --literal-pathspecs commit -q --only -m cleanup -- page.md
[[ "$(git -C "$tmp/wiki" diff-tree --no-commit-id --name-only -r HEAD)" == page.md ]] || fail 'unrelated cleanup commit'
[[ "$(git -C "$tmp/wiki" diff --cached --name-only)" == unrelated ]] || fail 'changed another staged path'
echo 'PASS: Git guards, search exclusions, tracker refresh, and archive Git contracts'
