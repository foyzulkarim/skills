#!/usr/bin/env bash
# Tests for save-report.sh. Each test runs in a disposable folder, with no network.
set -euo pipefail

script="$(cd "$(dirname "$0")/../dev-pipeline/skills/review" && pwd)/save-report.sh"
tmp="$(mktemp -d)"
trap 'cd / && find "$tmp" -depth -delete' EXIT

passed=0
failed=0
ok() { passed=$((passed + 1)); echo "PASS: $1"; }
bad() { failed=$((failed + 1)); echo "FAIL: $1" >&2; }
equal() { # $1 = test name, $2 = expected, $3 = actual
  if [ "$2" = "$3" ]; then ok "$1"; else bad "$1: expected '$2', got '$3'"; fi
}
is_file() { if [ -f "$1" ]; then echo yes; else echo no; fi; }

T=2026-11-06-0942
R=specs/reviews
BODY='# Review Report
body with $HOME and `x`'

# Make a new git repository, and go into it.
repo() {
  mkdir -p "$tmp/$1"
  cd "$tmp/$1"
  git init -q .
}
# Run the script with a body. Sets out and code.
save() {
  code=0
  out=$(printf '%s\n' "$BODY" | bash "$script" "$@" 2> "$tmp/err") || code=$?
}
count_files() { find . -name 'CODE-REVIEW-*' | wc -l | tr -d ' '; }

# ---- The name of each mode
repo names
save --mode pipeline --name 42-add-user-auth --timestamp $T
equal "pipeline name" "$R/CODE-REVIEW-PIPELINE-42-add-user-auth-$T.md" "$out"
equal "exit code of a save" 0 "$code"
equal "the folder is created, and the printed path is the file on disk" yes "$(is_file "$out")"
equal "the body is written unchanged" "$BODY" "$(cat "$out")"
save --mode pr --name 123 --timestamp $T
equal "pr name" "$R/CODE-REVIEW-PR-123-$T.md" "$out"
save --mode branch --name feature-x --timestamp $T
equal "branch name" "$R/CODE-REVIEW-BRANCH-feature-x-$T.md" "$out"
save --mode staged --timestamp $T
equal "staged name" "$R/CODE-REVIEW-STAGED-$T.md" "$out"
save --mode diff --name changes.diff --timestamp $T
equal "diff name" "$R/CODE-REVIEW-DIFF-changes.diff-$T.md" "$out"

# ---- An unsafe name
save --mode branch --name 'feat/42/a b:c' --timestamp $T
equal "unsafe characters become -" "$R/CODE-REVIEW-BRANCH-feat-42-a-b-c-$T.md" "$out"
save --mode diff --name '../../up' --timestamp $T
equal "a name cannot leave the folder" "$R/CODE-REVIEW-DIFF-..-..-up-$T.md" "$out"

# ---- The same name again
repo twice
save --mode pr --name 7 --timestamp $T
first=$out
echo "the first report" > "$first"
save --mode pr --name 7 --timestamp $T
equal "the second file gets -2" "$R/CODE-REVIEW-PR-7-$T-2.md" "$out"
save --mode pr --name 7 --timestamp $T
equal "the third file gets -3" "$R/CODE-REVIEW-PR-7-$T-3.md" "$out"
equal "the first file is not changed" "the first report" "$(cat "$first")"
equal "three calls give three files" 3 "$(count_files)"

# ---- An empty body
repo empty
code=0
bash "$script" --mode staged --timestamp $T < /dev/null > /dev/null 2> "$tmp/err" || code=$?
equal "an empty body exits 1" 1 "$code"
if [ -s "$tmp/err" ]; then ok "an empty body gives a message"; else bad "an empty body gives a message"; fi
code=0
printf ' \n\t\n' | bash "$script" --mode staged --timestamp $T > /dev/null 2>&1 || code=$?
equal "a blank body exits 1" 1 "$code"
equal "an empty body writes no file" 0 "$(count_files)"

# ---- Wrong usage
repo usage
for mode in pipeline pr branch diff; do
  save --mode $mode --timestamp $T
  equal "$mode with no --name exits 2" 2 "$code"
done
save --mode staged --name x --timestamp $T
equal "staged with --name exits 2" 2 "$code"
save --mode other --name x
equal "an unknown mode exits 2" 2 "$code"
save --name x
equal "no mode exits 2" 2 "$code"
save --mode pr --name 7 --timestamp 2026-11-06
equal "a bad timestamp exits 2" 2 "$code"
save --mode pr --name
equal "an option with no value exits 2" 2 "$code"
save --mode pr --name 7 --other
equal "an unknown option exits 2" 2 "$code"
equal "wrong usage writes no file" 0 "$(count_files)"

# ---- The default timestamp
repo default
save --mode pr --name 7
if [[ "$out" =~ ^$R/CODE-REVIEW-PR-7-[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{4}\.md$ ]]; then
  ok "the default timestamp has the pattern"
else
  bad "the default timestamp has the pattern: $out"
fi

# ---- The folder
mkdir -p sub
cd sub
save --mode pr --name 8 --timestamp $T
equal "from a subfolder, the path is relative to the root" "$R/CODE-REVIEW-PR-8-$T.md" "$out"
equal "from a subfolder, the file is below the root" yes "$(is_file "../$out")"
save --mode pr --name 8 --timestamp $T --dir "$tmp/own folder/"
equal "--dir gives <dir>/<name>" "$tmp/own folder/CODE-REVIEW-PR-8-$T.md" "$out"
equal "--dir creates the folder" yes "$(is_file "$out")"

mkdir -p "$tmp/no-repo"
cd "$tmp/no-repo"
export GIT_CEILING_DIRECTORIES="$tmp"
save --mode pr --name 9 --timestamp $T
equal "with no repository, the file is below the current folder" yes "$(is_file "$tmp/no-repo/$R/CODE-REVIEW-PR-9-$T.md")"

echo "save-report: $passed passed, $failed failed"
[ "$failed" = 0 ]
