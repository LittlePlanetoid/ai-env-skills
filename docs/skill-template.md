---
name: doing-something
description: Does X to Y. Use when the user asks to X, mentions Y, or wants Z.
---

# Doing something

Copy this file to `skills/<name>/SKILL.md`, where `<name>` matches the
`name` above: lowercase letters, digits and hyphens. Then delete this
paragraph.

Write the description in the third person, with what the skill does first
and when to use it second; it is the only part Claude sees before the skill
loads. Claude may use any skill when it fits and asks the user first when
it is not sure; do not add `disable-model-invocation: true`. A skill with
side effects, such as a release or a deploy, stops and asks before each
step that cannot be undone.

## Steps

1. One action per step, in the order Claude must do it.
2. Say what to run, not why it works: Claude knows the tools.

## Rules

- Only what Claude gets wrong without this skill.

## More

Keep this file under 500 lines. Put long reference material in
`reference/<topic>.md` and link it from here, one level deep. Put commands
that must run exactly the same way every time in `scripts/`, and say "Run".
