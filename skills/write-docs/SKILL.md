---
name: write-docs
description: Sets up a repository's technical documentation, generated from its code, the way the user's repositories already do it - TypeDoc for TypeScript plugins, a generated and CI-checked docs/reference.md for bash and Markdown repositories, or both for a mixed one. Use when the user asks to write, generate, add or set up technical documentation, API docs, a reference or TypeDoc for a repository.
argument-hint: "[repository folder, default the current one]"
---

# Write docs

Set up generated technical documentation in $ARGUMENTS (the current
repository if empty). The exact files are in
[reference/patterns.md](reference/patterns.md): copy them, then adapt the
names and paths. Work on a branch; shipping it is the release skill's job.

## Steps

1. **Detect** the kind from the tracked files (`git ls-files`):
   - **bash**: shell scripts and Markdown (skills, hooks, monitors), no
     `.ts`/`.tsx` sources.
   - **TypeScript**: a `tsconfig.json` with `.ts`/`.tsx` sources, and no
     shell scripts of its own beyond tests.
   - **mixed**: both.
   - Anything else (Python included): stop and say this kind is not
     supported yet; change nothing.

   Say the kind and why in one line. An existing `typedoc.json`,
   `scripts/gen-docs.sh` or `docs/reference.md` is updated in place, never
   replaced.
2. **bash** (pattern B in the reference):
   1. `scripts/gen-docs.sh` writes `docs/reference.md` from the code, with
      only the sections the repository has: each script's header comment
      (the comment lines right after the shebang), a `--help` text taken from
      its heredoc without running it, the `${NAME:-default}` variables the
      entry scripts read, and for a plugin its skills (frontmatter `name` and
      `description`), hooks and monitors. Leave out values that have one
      source elsewhere, such as pinned versions, and say so.
   2. Add a header comment (usage first) to every script that has none.
   3. `tests/test-gen-docs.sh` checks every script (and skill) is listed and
      fails when the committed `docs/reference.md` differs from a fresh run.
      Add it as a step of the existing CI workflow, and `scripts/*.sh` to its
      syntax and shellcheck steps if they list folders.
   4. Run the script, commit `docs/reference.md`, link it from the README.
3. **TypeScript** (pattern T in the reference):
   1. `typedoc.json` with the exported entry points, `out: docs/api`,
      `excludePrivate`, `skipErrorChecking`, and `tsconfig.docs.json`: the
      repository's `tsconfig.json` may extend a file only Claude Code
      generates, so TypeDoc gets a standalone one.
   2. `docs/api/` in `.gitignore`: the HTML is never committed.
   3. A `Docs` CI workflow: pinned typescript and typedoc,
      `--treatWarningsAsErrors`, `docs/api/` uploaded as the `docs`
      artifact.
   4. `/** */` comments on every export that has none; turn plain `//`
      comments above exports into `/** */`.
   5. A README line under its develop section with the build command.
4. **mixed**: do both. `docs/reference.md` links to the TypeDoc build (the
   `docs` artifact), and one CI workflow runs both checks.
5. **Check** locally: the generator and its test pass, and a stale reference
   fails the test (edit one header comment, run the test, undo); TypeDoc
   builds with `--treatWarningsAsErrors` and lists every export. Run the
   repository's own tests and linters too.
6. **Changelog**: one line under `## [Unreleased]`, in the
   `### 📚 Documentation` section (after Features, per the file's order).

## Rules

- Generated from the code only: never hand-write reference content that
  the code can give, and never copy a value whose single source is elsewhere.
- Pin every tool version in CI and in the README command.
- Publishing to GitHub Pages is out unless the user asks for it.
