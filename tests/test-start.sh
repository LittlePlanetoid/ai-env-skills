#!/usr/bin/env bash
# Tests the stand-by skill's start.sh with a mock gh: a fresh state, a kept
# one, another live stand-by's heartbeat, a stale one and --force.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/skills/stand-by/scripts/start.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

mkdir -p "$test_root/bin"
printf '#!/usr/bin/env bash\n[[ -z "${GH_FAIL:-}" ]] || exit 1\necho me\n' >"$test_root/bin/gh"
chmod +x "$test_root/bin/gh"
export PATH="$test_root/bin:$PATH" HOME="$test_root/home" CLAUDE_CODE_SESSION_ID=s1
state="$test_root/stand-by.json"
heartbeat="$HOME/.cache/ai-env/stand-by-heartbeat.json"
ago() { date -u -d "$1 minutes ago" +%Y-%m-%dT%H:%M:%SZ; }

if [[ "$(bash "$script" "$state")" != started ]] \
    || ! jq -e '.id == "s1" and .login == "me" and .lastScan == "" and .working == null
        and ([.queue, .mine, .asked, .prs, .prioritised, .typeAsked, .seen] | all(. == []))' "$state" >/dev/null \
    || ! jq -e '.id == "s1" and .interval == 60 and (.lastScan | length) > 0' "$heartbeat" >/dev/null; then
    fail 'A fresh start did not write the full state file and the heartbeat.'
fi

# A kept state keeps its data, takes this session's id and gains missing lists.
rm -f "$heartbeat"
echo '{"id": "old", "login": "me", "lastScan": "2000-01-01T00:00:00Z", "queue": ["o/r#1"], "seen": ["C1"]}' >"$state"
if [[ "$(bash "$script" "$state")" != started ]] \
    || ! jq -e '.id == "s1" and .queue == ["o/r#1"] and .seen == ["C1"] and .lastScan == "2000-01-01T00:00:00Z"
        and .asked == [] and .prs == [] and .prioritised == [] and .typeAsked == []' "$state" >/dev/null; then
    fail 'A kept state file lost data or did not gain its missing lists.'
fi

jq -n --arg t "$(ago 3)" '{id: "other", lastScan: $t, interval: 2}' >"$heartbeat"
if out="$(bash "$script" "$state")" || [[ "$out" != "running $(ago 3)" ]] \
    || ! jq -e '.id == "other"' "$heartbeat" >/dev/null; then
    fail "Another live stand-by was not refused, or its heartbeat was taken: $out"
fi

# With no interval, 5 counts: 8 minutes old is still live, 11 is not.
jq -n --arg t "$(ago 8)" '{id: "other", lastScan: $t}' >"$heartbeat"
if bash "$script" "$state" >/dev/null; then
    fail 'A heartbeat without interval, 8 minutes old, was taken as stale.'
fi
jq -n --arg t "$(ago 11)" '{id: "other", lastScan: $t}' >"$heartbeat"
if [[ "$(bash "$script" "$state")" != started ]] || ! jq -e '.id == "s1"' "$heartbeat" >/dev/null; then
    fail 'A stale heartbeat stopped the start.'
fi

# An empty lastScan never makes the next field pass for a time.
echo '{"id": "other", "lastScan": "", "interval": 5}' >"$heartbeat"
if [[ "$(bash "$script" "$state")" != started ]]; then
    fail 'A heartbeat with an empty lastScan was taken as live.'
fi

jq -n --arg t "$(ago 1)" '{id: "other", lastScan: $t, interval: 60}' >"$heartbeat"
if [[ "$(bash "$script" "$state" --force)" != started ]] || ! jq -e '.id == "s1"' "$heartbeat" >/dev/null; then
    fail '--force did not start over a live stand-by.'
fi

# This session's own fresh heartbeat never blocks a restart.
if [[ "$(bash "$script" "$state")" != started ]]; then
    fail 'The session'\''s own heartbeat blocked its start.'
fi

rm -f "$state" "$heartbeat"
if out="$(GH_FAIL=1 bash "$script" "$state")" || [[ "$out" != 'start failed: user' ]] || [[ -e "$state" ]]; then
    fail "A failing gh call did not fail the start cleanly: $out"
fi

finish 'All start tests passed.'
