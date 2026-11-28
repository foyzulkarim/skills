#!/usr/bin/env bash
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
FIXTURE_DIR="$(mktemp -d)"
trap 'rm -rf -- "$FIXTURE_DIR"' EXIT
export DASHBOARD_FIXTURE_TRANSCRIPT="$FIXTURE_DIR/session.jsonl"

cat > "$DASHBOARD_FIXTURE_TRANSCRIPT" <<'JSONL'
{"type":"user","timestamp":"2024-01-01T09:00:00Z","message":{"content":"Check the project"}}
{"type":"assistant","requestId":"request-1","timestamp":"2024-01-01T09:00:15Z","message":{"model":"fixture-model","usage":{"input_tokens":2,"output_tokens":3,"cache_read_input_tokens":4,"cache_creation_input_tokens":5}}}
{"type":"assistant","requestId":"request-1","timestamp":"2024-01-01T09:00:20Z","message":{"usage":{"input_tokens":4,"output_tokens":6,"cache_read_input_tokens":8,"cache_creation_input_tokens":10},"content":[{"type":"tool_use","name":"Bash"}]}}
{"type":"assistant","requestId":"request-1","timestamp":"2024-01-01T09:00:25Z","message":{"content":[{"type":"text","text":"Done"}]}}
{"type":"assistant","requestId":"request-2","timestamp":"2024-01-01T09:01:00Z","message":{"model":"fixture-model","content":[{"type":"text","text":"Ready"}]}}
JSONL

# Redirect transcript discovery to the fixture.
ls() { printf '%s\n' "$DASHBOARD_FIXTURE_TRANSCRIPT"; }
export -f ls

OUTPUT="$(bash "$SKILL_DIR/dashboard.sh" fixture --no-color)"
printf '%s\n' "$OUTPUT" | grep -F '1 user ⇄ 2 assistant msgs'
printf '%s\n' "$OUTPUT" | grep -F 'out 6  in 4  cache-read 8  cache-write 10'
printf '%s\n' "$OUTPUT" | grep -F 'Tools (1 calls)'
