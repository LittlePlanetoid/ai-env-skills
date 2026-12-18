#!/usr/bin/env bash
# Usage: start.sh <state file> [--force]
# The mechanics of starting stand-by (step 1), after the CronList check:
# refuses while another stand-by on this machine is live, writes or completes
# the state file, and writes the heartbeat. Prints one line: `started`, or
# `running <lastScan>` (exit 2) when another stand-by's heartbeat is fresh.
# --force (the user's "start anyway") starts even then. Exits 1 on an error.
set -uo pipefail
state="${1:?usage: start.sh <state file> [--force]}"
force="${2:-}"
heartbeat="$HOME/.cache/ai-env/stand-by-heartbeat.json"
now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Another stand-by is live while its heartbeat is younger than its interval
# (5 if it has none) plus 5 minutes.
if [[ "$force" != --force && -r "$heartbeat" ]]; then
    mine="$(jq -r '.id // empty' "$state" 2>/dev/null)"
    # `|`, not a tab: bash merges runs of tabs, so an empty field would shift.
    IFS='|' read -r id last interval < <(jq -r '"\(.id // "")|\(.lastScan // "")|\(.interval // 5)"' "$heartbeat" 2>/dev/null)
    if [[ -n "${id:-}" && "$id" != "$mine" && -n "${last:-}" ]] \
        && (($(date -u +%s) - $(date -u -d "$last" +%s 2>/dev/null || echo 0) < (interval + 5) * 60)); then
        printf 'running %s\n' "$last"
        exit 2
    fi
fi

if [[ -e "$state" ]]; then
    # Kept as it is, with this session's id and any list it lacks.
    jq --arg id "${CLAUDE_CODE_SESSION_ID:-}" '(if $id != "" then .id = $id else . end)
        | .asked //= [] | .prs //= [] | .prioritised //= [] | .typeAsked //= []' "$state" >"$state.$$" \
        && mv "$state.$$" "$state" || { rm -f "$state.$$"; echo 'start failed: state file'; exit 1; }
else
    login="$(gh api user --jq .login)" && [[ -n "$login" ]] || { echo 'start failed: user'; exit 1; }
    id="${CLAUDE_CODE_SESSION_ID:-$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')}"
    mkdir -p "$(dirname -- "$state")"
    # An empty lastScan makes the first scan read every open comment.
    jq -n --arg id "$id" --arg login "$login" '{id: $id, login: $login, lastScan: "", queue: [],
        working: null, mine: [], asked: [], prs: [], prioritised: [], typeAsked: [], seen: []}' >"$state" \
        || { echo 'start failed: state file'; exit 1; }
fi

mkdir -p "${heartbeat%/*}"
jq -n --arg id "$(jq -r .id "$state")" --arg now "$now" '{id: $id, lastScan: $now, interval: 60}' \
    >"$heartbeat.$$" && mv "$heartbeat.$$" "$heartbeat" || { rm -f "$heartbeat.$$"; echo 'start failed: heartbeat'; exit 1; }
echo started
