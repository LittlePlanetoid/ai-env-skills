## [Unreleased]

### 🚀 Features

- `/ai-env:release` keeps only the newest GitHub release: after publishing,
  it deletes older published releases (drafts and tags are kept) (#6)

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
