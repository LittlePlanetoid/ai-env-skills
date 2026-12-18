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
run_log="$test_root/run.log"
if ! env PATH="$test_root/bin:$PATH" GH_LOG="$log" AI_ENV_SKILLS_LOG="$run_log" "$script" owner/project >/dev/null 2>&1; then
    fail 'The script failed.'
fi
# The run log holds each issue labelled and the end of the run, and nothing more.
if [[ "$(cut -d' ' -f2- "$run_log")" != "INFO release.labels owner/project#1 +state::not started
INFO release.labels owner/project#2 +state::not started
INFO release.labels owner/project workflow labels set" ]]; then
    fail "The run log holds: $(cat "$run_log")"
fi

for created in 'state::not started' 'state::plan proposed' 'state::queued' 'state::waiting for answer' 'state::stopped' 'type::docs' 'type::chore' 'priority::low'; do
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

# labels.json is the label database: three kinds, every entry with its four
# fields as strings, and --list prints its names, from any directory, with
# no gh call.
json="$repo_root/skills/release/labels.json"
if ! jq -e 'keys == ["priority", "state", "type"] and all(.[][];
        (keys == ["color", "description", "name", "old"]) and all(.[]; type == "string"))' \
        "$json" >/dev/null; then
    fail 'labels.json does not parse, or an entry lacks name, color, description or old.'
fi
list_log="$test_root/list-log"
for kind in '' state type priority; do
    expected="$(jq -r --arg kind "$kind" 'if $kind == "" then .[][].name else .[$kind][].name end' "$json")"
    if [[ "$(cd / && env PATH="$test_root/bin:$PATH" GH_LOG="$list_log" "$script" --list $kind)" != "$expected" ]]; then
        fail "\`labels.sh --list $kind\` does not print the names of labels.json."
    fi
done
if [[ -e "$list_log" ]]; then
    fail '`labels.sh --list` called gh.'
fi
if "$script" --list nope >/dev/null 2>&1; then
    fail '`labels.sh --list nope` did not fail.'
fi

# "not started" is found by its name, not its place in labels.json; without
# it the script stops before any gh call. A copy of the skill runs with an
# edited labels.json.
mkdir -p "$test_root/release/scripts"
cp "$script" "$test_root/release/scripts/"
moved_log="$test_root/moved-log"
jq '.state |= .[1:] + .[:1]' "$json" >"$test_root/release/labels.json"
env PATH="$test_root/bin:$PATH" GH_LOG="$moved_log" "$test_root/release/scripts/labels.sh" owner/project >/dev/null 2>&1 || true
if ! grep -Fxq 'api repos/owner/project/issues/1/labels -f labels[]=state::not started --silent' "$moved_log"; then
    fail 'With "not started" not first in labels.json, the script did not add it to unlabelled issues.'
fi
missing_log="$test_root/missing-log"
jq '.state |= map(select(.name != "state::not started"))' "$json" >"$test_root/release/labels.json"
if env PATH="$test_root/bin:$PATH" GH_LOG="$missing_log" "$test_root/release/scripts/labels.sh" owner/project >/dev/null 2>&1 \
    || [[ -e "$missing_log" ]]; then
    fail 'Without "not started" in labels.json, the script did not fail before any gh call.'
fi

# labels.sh run through a symlink still finds labels.json.
ln -s "$script" "$test_root/link"
if [[ "$("$test_root/link" --list state)" != "$(jq -r '.state[].name' "$json")" ]]; then
    fail '`labels.sh --list` through a symlink does not print the names of labels.json.'
fi

# The label names live only in labels.json: no skill text spells one out.
if grep -nE '\b(state|type|priority)::[[:alnum:]]' "$repo_root"/skills/*/SKILL.md >&2; then
    fail 'A SKILL.md writes a label name; name the role and take the name from labels.json.'
fi

finish 'Workflow labels tests passed.'
