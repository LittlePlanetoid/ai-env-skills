#!/usr/bin/env bash
# Usage: watch.sh (run by monitors/monitors.json; never posts)
# Every 2 minutes, while the stand-by heartbeat's `id` is this session's
# $CLAUDE_CODE_SESSION_ID, refreshes the heartbeat (`interval` 2) and prints
# one line per new item on the user's repositories: a comment, review or
# review-thread comment by the user not starting with 🤖, a new issue, or a
# closed or merged issue or PR. Prints nothing when idle or off. Items printed
# once are kept in a seen file, so each is printed only once.
set -uo pipefail
# Only stdout reaches the session: drop gh and jq errors so they never wake it.
exec 2>/dev/null
dir="$HOME/.cache/ai-env"
heartbeat="$dir/stand-by-heartbeat.json"
seen="$dir/stand-by-watch-${CLAUDE_CODE_SESSION_ID:-none}.seen"
since='' login=''
log="$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/../../../scripts/log.sh"

# Prints "<key>\t<line>" rows not in the seen file as lines, and records them.
report() {
    local key line
    while IFS=$'\t' read -r key line; do
        [[ -n "$key" ]] && ! grep -Fxq -- "$key" "$seen" 2>/dev/null || continue
        printf '%s\n' "$line"
        printf '%s\n' "$key" >>"$seen"
    done
}

# One check of the activity since $since; fails if the user or search call
# fails (a failed call on one item skips only that item).
poll() {
    local items repo number pr
    [[ -n "$login" ]] || login="$(gh api user --jq .login)" || return
    items="$(gh api -X GET search/issues -f per_page=100 \
        -f q="user:$login archived:false updated:>=$since")" || return
    jq -r --arg since "$since" '.items[] |
        "\(.repository_url | sub(".*/repos/"; ""))#\(.number)" as $at |
        (select(.state == "closed" and (.closed_at // "") >= $since) |
            ["closed:" + .html_url, "\($at) closed"]),
        (select(.pull_request == null and .created_at >= $since) |
            ["issue:" + .html_url, "\($at) new issue"]) | @tsv' <<<"$items" | report
    # The user's own items only: a 🤖 one is Claude's, even under the user's name.
    local mine='select(.user.login == $login and (.body // "") != "" and (.body | startswith("🤖") | not))'
    while IFS=$'\t' read -r repo number pr; do
        gh api "repos/$repo/issues/$number/comments?since=$since&per_page=100" |
            jq -r --arg login "$login" --arg at "$repo#$number" \
                ".[] | $mine | [.node_id, \"\(\$at) comment\"] | @tsv" | report
        [[ ${PIPESTATUS[0]} == 0 ]] || continue
        [[ "$pr" == true ]] || continue
        gh api "repos/$repo/pulls/$number/reviews?per_page=100" |
            jq -r --arg login "$login" --arg at "$repo#$number" --arg since "$since" \
                '.[] | select(.user.login == $login and (.submitted_at // "") >= $since
                    and ((.body // "") != "" or .state == "APPROVED") and ((.body // "") | startswith("🤖") | not))
                | [.node_id, "\($at) review \(.state)"] | @tsv' | report
        [[ ${PIPESTATUS[0]} == 0 ]] || continue
        gh api "repos/$repo/pulls/$number/comments?since=$since&per_page=100" |
            jq -r --arg login "$login" --arg at "$repo#$number" \
                ".[] | $mine | [.node_id, \"\(\$at) thread\"] | @tsv" | report
        [[ ${PIPESTATUS[0]} == 0 ]] || continue
    done < <(jq -r '.items[] | [(.repository_url | sub(".*/repos/"; "")), .number,
        (.pull_request != null)] | @tsv' <<<"$items")
}

mkdir -p "$dir"
parent="$PPID"
while true; do
    # The session is gone (this loop was orphaned): stop, so the heartbeat goes stale.
    kill -0 "$parent" 2>/dev/null || exit 0
    if [[ -n "${CLAUDE_CODE_SESSION_ID:-}" ]] \
        && [[ "$(jq -r '.id // empty' "$heartbeat" 2>/dev/null)" == "$CLAUDE_CODE_SESSION_ID" ]]; then
        now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
        # Stand-by may stop (deleting the heartbeat) meanwhile: never bring it back.
        jq --arg now "$now" '.lastScan = $now | .interval = 2' "$heartbeat" >"$heartbeat.$$" \
            && [[ -e "$heartbeat" ]] && mv "$heartbeat.$$" "$heartbeat" || rm -f "$heartbeat.$$"
        # Search lags behind: look back 10 minutes; the seen file drops repeats.
        next="$(date -u -d "$now - 10 minutes" +%Y-%m-%dT%H:%M:%SZ)"
        [[ -n "$since" ]] || since="$next"
        # One poll's lines are printed at once, so they arrive as one notification.
        # Run log: new items and failed polls only, never idle polls.
        if poll >"$dir/watch.$$"; then
            since="$next"
        else
            "$log" ERROR stand-by.watch "poll failed"
        fi
        while IFS= read -r item; do "$log" INFO stand-by.watch "$item"; done <"$dir/watch.$$"
        cat "$dir/watch.$$"; rm -f "$dir/watch.$$"
    else
        since=''
    fi
    sleep 120
done
