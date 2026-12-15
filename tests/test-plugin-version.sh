#!/usr/bin/env bash
# Tests that the plugin version is the newest released version in CHANGELOG.md.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"

plugin_version="$(jq -r .version "$repo_root/.claude-plugin/plugin.json")"
changelog_version="$(sed -n 's/^## \[\([0-9][0-9.]*\(-[0-9A-Za-z.]*\)\?\)\].*/\1/p; T; q' "$repo_root/CHANGELOG.md")"
if [[ -z "$changelog_version" ]]; then
    fail 'No released version in CHANGELOG.md.'
elif [[ "$plugin_version" != "$changelog_version" ]]; then
    fail "The plugin version is '$plugin_version', expected '$changelog_version' from CHANGELOG.md."
fi

finish 'Plugin version tests passed.'
