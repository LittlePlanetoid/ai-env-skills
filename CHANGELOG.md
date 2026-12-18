## [Unreleased]

### 🚀 Features

- `/ai-env-skills:create-plugins` creates a new plugin repository the way
  squadview, tokenbar and ai-env-skills are made, from a TypeScript or a
  bash template with the run log rules, its tests, docs and an install
  README; it asks before creating the GitHub repository, tagging it or
  pinning it in AI_env (#42)
- `/ai-env-skills:write-docs` sets up a repository's technical
  documentation the way the user's repositories do it: TypeDoc for
  TypeScript plugins, a generated, CI-checked `docs/reference.md` for bash
  and Markdown repositories, or both for a mixed one; other kinds, Python
  included, are not supported yet (#70)
- New issues get GitHub's native type (Bug, Feature or Task) next to their
  `type::` label: the title prefix is the first guess, an issue describing
  a bug is Bug, and Claude asks when unsure; stand-by types the issues it
  triages and asks on the issue itself (#48)
- Stand-by's hourly job first runs `skills/stand-by/scripts/scan.sh`, the
  read-only part of a scan: it prints one line per thing to act on and
  nothing when idle, so an idle hour ends without loading the stand-by
  skill; checked by `tests/test-scan.sh` in CI (#32)
- In stand-by every question goes on the issue or PR it is about, as a
  `🤖 Question (<what>)` comment, and the reply is read there: "resume or
  stop?" for an issue another session left working, and the dev skill's
  questions when stand-by started it; once enough priority corrections are
  learned, stand-by opens the fine-tune issue itself instead of asking
  (#57)
- When asked about background tasks, stand-by names its 2-minute watcher,
  warns that stopping it leaves only the hourly scan for the rest of the
  session, and stops it only on a clear yes to that question (#66)
- Two new state labels: `queued` (plan approved, waiting its turn), which
  stand-by sets on "ok for plan" and a new session rebuilds its queue from,
  and `waiting for answer`, set while a blocking `🤖 Question` (plan
  details, "resume or stop?", the dev skill's) waits; the question ends
  with `Back to: <state>` and the reply puts that state back (#65)

### 🚜 Refactor

- Stand-by's skill is 38% shorter (265 lines from 428) with the same
  behaviour: `scripts/start.sh` starts it, `scripts/priorities.sh` keeps
  the learned priorities, `scan.sh --full` runs the searches, the reply
  rules are one, and the limits moved to `reference/limits.md`; each scan
  now reads open comments with the GraphQL query, so an older unresolved
  thread is no longer missed; checked by `tests/test-start.sh` and
  `tests/test-priorities.sh` in CI (#72)

### 📚 Documentation

- `docs/reference.md` lists every skill, hook, monitor and script with its
  description, generated from the code by `scripts/gen-docs.sh`; CI fails
  when it is stale (#47)

## [3.1.0] - 2026-12-17

### 🚀 Features

- A `SessionStart` hook (startup, resume, clear, compact) adds short
  token-saving rules from `hooks/token-rules.md` to every session; the dev
  skill briefs and rules and python-tests step 5 ask to filter long command
  output (`tail -n 50`, `grep -iE 'fail|error'`, `pytest -q`, `--lf`),
  checked by `tests/test-hooks.sh` in CI (#49)
- The dev skill works solo by default (edit, tests, self-review with
  `/ponytail-review`, PR) and starts its dev, reviewer, QA and publisher
  team only when the user asks; it asks first when a task looks big
  enough for one. In team mode the publisher runs on `haiku` and QA on
  `sonnet` (#51)
- The token rules ask Claude to suggest `/clear` between tasks and
  `/compact` between phases of a long task (LittlePlanetoid/AI_env#191)

## [3.0.0] - 2026-12-17

### 💥 Breaking

- The plugin is renamed `ai-env-skills`: plugin, marketplace and
  commands (`/ai-env-skills:<skill>`) (#14). To upgrade, uninstall the
  old plugin first, or every skill shows twice:

  ```
  claude plugin uninstall ai-env@ai-env
  claude plugin marketplace remove ai-env
  claude plugin marketplace add https://github.com/LittlePlanetoid/ai-env-skills
  claude plugin install ai-env-skills@ai-env-skills
  ```

  Then start a new session (or `/reload-plugins`) and restart any
  stand-by loop as `/ai-env-skills:stand-by`.

- `/ai-env-skills:release` drops its 2-minute PR loop: stand-by
  watches PRs in the user's own repos and handles their comments,
  reviews and merge go-aheads (approving reviews with no text included,
  on Claude's PRs with `CLAUDE_GH_TOKEN`). Release step 5 tells the user
  to start stand-by when none is live, or that nothing watches a PR
  outside their repos; on stop, stand-by lists its still-open PRs. No PR
  is watched while stand-by is off (#31, #37)

### 🚀 Features

- `/ai-env-skills:stand-by` refuses to start when another stand-by on this
  machine scanned within its interval plus 5 minutes, as its heartbeat
  `~/.cache/ai-env/stand-by-heartbeat.json` shows; it starts only on the
  user's clear re-approval (#18)
- `/ai-env-skills:stand-by` handles issues and PRs by priority,
  `priority::high` first, then medium, low and none; the next queued
  issue is the one with the highest priority when work starts (#22)
- `/ai-env-skills:stand-by`, when idle, plans one `state::not started`
  issue per scan that it used to skip for a 🤖 comment, highest priority
  first; a placeholder waiting for details gets one `🤖 Question` first,
  and the user's answer feeds the plan (#25)
- `/ai-env-skills:stand-by` is woken by a watcher monitor,
  `stand-by-watch`, that polls GitHub every 2 minutes without the model
  and wakes stand-by only on new activity: the user's comments, reviews
  (approvals with no text included) and review threads, new issues, and
  closed or merged items. Stand-by keeps a 60-minute safety scan in place
  of the 5-minute loop and the idle back-off. The watcher needs an
  interactive session in a trusted folder and arms from the plugin name
  `ai-env-skills` (#30, #33)
- `/ai-env-skills:stand-by` and `/ai-env-skills:release` set each new
  issue's priority (`priority::low`, `medium` or `high`) from rules, and
  learn from the user's corrections in a local file; stand-by proposes a
  fine-tuning issue for the rules once enough corrections pile up (#36)
- The skills and their scripts write a run log to
  `/logs/ai-env-skills.log`: one line per key event or error, with no
  private data, dropped quietly when `/logs` is missing (#29)

### 🐛 Bug Fixes

- `/ai-env-skills:stand-by` reads every open comment, review and thread
  of the user on its first scan, whatever their age, not only those from
  the last 10 minutes (#20)
- `/ai-env-skills:stand-by` asks once per session, "resume or stop?",
  about each open issue left `state::working` that no session follows;
  "resume" queues it (continuing on its open PR, planning first if it has
  no plan), "stop" marks the issue and its PR `state::stopped` (#21)

### 🚜 Refactor

- The workflow label names live only in `skills/release/labels.json`:
  `labels.sh` reads it (it now needs `jq`) and gains
  `--list [state|type|priority]`, the skills refer to labels by role
  (`<kind:role>`), and tests guard it (#12)

### ⚙️ Miscellaneous Tasks

- `scripts/usage.sh` reports the tokens of each model call of a Claude
  Code session (trigger, new input, cache read, cache write, output) to
  measure stand-by changes (#34)

## [2.0.0] - 2026-12-16

### 💥 Breaking

- Workflow labels are renamed to `state::…`; skill versions before this
  one search for the old names, so update the plugin in every session
  before running `labels.sh` (#7)

### 🚀 Features

- `/ai-env:release` keeps only the newest GitHub release: after publishing,
  it deletes older published releases (drafts and tags are kept) (#6)
- Labels are prefixed by kind: the workflow labels become `state::`
  labels, and new `type::` (bug, feat, docs, refactor, ci, chore) and
  `priority::` (low, medium, high) groups are added. `labels.sh` renames
  old labels in place, so issues keep them; GitHub's `bug`, `enhancement`
  and `documentation` become `type::bug`, `type::feat` and `type::docs`.
  Each new issue gets one type label (from its title prefix), one
  priority label (`medium` by default) and one state label, and
  `/ai-env:stand-by` adds a missing type or priority to the user's own
  new issues and says so (#7)

## [1.0.1] - 2026-12-15

### 📚 Documentation

- A proprietary `LICENSE`: all rights reserved, no permission to use,
  copy or distribute without written permission (#2)

## [1.0.0] - 2026-12-15

### 🚀 Features

- The `ai-env` plugin moved from AI_env into this repository, with its own
  version line: the skills `create-skills`, `dev`, `python-tests`,
  `release`, `remote-working` and `stand-by`, their scripts,
  `docs/skill-template.md` and the tests of the release skill's scripts
  (LittlePlanetoid/AI_env#147)
- `/ai-env:create-skills` works from this repository's root: skills go in
  `skills/<name>/`, it validates with `claude plugin validate --strict .`
  and is tried with `--plugin-dir .` (LittlePlanetoid/AI_env#147)
- `.claude-plugin/marketplace.json`, so the plugin installs with
  `claude plugin install ai-env@ai-env` (LittlePlanetoid/AI_env#147)
- CI runs `bash -n`, shellcheck and the tests on the scripts, and
  `claude plugin validate --strict .` (LittlePlanetoid/AI_env#147)
