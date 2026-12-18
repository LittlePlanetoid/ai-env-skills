#!/usr/bin/env bash
# Tests scripts/log.sh: one line per call in the format, and silence with no
# usable /logs.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/scripts/log.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'chmod -R u+w "$test_root"; rm -rf "$test_root"' EXIT

export <NAME>_LOG="$test_root/logs/<name>.log"
mkdir "$test_root/logs"
"$script" INFO run.start 'owner/repo#1'
"$script" WARN run.step $'owner/repo#1 a\r\nb'
"$script" ERROR run.end
time_re='[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z'
if ! grep -Eq "^$time_re INFO run\.start owner/repo#1$" "$<NAME>_LOG" \
    || [[ "$(cut -d' ' -f2- "$<NAME>_LOG")" != "INFO run.start owner/repo#1
INFO run.step owner/repo#1 a  b
ERROR run.end" ]]; then
    fail "log.sh did not append the lines in the format: $(cat "$<NAME>_LOG")"
fi

# A missing or read-only /logs: no output, exit 0, nothing created.
export <NAME>_LOG="$test_root/missing/<name>.log"
if [[ -n "$("$script" INFO run.start 2>&1)" ]] || [[ -e "$test_root/missing" ]]; then
    fail 'log.sh printed something or created the missing folder.'
fi
chmod a-w "$test_root/logs"
export <NAME>_LOG="$test_root/logs/new.log"
if ! "$script" INFO run.start || [[ -e "$<NAME>_LOG" ]]; then
    fail 'log.sh failed or wrote into a read-only folder.'
fi

finish 'Run log tests passed.'
