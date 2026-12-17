#!/usr/bin/env bash
# Helpers shared by the test scripts. Source it; do not run it.

failures=0
# Keeps the scripts under test out of the real run log, /logs/ai-env-skills.log.
export AI_ENV_SKILLS_LOG=/dev/null

# Records a failed check without stopping, so one run reports every failure.
fail() {
    printf 'FAIL: %s\n' "$1" >&2
    failures=$((failures + 1))
}

# Exits with an error if any check failed, otherwise prints SUCCESS_MESSAGE.
finish() {
    if ((failures > 0)); then
        printf '%d check(s) failed.\n' "$failures" >&2
        exit 1
    fi
    printf '%s\n' "$1"
}
