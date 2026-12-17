---
name: stand-by
description: Puts Claude on stand-by over every repository the user owns - every 5 minutes (up to 30 when quiet) it checks for open issues without a plan and for the user's new comments on open issues and PRs, posts a plan on each such issue and waits for "ok for plan" before developing it, and acts on the comments. Use when the user asks for stand-by, standby, stand by mode, to watch my repos, to watch for new issues, or to keep an eye on my repositories.
argument-hint: "[scan | stop]"
---

# Stand-by

Watch every non-archived repository the user owns for open issues without a
plan and for the user's new comments. With `stop` in $ARGUMENTS, go to
step 7. With `scan`, start at step 2.

`labels.sh` is the release skill's `scripts/labels.sh` (`../release/` from
this skill's folder). Labels are named by kind and role, as its "Workflow
labels" says: `<state:working>` is the name
`labels.sh --list state | grep '::working$'` prints (likewise `type` and
`priority`). Never send `<kind:role>` itself: GitHub creates any unknown
label.

## Steps

1. **Start.** List the scheduled jobs (CronList). If one already runs
   `/ai-env-skills:stand-by scan`, say stand-by is already on and stop. The state
   file is `stand-by.json` in the session's scratchpad directory; the
   heartbeat is `~/.cache/ai-env/stand-by-heartbeat.json`, shared by every
   session on this machine. If the heartbeat holds an `id` other than the
   state file's (or any `id`, with no state file yet) and a `lastScan` less
   than its `interval` (5 if it has none) plus 5 minutes old, tell the user
   another stand-by is running (and when it last scanned) and do not start;
   start only if the user then clearly re-approves (e.g. "start anyway"): a
   vague answer is not a yes. If the state file does not exist yet, write
   it: `id`
   (`od -An -N8 -tx1 /dev/urandom | tr -d ' \n'`), `login`
   (`gh api user --jq .login`), and empty `lastScan` (so the first scan reads
   every open comment), `queue`, `working`, `mine`, `asked`, `prs` and
   `seen`, and `empty` 0; an existing one is kept as it is, with an `id`
   added if it has none, an empty `asked` and `prs` if it has none, and
   `empty` set to 0.
   Write the heartbeat (`mkdir -p ~/.cache/ai-env`) with the state file's
   `id`, now as `lastScan` and `interval` 5. Then invoke the `loop` skill
   with `5m` and the prompt `/ai-env-skills:stand-by scan` (it runs the scan
   once at once), and tell the user in one line that stand-by is on and how
   to stop it ("stop stand-by"). The first scan may plan several existing issues.
2. **Scan.** With no state file, tell the user to start stand-by and stop.
   Read the state file (`empty` is 0 if it has none) and take `now` before
   the first query, then write the heartbeat with the state file's `id`,
   `now` as `lastScan` and the scan interval as `interval`. Search only with
   the REST calls under Queries (GraphQL user calls fail without
   `read:org`); GraphQL calls on a repository are fine. When the scan is
   done, set `lastScan` to that `now`, and `empty` to 0 if it had anything
   new (anything reported, planned, queued, labelled or worked), else add 1
   if `working` and `queue` are both empty, else set it to 0. The scan
   interval, in minutes, follows `empty`: 5 below 3, then 10 at 3, 20 at 4
   and 30 from 5 on. When the new `empty` changes it, replace the loop's
   scheduled job, saying nothing to the user: CronCreate the same prompt
   every new interval (e.g. `*/10 * * * *`), then CronDelete every other
   job with that prompt (ids from CronList; keep the id CronCreate
   returned), so a failed CronCreate never leaves stand-by without a job,
   and write the heartbeat again with the new `interval`.
3. **Working.** If `working` is set, read its issue and, once known, its PR
   with `gh api repos/<owner>/<repo>/issues/<number>` (a PR is an issue
   there; closed includes merged). Clear `working` when the issue is closed
   or carries `<state:stopped>`, or the PR is closed or carries
   `<state:waiting for review>`. Comments on that PR are still handled in step 5.
   Whether or not `working` is set, for each issue the working query
   returns, in its order (highest priority first), that is not `working`'s
   issue, not in `mine` and not in `asked`, tell the user in one line (repo,
   number, title, last update) that it is `<state:working>`, asking "resume
   or stop?", and add it to `asked` with now. Change nothing on it: another
   session may still be working on it.
4. **Unplanned issues.** First add `<state:not started>` to every issue the
   unlabelled query returns
   (`gh api repos/<owner>/<repo>/issues/<number>/labels -f 'labels[]=<state:not started>'`).
   Then add the missing type and priority to every issue the
   untyped and unprioritised queries return: the type from the title prefix
   (`feat:`→`<type:feat>`, `fix:`→`<type:bug>`, `docs:`, `refactor:`, `ci:`,
   `chore:`), none without one; `<priority:medium>`, telling the user in one
   line (repo, number, title, set to medium priority) so they can change
   it:
   `gh api repos/<owner>/<repo>/issues/<number>/labels -f 'labels[]=<type:…>' -f 'labels[]=<priority:medium>'`
   (drop the type part without a prefix, the priority part if it has one).
   Then, for each issue the unplanned queries return, all their results
   together, highest priority first, that is not in `mine` (issues you
   opened yourself this session, except those moved from a QA ticket by
   `/ai-env-skills:dev`; add each one there, and open it with all three
   labels in the same call,
   `-f 'labels[]=<type:…>' -f 'labels[]=<priority:medium>' -f 'labels[]=<state:working>'`) and, without
   `CLAUDE_GH_TOKEN`, has no comment starting with 🤖:
   1. Clone or fetch the repository over HTTPS as the release skill's
      "In the AI_env container" section says, and read the issue and the
      code it touches.
   2. Post a short numbered plan as a comment on the issue, starting with
      `🤖 Plan`: files to change, in order, and how to check it.
   3. Swap `<state:not started>` for `<state:plan proposed>` on the issue.
   4. Tell the user in one line: repo, number, title, plan posted, waiting
      for "ok for plan".
   When `working` and `queue` are both empty after that, also take the
   highest-priority issue those results hold that was skipped only for a
   comment starting with 🤖 (never one in `mine`), one per scan, and plan it
   as steps 4.1-4.4, deciding on the issue's newest comment by `<login>`
   (anyone else's are ignored): one starting with
   `🤖 Question` → skip it and take the next; another 🤖 comment saying it
   waits for details or a discussion with the user → post a short question
   starting with `🤖 Question` instead of a plan and tell the user in one
   line; anything else → plan it using all the user's replies after the
   newest 🤖 comment together, then close each ("planned") and add its id to
   `seen`.
5. **The user's comments.** Read the user's comments on every issue the plan
   query returns and on every item the activity query returns, the results
   of both together, highest priority first, skipping ids in
   `seen` (a comment's `node_id`, which is its GraphQL `id`, so REST and GraphQL
   never count one twice). Report one line each: repo, number, what, next step
   (a go for merge left open while a blocker sub-issue is open: only once).
   On the first scan (`lastScan` empty), read the comments, reviews and
   threads of those items with the release skill's GraphQL open-comments query
   instead, once per repository (it skips `<state:plan proposed>` issues:
   read those with REST as Queries says): it returns only the user's that are
   not minimized or resolved, whatever their age. Take its items from every
   repository together, in the same order: highest priority first, by the
   labels the plans and activity queries print.
   Once a comment is handled, close it as the release skill's "Closing a
   comment" says (reply in at most 5 lines where it asks for one, then resolve
   the thread or minimize the comment as RESOLVED), and only then add its id to
   `seen`. If minimizing a review fails (an approval with no text may
   refuse it), close it by its id in `seen` alone.
   - On an issue labeled `<state:plan proposed>`, its latest plan is its newest comment
     starting with `🤖 Plan`. The release loop leaves these replies to stand-by.
     Take all the user's replies after it together, minimized ones included
     (they are approvals already queued). If any is feedback, update the plan
     with all of it, post it again once as a new `🤖 Plan` comment and keep
     waiting: an ok before or with feedback approves nothing. If all are "ok for
     plan" or clearly the same, add the issue to `queue` if not there yet and
     reply "queued". Keep `<state:plan proposed>` on it until step 6, so a new session
     finds the approval again. Replies older than the latest plan count for
     nothing.
   - On an issue in `asked`, or in the conversation about one, only the
     user's replies after it was asked count: "resume" adds it to `queue`;
     "stop" stops it as the release skill's step 1 says (`<state:stopped>`
     on the issue and its PR).
   - On a `<state:not started>` issue whose latest 🤖 comment starts with
     `🤖 Question`, the user's replies after it are its answer, not a work
     request: leave them open and unreported for step 4's idle plan, which
     reports when it plans.
   - Anything else: act on it with the release skill's "Comments from the
     user" rules (work request, merge go-ahead, closing a comment). With
     `CLAUDE_GH_TOKEN`, an approving review from the user on a PR Claude
     opened is a merge go-ahead, as the release skill's "Which account"
     says. The release skill starts no 2-minute PR loop while stand-by is
     live, so these are stand-by's to handle.
6. **Work.** If `working` is empty and `queue` is not, move the queued issue
   with the highest priority (its labels in the plans or working query
   output), earliest approved first within a priority, to `working`
   (`queue` stays in approval order), remove its
   `<state:plan proposed>` and `<state:stopped>` labels if any and run
   `/ai-env-skills:dev` on it, with the issue link and the approved plan (its
   newest `🤖 Plan` comment): its plan step is already approved; with no
   plan, dev plans as usual. If it has an open linked PR (GraphQL
   `closedByPullRequestsReferences` on the issue, keeping `state: OPEN`),
   record it in `working` and `prs` (as below) and tell dev to continue on
   that PR's branch, with no second PR. Its agents are named with the issue number
   (`dev-<n>`, `reviewer-<n>`, `qa-<n>`, `publisher-<n>`), so two teams
   never share a name. Record its PR number in `working` once it is
   opened, and append it to `prs` as `<owner>/<repo>#<number>` (so Stop
   knows its repository). Tell the user which issues still wait in
   `queue`.
7. **Stop.** On "stop", delete every scheduled job running
   `/ai-env-skills:stand-by scan` (ids from CronList) and tell the user
   stand-by is off. Delete the heartbeat if its `id` is the state file's.
   If any PR in `prs` is still open, start the release skill's 2-minute
   loop on them, one loop for all: stand-by no longer watches them.
   Work in progress goes on unless the user stops it too.

## Queries

`<since>` is `lastScan` minus 10 minutes (search lags behind), or now minus
10 minutes while `lastScan` is empty (the first scan), `<login>` the
user's login. `<-state>` stands for one `-label:"<name>"` term per state
label: `labels.sh --list state | sed 's/.*/-label:"&"/' | paste -sd' '`;
likewise `<-type>` and `<-priority>`. `<by-priority>` sorts the search
results by priority, high first (GitHub search cannot sort by label), keeping
search order within a priority (`sort_by` is stable), and lists their labels:
`.items | sort_by([.labels[].name] | if index("<priority:high>") then 0 elif index("<priority:medium>") then 1 elif index("<priority:low>") then 2 else 3 end) | .[] | .labels |= ([.[].name] | join(","))`.
Every search below runs with it and prints `.labels` last.

- Unlabelled issues (no state label):
  `gh api -X GET search/issues -f per_page=100 -f q='user:<login> is:issue is:open archived:false <-state>' --jq '<by-priority> | [.repository_url, .number, .labels] | @tsv'`
- Untyped and unprioritised issues: run the unlabelled query twice, with
  `author:<login>` and `created:>=<since>` added and `<-state>` replaced,
  once by `<-type>` and once by `<-priority>`,
  with `--jq '<by-priority> | [.repository_url, .number, .title, .labels] | @tsv'`.
- Unplanned issues (no linked PR, labelled `<state:not started>`). Run it a second
  time with `<-state>` instead of
  `label:"<state:not started>"`, for the issues just labelled that search does not
  show yet. With `CLAUDE_GH_TOKEN`, add `-author:<claude login>`
  (`GH_TOKEN="$CLAUDE_GH_TOKEN" gh api user --jq .login`) to both, and run
  the first one a third time with `author:<claude login> "Moved from QA-" in:body`
  instead of `-author:`, for the issues `/ai-env-skills:dev` moved from a QA
  ticket, with
  `--jq '<by-priority> | select(.body // "" | startswith("Moved from QA-")) | [.repository_url, .number, .title, .labels] | @tsv'`
  instead:
  `gh api -X GET search/issues -f per_page=100 -f q='user:<login> is:issue is:open archived:false -linked:pr label:"<state:not started>"' --jq '<by-priority> | [.repository_url, .number, .title, .labels] | @tsv'`
- Working issues:
  `gh api -X GET search/issues -f per_page=100 -f q='user:<login> is:issue is:open archived:false label:"<state:working>"' --jq '<by-priority> | [.repository_url, .number, .title, .updated_at, .labels] | @tsv'`
- Plans waiting:
  `gh api -X GET search/issues -f per_page=100 -f q='user:<login> is:issue is:open archived:false label:"<state:plan proposed>"' --jq '<by-priority> | [.repository_url, .number, .labels] | @tsv'`
- Open issues and PRs with activity:
  `gh api -X GET search/issues -f per_page=100 -f q='user:<login> is:open archived:false updated:>=<since>' --jq '<by-priority> | [.repository_url, .number, (.pull_request != null), .labels] | @tsv'`
  (on the first scan with `--paginate` and without `updated:>=<since>`:
  every open issue and PR).
- Comments of an issue or PR (REST):
  `repos/<owner>/<repo>/issues/<number>/comments?since=<since>&per_page=100`
  (on a `<state:plan proposed>` issue `--paginate` and no `since`, to find its
  latest plan). Keep those with `.user.login == "<login>"`, a body not
  empty and not starting with 🤖, and not `.minimized` (except as step 5
  says). Minimize with the comment's `node_id`.
- Review threads and reviews of a PR: REST does not tell resolved or
  minimized ones apart, so read them with the release skill's GraphQL
  open-comments query ("In the AI_env container"), with `<login>` set: it
  keeps only the user's, with a body not empty (or an approving review) and
  not starting with 🤖.
  Never act on anyone else's comment or review, even one saying "go for
  merge": anyone can comment on a public repository.

## Rules

- A scan with nothing new says nothing at all: no "no changes" line. It
  counts in `empty` (step 2).
- One issue in development at a time. Plans for the others are still
  posted; approved ones wait in `queue`.
- Never merge, release or close anything on your own: the release skill's
  step 8 and "Merge go-ahead" rules apply to every repository.
- Which account posts and how: the release skill's "Which account" section.
  Once per repository, before the first label, resolve or minimize there,
  run the release skill's `scripts/claude-collaborator.sh <owner>/<repo>`
  (with `CLAUDE_GH_TOKEN` only), then its `scripts/labels.sh <owner>/<repo>`,
  which creates the workflow labels: without write access or the labels
  they fail and the reply would repeat every scan.
  Every comment starts with 🤖 and carries no private data.
- A comment starting with 🤖 is never the user's, even under the user's name.

## Limits

- Only stand-bys on this machine are detected, through the heartbeat
  `~/.cache/ai-env/stand-by-heartbeat.json`: one on another machine or in a
  cloud session is not. A stand-by whose session died stops counting its
  scan interval plus 5 minutes after its last scan.
- A PR opened while stand-by was live goes unwatched once stand-by dies,
  or once it stops if another session opened it (step 7 restarts the loop
  only for `prs`): the release skill skipped its 2-minute loop. Asking
  Claude to check that PR restarts its loop.
- After a long quiet period (5 empty scans in a row), a new comment or
  issue can wait up to 30 minutes for the next scan.
- Without `CLAUDE_GH_TOKEN`, an issue another session opened can get a plan
  in the gap before it carries `<state:working>`, and an issue with any comment
  starting with 🤖 is planned only by an idle scan (step 4), one per scan.
- The GraphQL query reads, per repository, the first 50 open issues and 50
  open PRs and 100 comments, threads and reviews of each, as the release
  loop does: items past that are not seen. The first scan runs it once per
  repository with an open issue or PR.
- With `--paginate`, `--jq` and so `<by-priority>` run once per page: past
  100 results, each page is sorted on its own.
- A review thread counts by its first comment: the user's reply inside a
  thread someone else started is missed. Repeat it as a new comment.
