#!/usr/bin/env bash
# Usage: scan.sh <state file> [--full] (never posts or labels)
# The read-only part of a stand-by scan: prints one line per thing a scan
# would act on, and nothing when there is none, so the hourly job loads the
# full stand-by skill only when there is work. When it prints nothing it moves
# the state's `lastScan` and the heartbeat on, as a full scan would.
# --full prints instead the search results the scan's steps act on, one row
# per item: query, <owner>/<repo>#<number>, pr or issue, native type,
# updated_at, labels (comma-separated), title; each query's rows highest
# priority first. Queries: unlabelled, untyped, unprioritised, unplanned,
# working, queued (oldest first within a priority), plans, activity (every
# open item on the first scan). It changes nothing.
# Exits 1, printing an error line, when a call fails: the job then runs the
# full scan, which reports the failure.
set -uo pipefail
state="${1:?usage: scan.sh <state file> [--full]}"
mode="${2:-}"
heartbeat="$HOME/.cache/ai-env/stand-by-heartbeat.json"
labels="$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/../../release/scripts/labels.sh"

fail() { printf 'scan failed: %s\n' "$1"; exit 1; }
# Search issues of the user; prints "<owner>/<repo>#<number>\t<type>" rows.
search() {
    gh api -X GET search/issues -f per_page=100 -f q="user:$login is:issue is:open archived:false $1" \
        --jq '.items[] | "\(.repository_url | sub(".*/repos/"; ""))#\(.number)\t\(.type.name // "")"' \
        || fail "search $1"
}
# Whether item $1 ("<owner>/<repo>#<number>") is named in state list $2.
# Entries are "<owner>/<repo>#<number>" strings, or objects holding one or
# `repo` and `number` (`typeAsked`).
listed() {
    jq -e --arg at "$1" --arg key "$2" 'any(.[$key][]?; (tojson | contains($at + "\""))
        or (type == "object" and "\(.repo)#\(.number)" == $at))' "$state" >/dev/null
}
# Terms excluding every label of one kind (state, type or priority).
without() { "$labels" --list "$1" | sed 's/.*/-label:"&"/' | paste -sd' '; }
label() { "$labels" --list "$1" | grep -- "::$2\$"; }
# --full: prints one row per item of the search "$2" as query "$1". Extra gh
# arguments follow; a jq filter on each item comes from $filter.
rows() {
    local query="$1" terms="$2" high medium low
    shift 2
    high="$(label priority high)" medium="$(label priority medium)" low="$(label priority low)"
    gh api -X GET search/issues -f per_page=100 "$@" -f q="user:$login is:open archived:false $terms" \
        --jq ".items | sort_by([.labels[].name] | if index(\"$high\") then 0 elif index(\"$medium\") then 1
            elif index(\"$low\") then 2 else 3 end) | .[] | ${filter:-.}
            | [\"$query\", \"\\(.repository_url | sub(\".*/repos/\"; \"\"))#\\(.number)\",
               (if .pull_request then \"pr\" else \"issue\" end), (.type.name // \"\"), .updated_at,
               ([.labels[].name] | join(\",\")), (.title | gsub(\"[\\t\\n]\"; \" \"))] | @tsv" \
        || fail "search $query"
}

[[ -r "$state" ]] || fail "no state file"
login="$(jq -r '.login // empty' "$state")"
[[ -n "$login" ]] || login="$(gh api user --jq .login)" || fail "user"
now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
last="$(jq -r '.lastScan // ""' "$state")"
# Search lags behind: look back 10 minutes; `seen` drops repeats.
since="$(date -u -d "${last:-$now} - 10 minutes" +%Y-%m-%dT%H:%M:%SZ)"
working="$(jq -r '.working | if type == "object" then .issue // empty else . // empty end' "$state")"
out=()
if [[ "$mode" == --full ]]; then
    not_started="label:\"$(label state 'not started')\""
    rows unlabelled "is:issue $(without state)"
    rows untyped "is:issue author:$login created:>=$since $(without type)"
    rows unprioritised "is:issue author:$login created:>=$since $(without priority)"
    # The second search finds issues just labelled, which search shows late.
    claude=''
    if [[ -n "${CLAUDE_GH_TOKEN:-}" ]]; then
        claude="$(GH_TOKEN="$CLAUDE_GH_TOKEN" gh api user --jq .login)" || fail "claude user"
    fi
    for terms in "$not_started" "$(without state)"; do
        rows unplanned "is:issue -linked:pr $terms${claude:+ -author:$claude}"
    done
    # Issues the dev skill moved from a QA ticket, opened by Claude's account.
    [[ -z "$claude" ]] || filter='select(.body // "" | startswith("Moved from QA-"))' \
        rows unplanned "is:issue -linked:pr $not_started author:$claude \"Moved from QA-\" in:body"
    rows working "is:issue label:\"$(label state working)\""
    rows queued "is:issue label:\"$(label state queued)\"" -f sort=created -f order=asc
    rows plans "is:issue label:\"$(label state 'plan proposed')\""
    if [[ -n "$last" ]]; then
        rows activity "updated:>=$since"
    else
        rows activity "" --paginate
    fi
    exit 0
fi

# The first scan reads every open comment: always the full skill.
[[ -n "$last" ]] || out+=("first scan")

# Step 3: the work in progress ended (issue closed or stopped, PR closed or
# waiting for review), or another session's issue is labelled working.
if [[ -n "$working" ]]; then
    for item in "$working" "$(jq -r --arg at "${working%#*}" '.working.pr // empty | "\($at)#\(.)"' "$state" 2>/dev/null)"; do
        [[ "$item" == */*#* ]] || continue
        gh api "repos/${item%#*}/issues/${item##*#}" --jq \
            '.state == "closed" or any(.labels[].name; endswith("::stopped") or endswith("::waiting for review"))' \
            2>/dev/null | grep -qx true && out+=("$item working ended")
    done
fi
while IFS=$'\t' read -r item _; do
    [[ -n "$item" && "$item" != "$working" ]] || continue
    listed "$item" mine || listed "$item" asked || out+=("$item labelled working")
done < <(search "label:\"$(label state working)\"")

# Step 6: an approved plan waits (in `queue`, or labelled queued for a new
# session) and nothing is in development.
queued=''
jq -e '(.queue // []) | length > 0' "$state" >/dev/null && queued=1
if [[ -z "$queued" ]]; then
    found="$(search "label:\"$(label state queued)\"")" || { printf '%s\n' "$found"; exit 1; }
    [[ -z "$found" ]] || queued=1
fi
[[ -n "$working" || -z "$queued" ]] || out+=("queue waiting")

# Step 4: issues to label, type or plan.
while IFS=$'\t' read -r item _; do [[ -n "$item" ]] && out+=("$item no state label"); done \
    < <(search "$(without state)")
for kind in type priority; do
    while IFS=$'\t' read -r item _; do [[ -n "$item" ]] && out+=("$item no $kind label"); done \
        < <(search "author:$login created:>=$since $(without "$kind")")
done
idle=''
[[ -n "$working" || -n "$queued" ]] || idle=1
while IFS=$'\t' read -r item type; do
    [[ -n "$item" ]] || continue
    [[ -n "$type" ]] || listed "$item" typeAsked || out+=("$item no issue type")
    listed "$item" mine && continue
    # "<login>\t<first line>" of each comment, oldest first.
    comments="$(gh api "repos/${item%#*}/issues/${item##*#}/comments?per_page=100" --paginate \
        --jq '.[] | [.user.login, (.body | split("\n")[0])] | @tsv')" || fail "comments $item"
    cut -f2 <<<"$comments" | grep -q '^🤖' || { out+=("$item to plan"); continue; }
    newest="$(awk -F'\t' -v l="$login" '$1 == l { b = $2 } END { print b }' <<<"$comments")"
    # Idle planning (step 4): one waiting on a 🤖 Question is skipped.
    [[ -n "$idle" && "$newest" != "🤖 Question"* ]] && out+=("$item to plan when idle")
done < <(search "-linked:pr label:\"$(label state 'not started')\"")

# Step 5: the user's comments, reviews and review-thread comments not in `seen`.
mine='select(.user.login == $login and (.body // "") != "" and (.body | startswith("🤖") | not)) | .node_id'
items="$(gh api -X GET search/issues -f per_page=100 -f q="user:$login is:open archived:false updated:>=$since" \
    --jq '.items[] | [(.repository_url | sub(".*/repos/"; "")), .number, (.pull_request != null)] | @tsv')" \
    || fail "activity"
while IFS=$'\t' read -r repo number pr; do
    [[ -n "$repo" ]] || continue
    ids="$(gh api "repos/$repo/issues/$number/comments?since=$since&per_page=100" \
        | jq -r --arg login "$login" ".[] | $mine")" || fail "comments $repo#$number"
    if [[ "$pr" == true ]]; then
        ids+=$'\n'"$(gh api "repos/$repo/pulls/$number/reviews?per_page=100" | jq -r --arg login "$login" --arg since "$since" \
            '.[] | select(.user.login == $login and (.submitted_at // "") >= $since
                and ((.body // "") != "" or .state == "APPROVED") and ((.body // "") | startswith("🤖") | not)) | .node_id')" \
            || fail "reviews $repo#$number"
        ids+=$'\n'"$(gh api "repos/$repo/pulls/$number/comments?since=$since&per_page=100" \
            | jq -r --arg login "$login" ".[] | $mine")" || fail "threads $repo#$number"
    fi
    while IFS= read -r id; do
        [[ -n "$id" ]] && ! jq -e --arg id "$id" '(.seen // []) | index($id)' "$state" >/dev/null \
            && out+=("$repo#$number user comment")
    done <<<"$ids"
done <<<"$items"

# Learned priorities: a priority stand-by set was changed, or the issue closed.
while IFS=$'\t' read -r repo number set; do
    [[ -n "$repo" ]] || continue
    gh api "repos/$repo/issues/$number" \
        --jq ".state == \"closed\" or ([.labels[].name | select(test(\"^priority::\")) | sub(\".*::\"; \"\")] != [\"$set\"])" \
        2>/dev/null | grep -qx true && out+=("$repo#$number priority to learn")
done < <(jq -r '.prioritised // [] | .[] | [.repo, .number, .set] | @tsv' "$state")

if ((${#out[@]})); then
    printf '%s\n' "${out[@]}" | sort -u
    exit 0
fi
# Nothing to do: move lastScan and the heartbeat on, as a full scan would.
jq --arg now "$now" '.lastScan = $now' "$state" >"$state.$$" && mv "$state.$$" "$state" || rm -f "$state.$$"
id="$(jq -r '.id // empty' "$state")"
if [[ -n "$id" ]] && { [[ ! -e "$heartbeat" ]] || [[ "$(jq -r '.id // empty' "$heartbeat")" == "$id" ]]; }; then
    mkdir -p "${heartbeat%/*}"
    jq -n --arg id "$id" --arg now "$now" '{id: $id, lastScan: $now, interval: 60}' >"$heartbeat.$$" \
        && mv "$heartbeat.$$" "$heartbeat" || rm -f "$heartbeat.$$"
fi
