#!/usr/bin/env bash
# Tests scripts/usage.sh on a small synthetic transcript.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/scripts/usage.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

# A stand-by scan and injected skill text (meta: keeps the trigger), then a
# call split over two lines (same message.id), a subagent line, then two PR loop prompts (worded differently) and an agent
# message, each with one call. The old /ai-env: name is used here; PR loop
# prompts and agent messages are meta text like in real transcripts.
transcript="$test_root/session.jsonl"
cat >"$transcript" <<'JSONL'
{"type":"user","timestamp":"2026-01-01T10:00:00.000Z","message":{"content":"<command-name>/ai-env:stand-by</command-name>\n<command-args>scan</command-args>"}}
{"type":"user","isMeta":true,"timestamp":"2026-01-01T10:00:00.500Z","message":{"content":[{"type":"text","text":"Base directory for this skill: /skills/stand-by"}]}}
{"type":"assistant","timestamp":"2026-01-01T10:00:01.000Z","message":{"id":"msg_a","model":"m","usage":{"input_tokens":3,"cache_read_input_tokens":100,"cache_creation_input_tokens":20,"output_tokens":7}}}
{"type":"assistant","timestamp":"2026-01-01T10:00:02.000Z","message":{"id":"msg_a","model":"m","usage":{"input_tokens":3,"cache_read_input_tokens":100,"cache_creation_input_tokens":20,"output_tokens":7}}}
{"type":"assistant","isSidechain":true,"timestamp":"2026-01-01T10:00:03.000Z","message":{"id":"msg_s","model":"m","usage":{"input_tokens":1000,"cache_read_input_tokens":1000,"cache_creation_input_tokens":1000,"output_tokens":1000}}}
{"type":"user","isMeta":true,"timestamp":"2026-01-01T10:05:00.000Z","message":{"content":[{"type":"text","text":"Scan these open PRs: owner/repo#1"}]}}
{"type":"assistant","timestamp":"2026-01-01T10:05:01.000Z","message":{"id":"msg_b","model":"m","usage":{"input_tokens":2,"cache_read_input_tokens":200,"cache_creation_input_tokens":0,"output_tokens":5}}}
{"type":"user","isMeta":true,"timestamp":"2026-01-01T10:06:00.000Z","message":{"content":"Another Claude session sent a message: hello"}}
{"type":"assistant","timestamp":"2026-01-01T10:06:01.000Z","message":{"id":"msg_c","model":"m","usage":{"input_tokens":1,"cache_read_input_tokens":300,"cache_creation_input_tokens":10,"output_tokens":4}}}
{"type":"user","isMeta":true,"timestamp":"2026-01-01T10:07:00.000Z","message":{"content":"Scan owner/repo PR #1 and issue #2 per the release skill"}}
{"type":"assistant","timestamp":"2026-01-01T10:07:01.000Z","message":{"id":"msg_d","model":"m","usage":{"input_tokens":1,"cache_read_input_tokens":400,"cache_creation_input_tokens":0,"output_tokens":3}}}
JSONL

tab=$'\t'
expected="time${tab}trigger${tab}input${tab}cache_read${tab}cache_write${tab}output
2026-01-01T10:00:01${tab}scan${tab}3${tab}100${tab}20${tab}7
2026-01-01T10:05:01${tab}pr-loop${tab}2${tab}200${tab}0${tab}5
2026-01-01T10:06:01${tab}agent-msg${tab}1${tab}300${tab}10${tab}4
2026-01-01T10:07:01${tab}pr-loop${tab}1${tab}400${tab}0${tab}3
TOTAL${tab}4 calls${tab}7${tab}1000${tab}30${tab}19"
if [[ "$("$script" "$transcript")" != "$expected" ]]; then
    fail "usage.sh printed unexpected rows or totals: $("$script" "$transcript")"
fi

# since keeps only the later calls; the new /ai-env-skills: name counts as a scan too.
if [[ "$("$script" "$transcript" 2026-01-01T10:01 | tail -n 1)" != "TOTAL${tab}3 calls${tab}4${tab}900${tab}10${tab}12" ]]; then
    fail 'usage.sh did not skip the calls before the since time.'
fi
sed -i 's|/ai-env:stand-by|/ai-env-skills:stand-by|' "$transcript"
if [[ "$("$script" "$transcript" | sed -n 2p | cut -f 2)" != scan ]]; then
    fail 'usage.sh did not see /ai-env-skills:stand-by scan as a scan.'
fi

missing_out="$("$script" "$test_root/missing.jsonl" 2>/dev/null)" && status=0 || status=$?
if [[ -n "$missing_out" || $status -eq 0 ]]; then
    fail 'usage.sh did not fail with empty stdout on a missing file.'
fi

finish 'usage.sh tests passed.'
