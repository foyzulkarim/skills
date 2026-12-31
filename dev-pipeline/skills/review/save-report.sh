#!/usr/bin/env bash
# save-report.sh: write one review report with a unique name, and print its path.
#
# Usage:
#   save-report.sh --mode <pipeline|pr|branch|staged|diff> [--name <identifying part>]
#                  [--timestamp <YYYY-MM-DD-HHMM>] [--dir <folder>] < <report body>
#
#   --mode       The review mode. It is in the file name in upper case.
#   --name       Required for each mode except staged, which has no name.
#                  pipeline       the identifying part of the ARCH file name
#                                 (ARCH-42-add-user-auth.md -> 42-add-user-auth)
#                  pr             the number of the pull request
#                  branch, diff   the name of the branch or of the diff file
#                Each character outside [A-Za-z0-9._-] becomes "-" (a character
#                of more than one byte becomes more than one "-").
#   --timestamp  Default: the current local time.
#   --dir        Default: specs/reviews below the root of the git repository, or
#                below the current folder when it is not in a repository.
#
# The file name is CODE-REVIEW-<MODE>-<name>-<timestamp>.md, or
# CODE-REVIEW-STAGED-<timestamp>.md. If that file exists, the script adds -2, -3, ...
# before ".md".
#
# Output: one line, the path of the file. It is relative to the root of the
# repository. With --dir, it is <folder>/<file name>.
#
# Side effects: creates the folder and one new file. It never overwrites a file, and
# runs no git command that changes the repository.
#
# Exit codes:
#   0  done
#   1  the report body is empty. No file is written
#   2  wrong usage, or the file cannot be written
set -euo pipefail

die() { echo "save-report: $*" >&2; exit 2; }

mode="" name="" timestamp="" dir=""
while [ $# -gt 0 ]; do
  case $1 in
    --mode | --name | --timestamp | --dir)
      [ $# -ge 2 ] && [ -n "$2" ] || die "$1 needs a value"
      case $1 in
        --mode) mode=$2 ;;
        --name) name=$2 ;;
        --timestamp) timestamp=$2 ;;
        --dir) dir=$2 ;;
      esac
      shift 2 ;;
    *) die "unknown argument: $1" ;;
  esac
done

case $mode in
  pipeline | pr | branch | diff) [ -n "$name" ] || die "--mode $mode needs --name" ;;
  staged) [ -z "$name" ] || die "--mode staged has no --name" ;;
  "") die "--mode is required: pipeline, pr, branch, staged or diff" ;;
  *) die "unknown mode: $mode. Use pipeline, pr, branch, staged or diff" ;;
esac

[ -n "$timestamp" ] || timestamp=$(date +%Y-%m-%d-%H%M)
case $timestamp in
  [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]) ;;
  *) die "--timestamp must have the form YYYY-MM-DD-HHMM: $timestamp" ;;
esac

[ ! -t 0 ] || die "give the report body on stdin"
body=$(mktemp)
trap 'rm -f -- "$body"' EXIT
cat > "$body"
if ! LC_ALL=C grep -q '[^[:space:]]' "$body"; then
  echo "save-report: the report body is empty. No file is written" >&2
  exit 1
fi

if [ -n "$dir" ]; then
  folder=$dir
  shown=${dir%/}
else
  root=$(git rev-parse --show-toplevel 2> /dev/null) || root=$PWD
  shown=specs/reviews
  folder=$root/$shown
fi
mkdir -p -- "$folder" || die "cannot create the folder $folder"

stem=CODE-REVIEW-$(printf '%s' "$mode" | tr '[:lower:]' '[:upper:]')
[ -z "$name" ] || stem=$stem-$(printf '%s' "$name" | LC_ALL=C tr -c 'A-Za-z0-9._-' '-')
stem=$stem-$timestamp

# noclobber creates the file only if it does not exist, also when two calls run
# at the same time.
file=$stem.md
n=1
until (set -C; : > "$folder/$file") 2> /dev/null; do
  [ -e "$folder/$file" ] || [ -L "$folder/$file" ] || die "cannot write $folder/$file"
  n=$((n + 1))
  file=$stem-$n.md
done
cat "$body" > "$folder/$file" || { rm -f -- "$folder/$file"; die "cannot write $folder/$file"; }

echo "$shown/$file"
