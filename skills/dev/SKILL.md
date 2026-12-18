---
name: dev
description: Develops a feature, fix or refactor in any language from start to finish - understands the code, writes a plan, then by default does the work alone (edit, test, self-review, PR) and merges only once the user says go for merge. Only when the user asks for a team does it run sub-agents (a dev, a reviewer, a QA tester and a publisher) that iterate until the reviewer approves and QA validates, then the publisher opens the PR. Language-agnostic skeleton that defers to language skills (such as python-tests) when they fit. Use when the user asks to develop, implement, build, code, add a feature, fix a bug, refactor, or "go dev" on a task.
argument-hint: "[task to develop]"
---

# Dev

Develop $ARGUMENTS, or the task described in this conversation. Language
details belong to other skills: use a matching language skill whenever one
exists (for example `ai-env-skills:python-tests` for Python tests).

`labels.sh` is the release skill's `scripts/labels.sh` (`../release/` from
this skill's folder). Labels are named by kind and role, as its "Workflow
labels" says: `<state:working>` is the name
`labels.sh --list state | grep '::working$'` prints (likewise `type` and
`priority`). Never send `<kind:role>` itself: GitHub creates any unknown
label.

## Steps

1. **Understand.** Read the task, then the code it touches: callers, tests,
   config, docs, exports. If the goal, the scope or the expected behaviour is
   unclear, ask once before going further. If the task is a GitHub issue,
   add the `<state:working>` label to it now, in place of `<state:not started>` (the
   release skill's "Workflow labels" lists the labels and when each comes
   off).
2. **Plan.** Write a short numbered plan: files to change, the order, how each
   part will be checked. Mark which parts are independent of each other.
   If the task is a GitHub issue, always post the plan on it as a comment
   starting with `🤖 Plan`, even when it was already shown or discussed in
   the conversation, replace `<state:working>` with `<state:plan proposed>` on the issue and
   wait for the user's "ok for plan", in the conversation or on the issue;
   then swap `<state:plan proposed>` back to `<state:working>`. Skip this only when the
   issue already carries an approved plan (a `/ai-env-skills:stand-by` run).
   Without an issue, show the plan and wait for the user's go-ahead when the
   task touches more than a few files or changes public behaviour; otherwise
   go on.
   Every plan states its mode. **Solo** is the default (see Solo mode).
   **Team** (steps 4 to 6) only when the user asks for it, in the request or
   the plan approval ("with team"). If you judge the work big enough for a
   team and the user did not ask, ask them once, saying why, and stay solo
   unless they answer team.
3. **Branch.** Never work on `main`. Create `feat/<topic>`, `fix/<topic>` or
   `refactor/<topic>` from an up-to-date `main`, unless the user is already on
   a branch for this task.
4. **Team** (team mode only; solo skips to Solo mode). Start a team of four
   sub-agents and coordinate them yourself:
   you route work, check reports and talk to the user, and never write code,
   review or test in their place. Start each under its role name (`dev`,
   `reviewer`, `qa`, `publisher`), so status lines such as squadview show the
   team, and keep each one alive across rounds: send it the next round with
   SendMessage instead of starting a new agent. Pass the Agent `model`
   parameter to keep cost down: `haiku` for the publisher, `sonnet` for QA;
   the dev and the reviewer keep the session's model. If a model is not
   available, use the session's. Every message that hands an
   agent work is a brief with:
   - the task, the plan and the branch, and the folder to work in;
   - its deliverables for this round, and what it must not touch;
   - the decisions so far (see Decisions);
   - run commands with long output filtered (`| tail -n 50`,
     `| grep -iE 'fail|error'`, quiet flags such as `pytest -q`) and report
     only failures plus a one-line pass/fail count, never raw logs.
   - **Dev** implements the plan, adds or updates tests for new logic (with
     the language's test skill if there is one) and runs the project's tests,
     linters and formatters (look in the README, `Makefile`, `justfile`,
     `package.json`, `pyproject.toml`, `Cargo.toml`,
     `.pre-commit-config.yaml` or CI config). It follows the code's existing
     conventions, adds nothing the plan does not need, never skips or deletes
     a test to make it pass. It commits its work in Conventional Commits
     form and pushes it to the branch only when you tell it the round is
     done (step 5); it never pushes to `main`, opens a PR or merges.
   - **Reviewer** reviews the dev's changes on the branch (`git diff main`,
     uncommitted and new files included) with the `/ponytail-review` skill
     and without editing: correctness, edge cases, security, missing tests,
     leftover debug code, docs and changelog the change makes stale, private
     data (see Rules). Its job is internal: it never posts on a PR or an
     issue, and reports its verdict to you only:
     **Request changes** with one finding per line (file, line, what to
     change), or **Approve**.
   - **QA** tests the branch once the reviewer approves, without editing
     the code. Its job is internal like the reviewer's: it never posts on a
     PR or an issue, and reports to you only. It works through every open QA ticket (see QA tickets), then
     tests deeper than the dev did: edge cases, invalid, empty and boundary
     input, error paths, callers the change can break, and the real command
     or app run end to end (with the `run` skill when it fits). Throwaway
     test scripts go in the scratchpad; a test worth keeping becomes a
     ticket for the dev. It reports **Validate** when every ticket is
     verified or moved, or **Reject** with the tickets still open or newly
     opened.
   - **Publisher** waits, doing nothing, until the dev has pushed a round
     the reviewer and QA are done with (step 6). Then it ships the dev's
     pushed branch with `ai-env-skills:release`: issue, changelog, PR, CI, and the
     merge only on the user's go for merge. It never commits code.
5. **Iterate.** Loop, with nothing pushed, until the dev, the reviewer and
   QA are all done in one round:
   1. Send the dev the plan (first round), the reviewer's findings, or the
      open QA tickets.
   2. When the dev reports done, check that all of the project's tests pass;
      if they do not, send it back to the dev, or ask the user.
   3. Call the reviewer on the dev's changes. On request changes, go back
      to 1.
   4. Once the reviewer approves, send QA the open tickets. On reject, go
      back to 1 with its tickets; the fix goes through the reviewer again.
   5. Once QA validates, tell the dev the round is done: it commits and
      pushes its work to the branch.

   Repeat as many rounds as needed. If the same finding or ticket comes back
   three rounds in a row, or two agents disagree, stop and ask the user.
6. **Publish.** As soon as the dev has pushed, start the publisher on
   `ai-env-skills:release`, without asking: the user reviews and gives their go
   on the PR, so there is nothing to wait for before it exists. It adds the
   changelog entry, opens the PR with a `## QA tickets` section in its
   description that sums up every ticket done, one line per ticket (id,
   title, how it was resolved, or "moved to #<n>", plus " (blocker)" for
   a blocker ticket), waits for CI and marks the PR waiting for review
   (release skill step 7). Once the main issue exists, link to it every
   moved issue not linked yet (see QA tickets).
7. **Report and merge.** Tell the user in a few lines what changed, how it
   was tested, how many rounds it took, what was not checked, the PR
   link and the publisher's line on whether the PR is watched (release
   step 5; in solo mode, yours), then **stop** and wait for their go for merge, in the conversation
   or on the PR. A change they ask for instead is a new round (step 5, or
   Solo mode's step 1).
   When CI passes, none of the user's comments on the PR is open and every
   sub-issue listed as moved (blocker) is closed, the go for merge is the
   release skill's step 8 request: the publisher merges, or you in solo
   mode (squash-merge unless the user said otherwise).
   In solo mode, a CI failure or a user comment on the PR sends you back
   to Solo mode's step 1. In team mode, it is a new round (step 5): the
   dev pushes its fix only once the reviewer and QA are done again, the
   publisher updates the changelog entry if the fix changes what it says
   and the `## QA tickets` section, and it merges only on a new go for
   merge. The changelog stays the publisher's job, never the dev's. Then ask the user
   whether a tag is needed, and tag only if they say so (release skill
   step 9).

## Solo mode

The default, in place of steps 4 to 6: no sub-agents. You do the work
yourself, on the branch from step 3:

1. Implement the plan, adding or updating tests for new logic (with the
   language's test skill if there is one), following the code's existing
   conventions and adding nothing the plan does not need.
2. Run the project's tests, linters and formatters (step 4 says where to
   find them), with long output filtered; fix every failure.
3. Review your own diff (`git diff main`, new files included) with the
   `/ponytail-review` skill, and fix what it finds. Any side effect or
   untested risk you notice is checked now or named in your report.
4. Commit in Conventional Commits form, push the branch, and ship it with
   `ai-env-skills:release` yourself: changelog, PR, CI, waiting for review.
   Then go to step 7. A CI failure or a user comment on the PR goes back
   to 1 here.

The run log has no rounds in solo mode: log `dev.push` with `round 1`, then
one more round for each later fix.

## Started by stand-by

When `/ai-env-skills:stand-by` started this run, the user is away from the
conversation. Every question this skill asks the user (an unclear task, a
team, failing tests, a stuck round, a ticket to move, a denied action, a
tag) goes on the issue, or on its PR once there is one, as a comment
starting with `🤖 Question (dev)`, and the run waits for the reply there:
stand-by passes it on (its step 5). The question blocks the issue: swap its
state for `<state:waiting for answer>` and end it with `Back to: <role>`,
as the release skill's "Workflow labels" says. Reports to the user go there too, in a
few lines, and in one line in the conversation.

## Decisions

Keep a numbered list of what the user decided during the work: a choice
between options, a rule ("no new dependency"), a correction. Add each one
as it comes, from the conversation or a PR comment, and put the whole list
in every brief, so an agent started or resumed later follows it too. A
decision that changes the plan sends you back to **Plan**.

## Run log

You (not the sub-agents) append one line to the plugin's run log at these
points only, with `../../scripts/log.sh` from this skill's folder (it never
fails or prints, and writes nothing outside AI_env):
`../../scripts/log.sh INFO dev.round-start 'owner/repo#29 round 2'`.

- `INFO dev.plan-posted '<owner>/<repo>#<issue>'`: step 2, plan posted.
- `INFO dev.round-start '<owner>/<repo>#<issue> round <n>'`: step 5.1.
- `INFO dev.round-end '<owner>/<repo>#<issue> round <n> <approved|changes|rejected|validated>'`:
  the round's last verdict.
- `INFO dev.push '<owner>/<repo>#<issue> round <n>'`: the dev pushed.
- `ERROR dev.error '<owner>/<repo>#<issue> <step>'`: a step failed or stopped
  the work (tests failing again, a denied action, a stuck round).

The publisher's PR and merge lines come from the release skill. Without an
issue, use `<owner>/<repo>` alone.

The detail holds only repository names, issue and PR numbers, labels and
short fixed words: never text from comments, prompts or plans, links, names,
emails, tokens or session ids. Log nothing else: an idle step logs nothing.

## QA tickets

Any agent opens a ticket in its report when it sees a side effect, a risk
or a case nobody tested; the dev and the reviewer do so while they work.
You keep the list, number the tickets and pass them on: never file them as
GitHub issues, except a ticket moved to a sub-issue (below). Each ticket,
after the usual defect-report fields:

```
QA-<n> · <title>
From: dev | reviewer | qa       Severity: blocker | major | minor
Where: file:line or command
Steps: …   Expected: …   Actual: … (or "unverified risk")
Status: open → fixed (dev) → verified | reopened (qa), or moved (#<n>)
```

Only QA marks a ticket verified; a reopened ticket goes back to the dev.

A ticket that needs a large change (beyond the plan's scope, or more than
a small fix) can move out of this run. Propose it to the user once per
ticket: the ticket and a one-line reason why it is large. Only on their
yes, open a plain issue with the ticket's title, starting with `fix:` for
a bug or another of the release skill's six prefixes, the
`<state:not started>` label, the type of that prefix, its native type
(the release skill's "Workflow labels" type rule; a bug ticket is `Bug`),
the priority the release skill's "Workflow labels" rules give (the
ticket's severity counts) and a body that starts with the line `Moved from QA-<n> of #<main>` (or
`of branch <branch>` when there is no main issue yet), then the ticket's
fields (severity, where, steps, expected, actual):
`gh api repos/<owner>/<repo>/issues -f title='fix: ...' -f body=... -f 'labels[]=<type:bug>' -f 'labels[]=<priority:…>' -f 'labels[]=<state:not started>' -f type=Bug --jq .id,.number`.
It gets planned like any new issue (`/ai-env-skills:stand-by` or the user): never
add it to stand-by's `mine` or give it the `<state:working>` label. Link it as a
sub-issue of the main issue, with the numeric id, not the number (with no
main issue yet, once the publisher has opened it):
`gh api repos/<owner>/<repo>/issues/<main>/sub_issues -F sub_issue_id=<id>`.
The ticket becomes `moved (#<n>)` and the run goes on without it; this run
never develops it. When its fix needs the main PR's code, its branch and PR
are based on the main PR's branch; its publisher closes the sub-issue right
after that PR merges (GitHub closes issues only on merges into the default
branch).

## Rules

- One step at a time, in order; go back to **Plan** if the work turns out
  different from it, and tell the user.
- In team mode, only the dev pushes code, and only once the reviewer and QA are done
  with its round. Only the publisher opens the PR and writes the
  changelog, once the dev has pushed, and merges, only after the user's go
  for merge.
- The reviewer and QA never post on GitHub: their reviews, verdicts and
  tickets stay between the agents and you.
- Check every agent's report against the code before passing it on.
- Scope stays the plan's. An agent that finds more to do (a bug nearby, a
  refactor, a missing feature) opens a ticket and does not do it; you ask
  the user whether it joins this change or becomes separate work (a ticket
  moved to a sub-issue, see QA tickets).
- Long command output is filtered (`tail`, `grep`, quiet flags); you and
  every agent report only failures plus a pass/fail count, never raw logs.
- Sub-agents never start sub-agents of their own; only you do.
- An action the user or a permission rule denied stays denied: no agent
  tries it again another way. It reports the denial, and you ask the user.
- Nothing pushed to GitHub (code, docs, commits, issues, PRs, comments)
  carries private data: no person's name or email, no Claude session id or
  link, no URL other than public ones the change needs (such as links to this
  repository). Attribution lines the harness asks for stay.
