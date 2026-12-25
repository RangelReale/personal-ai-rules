# Instructions for AI agents

This repository holds Rangel Reale's reusable AI coding rules, as a Claude Code plugin marketplace
(`personal-ai-rules`, plugin `personal-rules`), an Antigravity plugin (`plugins/personal-rules/`),
and reusable GitHub Actions workflows.

## Using the rules from another AI tool

The rules are plain Markdown; read them directly:

- Always-on rules for every repository: `plugins/personal-rules/rules/AGENTS.md`.
- Language rules: `plugins/personal-rules/skills/{android,rust,go,cpp}/SKILL.md`.
- What a repository should hold, and how to check and fix it:
  `plugins/personal-rules/reference/features.md`.
- Commands (procedures): `plugins/personal-rules/skills/{new-project,check,establish,ci-mode,ci-pause,build-queue,merge-queue,integration-branch,promote,split-platforms,ask-multiple,mmp,coordinate-prs,release,add-*}/SKILL.md`.
  `${CLAUDE_PLUGIN_ROOT}` in them means `plugins/personal-rules/` of this repository.

## Working on this repository

The always-on rules apply here too. In addition:

- **Layout.** `.claude-plugin/marketplace.json` (Claude Code marketplace) → `plugins/personal-rules/`
  (dual Claude Code & Antigravity plugin: `plugin.json` for Antigravity, `.claude-plugin/plugin.json`
  for Claude Code, `rules/AGENTS.md` loaded natively by Antigravity and via `hooks/hooks.json` at
  session start in Claude Code, `skills/`, `reference/`, `templates/`, `scripts/`,
  and `bin/`, whose programs are on the PATH of Claude Code's sessions).
  `.github/workflows/` holds the reusable workflows (`on: workflow_call`) that project callers pin by
  tag, plus this repository's own `ci.yml` and `release.yml`.
- **Keep `rules/AGENTS.md` short** (tests fail at 9000 bytes): it is injected into every session.
  Put detail in skills or the reference.
- **Caller templates are generated.** Edit `scripts/gen-templates.py`, then run
  `python3 -I scripts/gen-templates.py plugins/personal-rules/templates/workflows`; CI fails when
  the committed templates differ.
- **Reusable workflows are a public API.** Projects pin them by tag. Do not rename or remove an
  input or output, or change its meaning, without a major version change; add inputs with
  defaults that keep the old behaviour.
- **One definition of correct.** `check` and every `add-*` command read
  `reference/features.md`; change an expectation there, not in a skill.
- **Check a change:** `bash tests/run.sh`, `actionlint`, `bash scripts/lint-templates.sh`,
  `shellcheck plugins/personal-rules/scripts/*.sh scripts/*.sh tests/*.sh`,
  `claude plugin validate .`.
- **Releases.** `version` in `plugins/personal-rules/.claude-plugin/plugin.json` and
  `plugins/personal-rules/plugin.json` must match the tag `v<version>` (CI and the release fail
  otherwise). Use the plugin's own `/personal-rules:release`, which bumps both manifests and merges
  `changelog.d/`.
