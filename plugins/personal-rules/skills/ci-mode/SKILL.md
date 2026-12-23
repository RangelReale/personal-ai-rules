---
name: ci-mode
description: Choose how much CI runs - "full" tests every platform and component on every pull request and push, "linux-first" tests only Linux in the merge queue and on master too, plus a platform whose own files changed, and everything once a day and before a release, "tiered" goes back to the default (quick pull requests on Linux, every platform on master, in the merge queue and before a release). Records the choice as ci-mode in .github/personal-rules.yml. Use only when the user asks to test everything all the time, to test Linux first, or to go back to tiered CI.
argument-hint: full | linux-first | tiered
disable-model-invocation: true
---

# Test everything all the time, Linux first, or in tiers

The reference is [reference/features.md](../../reference/features.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/features.md`, feature `ci`, "Tiered CI").

The argument is `full`, `linux-first` or `tiered`; without one, say which mode the record holds (no `ci-mode` is
`tiered`) and ask. For one pull request, suggest the label `ci:full` instead, and only for a
risky change in shared code: it builds macOS, and the merge queue builds every platform anyway.

With `integration-branch` in the record, `linux-first` and `tiered` change nothing: only promotions run
CI, on Linux and what their labels ask for. `full` tests everything on each promotion. Say so and ask.

1. Read `.github/personal-rules.yml`. `ci` must be in `features`; else stop and say that
   `/personal-rules:add-ci` adds it. If `ci-mode` already matches, check step 2 and report; stop
   unless something is missing.
2. The mode works through `changes.yml` of this repository at v0.10.0 or newer, which reads the record; `linux-first` needs v0.23.0 or newer.
   If the CI pins an older ref, or is `custom` without it, do the conversion in the reference
   ("Converting an existing CI") in the same worktree, after showing the edits and getting a yes.
   `linux-first` also needs the template's daily `schedule` with `refresh`, which is all that tests the
   other platforms then: add it if missing. Its value depends on the path rules, so compare
   `platforms` and `full-paths` with the tree (reference, "Path rules"): every file that only one
   platform compiles, and every build file with conditions for several. A CI that chooses platforms
   by the event (`merge_group`, `push`) follows `full` and `platforms` instead.
3. In a worktree, set `ci-mode`, commit (`ci: test everything on every run`, `ci: test linux first`, or
   `ci: go back to tiered CI`) and merge it with `/personal-rules:mmp`. The protection needs no change: `CI result`
   stays the only required check.
   With `merge-queue: true`, the queue's ruleset follows the mode: `grouping_strategy` `ALLGREEN` in
   every mode, and `min_entries_to_merge` 1 with `linux-first`, 2 otherwise. When they differ, show the
   values and offer to set them as `/personal-rules:merge-queue` does (its step 4, after a yes),
   **before** merging the switch to `linux-first`: with `HEADGREEN`, a quick pull request that passes
   merges the one ahead of it, whose Windows or macOS build still runs or failed.
4. Report the mode. Open pull requests follow it from their next push; documentation and version-only
   changes still build nothing. For `full`, say what it costs: every pull request waits for the
   slowest platform, and macOS jobs queue across all the account's
   repositories. For `linux-first`, say that a break on another platform can be on `master` for up to a
   day, that the daily run's failures are fixed first, and that a release tests everything on its
   tag before it publishes.
