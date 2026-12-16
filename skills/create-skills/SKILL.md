---
name: create-skills
description: Writes a new custom skill into this repository's skills/ folder, or improves one there, and checks it with the plugin validator. Use when the user asks to create, write, add or improve a skill, or to turn a workflow from the conversation into a skill.
argument-hint: "[what the skill should do]"
---

# Create skills

Write a skill for $ARGUMENTS in `skills/`, starting from
`docs/skill-template.md`. Work from the root of this repository.

## Steps

1. **Collect.** Take the steps, rules and corrections from the conversation
   or from what the user describes. If the job, the trigger or the side
   effects are unclear, ask once before writing.
2. **Name.** Lowercase letters, digits and hyphens, at most 64 characters,
   without `claude` or `anthropic`. Check that `skills/<name>/` does
   not exist yet; if it does, edit that skill instead.
3. **Description.** Third person, under 1,024 characters: what it does, then
   "Use when …" with the words the user would say. This is all Claude sees
   before the skill loads, so the trigger words matter most.
4. **Invocation.**
   - Leave model invocation on, so Claude uses the skill whenever it fits.
     Never add `disable-model-invocation: true`. If the skill has side
     effects (push, merge, deploy, delete, send), its steps stop and ask
     before each one that cannot be undone.
   - Background knowledge the user never runs as a command: add
     `user-invocable: false`.
   - Takes input: add `argument-hint` and use `$ARGUMENTS` in the body.
5. **Body.** Copy the template to `skills/<name>/SKILL.md`, delete
   its notes, and write numbered steps in the order Claude must act. Keep
   only what Claude would get wrong without the skill: no explanations of
   tools it knows. Under 500 lines; move long reference material to
   `reference/<topic>.md`, linked from `SKILL.md`, one level deep. Commands
   that must never vary go in `scripts/`, called with "Run".
6. **Validate.** Run `claude plugin validate --strict .` and fix every
   error and warning.
7. **Register.** Add a row for `/ai-env-skills:<name>` to the "Included skills"
   table in `README.md`, and a line under `## [Unreleased]` in
   `CHANGELOG.md`.
8. **Install docs.** If the user has not said yet whether the `ai-env-skills`
   plugin is listed in the official Claude Code plugin directory, ask once.
   Then check in this order; the first match wins:
   1. Listed: nothing to do.
   2. No `.claude-plugin/marketplace.json`: say that the plugin has no
      marketplace, so it is only loaded with `--plugin-dir`. Installing it
      by GitHub URL needs that file. Ask before adding it and an
      `## Install` section to `README.md`; change nothing without a yes.
   3. `README.md` shows the GitHub-URL form below, at the prompt and from a
      shell: leave it as is. No duplicate, no rewrite.
   4. `README.md` shows the old `--marketplace` form: replace it with the
      GitHub-URL form below.
   5. Anything else (no `## Install` section, or partial or other install
      text): ask before adding or changing the `## Install` section; change
      nothing without a yes. ``## Install the `claude` Bash command`` is not
      that section.

   The GitHub-URL form adds the repository as a marketplace, then installs
   the plugin from it. `<plugin>` is the `name` in
   `.claude-plugin/plugin.json`, `<marketplace>` the `name` in
   `.claude-plugin/marketplace.json`. At the prompt:

   ```
   /plugin marketplace add https://github.com/<owner>/<repo>
   /plugin install <plugin>@<marketplace>
   ```

   Then pick a scope (user is first). From a shell:

   ```
   claude plugin marketplace add https://github.com/<owner>/<repo>
   claude plugin install <plugin>@<marketplace>
   ```
9. **Try it.** Tell the user to start a new session with
   `--plugin-dir .` from this repository's root (or `--plugin-dir` and the
   path to its clone) and to run `/ai-env-skills:<name>` on a real task. Skills
   load at session start, so the current session cannot test it.
