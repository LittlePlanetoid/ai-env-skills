# Plugin logging rules

Learned from the run logs added to ai-env-skills, squadview and tokenbar.
Back to [the skill](../SKILL.md).

## Every plugin

- One file per plugin, `/logs/<name>.log`, append only. One line per event:
  `<YYYY-MM-DDTHH:MM:SSZ> <INFO|ERROR> <event> <detail>`. The time has no
  milliseconds; any level other than `ERROR` is written as `INFO`; each `\r`
  or `\n` becomes one space; an empty detail leaves no trailing space.
- The plugin never creates `/logs`: AI_env provides it. If it is missing or
  cannot be written, the line is dropped quietly. Logging never breaks or
  slows the plugin.
- No rotation or size cap in the plugin: AI_env rotates `/logs`.
- No private data. Log only repo names, issue and PR numbers, labels, agent
  names, states and numbers. Never titles, branch names (often made from
  issue titles), task text, prompts, tool input or output, logins, emails,
  session ids, links or error messages (log the error kind only).
- Log at key points only: idle checks, polls and redraws log nothing unless
  a value changed.

## bash and skills plugins

- `scripts/log.sh <INFO|ERROR> <event> <detail>` always exits 0 and prints
  nothing. `<NAME>_LOG` overrides its path for tests only; `tests/utils.sh`
  points it at `/dev/null`.
- Scripts call it with `2>/dev/null || true`, so they keep working without
  it. An `EXIT` trap logs an `ERROR` line on failure and keeps the exit code.
- A `SKILL.md` calls it as `../../scripts/log.sh …` from the skill's folder.

## TypeScript hook plugins

- No direct file access: the hook runtime refuses `node:fs`, and
  `$.fs.write` replaces the whole file and creates missing folders.
- Append through `$.process.run(['sh', '-c', 'printf "%s\n" "$1" >> "$2"',
  'sh', line, path], { timeoutMs: 2000 })`: the line is an argument, so
  nothing in it runs, and a redirect into a missing folder fails instead of
  creating it.
- Queue the writes in order, never await them, swallow every failure.
- Render and status-line hooks run on every redraw: compare with the last
  logged values and log only on a change.
- Record values needed later (an agent's name) when they first appear.
- Test with the test's own `on('process.run')` hook: no test-only setting in
  the plugin code. `claude -p` never draws the status line or band, so check
  render-side lines in tests or an interactive session.
- Windows has no `sh`, so nothing is logged there.

## What review and QA caught

- Pin the shared line format in each plugin's test (a regex such as `\d\dZ`).
- Branch names leaked issue titles: never log them.
- A failed first write, or an empty or broken file, can stop logging for
  good: write to a temp file and `mv` it into place, and make appends
  tolerate a missing or empty file.
- Placeholders must mean one thing everywhere (`<repo>` vs
  `<owner>/<repo>`): compare values in the same form.
- A process per event is fine for rare events, never per redraw.
