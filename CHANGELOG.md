## [1.0.0] - 2026-12-15

### 🚀 Features

- The `ai-env` plugin moved from AI_env into this repository, with its own
  version line: the skills `create-skills`, `dev`, `python-tests`,
  `release`, `remote-working` and `stand-by`, their scripts,
  `docs/skill-template.md` and the tests of the release skill's scripts
  (#147)
- `/ai-env:create-skills` works from this repository's root: skills go in
  `skills/<name>/`, it validates with `claude plugin validate --strict .`
  and is tried with `--plugin-dir .` (#147)
- `.claude-plugin/marketplace.json`, so the plugin installs with
  `claude plugin install ai-env@ai-env` (#147)
