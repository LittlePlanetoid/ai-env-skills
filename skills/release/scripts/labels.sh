#!/usr/bin/env bash
# Usage: labels.sh <owner>/<repo>
#        labels.sh --list [state|type|priority]
# Creates or updates the workflow labels of ../labels.json on a repository
# (needs write access), renaming each old name in place so issues keep it,
# and adds the state label whose role is "not started" to every open issue
# that has no state label. With --list, prints the label names of one kind, or
# all, one per line, without touching a repository.
set -Eeuo pipefail
here="$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")"
json="$here/../labels.json"
# The plugin's run log; never fails, even with log.sh missing.
log() { "$here/../../../scripts/log.sh" "$@" 2>/dev/null || true; }

if [[ "${1:-}" == --list ]]; then
    jq -r --arg kind "${2:-}" \
        'if $kind == "" then .[][].name elif has($kind) then .[$kind][].name
         else error("unknown kind: \($kind)") end' "$json"
    exit
fi
repo="${1:?usage: labels.sh <owner>/<repo> | --list [state|type|priority]}"
trap '((! $?)) || log ERROR release.labels "$repo failed"' EXIT

# name|color|description|old name
rows="$(jq -r '.[][] | [.name, .color, .description, .old] | join("|")' "$json")"
mapfile -t labels <<<"$rows"
states="$(jq -r '[.state[].name | tojson] | join(",")' "$json")"
not_started="$(jq -r '.state[] | select(.name | endswith("::not started")) | .name' "$json")"
[[ -n "$not_started" ]] || { echo 'labels.json has no "not started" state label.' >&2; exit 1; }

existing="$(gh api --paginate "repos/$repo/labels?per_page=100" --jq '.[].name')"
for label in "${labels[@]}"; do
    IFS='|' read -r name color description old <<<"$label"
    # The new name, else the old one, matched case-insensitively, is renamed
    # in place, not added a second time.
    current="$(grep -Fixm1 -- "$name" <<<"$existing" || true)"
    if [[ -z "$current" && -n "$old" ]]; then
        current="$(grep -Fixm1 -- "$old" <<<"$existing" || true)"
    fi
    if [[ -n "$current" ]]; then
        gh api -X PATCH "repos/$repo/labels/${current// /%20}" \
            -f new_name="$name" -f color="$color" -f description="$description" --silent
    else
        gh api "repos/$repo/labels" \
            -f name="$name" -f color="$color" -f description="$description" --silent
    fi
done

unlabelled="$(gh api --paginate "repos/$repo/issues?state=open&per_page=100" \
    --jq ".[] | select(.pull_request == null and (any(.labels[].name; IN($states)) | not)) | .number")"
for number in $unlabelled; do
    gh api "repos/$repo/issues/$number/labels" -f "labels[]=$not_started" --silent
    log INFO release.labels "$repo#$number +$not_started"
done
log INFO release.labels "$repo workflow labels set"
printf 'Workflow labels set on %s.\n' "$repo"
