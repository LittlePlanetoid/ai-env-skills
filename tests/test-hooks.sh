#!/usr/bin/env bash
# Tests the plugin's SessionStart hook that prints the token rules.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"

if ! command=$(jq -er '.hooks.SessionStart[0].hooks[0].command' "$repo_root/hooks/hooks.json"); then
    fail 'hooks/hooks.json does not parse or has no SessionStart command.'
elif ! output=$(CLAUDE_PLUGIN_ROOT="$repo_root" bash -c "$command"); then
    fail "The SessionStart command failed: $command"
elif [[ "$output" != "$(cat "$repo_root/hooks/token-rules.md")" ]]; then
    fail 'The SessionStart command did not print hooks/token-rules.md.'
fi

finish 'Hook tests passed.'
