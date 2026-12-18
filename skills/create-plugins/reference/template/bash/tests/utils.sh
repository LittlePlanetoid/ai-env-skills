#!/usr/bin/env bash
# Helpers shared by the test scripts. Source it; do not run it.

failures=0
# Keeps the scripts under test out of the real run log, /logs/<name>.log.
export <NAME>_LOG=/dev/null

# Records a failed check without stopping, so one run reports every failure.
fail() {
    printf 'FAIL: %s\n' "$1" >&2
    failures=$((failures + 1))
}

# Exits with an error if any check failed, otherwise prints its argument.
finish() {
    if ((failures > 0)); then
        printf '%d check(s) failed.\n' "$failures" >&2
        exit 1
    fi
    printf '%s\n' "$1"
}
