#!/usr/bin/env bash
# snapshot.sh — back up files before /code-quality edits them, and restore a
# group of edits whose checks fail. It never uses git: the copies also hold the
# developer's uncommitted work.
#
# Usage:
#   snapshot.sh init                          create a run folder; print its path
#   snapshot.sh save <run> <group> <path>...  copy each path before its first edit
#   snapshot.sh restore <run> <group>         put the copies back; delete new files
#   snapshot.sh list <run>                    show what each group saved
#
# Run `init` from the project root. Give paths relative to that root, or as
# absolute paths inside it. `save` on a path that does not exist yet records it
# as a new file, and `restore` deletes it and the empty folders made for it. A
# second `save` of the same file in the same group keeps the first copy, also
# when the path is written in a different way (`a//b.ts`, `./a/b.ts`). A copy
# always holds the content from before the group's first edit. The group name
# `root` is reserved.
#
# Run folder layout:
#   <run>/root                  the project root
#   <run>/<group>/files/<path>  the copies
#   <run>/<group>/saved         one copied path per line
#   <run>/<group>/new           one new path per line
#   <run>/<group>/dirs          one folder per line that was missing at save time
set -euo pipefail

USAGE="Usage: snapshot.sh init | save <run> <group> <path>... | restore <run> <group> | list <run>"

die() { echo "Error: $*" >&2; exit 1; }

load_run() {
  RUN="${1:?$USAGE}"
  [ -f "$RUN/root" ] || die "'$RUN' is not a snapshot run folder (no root file). Run 'snapshot.sh init' first."
  ROOT="$(cat "$RUN/root")"
  [ -d "$ROOT" ] || die "project root '$ROOT' does not exist."
  ROOT_PHYS="$(cd "$ROOT" && pwd -P)"
}

check_group() {
  [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] \
    || die "group name '$1' must use only letters, digits, '.', '_' and '-'."
  [ "$1" != root ] || die "group name 'root' is reserved for the run folder's root file."
}

# rel_path <path> — the canonical path relative to the project root, or an
# error. Empty and '.' parts are removed, and symbolic links in the nearest
# existing parent folder are resolved, so one file always gives one result.
# That parent folder must be inside the project root.
rel_path() {
  local p="$1" part norm="" dir rest="" base
  local parts=()
  case "$p" in *$'\n'*) die "path contains a newline." ;; esac
  case "$p" in
    "$ROOT"/*) p="${p#"$ROOT"/}" ;;
    "$ROOT_PHYS"/*) p="${p#"$ROOT_PHYS"/}" ;;
    /*) die "'$1' is outside the project root '$ROOT'." ;;
  esac
  [ -n "$p" ] || die "empty path."
  IFS=/ read -ra parts <<< "$p"
  for part in "${parts[@]+"${parts[@]}"}"; do
    case "$part" in
      "" | .) ;;
      ..) die "'$1' contains '..'." ;;
      *) norm="${norm:+$norm/}$part" ;;
    esac
  done
  [ -n "$norm" ] || die "empty path."

  dir="$(dirname "$norm")"
  base="$(basename "$norm")"
  while [ "$dir" != . ] && [ ! -d "$ROOT/$dir" ]; do
    rest="$(basename "$dir")${rest:+/$rest}"
    dir="$(dirname "$dir")"
  done
  dir="$(cd -P -- "$ROOT/$dir" && pwd -P)" || die "cannot open the parent folder of '$1'."
  case "$dir/" in
    "$ROOT_PHYS"/*) ;;
    *) die "'$1' is outside the project root after symbolic links are resolved." ;;
  esac
  dir="${dir#"$ROOT_PHYS"}"
  dir="${dir#/}"
  printf '%s' "${dir:+$dir/}${rest:+$rest/}$base"
}

# safe_target <rel> — true when the recorded path is not a symbolic link and
# still resolves to itself inside the project root. Restore checks this again,
# because the group's edits can add a symbolic link after the save.
safe_target() {
  local now
  [ ! -L "$ROOT/$1" ] || return 1
  now="$(rel_path "$1" 2> /dev/null)" || return 1
  [ "$now" = "$1" ]
}

listed() { [ -f "$2" ] && grep -Fxq -- "$1" "$2"; }

cmd_init() {
  [ $# -eq 0 ] || die "init takes no arguments."
  local run
  run="$(mktemp -d "${TMPDIR:-/tmp}/code-quality.XXXXXX")"
  pwd > "$run/root"
  echo "$run"
}

cmd_save() {
  load_run "${1:-}"
  local group="${2:?$USAGE}"
  check_group "$group"
  shift 2
  [ $# -gt 0 ] || die "save needs at least one path."
  local gdir="$RUN/$group" rel abs d
  local rels=()

  # Check every path before the first copy.
  for p in "$@"; do
    rel="$(rel_path "$p")"
    abs="$ROOT/$rel"
    if [ -L "$abs" ]; then die "'$rel' is a symbolic link. Save the file it points to."; fi
    if [ -e "$abs" ] && [ ! -f "$abs" ]; then die "'$rel' is not a regular file."; fi
    rels+=("$rel")
  done

  mkdir -p "$gdir/files"
  for rel in "${rels[@]}"; do
    abs="$ROOT/$rel"
    if listed "$rel" "$gdir/saved" || listed "$rel" "$gdir/new"; then
      echo "kept     $rel (already saved in $group)"
    elif [ -f "$abs" ]; then
      mkdir -p "$gdir/files/$(dirname "$rel")"
      cp -p "$abs" "$gdir/files/$rel"
      cmp -s "$abs" "$gdir/files/$rel" || die "the copy of '$rel' does not match the file."
      printf '%s\n' "$rel" >> "$gdir/saved"
      echo "saved    $rel"
    else
      printf '%s\n' "$rel" >> "$gdir/new"
      # Record each missing parent folder, so restore can remove it again.
      d="$(dirname "$rel")"
      while [ "$d" != . ] && [ ! -d "$ROOT/$d" ]; do
        listed "$d" "$gdir/dirs" || printf '%s\n' "$d" >> "$gdir/dirs"
        d="$(dirname "$d")"
      done
      echo "new      $rel (restore deletes it)"
    fi
  done
}

cmd_restore() {
  load_run "${1:-}"
  local group="${2:?$USAGE}"
  check_group "$group"
  local gdir="$RUN/$group" rel failed=0
  [ -d "$gdir" ] || die "group '$group' has no saved files in '$RUN'."

  if [ -f "$gdir/saved" ]; then
    # Errors are handled per file, so one failure does not stop the others.
    while IFS= read -r rel; do
      if ! safe_target "$rel"; then
        echo "Error: '$rel' is now a symbolic link or leads outside the project root. Not restored." >&2
        failed=1
      elif mkdir -p "$(dirname "$ROOT/$rel")" \
        && cp -p "$gdir/files/$rel" "$ROOT/$rel" \
        && cmp -s "$gdir/files/$rel" "$ROOT/$rel"; then
        echo "restored $rel"
      else
        echo "Error: could not restore '$rel' from its copy." >&2
        failed=1
      fi
    done < "$gdir/saved"
  fi

  if [ -f "$gdir/new" ]; then
    while IFS= read -r rel; do
      if [ -e "$ROOT/$rel" ] || [ -L "$ROOT/$rel" ]; then
        # rm removes a symbolic link itself, so only the parent folders matter.
        if [ "$(rel_path "$rel" 2> /dev/null)" != "$rel" ]; then
          echo "Error: the path to the new file '$rel' leads outside the project root. Not deleted." >&2
          failed=1
        elif rm -f -- "$ROOT/$rel"; then
          echo "deleted  $rel"
        else
          echo "Error: could not delete the new file '$rel'." >&2
          failed=1
        fi
      fi
    done < "$gdir/new"
  fi

  if [ -f "$gdir/dirs" ]; then
    # Reverse order puts each child folder before its parent. rmdir removes
    # only an empty folder, so a folder that holds other files stays.
    while IFS= read -r rel; do
      if [ -d "$ROOT/$rel" ] && safe_target "$rel" && rmdir -- "$ROOT/$rel" 2> /dev/null; then
        echo "removed  $rel/"
      fi
    done < <(sort -r "$gdir/dirs")
  fi

  [ "$failed" -eq 0 ] || die "restore of group '$group' is incomplete. The copies are in '$gdir/files'."
}

cmd_list() {
  load_run "${1:-}"
  echo "root     $ROOT"
  local gdir group
  for gdir in "$RUN"/*/; do
    [ -d "$gdir" ] || continue
    group="$(basename "$gdir")"
    [ -f "$gdir/saved" ] && sed "s|^|$group saved |" "$gdir/saved"
    [ -f "$gdir/new" ] && sed "s|^|$group new   |" "$gdir/new"
  done
  return 0
}

case "${1:-}" in
  init) shift; cmd_init "$@" ;;
  save) shift; cmd_save "$@" ;;
  restore) shift; cmd_restore "$@" ;;
  list) shift; cmd_list "$@" ;;
  *) echo "$USAGE" >&2; exit 1 ;;
esac
