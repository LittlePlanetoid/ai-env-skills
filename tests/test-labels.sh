#!/usr/bin/env bash
# Tests the release skill's labels.sh with a mock gh.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/skills/release/scripts/labels.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

# Mock gh: logs its arguments to GH_LOG. The repository has the old labels
# `bug`, `Waiting for review` (a case variant), `working` and `enhancement`,
# the new `priority::high` and the unrelated `wontfix`; its open issues are
# run through the script's --jq filter with jq. owner/both has `working` and
# `state::working`.
mkdir -p "$test_root/bin"
cat >"$test_root/bin/gh" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$GH_LOG"
case "$*" in
    "api --paginate repos/owner/project/labels?per_page=100 --jq .[].name")
        printf '%s\n' bug 'Waiting for review' working enhancement priority::high wontfix ;;
    "api --paginate repos/owner/both/labels?per_page=100 --jq .[].name")
        printf '%s\n' working state::working ;;
    "api --paginate repos/owner/project/issues?state=open&per_page=100 --jq "*)
        jq "${@: -1}" <<'JSON' ;;
[
  {"number": 1, "labels": []},
  {"number": 2, "labels": [{"name": "bug"}]},
  {"number": 3, "labels": [{"name": "state::working"}]},
  {"number": 4, "labels": [{"name": "state::plan proposed"}, {"name": "type::bug"}]},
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

for created in 'state::not started' 'state::plan proposed' 'state::stopped' 'type::docs' 'type::chore' 'priority::low'; do
    if ! grep -Fq "api repos/owner/project/labels -f name=$created -f color=" "$log"; then
        fail "The script did not create the \`$created\` label."
    fi
done
for renamed in 'Waiting%20for%20review|state::waiting for review' 'working|state::working' 'bug|type::bug' 'enhancement|type::feat' 'priority::high|priority::high'; do
    IFS='|' read -r old new <<<"$renamed"
    if ! grep -q "^api -X PATCH repos/owner/project/labels/$old -f new_name=$new -f color=" "$log" \
        || grep -Fq "labels -f name=$new " "$log"; then
        fail "The script did not rename \`$old\` to \`$new\` in place, or added a second one."
    fi
done
if grep -Fq wontfix <(grep -v -- --paginate "$log"); then
    fail 'The script touched the unrelated `wontfix` label.'
fi

# Both the old `working` and the new `state::working` exist: the new one is
# updated, the old one left alone, and no third one is created.
both_log="$test_root/both-log"
if ! env PATH="$test_root/bin:$PATH" GH_LOG="$both_log" "$script" owner/both >/dev/null 2>&1; then
    fail 'The script failed when both `working` and `state::working` exist.'
fi
if ! grep -q '^api -X PATCH repos/owner/both/labels/state::working -f new_name=state::working ' "$both_log" \
    || grep -q 'labels/working \|labels -f name=state::working ' "$both_log"; then
    fail 'The script touched the old `working` label or added a second `state::working`.'
fi

labelled="$(sed -n 's|^api repos/owner/project/issues/\([0-9]*\)/labels -f labels\[\]=state::not started --silent$|\1|p' "$log" | tr '\n' ' ')"
if [[ "$labelled" != '1 2 ' ]]; then
    fail "The script added \`state::not started\` to issues '$labelled', expected '1 2 '."
fi

finish 'Workflow labels tests passed.'
