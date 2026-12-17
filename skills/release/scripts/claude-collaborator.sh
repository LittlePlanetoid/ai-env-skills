#!/usr/bin/env bash
# Usage: claude-collaborator.sh <owner>/<repo>
# Adds Claude's account (CLAUDE_GH_TOKEN) as a collaborator with write access
# on a repository the user (GH_TOKEN) owns, and accepts the invitation.
set -Eeuo pipefail
repo="${1:?usage: claude-collaborator.sh <owner>/<repo>}"
# The plugin's run log; never fails, even with log.sh missing.
log() { "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/../../../scripts/log.sh" "$@" 2>/dev/null || true; }
trap '((! $?)) || log ERROR release.collaborator "$repo failed"' EXIT
: "${GH_TOKEN:?GH_TOKEN (your token) is not set}"
: "${CLAUDE_GH_TOKEN:?CLAUDE_GH_TOKEN (Claude account token) is not set}"

user="$(gh api user --jq .login)"
claude="$(GH_TOKEN="$CLAUDE_GH_TOKEN" gh api user --jq .login)"
owner="${repo%%/*}"
if [[ "${owner,,}" != "${user,,}" ]]; then
    printf '%s is not owned by %s; act there as %s.\n' "$repo" "$user" "$user" >&2
    exit 1
fi
if gh api "repos/$repo/collaborators/$claude" --silent 2>/dev/null; then
    printf '%s already collaborates on %s.\n' "$claude" "$repo"
    exit 0
fi
gh api -X PUT "repos/$repo/collaborators/$claude" -f permission=push --silent
invitation="$(GH_TOKEN="$CLAUDE_GH_TOKEN" gh api user/repository_invitations \
    --jq ".[] | select(.repository.full_name | ascii_downcase == (\"$repo\" | ascii_downcase)) | .id")"
if [[ -z "$invitation" ]]; then
    printf 'No pending invitation for %s on %s.\n' "$claude" "$repo" >&2
    exit 1
fi
GH_TOKEN="$CLAUDE_GH_TOKEN" gh api -X PATCH "user/repository_invitations/$invitation" --silent
log INFO release.collaborator "$repo Claude account added"
printf '%s now collaborates on %s.\n' "$claude" "$repo"
