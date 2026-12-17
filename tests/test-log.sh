#!/usr/bin/env bash
# Tests scripts/log.sh: one line per call, and silence with no usable /logs.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/scripts/log.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'chmod -R u+w "$test_root"; rm -rf "$test_root"' EXIT

# Two calls append two lines in the format; a newline in the detail stays on one line.
export AI_ENV_SKILLS_LOG="$test_root/logs/ai-env-skills.log"
mkdir "$test_root/logs"
"$script" INFO dev.round-start 'owner/repo#29 round 1'
"$script" ERROR dev.push "owner/repo#29 push
failed"
time_re='[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z'
if ! grep -Eq "^$time_re INFO dev\.round-start owner/repo#29 round 1$" "$AI_ENV_SKILLS_LOG" \
    || ! grep -Eq "^$time_re ERROR dev\.push owner/repo#29 push failed$" "$AI_ENV_SKILLS_LOG" \
    || [[ "$(wc -l <"$AI_ENV_SKILLS_LOG")" != 2 ]]; then
    fail "log.sh did not append the two lines in the format: $(cat "$AI_ENV_SKILLS_LOG")"
fi

# Any other level is INFO; \r goes like \n; no event is "-" and no detail leaves no trailing space.
: >"$AI_ENV_SKILLS_LOG"
"$script" WARN dev.push $'owner/repo#29 a\r\nb'
"$script" ERROR
"$script" INFO dev.plan-posted
if [[ "$(cut -d' ' -f2- "$AI_ENV_SKILLS_LOG")" != "INFO dev.push owner/repo#29 a  b
ERROR -
INFO dev.plan-posted" ]]; then
    fail "log.sh wrote a bad level, \\r, event or trailing space: $(cat -A "$AI_ENV_SKILLS_LOG")"
fi

# No /logs folder: exits 0, prints nothing and creates nothing.
export AI_ENV_SKILLS_LOG="$test_root/missing/ai-env-skills.log"
if ! out="$("$script" INFO stand-by.scan 'owner/repo#1 comment' 2>&1)" || [[ -n "$out" ]] \
    || [[ -e "$test_root/missing" ]]; then
    fail "log.sh without /logs failed, printed or created it: $out"
fi

# A read-only /logs (skipped where it stays writable, as for a real root): exits 0 and prints nothing.
mkdir "$test_root/ro" && chmod a-w "$test_root/ro"
if [[ ! -w "$test_root/ro" ]]; then
    export AI_ENV_SKILLS_LOG="$test_root/ro/ai-env-skills.log"
    if ! out="$("$script" ERROR stand-by.scan failed 2>&1)" || [[ -n "$out" ]]; then
        fail "log.sh with a read-only /logs failed or printed: $out"
    fi
fi

finish 'Run log tests passed.'
