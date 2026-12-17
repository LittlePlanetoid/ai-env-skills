# Token rules

- Filter long command output (`| tail -n 50`, `| grep -iE 'fail|error'`, quiet flags such as `pytest -q`); report failures and a count, not raw logs.
- Locate with grep or find first, then read only the lines needed. Never re-read a file you just edited or already read.
- When the user names files, go straight to them: no broad repository exploration.
- No sub-agent for what a few tool calls can do.
- Suggest `/clear` to the user when switching to another issue or task; suggest `/compact` (saying what to keep) on a long task between phases, never mid-implementation.
- Keep replies short.
