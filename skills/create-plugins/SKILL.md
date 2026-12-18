---
name: create-plugins
description: Creates a new Claude Code plugin repository the way the user's plugins are made - a TypeScript hook plugin like squadview and tokenbar, or a bash and skills plugin like ai-env-skills - from a template with a run log, its tests, docs and an install README, and asks before creating the GitHub repository, tagging it or pinning it in AI_env. Use when the user asks to create, start, scaffold or set up a new plugin.
argument-hint: "[plugin name and what it does]"
---

# Create plugins

Create a plugin for $ARGUMENTS from [reference/template/](reference/template/).
Logging follows [reference/logging.md](reference/logging.md). Ask once for
anything below that is unclear.

## Steps

1. **Ask** the name (lowercase letters, digits and hyphens), one line on what
   it shows or does, and its kind:
   - **TypeScript hook**: status line, band or hooks in the session
     (squadview, tokenbar).
   - **bash/skills**: skills and the shell scripts they run (ai-env-skills).
2. **Scaffold** a new folder next to the user's other repositories, never
   inside one: copy `template/common/` and `template/<typescript|bash>/`, then
   replace `<name>`, `<NAME>` (upper case, `-` as `_`), `<description>`,
   `<owner>` (`gh api user --jq .login`), `<year>`, `<copyright holder>`
   (`git config user.name`) and, for bash, `<claude code version>` (the
   `CLAUDE_CODE_VERSION` AI_env pins). `git init` it. No `<…>` placeholder may
   remain except in `README.md`'s log and develop lines and the CHANGELOG
   line, which step 3 fills.
3. **Make it do its job**: write the plugin's first feature from the user's
   line, in the template's layout (`hooks/register.tsx`, or `skills/<skill>/`
   with `/ai-env-skills:create-skills`). Log its events with the template's
   `log` helper as `reference/logging.md` says, and add their tests next to
   the template's. Fill the README's log line (which events, what each line
   holds), its develop commands (TypeScript: `claude --plugin-dir .`,
   `claude plugin validate .`, `claude plugin test .`; bash: the
   `tests/*.sh` loop and `claude plugin validate --strict .`) and the
   CHANGELOG line.
4. **Docs**: run `/ai-env-skills:write-docs` on the new folder.
5. **Check** locally:
   - TypeScript: `claude plugin test .` passes, and `claude plugin validate .`
     passes. Its `--strict` mode also fails on a known type warning in the
     log test's mocked `process.run`, as in tokenbar.
   - bash: every `tests/*.sh`, `shellcheck --severity=warning` and
     `claude plugin validate --strict .` pass.
6. **Publish, asking before each step**: these leave the machine, so ask the
   user once per step and do it only on a yes.
   1. Create the GitHub repository (`gh repo create <owner>/<name> --public
      --source . --push`, after a first commit) and add the `ai` topic.
   2. Create the workflow labels with the release skill's
      `scripts/labels.sh <owner>/<name>`.
   3. Tag `v0.1.0` and publish its release, as the release skill says.
   4. Pin it in AI_env: a separate AI_env issue and PR adding
      `{ "name": "<name>", "version": "0.1.0", "url": "https://github.com/<owner>/<name>.git", "method": "git" }`
      to `plugins.json`.

## Rules

- The plugin never creates `/logs` and never logs private text
  (`reference/logging.md`).
- Keep the template's layout and names, so every plugin of the user reads
  the same.
