# Stand-by limits

What stand-by cannot see or do: facts for the user, never steps.

- Only stand-bys on this machine are detected, through the heartbeat
  `~/.cache/ai-env/stand-by-heartbeat.json`: one on another machine or in a
  cloud session is not. A stand-by whose session died stops counting its
  `interval` plus 5 minutes after the heartbeat's last write: 7 minutes if
  its watcher wrote it last, 65 if a scan did.
- Nothing watches open PRs while no stand-by is live: once it stops (its step 7
  lists only the open PRs in `prs`) or its session dies. Asking Claude to
  check a PR scans it once.
- The watcher wakes a scan only for the user's comments, reviews and
  review-thread comments, new issues and closed or merged items, within
  about 2 minutes (plus search lag). Anything else, such as an issue another
  session labels `<state:working>` (its step 3), waits for the hourly scan, and
  step 4's idle planning then takes one issue per hour.
- The watcher reads only the first 100 reviews of a PR (they cannot be
  filtered by date): on a PR with more, a new review wakes no scan.
- The watcher runs only in an interactive session in a trusted folder (not
  `claude -p`) and starts only once per session. It stays quiet, so
  stand-by scans only hourly, without `$CLAUDE_CODE_SESSION_ID`, when the
  session id changes (`/clear`, `--resume`; not tested) until stand-by is
  started again, and in a session that another stand-by's "start anyway"
  took the heartbeat from. Whether the monitor keeps running past 30
  minutes is not tested yet.
- Without `CLAUDE_GH_TOKEN`, an issue another session opened can get a plan
  in the gap before it carries `<state:working>`, and an issue with any comment
  starting with 🤖 is planned only by an idle scan (its step 4), one per scan.
- The GraphQL query reads, per repository, the first 50 open issues and 50
  open PRs and 100 comments, threads and reviews of each: items past that
  are not seen. Each scan runs it once per repository with activity (the
  first scan, once per repository with an open issue or PR).
- With `--paginate`, `--jq` and so `<by-priority>` run once per page: past
  100 results, each page is sorted on its own.
- A priority is a guess until a few corrections are learned. Only a
  change of a priority stand-by set counts as a correction, and only until
  the first scan after the issue closes. `prioritised` lives in the
  session's state file, so a correction to an issue prioritised in an
  earlier session is not learned. The seed reads only 100 of the user's labelled
  issues, and holds the `<priority:medium>` an older stand-by set on them
  as if the user had chosen it.
- A review thread counts by its first comment: the user's reply inside a
  thread someone else started is missed. Repeat it as a new comment.
