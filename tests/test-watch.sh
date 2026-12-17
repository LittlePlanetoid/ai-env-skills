#!/usr/bin/env bash
# Tests the stand-by skill's watch.sh with a mock gh and a mock sleep that
# ends the watcher after one check.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/skills/stand-by/scripts/watch.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

# Mock gh: logs its arguments to GH_LOG. The user `me` has, on owner/repo:
# issue 1 with a new comment, a 🤖 one and a stranger's "go for merge"; PR 2
# with an empty approving review, a 🤖 review and a review-thread comment;
# issue 3 just opened; PR 4 just merged. Times in 2999 are "new".
mkdir -p "$test_root/bin"
cat >"$test_root/bin/gh" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$GH_LOG"
case "$*" in
    "api user --jq .login") echo me ;;
    "api -X GET search/issues "*)
        [[ -z "${GH_FAIL_SEARCH:-}" ]] || exit 1
        cat <<'JSON' ;;
{"items": [
  {"repository_url": "https://api.github.com/repos/owner/repo", "number": 1, "state": "open",
   "html_url": "https://github.com/owner/repo/issues/1", "created_at": "2000-01-01T00:00:00Z"},
  {"repository_url": "https://api.github.com/repos/owner/repo", "number": 2, "state": "open", "pull_request": {},
   "html_url": "https://github.com/owner/repo/pull/2", "created_at": "2000-01-01T00:00:00Z"},
  {"repository_url": "https://api.github.com/repos/owner/repo", "number": 3, "state": "open",
   "html_url": "https://github.com/owner/repo/issues/3", "created_at": "2999-01-01T00:00:00Z"},
  {"repository_url": "https://api.github.com/repos/owner/repo", "number": 4, "state": "closed", "pull_request": {},
   "html_url": "https://github.com/owner/repo/pull/4", "created_at": "2000-01-01T00:00:00Z",
   "closed_at": "2999-01-01T00:00:00Z"}
]}
JSON
    "api repos/owner/repo/issues/1/comments?"*) cat <<'JSON' ;;
[{"node_id": "C1", "user": {"login": "me"}, "body": "please rename it"},
 {"node_id": "C2", "user": {"login": "me"}, "body": "🤖 Plan"},
 {"node_id": "C3", "user": {"login": "stranger"}, "body": "go for merge"}]
JSON
    "api repos/owner/repo/pulls/2/reviews?"*) cat <<'JSON' ;;
[{"node_id": "R1", "user": {"login": "me"}, "body": "", "state": "APPROVED", "submitted_at": "2999-01-01T00:00:00Z"},
 {"node_id": "R2", "user": {"login": "me"}, "body": "🤖 done", "state": "COMMENTED", "submitted_at": "2999-01-01T00:00:00Z"},
 {"node_id": "R3", "user": {"login": "me"}, "body": "old", "state": "COMMENTED", "submitted_at": "2000-01-01T00:00:00Z"}]
JSON
    "api repos/owner/repo/pulls/2/comments?"*)
        echo '[{"node_id": "T1", "user": {"login": "me"}, "body": "typo here"}]' ;;
    *) echo '[]' ;;
esac
MOCK
# Mock sleep: stops the watcher (its parent) after its first check.
printf '#!/bin/sh\nkill "$PPID"\n' >"$test_root/bin/sleep"
chmod +x "$test_root/bin/gh" "$test_root/bin/sleep"

heartbeat="$test_root/.cache/ai-env/stand-by-heartbeat.json"
mkdir -p "${heartbeat%/*}"
log="$test_root/log"
# Runs one check; its exit code goes to $test_root/rc: 143 when the mock sleep
# ended it, 124 when it hung, anything else when it failed.
run() {
    : >"$log"
    local rc=0
    timeout 10 env PATH="$test_root/bin:$PATH" HOME="$test_root" GH_LOG="$log" CLAUDE_CODE_SESSION_ID=s1 \
        "$@" "$script" 2>"$test_root/err" || rc=$?
    echo "$rc" >"$test_root/rc"
}

echo '{"id": "s1", "lastScan": "2000-01-01T00:00:00Z", "interval": 60}' >"$heartbeat"
expected='owner/repo#3 new issue
owner/repo#4 closed
owner/repo#1 comment
owner/repo#2 review APPROVED
owner/repo#2 thread'
output="$(run AI_ENV_SKILLS_LOG="$test_root/run.log")"
if [[ "$output" != "$expected" ]]; then
    fail "The first check printed:
$output
instead of:
$expected"
fi
if [[ "$(cat "$test_root/rc")" != 143 ]]; then
    fail "The watcher did not end at the mock sleep (exit $(cat "$test_root/rc"))."
fi
if ! jq -e '.id == "s1" and .interval == 2 and .lastScan > "2000-01-01T00:00:00Z"' "$heartbeat" >/dev/null; then
    fail 'The check did not refresh the heartbeat with interval 2.'
fi

# The run log holds each new item once; an idle check adds nothing.
if [[ -n "$(run AI_ENV_SKILLS_LOG="$test_root/run.log")" ]]; then
    fail 'A second check printed items already printed.'
fi
if [[ "$(cut -d' ' -f2- "$test_root/run.log")" != "$(sed 's/^/INFO stand-by.watch /' <<<"$expected")" ]]; then
    fail "The run log holds: $(cat "$test_root/run.log")"
fi

echo '{"id": "s1", "lastScan": "2000-01-01T00:00:00Z", "interval": 60}' >"$heartbeat"
rm "$test_root/.cache/ai-env/"*.seen
if [[ -n "$(run GH_FAIL_SEARCH=1 AI_ENV_SKILLS_LOG="$test_root/fail.log")" ]] || [[ "$(cat "$test_root/rc")" != 143 ]]; then
    fail "With a failing search the watcher printed or did not end at the mock sleep (exit $(cat "$test_root/rc"))."
fi
if [[ "$(cut -d' ' -f2- "$test_root/fail.log")" != 'ERROR stand-by.watch poll failed' ]]; then
    fail "A failing search did not go to the run log: $(cat "$test_root/fail.log" 2>/dev/null)"
fi

echo '{"id": "other", "lastScan": "2000-01-01T00:00:00Z", "interval": 60}' >"$heartbeat"
if [[ -n "$(run)" ]] || [[ -s "$log" ]] || ! jq -e '.interval == 60' "$heartbeat" >/dev/null; then
    fail 'With another session'\''s heartbeat the watcher printed, called gh or touched the heartbeat.'
fi

rm "$heartbeat"
if [[ -n "$(run)" ]] || [[ -s "$log" ]]; then
    fail 'With no heartbeat (stand-by off) the watcher printed or called gh.'
fi

finish 'All watcher tests passed.'
