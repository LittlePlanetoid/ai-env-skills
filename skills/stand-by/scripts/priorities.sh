#!/usr/bin/env bash
# Usage: priorities.sh seed <login> | append <owner>/<repo> <number> <type> <set> <now> | check | asked
# The learned priorities file, ~/.claude/ai-env/priorities.json: a list of
# {repo, number, title, type, set, now}, where `now` is the priority the user
# gave and `set` the one stand-by had set (a correction), or null.
#   seed    writes it from the user's own issues with a priority label, only
#           when it does not exist yet (a failed query writes nothing).
#   append  adds one correction; the title is read from GitHub, and <type> is
#           empty for none.
#   check   prints `true` when the corrections since the last `asked` are 20
#           or more, or 3 of them share type, set and now; else `false`.
#   asked   records the current count of corrections as asked.
# A missing or empty file counts as empty; a failed write leaves no .tmp.
set -uo pipefail
dir="$HOME/.claude/ai-env"
file="$dir/priorities.json"
asked_file="$dir/priorities-asked"
labels="$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/../../release/scripts/labels.sh"

# Writes $1 to the file through a .tmp; empty (a failed command) writes nothing.
save() {
    [[ -n "$1" ]] || exit 1
    printf '%s\n' "$1" >"$file.tmp" && mv "$file.tmp" "$file" || { rm -f "$file.tmp"; exit 1; }
}
# A jq list of the label names of one kind: "a","b".
names() { "$labels" --list "$1" | sed 's/.*/"&"/' | paste -sd,; }
corrections() { jq '[.[]? | select(.set != null)]' "$file" 2>/dev/null || echo '[]'; }

case "${1:-}" in
    seed)
        login="${2:?usage: priorities.sh seed <login>}"
        [[ -s "$file" ]] && exit 0
        mkdir -p "$dir"
        priorities="$(names priority)" types="$(names type)"
        out="$(gh api -X GET search/issues -f per_page=100 \
            -f q="user:$login author:$login is:issue archived:false label:$priorities" \
            --jq "[.items[] | {repo: (.repository_url | sub(\".*/repos/\"; \"\")), number, title,
                type: (first(.labels[].name | select(IN($types)) | sub(\".*::\"; \"\")) // null), set: null,
                now: (first(.labels[].name | select(IN($priorities))) | sub(\".*::\"; \"\"))}]")" || exit 1
        save "$out" ;;
    append)
        (($# == 6)) || { echo 'usage: priorities.sh append <owner>/<repo> <number> <type> <set> <now>' >&2; exit 1; }
        title="$(gh api "repos/$2/issues/$3" --jq .title)" || exit 1
        mkdir -p "$dir"
        out="$({ cat "$file" 2>/dev/null; } | jq -n --arg repo "$2" --argjson number "$3" --arg title "$title" \
            --arg type "$4" --arg set "$5" --arg now "$6" \
            '([inputs] | add // []) + [{$repo, $number, $title, type: (if $type == "" then null else $type end), $set, $now}]')" || exit 1
        save "$out" ;;
    check)
        corrections | jq --argjson a "$(cat "$asked_file" 2>/dev/null || echo 0)" \
            '.[$a:] | length >= 20 or ([group_by([.type, .set, .now])[] | length] | max // 0) >= 3' ;;
    asked)
        mkdir -p "$dir"
        corrections | jq length >"$asked_file" ;;
    *) echo 'usage: priorities.sh seed <login> | append <owner>/<repo> <number> <type> <set> <now> | check | asked' >&2
        exit 1 ;;
esac
