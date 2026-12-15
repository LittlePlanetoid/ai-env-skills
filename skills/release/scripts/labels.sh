#!/usr/bin/env bash
# Usage: labels.sh <owner>/<repo>
# Creates or updates the workflow labels (state::, type::, priority::) on a
# repository (needs write access), renaming each old name in place so issues
# keep it, and adds `state::not started` to every open issue that has no
# state:: label.
set -Eeuo pipefail
repo="${1:?usage: labels.sh <owner>/<repo>}"

# name|color|description|old name
labels=(
    'state::not started|ededed|New issue, no plan yet|not started'
    'state::plan proposed|fbca04|A plan waits for "ok for plan"|plan proposed'
    'state::working|1d76db|Claude is working on it|working'
    'state::waiting for review|ff6a00|PR ready, waiting for review|waiting for review'
    'state::stopped|b60205|Work stopped before review|stopped'
    'type::bug|d73a4a|Something does not work|bug'
    'type::feat|a2eeef|New feature or request|enhancement'
    'type::docs|0075ca|Documentation|documentation'
    'type::refactor|c5def5|Code change without new behaviour|'
    'type::ci|5319e7|CI and build|'
    'type::chore|cfd3d7|Maintenance|'
    'priority::low|c2e0c6|Low priority|'
    'priority::medium|fbca04|Medium priority|'
    'priority::high|b60205|High priority|'
)

existing="$(gh api --paginate "repos/$repo/labels?per_page=100" --jq '.[].name')"
names=""
for label in "${labels[@]}"; do
    IFS='|' read -r name color description old <<<"$label"
    [[ "$name" == state::* ]] && names+="\"$name\","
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
    --jq ".[] | select(.pull_request == null and (any(.labels[].name; IN(${names%,})) | not)) | .number")"
for number in $unlabelled; do
    gh api "repos/$repo/issues/$number/labels" -f 'labels[]=state::not started' --silent
done
printf 'Workflow labels set on %s.\n' "$repo"
