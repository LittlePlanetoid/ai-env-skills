# ai-env-skills

Custom Claude Code skills, shipped as the `ai-env-skills` plugin, so each skill runs
as `/ai-env-skills:<skill>`.

## Install

In [AI_env](https://github.com/LittlePlanetoid/AI_env) the plugin is baked
into the image. Elsewhere, add this repository as a marketplace and install
the plugin from it. At the prompt:

```
/plugin marketplace add https://github.com/LittlePlanetoid/ai-env-skills
/plugin install ai-env-skills@ai-env-skills
```

Then pick a scope (user is first). From a shell:

```bash
claude plugin marketplace add https://github.com/LittlePlanetoid/ai-env-skills
claude plugin install ai-env-skills@ai-env-skills
```

Or load a clone for one session:

```bash
claude --plugin-dir /path/to/ai-env-skills
```

## Custom skills

```text
.claude-plugin/plugin.json
skills/
└── <skill>/
    ├── SKILL.md        # required, under 500 lines
    ├── reference/      # optional: longer docs, linked from SKILL.md
    └── scripts/        # optional: commands Claude runs as they are
```

To add a skill, ask Claude for one, or run `/ai-env-skills:create-skills`, from
this repository. To write one yourself, copy `docs/skill-template.md` to
`skills/<skill>/SKILL.md` and follow the notes in it. To try a skill, start
Claude Code from this repository with the working copy loaded:

```bash
claude --plugin-dir .
```

Included skills:

| Skill | What it does |
| --- | --- |
| `/ai-env-skills:dev` | Develops a task in any language: plan, then by default does it alone (edit, tests, self-review, PR) and merges on your go for merge. Ask for a team to get a dev, reviewer, QA and publisher instead: internal review and QA rounds, the dev pushes once both pass, then the publisher opens the PR |
| `/ai-env-skills:create-skills` | Writes or improves a skill in `skills/` and validates it |
| `/ai-env-skills:create-plugins` | Creates a new plugin repository like yours (TypeScript hooks or bash and skills) with a run log, tests, docs and install README; asks before creating the GitHub repository, tagging or pinning it in AI_env |
| `/ai-env-skills:python-tests` | Writes pytest tests your way (classes, behaviour, no mocks), runs them and fixes failures |
| `/ai-env-skills:release` | Issue, branch, draft PR and CI, then stops for your review; merges and tags only when you ask |
| `/ai-env-skills:remote-working` | Starts a Remote Control session and prints its link as a QR code |
| `/ai-env-skills:write-docs` | Sets up docs generated from the code: TypeDoc for TypeScript plugins, a CI-checked `docs/reference.md` for bash and Markdown repositories, or both |
| `/ai-env-skills:stand-by` | Watches all your repositories (a watcher wakes it within about 2 minutes of new activity, with an hourly safety scan): posts a plan on each open issue without one and develops it on your "ok for plan"; acts on your new comments; sets each new issue's priority, learning from your corrections |

The plugin also has a `SessionStart` hook (`hooks/hooks.json`) that adds the
short token-saving rules in `hooks/token-rules.md` to each session: filter
long command output, read only the lines needed, no needless sub-agents.

## Run log

In AI_env, the skills and their scripts append one line per key event (plan
posted, round start and end, push, PR opened, merge, new stand-by activity,
labels set, errors) to `/logs/ai-env-skills.log`:
`<UTC time> <INFO|ERROR> <event> <detail>`, with only repository names, issue
and PR numbers, labels and events. Without a writable `/logs`, nothing is
written.

## Measure token use

Claude Code keeps each session transcript in
`~/.claude/projects/<project>/<session>.jsonl` (under `$CLAUDE_CONFIG_DIR`
instead of `~/.claude` when it is set). `scripts/usage.sh` prints one line
per model call of the main thread (time, what started the turn: `scan`,
`pr-loop` (the release skill's old PR loop, in older transcripts),
`agent-msg` or `user`; new input, cache read, cache write and
output tokens), then the totals. Subagent calls are left out.

```bash
scripts/usage.sh ~/.claude/projects/<project>/<session>.jsonl 2026-01-01T10:00
```

The optional second argument, a UTC time (`YYYY-MM-DDTHH:MM`), keeps only
calls from that time on. To measure a change, run it on a stretch of a
session before the change, then on one after it, and compare the totals.

## Reference

[`docs/reference.md`](docs/reference.md) lists every skill, hook, monitor and
script with its description, generated from the code by `scripts/gen-docs.sh`.
After changing one of them, run the script and commit the result: CI fails on
a stale reference.

## Tests

```bash
for t in tests/test-*.sh; do bash "$t"; done
claude plugin validate --strict .
```
