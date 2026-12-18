#!/usr/bin/env bash
# Tests scripts/gen-docs.sh: the reference lists every skill and every script,
# and the committed docs/reference.md is up to date.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
out="$(mktemp)"
trap 'rm -f "$out"' EXIT

bash "$repo_root/scripts/gen-docs.sh" "$out"
for f in "$repo_root"/skills/*/SKILL.md; do
    name="$(basename -- "$(dirname -- "$f")")"
    grep -q "^### \[$name\](" "$out" || fail "The reference does not list the skill $name."
done
for f in "$repo_root"/scripts/*.sh "$repo_root"/skills/*/scripts/*.sh; do
    path="${f#"$repo_root"/}"
    grep -Fq "### [\`$path\`]" "$out" || fail "The reference does not list the script $path."
done
if grep -q '^$' <(sed -n '/^```text$/{n;p}' "$out"); then
    fail 'A script has no header comment.'
fi
cmp -s "$out" "$repo_root/docs/reference.md" \
    || fail 'docs/reference.md is stale: run scripts/gen-docs.sh and commit it.'

finish 'Reference docs tests passed.'
