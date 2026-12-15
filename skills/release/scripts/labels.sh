#!/usr/bin/env bash
# Usage: labels.sh <owner>/<repo>
# Creates or updates the five workflow labels on a repository (needs write
# access) and adds `not started` to every open issue that has none of them.
set -Eeuo pipefail
repo="${1:?usage: labels.sh <owner>/<repo>}"

labels=(
    'not started|ededed|New issue, no plan yet'
    'plan proposed|fbca04|A plan waits for "ok for plan"'
    'working|1d76db|Claude is working on it'
    'waiting for review|ff6a00|PR ready, waiting for review'
    'stopped|b60205|Work stopped before review'
)

existing="$(gh api --paginate "repos/$repo/labels?per_page=100" --jq '.[].name')"
names=""
for label in "${labels[@]}"; do
    IFS='|' read -r name color description <<<"$label"
    names+="\"$name\","
    # A label that differs only in case is renamed, not added a second time.
    current="$(grep -Fixm1 -- "$name" <<<"$existing" || true)"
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
    gh api "repos/$repo/issues/$number/labels" -f 'labels[]=not started' --silent
done
printf 'Workflow labels set on %s.\n' "$repo"
