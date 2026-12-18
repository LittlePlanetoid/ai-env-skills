#!/usr/bin/env bash
# Tests the stand-by skill's priorities.sh with a mock gh: seed, append (a
# quote in the title), failures that must keep the file, and the ask check.
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
script="$repo_root/skills/stand-by/scripts/priorities.sh"
# shellcheck source=tests/utils.sh
source "$repo_root/tests/utils.sh"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

# Mock gh: the search holds o/r#1 (feat, high) and o/r#2 (no type, low); an
# issue's title has a quote in it. GH_FAIL makes every call fail.
mkdir -p "$test_root/bin"
cat >"$test_root/bin/gh" <<'MOCK'
#!/usr/bin/env bash
[[ -z "${GH_FAIL:-}" ]] || exit 1
case "$*" in
    *search/issues*) jq "${@: -1}" <<'JSON' ;;
{"items": [
  {"repository_url": "https://api.github.com/repos/o/r", "number": 1, "title": "one",
   "labels": [{"name": "type::feat"}, {"name": "priority::high"}]},
  {"repository_url": "https://api.github.com/repos/o/r", "number": 2, "title": "two",
   "labels": [{"name": "priority::low"}, {"name": "bug"}]}]}
JSON
    *repos/o/r/issues/*) echo "it's \"quoted\"" ;;
    *) exit 1 ;;
esac
MOCK
chmod +x "$test_root/bin/gh"
export PATH="$test_root/bin:$PATH" HOME="$test_root/home"
file="$HOME/.claude/ai-env/priorities.json"

if GH_FAIL=1 bash "$script" seed me || [[ -e "$file" || -e "$file.tmp" ]]; then
    fail 'A failed seed wrote a file.'
fi
bash "$script" seed me
if ! jq -e '. == [{repo: "o/r", number: 1, title: "one", type: "feat", set: null, now: "high"},
        {repo: "o/r", number: 2, title: "two", type: null, set: null, now: "low"}]' "$file" >/dev/null; then
    fail "Seed wrote: $(cat "$file")"
fi
before="$(cat "$file")"
bash "$script" seed me
if [[ "$(cat "$file")" != "$before" ]]; then
    fail 'A second seed replaced the existing file.'
fi

bash "$script" append o/r 3 '' medium low
if ! jq -e '.[-1] == {repo: "o/r", number: 3, title: "it'\''s \"quoted\"", type: null, set: "medium", now: "low"}' "$file" >/dev/null \
    || [[ "$(jq length "$file")" != 3 ]]; then
    fail "Append with a quote in the title wrote: $(jq -c '.[-1]' "$file")"
fi
before="$(cat "$file")"
if GH_FAIL=1 bash "$script" append o/r 4 bug low high || [[ "$(cat "$file")" != "$before" || -e "$file.tmp" ]]; then
    fail 'A failed append changed the file or left a .tmp.'
fi
if bash "$script" append o/r 4 bug 2>/dev/null; then
    fail 'Append with missing arguments did not fail.'
fi

if [[ "$(bash "$script" check)" != false ]]; then
    fail 'One correction was taken as time to ask.'
fi
bash "$script" append o/r 5 feat medium low
bash "$script" append o/r 6 bug medium low
if [[ "$(bash "$script" check)" != false ]]; then
    fail 'Three corrections with different types were taken as time to ask.'
fi
bash "$script" append o/r 7 '' medium low
if [[ "$(bash "$script" check)" != false ]]; then
    fail 'Two corrections sharing type, set and now were taken as time to ask.'
fi
bash "$script" append o/r 8 '' medium low
if [[ "$(bash "$script" check)" != true ]]; then
    fail 'Three corrections sharing type, set and now did not ask.'
fi
bash "$script" asked
if [[ "$(cat "$HOME/.claude/ai-env/priorities-asked")" != 5 || "$(bash "$script" check)" != false ]]; then
    fail 'Asked did not record the count, or check still says true after it.'
fi

rm -f "$file" "$HOME/.claude/ai-env/priorities-asked"
if [[ "$(bash "$script" check)" != false ]]; then
    fail 'With no file, check did not print false.'
fi

finish 'All priorities tests passed.'
