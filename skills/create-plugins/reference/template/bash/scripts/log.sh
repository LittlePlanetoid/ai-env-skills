#!/usr/bin/env bash
# Usage: log.sh <INFO|ERROR> <event> <detail...>
# Appends "<UTC time> <level> <event> <detail>" as one line to the run log,
# /logs/<name>.log (<NAME>_LOG overrides it, for tests). /logs is provided by
# AI_env and never created here: when it is missing or read-only, the line is
# dropped. Never prints, always exits 0. Log only repo names, issue and PR
# numbers, labels and events: no tokens, names, links or text.
level=INFO; [[ "${1:-}" == ERROR ]] && level=ERROR
line="$(date -u +%Y-%m-%dT%H:%M:%SZ) $level ${2:--}${3:+ ${*:3}}"
printf '%s\n' "${line//[$'\r\n']/ }" 2>/dev/null >>"${<NAME>_LOG:-/logs/<name>.log}"
exit 0
