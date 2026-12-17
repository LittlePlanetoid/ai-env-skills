#!/usr/bin/env bash
# usage.sh <transcript.jsonl> [since] - token usage per main-thread model call.
# since: optional UTC time (YYYY-MM-DDTHH:MM); only calls from then on are listed.
# Columns: time, trigger (what started the turn: scan, pr-loop (old release PR loop), agent-msg or user),
# input, cache_read, cache_write, output. Ends with a TOTAL line.
# One API call is written as several lines (one per content block): each message.id
# is counted once. Subagent (sidechain) lines are skipped.
set -euo pipefail
# Read-only: only a failure goes to the run log, without the transcript path (it holds the session id).
trap '((! $?)) || "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")/log.sh" ERROR usage.report failed 2>/dev/null || true' EXIT
f=${1:?usage: usage.sh <transcript.jsonl> [since]}
since=${2:-}
[[ -r $f ]] || { echo "usage.sh: cannot read $f" >&2; exit 1; }
jq -rs --arg since "$since" '
  def trig: .message.content | if type == "string" then . else (map(.text? // "") | join(" ")) end
    | if test("<command-name>/[^<]*stand-by</command-name>\\s*<command-args>scan") then "scan"
      elif test("^Scan [^\\n]*PR") then "pr-loop"
      elif startswith("Another Claude session") then "agent-msg"
      else "user" end;
  reduce (.[] | select(.isSidechain != true)) as $l ({t: "-", seen: {}, rows: []};
    if $l.type == "user" and ($l.message.content | type == "string" or any(.[]; .type == "text"))
         and ($l.isMeta != true or (($l | trig) | IN("pr-loop", "agent-msg")))  # meta = injected text; only PR loop prompts and agent messages start a turn
      then .t = ($l | trig)
    elif $l.type == "assistant" and $l.message.model != "<synthetic>"  # synthetic = local error notes, no API call
         and (.seen[$l.message.id] | not) and $l.timestamp >= $since
      then .seen[$l.message.id] = true
         | $l.message.usage as $u
         | .rows += [[$l.timestamp[0:19], .t, $u.input_tokens // 0, $u.cache_read_input_tokens // 0,
                      $u.cache_creation_input_tokens // 0, $u.output_tokens // 0]]
    else . end)
  | .rows as $r
  | (["time", "trigger", "input", "cache_read", "cache_write", "output"] | @tsv),
    ($r[] | @tsv),
    (["TOTAL", "\($r | length) calls"] + [range(2; 6) as $i | $r | map(.[$i]) | add // 0] | @tsv)
' "$f"
