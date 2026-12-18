#!/usr/bin/env bash
# Tests the stand-by skill's scan.sh with a mock gh: silent when there is
# nothing to do, one line per thing to act on otherwise.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/skills/stand-by/scripts/scan.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

# Mock gh. With GH_BUSY set, the user `me` has on owner/repo: issue 5 not
# started with no comment, issue 6 not started, with no issue type, whose
# newest comment by `me` is a 🤖 Question, and issue 7 with a new comment by `me`, a 🤖 one and a
# stranger's. With GH_QUEUED set, issue 8 is labelled queued. Without them,
# every search is empty.
mkdir -p "$test_root/bin"
cat >"$test_root/bin/gh" <<'MOCK'
#!/usr/bin/env bash
[[ -z "${GH_FAIL:-}" ]] || exit 1
empty='{"items": []}'
item() { printf '{"repository_url": "https://api.github.com/repos/owner/repo", "number": %s, "type": %s}' "$1" "${2:-null}"; }
case "$*" in
    *"search/issues"*-linked:pr*)
        [[ -n "${GH_BUSY:-}" ]] || { jq -r "${@: -1}" <<<"$empty"; exit; }
        jq -r "${@: -1}" <<<"{\"items\": [$(item 5 '{"name": "Task"}'), $(item 6)]}" ;;
    *"search/issues"*"updated:>="*)
        [[ -n "${GH_BUSY:-}" ]] || { jq -r "${@: -1}" <<<"$empty"; exit; }
        jq -r "${@: -1}" <<<"{\"items\": [$(item 7)]}" ;;
    *"search/issues"*' label:"state::queued"'*)
        [[ -n "${GH_QUEUED:-}" ]] || { jq -r "${@: -1}" <<<"$empty"; exit; }
        jq -r "${@: -1}" <<<"{\"items\": [$(item 8)]}" ;;
    *"search/issues"*) jq -r "${@: -1}" <<<"$empty" ;;
    *"issues/5/comments"*) ;;
    *"issues/6/comments"*) jq -r "${@: -1}" <<<'[{"user": {"login": "me"}, "body": "🤖 Question (type)\nBug?"}]' ;;
    *"issues/7/comments"*) cat <<'JSON' ;;
[{"node_id": "C1", "user": {"login": "me"}, "body": "please rename it"},
 {"node_id": "C2", "user": {"login": "me"}, "body": "🤖 Plan"},
 {"node_id": "C3", "user": {"login": "someone"}, "body": "go for merge"}]
JSON
    *) exit 1 ;;
esac
MOCK
chmod +x "$test_root/bin/gh"
export PATH="$test_root/bin:$PATH" HOME="$test_root/home"
state="$test_root/stand-by.json"
heartbeat="$HOME/.cache/ai-env/stand-by-heartbeat.json"

new_state() {
    jq -n --argjson extra "${1:-{\}}" '{id: "s1", login: "me", lastScan: "2000-01-01T00:00:00Z",
        queue: [], working: null, mine: [], asked: [], seen: [], prioritised: [], typeAsked: []} + $extra' >"$state"
}

new_state
if [[ -n "$(bash "$script" "$state")" ]]; then
    fail 'With nothing to do the scan printed something.'
fi
if [[ "$(jq -r .lastScan "$state")" == 2000-* ]] || ! jq -e '.id == "s1" and .interval == 60' "$heartbeat" >/dev/null; then
    fail 'An idle scan did not move lastScan on or write the heartbeat.'
fi

echo '{"id": "other", "lastScan": "2000-01-01T00:00:00Z", "interval": 2}' >"$heartbeat"
bash "$script" "$state" >/dev/null
if ! jq -e '.id == "other"' "$heartbeat" >/dev/null; then
    fail 'An idle scan took another session'\''s heartbeat.'
fi

new_state '{"lastScan": ""}'
if [[ "$(bash "$script" "$state")" != 'first scan' ]]; then
    fail 'A first scan (empty lastScan) did not ask for the full scan.'
fi

new_state '{"queue": ["owner/repo#9"]}'
if [[ "$(bash "$script" "$state")" != 'queue waiting' ]]; then
    fail 'An approved plan with nothing in development was not reported.'
fi

new_state
if [[ "$(GH_QUEUED=1 bash "$script" "$state")" != 'queue waiting' ]]; then
    fail 'A queued issue missing from queue (a new session) was not reported.'
fi

new_state
expected='owner/repo#5 to plan
owner/repo#6 no issue type
owner/repo#7 user comment'
if [[ "$(GH_BUSY=1 bash "$script" "$state")" != "$expected" ]]; then
    fail "Busy scan printed: $(GH_BUSY=1 bash "$script" "$state")"
fi
if [[ "$(jq -r .lastScan "$state")" != 2000-* ]]; then
    fail 'A scan with work moved lastScan on: the full scan would miss it.'
fi

new_state '{"mine": ["owner/repo#5"], "seen": ["C1"], "typeAsked": [{"repo": "owner/repo", "number": 6}]}'
if [[ -n "$(GH_BUSY=1 bash "$script" "$state")" ]]; then
    fail 'An issue in mine or typeAsked, or a comment in seen, was reported.'
fi

new_state
if out="$(GH_FAIL=1 bash "$script" "$state")" || [[ "$out" != 'scan failed: '* ]]; then
    fail "A failing gh call did not fail the scan: $out"
fi

finish 'All scan tests passed.'
