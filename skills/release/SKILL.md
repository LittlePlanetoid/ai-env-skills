---
name: release
description: Ships a change in a GitHub repository through issue, branch, pull request, CI and review, then merges and tags only when the user says so. Use when the user asks to ship, release, open a PR for, merge or tag a change.
argument-hint: "[what to ship]"
---

# Release

Ship $ARGUMENTS with this flow. Stop and ask wherever a step says so.
A label written `<kind:role>`, such as `<state:working>`, stands for its
name in `labels.json` (see Workflow labels).

## Steps

1. **Issue.** First run `scripts/labels.sh <owner>/<repo>` from this
   skill's folder: it creates the workflow labels (see Workflow labels) and
   needs write access (with `CLAUDE_GH_TOKEN`, run `claude-collaborator.sh`
   before it, see Which account). Open a GitHub issue describing the task,
   unless one exists, with its type, priority and state labels
   (see Workflow labels).
   Add the `<state:working>` label to it before the first change, in place of
   `<state:not started>` or `<state:queued>`, so the user sees which issues are in progress. Remove it when `<state:waiting for review>` goes on
   (step 7) or the issue closes. If the work stops before `<state:waiting for
   review>` (the user stops it, or you stop with it unfinished), replace
   `<state:working>` with `<state:stopped>` on the issue and add `<state:stopped>` to its PR, if
   there is one. Remove `<state:stopped>` from both when the work starts again.
2. **Branch.** From an up-to-date `main`, create `feat/<topic>` or
   `fix/<topic>`. Never commit to `main`.
3. **Commits.** One commit per major step, in Conventional Commits form
   (`feat:`, `fix:`, `docs:`, `refactor:`, `perf:`, `test:`).
4. **Changelog.** If the repository has `CHANGELOG.md`, add the change under
   `## [Unreleased]` in its existing style, with the issue or PR number.
5. **Pull request.** Open it as a draft, based on `main`, with `Fixes #<issue>`
   in the body. Only `/ai-env-skills:stand-by` watches it for the user's
   comments after that. If no stand-by is live, tell the user in one line to
   start it so the PR is watched. A stand-by is live while the heartbeat
   `~/.cache/ai-env/stand-by-heartbeat.json` has a `lastScan` less than its
   `interval` (5 if it has none) plus 5 minutes old (missing or unreadable:
   not live). In a repository the user does not own, which stand-by never
   sees, tell them instead in one line that nothing watches the PR and to
   ask you to check it once they have commented.
6. **CI.** Wait for the checks, fix failures with new commits and push again.
   Never force-push unless the user asked for it.
7. **Review.** When CI passes, first scan the PR and its issue (see
   Comments from the user) and act on every new comment, review or state
   change, even if the last stand-by scan was minutes ago: a comment left
   while CI ran is otherwise missed. Only when none is left, mark the PR
   ready for review, add the
   `<state:waiting for review>` label to the PR and to its issue (removing
   `<state:working>` from the issue), give the user the
   PR link and **stop**. Do not merge. The label means the user can review
   now. Remove it from both as soon as you see a change request or a comment
   from the user on either, or push more work, even before you start on it,
   and put `<state:working>` back on the issue.
   Add it back to both only when every requested change is done, CI passes
   and you need the user's review again.
8. **Merge.** Only after the user explicitly asks to merge this PR, in the
   conversation or in a PR comment (see below), and only when none of the
   user's comments on it is open and every sub-issue its `## QA tickets`
   section lists as moved (blocker) is closed; otherwise reply once that
   the merge waits for #<n> and leave the request open. Ask how, unless a
   comment decided it: squash-merge, or squash the branch to one commit
   and merge with a merge commit. After the merge, remove the `<state:waiting for
   review>` label from the issue. Never use `--delete-branch` on a PR that
   other PRs are based on: GitHub closes them.
9. **Tag.** Ask whether to tag. If yes, show the version first, then move
   `## [Unreleased]` to `## [X.Y.Z] - <date>` through its own release issue
   and `docs/release-X.Y.Z` PR (steps 1 to 8). That PR also sets the
   `version` of the repository's plugin manifest, if any
   (`.claude-plugin/plugin.json` or `plugin/.claude-plugin/plugin.json`), to
   `X.Y.Z`. In that PR's body, summarize
   the changes since the last tag (`git log <last tag>..main`): one line per
   change with its PR number, grouped like the changelog. For a new major
   version, summarize since the previous major one instead: `v2.0.0` covers
   everything since `v1.0.0` (or the first tag if it does not exist). After
   the merge, push an annotated tag `vX.Y.Z` with message `vX.Y.Z` on the
   merge commit on `main`.
   Never publish a GitHub release on your own: create one only when the
   user asks for it. You may suggest one in a line when many features,
   breaking changes or major fixes have landed since the latest GitHub
   release (`gh api repos/<owner>/<repo>/releases/latest`). A release's
   notes hold the changelog since the previous GitHub release: every
   `## [X.Y.Z]` section newer than that release, newest first, with
   their headings (all sections if there is no earlier release).
   A repository keeps only its newest GitHub release. Read the previous
   release for the notes before publishing. Once
   `POST repos/<owner>/<repo>/releases` succeeds (its `.id` is the new
   id), delete every other published release, with no extra question;
   keep drafts. List them with `gh api --paginate
   repos/<owner>/<repo>/releases --jq '.[] | select(.id != <new id> and
   (.draft | not)) | .id'` and delete each with `gh api -X DELETE
   repos/<owner>/<repo>/releases/<id>`. Their tags stay: deleting a
   release never deletes its tag. If publishing fails, delete nothing.

## Run log

Append one line to the plugin's run log at these points only, with
`../../scripts/log.sh` from this skill's folder (it never fails or prints,
and writes nothing outside AI_env):
`../../scripts/log.sh INFO release.pr-opened 'owner/repo#30 for #29'`.

- `INFO release.push '<owner>/<repo>#<pr or issue>'`: you pushed (step 6).
- `INFO release.pr-opened '<owner>/<repo>#<pr> for #<issue>'`: step 5.
- `INFO release.merge '<owner>/<repo>#<pr>'`: step 8, merged.
- `ERROR release.error '<owner>/<repo>#<pr or issue> <step>'`: a step failed
  (CI failing, a push or merge refused).

`labels.sh` and `claude-collaborator.sh` log their own changes and errors.

The detail holds only repository names, issue and PR numbers, labels and
short fixed words: never text from comments, prompts or plans, links, names,
emails, tokens or session ids. Log nothing else: an idle step logs nothing.

## Workflow labels

`labels.json` in this skill's folder is the label database and the only
place their names are written: three kinds (`state`, `type`, `priority`),
each label with its name, color, description and the old name `labels.sh`
renames in place (also GitHub's `bug`, `enhancement`, `documentation`), so
issues keep it. The skills name a label by kind and role: `<state:working>`
is the `state` label whose name ends in `::working`. Print the names with
`scripts/labels.sh --list [state|type|priority]`, one with
`scripts/labels.sh --list state | grep '::working$'`. Never send
`<kind:role>` itself: GitHub creates any unknown label.

Every open issue carries exactly one state label. They follow one path,
`not started` → `plan proposed` → `queued` → `working` →
`waiting for review`, with `waiting for answer` and `stopped` as detours:

| State | Set / removed by |
| --- | --- |
| `not started` | Set by `labels.sh` and stand-by scans on an open issue with no state label, or when it is opened; removed when a plan is posted or work starts |
| `plan proposed` | Set when a `🤖 Plan` comment is posted (dev, stand-by); removed on "ok for plan" |
| `queued` | Set by stand-by on "ok for plan" (plan approved, waiting its turn); removed when work starts |
| `working` | Set when work starts (step 1); removed by `<state:waiting for review>`, `<state:stopped>`, `<state:waiting for answer>` or the issue closing |
| `waiting for review` | Set on the issue and its PR in step 7; removed on a comment, a change request, more work or the merge |
| `waiting for answer` | Set in place of the state when a blocking `🤖 Question` is posted (below); removed when the user replies on the issue |
| `stopped` | Set on the issue and its PR when work stops (step 1); removed when it starts again |

A blocking question is one the work cannot go on without: plan details
before a plan, "resume or stop?" on an issue another session left working,
and a `🤖 Question (dev)`. Posting one swaps the issue's state for
`<state:waiting for answer>` and ends the question with one line
`Back to: <role>`, the role of the state it replaced. The user's reply on the
issue puts that state back (stand-by's "resume or stop?" puts the one the
answer gives). A question that does not block, such as
`🤖 Question (type)`, changes no state.

Types: `bug`, `feat`, `docs`, `refactor`, `ci`, `chore`; priorities: `low`,
`medium`, `high`.

Every new issue gets one type, one priority and one state label in the
same call that creates it. The state is `<state:not started>`, or
`<state:working>` if work starts on it at once. An issue you open always
starts its title with one of six prefixes, so its type always maps: take
it from the title prefix (`feat:`→`feat`, `fix:`→`bug`, `docs:`,
`refactor:`, `ci:`, `chore:`) and set the priority the rules below give,
unless told otherwise:
`-f 'labels[]=<type:feat>' -f 'labels[]=<priority:…>' -f 'labels[]=<state:not started>'`.
Issues the user opens get the missing ones from stand-by; existing issues
get nothing beyond the renames.

Every new issue also gets its native issue type in that call
(`-f type=<Type>`), by this rule: the prefix is the first guess (`fix:`→`Bug`,
`feat:`→`Feature`, any other or none→`Task`), and a title or body that
describes something broken, wrong or failing makes it `Bug`. When unsure,
leave it unset and ask the user in one line (repo, number, your guess, why
you hesitate; stand-by asks on the issue instead). Set a type later, such
as on their answer, with
`gh api -X PATCH repos/<owner>/<repo>/issues/<number> -f type=<Type>`. If
GitHub rejects the type (a repo without issue types), create the issue
without `type` and say so in one line.

Priority rules, the user's own; never ask for a priority, set it:

- `low`: docs, refactor, chore, tests or other changes that leave the main
  code unchanged; small bugs.
- `medium`: small new features and anything else.
- `high`: much-wanted fixes, and breaking features or fixes.

Before the rules, read the learned priorities, if the file exists:
`jq -c '.[-50:] | sort_by(.set == null) | .[]' ~/.claude/ai-env/priorities.json`
(corrections first; stand-by's "Learned priorities" says what they hold). A
correction of a similar issue beats the rules. Tell the user in one line
the priority set and why; when not sure, still set the best guess and say
so in that line.

## Comments from the user

When you scan the repository's open issues and PRs, act on the user's
comments that are still open: on a PR, review threads not resolved and
review summaries (the text of a submitted review) not marked as resolved;
anywhere, comments not marked as resolved. A review summary counts as a
comment. Skip issues labeled `<state:plan proposed>`: their comments belong to
`/ai-env-skills:stand-by`.

When the user asks you to work on, check or merge a PR, even one opened in
another session, scan it at once first: they may have left a comment or a
"go for merge" long ago.

Each scan also checks each PR's
state: reviews (approved, changes requested), merged, closed, labels. A
comment on a PR still in progress updates that PR: push the work to its
branch instead of waiting for it to be merged. When a scan finds a new
comment or a state change, tell the user in one line per item (what, where,
what you will do).

- **Work request.** Work on it as review feedback (step 7). If you did only
  part of it, leave it open and reply with what is left. If it is on a merged
  or closed PR, or on an issue with no open PR, do the work in a new PR
  (steps 1 to 7) and link it in the reply.
- **Merge go-ahead.** A comment on a PR such as "go for merge", "ok for
  merge" or close to it is the explicit request of step 8, if CI passes,
  no commit was pushed after the comment and every moved (blocker)
  sub-issue is closed (else reply once that the merge waits for #<n> and
  leave the comment open until it closes). If its fix then lands on this
  PR's branch, the old go no longer counts: reply that the PR needs a new
  review and go for merge, close the comment, and put `<state:waiting for review>`
  back once CI passes. Squash-merge unless the comment says otherwise, then
  close the comment and tell the user. If you are not sure the comment
  means merge, ask the user instead.
- **Closing a comment.** Close it only when you have done what it asks, or
  when you and the user decided together not to do it. Never drop one on your
  own. First reply to it in at most 5 lines, explaining what you did and
  where (commits, PR), or what you both decided and why. Then close it: resolve the review thread, or
  mark the comment as resolved.
- **No merge or close with open comments.** Never merge or close a PR while
  any of the user's comments on it is still open. Finish them, or ask the
  user.

## Which account

- **The user's repositories** (owner is `gh api user --jq .login`), when
  `CLAUDE_GH_TOKEN` is set: act as Claude's own account, so the user can
  review your PRs. Before the first push to a repository, run
  `scripts/claude-collaborator.sh <owner>/<repo>` from this skill's folder;
  it adds that account as a collaborator if it is not one yet. Then prefix
  every `gh` and `git push` or `git fetch` command with
  `GH_TOKEN="$CLAUDE_GH_TOKEN"`. An approving review from the user on the PR
  is the explicit merge request of step 8.
- **Any other repository** (owned by someone else), or without
  `CLAUDE_GH_TOKEN`: push, open PRs and comment in the user's name, with the
  user's `GH_TOKEN` and no prefix. Never use `CLAUDE_GH_TOKEN` there and never
  run `claude-collaborator.sh` on it.

Start any comment you post with 🤖 and never treat those as the user's; as
the user's account, they also carry the user's name.

Nothing you push or post to GitHub (code, docs, commits, issues, PRs,
comments) carries private data: no person's name or email, no Claude session
id or link, no URL other than public ones the change needs (such as links to
this repository). Attribution lines the harness asks for stay.

## In the AI_env container

The container has no SSH client and the GitHub token lacks `read:org`:

- Push and fetch over HTTPS with `gh` as the credential helper. With
  `url=https://github.com/<owner>/<repo>.git` from the `origin` remote:
  `git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push "$url" <branch>`
- `gh pr create`, `gh pr edit` and `gh pr checks --json` fail with a GraphQL
  error. Use the REST API instead:
  - Create: `gh api repos/<owner>/<repo>/pulls -f title=… -f head=<branch> -f base=main -f body=… -F draft=true`
  - Checks: `gh api "repos/<owner>/<repo>/actions/runs?head_sha=<sha>" --jq '.workflow_runs[] | [.name, .status, .conclusion] | @tsv'`
  - Ready for review: `gh pr ready <number>`; if it also fails, ask the user
    to mark the PR ready on GitHub.
  - Add the label to a PR or an issue: `gh api repos/<owner>/<repo>/issues/<number>/labels -f 'labels[]=<state:waiting for review>'`
  - Remove it: `gh api -X DELETE 'repos/<owner>/<repo>/issues/<number>/labels/<state:waiting for review>'`,
    with spaces as `%20`
  - Open comments, review threads and review summaries on open issues and
    PRs, as `id`, link and text, the user's only: on a public repository
    anyone can comment, and a stranger's "go for merge" is not the user's
    (save the query below as `q.graphql`; it reads the first 50 issues, 50
    PRs and 100 comments of each; `<login>` is `gh api user --jq .login`):
    `gh api graphql -F owner=<owner> -F repo=<repo> -F query=@q.graphql --jq '[.data.repository.issues.nodes[], .data.repository.pullRequests.nodes[]] | .[] | select([.labels.nodes[]?.name] | index("<state:plan proposed>") | not) | ((.comments.nodes[] | select(.author.login == "<login>" and (.isMinimized | not) and (.body | startswith("🤖") | not)) | [.id, .url, .body]), (.reviewThreads.nodes[]? | select((.isResolved | not) and .comments.nodes[0].author.login == "<login>") | [.id, .comments.nodes[0].url, .comments.nodes[0].body]), (.reviews.nodes[]? | select(.author.login == "<login>" and (.isMinimized | not) and (.body != "" or .state == "APPROVED") and (.body | startswith("🤖") | not)) | [.id, .url, "\(.state): \(.body)"])) | @tsv'`

    ```graphql
    query($owner: String!, $repo: String!) {
      repository(owner: $owner, name: $repo) {
        issues(states: OPEN, first: 50) { nodes { number labels(first: 20) { nodes { name } } comments(first: 100) { nodes { id url isMinimized body author { login } } } } }
        pullRequests(states: OPEN, first: 50) { nodes { number
          comments(first: 100) { nodes { id url isMinimized body author { login } } }
          reviewThreads(first: 100) { nodes { id isResolved comments(first: 1) { nodes { url body author { login } } } } }
          reviews(first: 100) { nodes { id url isMinimized state body author { login } } } } }
      }
    }
    ```
  - Reply in a review thread: `gh api graphql -f query='mutation($id: ID!, $body: String!) { addPullRequestReviewThreadReply(input: {pullRequestReviewThreadId: $id, body: $body}) { comment { url } } }' -f id=<id> -f body='🤖 …'`
  - Reply to an issue or PR comment, which has no threads: post a new comment
    on that issue or PR that links the comment: `gh api repos/<owner>/<repo>/issues/<number>/comments -f body='🤖 About <comment link>: …'`
  - Resolve a review thread: `gh api graphql -f query='mutation { resolveReviewThread(input: {threadId: "<id>"}) { thread { isResolved } } }'`
  - Mark a comment or a review summary as resolved: `gh api graphql -f query='mutation { minimizeComment(input: {subjectId: "<id>", classifier: RESOLVED}) { minimizedComment { isMinimized } } }'`
