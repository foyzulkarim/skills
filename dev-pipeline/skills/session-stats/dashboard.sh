#!/usr/bin/env bash
# session-stats — render a Claude Code session transcript as a terminal dashboard
# Usage:
#   dashboard.sh                    # current session (via CLAUDE_CODE_SESSION_ID)
#   dashboard.sh <session-id>       # any session by id
#   dashboard.sh --color            # force ANSI colors (auto-on when stdout is a TTY)
set -euo pipefail

command -v jq >/dev/null 2>&1 || { echo "Error: jq is required. Install it via: brew install jq" >&2; exit 1; }

# ── args ──────────────────────────────────────────────────────────────────────
COLOR_MODE="auto"
ARGS=()
for a in "$@"; do
  case "$a" in
    --color)    COLOR_MODE="on" ;;
    --no-color) COLOR_MODE="off" ;;
    *)          ARGS+=("$a") ;;
  esac
done
SESSION_ID="${ARGS[0]:-${CLAUDE_CODE_SESSION_ID:-}}"
[[ -n "$SESSION_ID" ]] || { echo "Error: no session id — pass one as an argument or run inside a Claude Code session." >&2; exit 1; }

# Session ids are UUIDs, unique across projects — glob instead of guessing the
# project-directory slug rules.
JSONL="$(ls "$HOME"/.claude/projects/*/"$SESSION_ID".jsonl 2>/dev/null | head -1 || true)"
[[ -n "$JSONL" ]] || { echo "Error: no transcript found for session ${SESSION_ID}." >&2; exit 1; }

if [[ "$COLOR_MODE" == "on" || ( "$COLOR_MODE" == "auto" && -t 1 ) ]]; then
  B='\033[1m'; D='\033[2m'; C='\033[36m'; G='\033[32m'; R='\033[0m'
else
  B=''; D=''; C=''; G=''; R=''
fi

# ── aggregate transcript ──────────────────────────────────────────────────────
read -r USER_MSGS ASST_MSGS OUT_TOK IN_TOK CACHE_RD CACHE_WR MODEL STARTED MINUTES <<EOF
$(jq -rs '
  def ts: sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601? // empty;
  [ .[] | select(.type=="user" and (.message.content|type)=="string") ] as $u |
  # One API request is written as several lines (one per content block) that repeat
  # requestId and usage. Keep the last line of each request, in file order.
  ( [ reduce (to_entries[] | select(.value.type=="assistant")) as $e ({};
        .[($e.value.requestId // $e.value.message.id // $e.value.uuid // "line-\($e.key)") | tostring]
          = {i: $e.key, v: $e.value})
      | .[] ] | sort_by(.i) | map(.v) ) as $a |
  [ .[] | .timestamp? // empty | ts ] as $t |
  [ ($u|length),
    ($a|length),
    ([$a[].message.usage.output_tokens // 0] | add // 0),
    ([$a[].message.usage.input_tokens // 0] | add // 0),
    ([$a[].message.usage.cache_read_input_tokens // 0] | add // 0),
    ([$a[].message.usage.cache_creation_input_tokens // 0] | add // 0),
    ($a[-1].message.model // "?"),
    (if ($t|length) > 0 then ($t|min|strftime("%H:%M")) else "?" end),
    (if ($t|length) > 1 then ((($t|max) - ($t|min)) / 60 | round) else 0 end)
  ] | @tsv' "$JSONL")
EOF

TOOL_TOTAL="$(jq -rs '[ .[] | select(.type=="assistant") | .message.content[]?
  | select(.type=="tool_use") ] | length' "$JSONL")"
TOOLS="$(jq -rs '[ .[] | select(.type=="assistant") | .message.content[]?
  | select(.type=="tool_use") | .name ]
  | group_by(.) | map({n: .[0], c: length}) | sort_by(-.c) | .[:6][]
  | "\(.c)\t\(.n)"' "$JSONL")"
TOOL_MAX="$(printf '%s\n' "$TOOLS" | awk -F'\t' 'NR==1{print $1+0}')"

fmt() { awk -v n="$1" 'BEGIN{ if (n>=1000000) printf "%.1fM", n/1000000; else if (n>=1000) printf "%.1fk", n/1000; else printf "%d", n }'; }
line() { printf "${D}%s${R}\n" "──────────────────────────────────────────────────────"; }

# ── render ────────────────────────────────────────────────────────────────────
echo
printf "${B}${C} Session ${R}${D}%s…${R}  ${D}model${R} %s  ${D}since${R} %s UTC (%sm)\n" \
  "${SESSION_ID:0:8}" "$MODEL" "$STARTED" "$MINUTES"
line
printf "${B} Conversation${R}   %s user ⇄ %s assistant msgs\n" "$USER_MSGS" "$ASST_MSGS"
printf "${B} Tokens${R}         out ${G}%s${R}  in %s  cache-read ${C}%s${R}  cache-write %s\n" \
  "$(fmt "$OUT_TOK")" "$(fmt "$IN_TOK")" "$(fmt "$CACHE_RD")" "$(fmt "$CACHE_WR")"
line
printf "${B} Tools${R} (%s calls)\n" "$TOOL_TOTAL"
if [[ "$TOOL_TOTAL" -eq 0 ]]; then
  printf "   ${D}none yet${R}\n"
else
  while IFS=$'\t' read -r c n; do
    [[ -z "${c:-}" ]] && continue
    w=$(( c * 24 / (TOOL_MAX > 0 ? TOOL_MAX : 1) )); (( w < 1 )) && w=1
    bar="$(printf '█%.0s' $(seq 1 "$w"))"
    printf "   %-18s ${C}%s${R}%*s %s\n" "$n" "$bar" "$(( 24 - w ))" "" "$c"
  done <<< "$TOOLS"
fi
line
echo
