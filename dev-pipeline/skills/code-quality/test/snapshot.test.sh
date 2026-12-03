#!/usr/bin/env bash
# Regression test for snapshot.sh. It uses a disposable folder with no git.
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
SNAP="$SKILL_DIR/snapshot.sh"
WORK="$(mktemp -d)"
RUNS=()
cleanup() {
  rm -rf -- "$WORK"
  local r
  for r in "${RUNS[@]+"${RUNS[@]}"}"; do rm -rf -- "$r"; done
}
trap cleanup EXIT

PASS=0
fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { PASS=$((PASS + 1)); echo "ok   $*"; }
content_is() { [ "$(cat "$1")" = "$2" ] || fail "$1: expected '$2', got '$(cat "$1")'"; }

new_project() {
  PROJ="$(mktemp -d "$WORK/proj.XXXXXX")"
  cd "$PROJ"
  RUN="$(bash "$SNAP" init)"
  RUNS+=("$RUN")
}

# 1. Two files with the same base name keep separate copies.
new_project
mkdir -p api services
echo "api original" > api/index.ts
echo "services original" > services/index.ts
bash "$SNAP" save "$RUN" 1-remove api/index.ts services/index.ts > /dev/null
echo "api edited" > api/index.ts
echo "services edited" > services/index.ts
bash "$SNAP" restore "$RUN" 1-remove > /dev/null
content_is api/index.ts "api original"
content_is services/index.ts "services original"
ok "same base name in two folders"

# 2. A path that does not exist at save time is deleted by restore.
new_project
bash "$SNAP" save "$RUN" 0-pin src/new.test.ts > /dev/null
mkdir -p src && echo "pin" > src/new.test.ts
bash "$SNAP" restore "$RUN" 0-pin > /dev/null
[ ! -e src/new.test.ts ] || fail "new file was not deleted"
ok "new file deleted on restore"

# 3. A second save in the same group keeps the first copy.
new_project
echo "v1" > a.ts
bash "$SNAP" save "$RUN" 2-name a.ts > /dev/null
echo "v2" > a.ts
out="$(bash "$SNAP" save "$RUN" 2-name a.ts)"
case "$out" in kept*) ;; *) fail "expected 'kept', got '$out'" ;; esac
echo "v3" > a.ts
bash "$SNAP" restore "$RUN" 2-name > /dev/null
content_is a.ts "v1"
ok "second save keeps the first copy"

# 4. Restoring a later group returns to the state after the earlier group.
new_project
echo "original" > b.ts
bash "$SNAP" save "$RUN" 1-remove b.ts > /dev/null
echo "after group 1" > b.ts
bash "$SNAP" save "$RUN" 3-simplify b.ts > /dev/null
echo "after group 3" > b.ts
bash "$SNAP" restore "$RUN" 3-simplify > /dev/null
content_is b.ts "after group 1"
ok "groups restore in layers"

# 5. A file that the group deleted comes back.
new_project
mkdir -p lib
echo "dead code" > lib/old.ts
bash "$SNAP" save "$RUN" 1-remove lib/old.ts > /dev/null
rm lib/old.ts && rmdir lib
bash "$SNAP" restore "$RUN" 1-remove > /dev/null
content_is lib/old.ts "dead code"
ok "deleted file restored"

# 6. Absolute paths inside the root and names with spaces work.
new_project
mkdir -p "my dir"
echo "spaced" > "my dir/a file.ts"
bash "$SNAP" save "$RUN" 4-restructure "$PROJ/my dir/a file.ts" > /dev/null
echo "changed" > "my dir/a file.ts"
bash "$SNAP" restore "$RUN" 4-restructure > /dev/null
content_is "my dir/a file.ts" "spaced"
ok "absolute path and spaces"

# 7. Unsafe input is refused, and nothing is saved from a refused call.
new_project
echo "x" > c.ts
mkdir -p d
for bad in "../outside.ts" "/etc/hosts" "d" "a/../c.ts"; do
  if bash "$SNAP" save "$RUN" 1-remove c.ts "$bad" 2> /dev/null; then
    fail "save accepted '$bad'"
  fi
done
[ ! -f "$RUN/1-remove/saved" ] || fail "a refused save recorded a path"
if bash "$SNAP" save "$RUN" "../g" c.ts 2> /dev/null; then fail "save accepted group '../g'"; fi
if bash "$SNAP" restore "$RUN" 9-missing 2> /dev/null; then fail "restore accepted a missing group"; fi
if bash "$SNAP" save "$WORK" 1-remove c.ts 2> /dev/null; then fail "save accepted a folder that is not a run"; fi
ok "unsafe input refused"

# 8. Restore works from another directory, because the run records the root.
new_project
echo "root file" > e.ts
bash "$SNAP" save "$RUN" 5-layer e.ts > /dev/null
echo "edited" > e.ts
(cd / && bash "$SNAP" restore "$RUN" 5-layer > /dev/null)
content_is e.ts "root file"
ok "restore from another directory"

# 9. list shows each group's saved and new paths.
new_project
echo "y" > f.ts
bash "$SNAP" save "$RUN" 1-remove f.ts g.ts > /dev/null
listing="$(bash "$SNAP" list "$RUN")"
printf '%s\n' "$listing" | grep -Fxq "1-remove saved f.ts" || fail "list: no saved line"
printf '%s\n' "$listing" | grep -Fxq "1-remove new   g.ts" || fail "list: no new line"
ok "list output"

# 10. A symbolic link in a parent folder cannot lead outside the root.
new_project
mkdir -p "$WORK/outside"
echo "shared" > "$WORK/outside/x.js"
ln -s "$WORK/outside" linkdir
for bad in "linkdir/x.js" "linkdir/new.js" "linkdir/sub/new.js"; do
  if bash "$SNAP" save "$RUN" 1-remove "$bad" 2> /dev/null; then
    fail "save accepted '$bad' through a symbolic link"
  fi
done
content_is "$WORK/outside/x.js" "shared"
ok "symbolic link parent refused"

# 11. A missing copy does not stop the rest of the restore.
new_project
echo "one" > h1.ts
echo "two" > h2.ts
bash "$SNAP" save "$RUN" 3-simplify h1.ts h2.ts made.ts > /dev/null
echo "edited" > h1.ts
echo "edited" > h2.ts
echo "made" > made.ts
rm "$RUN/3-simplify/files/h1.ts"
if err="$(bash "$SNAP" restore "$RUN" 3-simplify 2>&1 > /dev/null)"; then
  fail "restore with a missing copy exited 0"
fi
case "$err" in *"could not restore 'h1.ts'"*"incomplete"*) ;; *) fail "unexpected error text: $err" ;; esac
content_is h2.ts "two"
[ ! -e made.ts ] || fail "new file was not deleted after a failed restore"
ok "partial restore continues and reports incomplete"

# 12. One file written in different ways is saved once, and the first copy wins.
new_project
mkdir -p a real
echo "orig" > a/b.ts
echo "orig r" > real/r.ts
ln -s real alias
bash "$SNAP" save "$RUN" 1-x a/b.ts real/r.ts > /dev/null
echo "edited" > a/b.ts
echo "edited r" > real/r.ts
for same in "a//b.ts" "./a/./b.ts" "$PROJ//a/b.ts" "alias/r.ts"; do
  out="$(bash "$SNAP" save "$RUN" 1-x "$same")"
  case "$out" in kept*) ;; *) fail "'$same': expected 'kept', got '$out'" ;; esac
done
echo "v3" > a/b.ts
bash "$SNAP" restore "$RUN" 1-x > /dev/null
content_is a/b.ts "orig"
content_is real/r.ts "orig r"
ok "different spellings of one path"

# 13. The group name 'root' is refused with a clear message.
new_project
echo "x" > c.ts
if err="$(bash "$SNAP" save "$RUN" root c.ts 2>&1)"; then fail "save accepted group 'root'"; fi
case "$err" in *"reserved"*) ;; *) fail "unexpected error text: $err" ;; esac
ok "group 'root' refused"

# 14. Restore does not write through a parent folder that became a symbolic link.
new_project
mkdir -p lib "$WORK/shared"
echo "lib orig" > lib/x.ts
echo "shared" > "$WORK/shared/x.ts"
echo "shared new" > "$WORK/shared/n.ts"
bash "$SNAP" save "$RUN" 5-restructure lib/x.ts lib/n.ts > /dev/null
rm -rf lib && ln -s "$WORK/shared" lib
if err="$(bash "$SNAP" restore "$RUN" 5-restructure 2>&1 > /dev/null)"; then
  fail "restore through a symbolic link exited 0"
fi
case "$err" in *"Not restored"*"Not deleted"*"incomplete"*) ;; *) fail "unexpected error text: $err" ;; esac
content_is "$WORK/shared/x.ts" "shared"
content_is "$WORK/shared/n.ts" "shared new"
ok "restore refuses a symbolic link parent"

# 15. Restore removes the empty folders made for new files, and keeps the rest.
new_project
mkdir -p keep
bash "$SNAP" save "$RUN" 0-pin src/a/one.test.ts src/b/two.test.ts keep/three.test.ts > /dev/null
mkdir -p src/a src/b && echo "1" > src/a/one.test.ts && echo "2" > src/b/two.test.ts
echo "3" > keep/three.test.ts
bash "$SNAP" restore "$RUN" 0-pin > /dev/null
[ ! -e src ] || fail "empty folder 'src' was not removed"
[ -d keep ] || fail "folder 'keep' existed before the save and was removed"
ok "empty new folders removed"

echo "PASS: $PASS checks"
