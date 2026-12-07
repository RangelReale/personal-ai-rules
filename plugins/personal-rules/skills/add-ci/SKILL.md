---
name: add-ci
description: Add or update CI - the language's CI caller workflow with the PR run-name, tiered CI (pull requests on Linux, every platform on master and before a release), path rules fitted to the repository so CI runs only what a change needs, and the single CI result check. Idempotent and safe on an existing repository. Use when asked to add or update the ci setup of a repository, or to make CI faster.
disable-model-invocation: true
---

# Add `ci`

1. Read the `ci` section of [reference/features.md](../../reference/features.md)
   (`${CLAUDE_PLUGIN_ROOT}/reference/features.md`) and
   `.github/personal-rules.yml` (if the record is missing, create it as the reference says, after
   the user confirms the guess).
2. Audit only the `ci` items and show what is `ok`, `differs` or `missing`. If all are `ok`,
   say so and stop. A `ci.yml` without the personal-rules header is the project's own: propose
   adding `ci` to `custom` and audit its contract (reference, "Custom workflows"); replace it with
   the template only if the user asks and the template does everything it does. A CI that is not
   tiered is converted, `custom` or not (reference, "Converting an existing CI").
3. Early-stage repositories normally have no CI: if `stage` is `early`, say that `/personal-rules:establish` adds CI together with the protection, and continue only if the user still wants CI now.
4. Survey the tree and the build for path rules (reference, "Path rules"): propose the `ignore`,
   `components`, `groups`, `platforms` and `full-paths` entries, the full matrix, and the jobs to gate on groups, in one list
   for the user to confirm or trim. Platform code left in shared files cannot get a `platforms`
   line: offer to move it first (`/personal-rules:split-platforms`).
5. In a worktree, apply the fix for each item that is not `ok` and the confirmed path rules,
   keeping the project's own additions; in a `custom` workflow, as edits the user agreed to. Add
   `ci` to `features` in the record and set its `version` to the plugin's. With `release`, add the
   release gate; create the `ci:full` label.
6. Commit (`ci: add ci` for workflows, `chore: add ci` otherwise) and merge by the
   repository's stage.
