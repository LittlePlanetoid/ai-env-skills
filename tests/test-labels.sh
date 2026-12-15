#!/usr/bin/env bash
# Tests the release skill's labels.sh with a mock gh.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/skills/release/scripts/labels.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

# Mock gh: logs its arguments to GH_LOG. The repository has the labels
# `bug`, `Waiting for review` (a case variant) and `working`; its open
# issues are run through the script's --jq filter with jq.
mkdir -p "$test_root/bin"
cat >"$test_root/bin/gh" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$GH_LOG"
case "$*" in
    "api --paginate repos/owner/project/labels?per_page=100 --jq .[].name")
        printf '%s\n' bug 'Waiting for review' working ;;
    "api --paginate repos/owner/project/issues?state=open&per_page=100 --jq "*)
        jq "${@: -1}" <<'JSON' ;;
[
  {"number": 1, "labels": []},
  {"number": 2, "labels": [{"name": "bug"}]},
  {"number": 3, "labels": [{"name": "working"}]},
  {"number": 4, "labels": [{"name": "plan proposed"}, {"name": "bug"}]},
  {"number": 5, "labels": [], "pull_request": {}}
]
JSON
esac
MOCK
chmod +x "$test_root/bin/gh"

log="$test_root/log"
if ! env PATH="$test_root/bin:$PATH" GH_LOG="$log" "$script" owner/project >/dev/null 2>&1; then
    fail 'The script failed.'
fi

for created in 'not started' 'plan proposed' 'stopped'; do
    if ! grep -Fq "api repos/owner/project/labels -f name=$created -f color=" "$log"; then
        fail "The script did not create the \`$created\` label."
    fi
done
if ! grep -Fqx 'api -X PATCH repos/owner/project/labels/Waiting%20for%20review -f new_name=waiting for review -f color=ff6a00 -f description=PR ready, waiting for review --silent' "$log" \
    || grep -Fq 'labels -f name=waiting for review' "$log"; then
    fail 'The script did not rename the case variant of `waiting for review`, or added a second one.'
fi
if ! grep -Fqx 'api -X PATCH repos/owner/project/labels/working -f new_name=working -f color=1d76db -f description=Claude is working on it --silent' "$log"; then
    fail 'The script did not update the existing `working` label.'
fi

labelled="$(sed -n 's|^api repos/owner/project/issues/\([0-9]*\)/labels -f labels\[\]=not started --silent$|\1|p' "$log" | tr '\n' ' ')"
if [[ "$labelled" != '1 2 ' ]]; then
    fail "The script added \`not started\` to issues '$labelled', expected '1 2 '."
fi

finish 'Workflow labels tests passed.'
