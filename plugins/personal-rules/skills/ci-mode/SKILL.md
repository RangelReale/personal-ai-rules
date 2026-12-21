---
name: ci-mode
description: Choose how much CI runs - "full" tests every platform and component on every pull request and push, "tiered" goes back to the default (quick pull requests on Linux, every platform on master, in the merge queue and before a release). Records the choice as ci-mode in .github/personal-rules.yml. Use only when the user asks to test everything all the time or to go back to tiered CI.
argument-hint: full | tiered
disable-model-invocation: true
---

# Test everything all the time, or go back to tiers

The reference is [reference/features.md](../../reference/features.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/features.md`, feature `ci`, "Tiered CI").

The argument is `full` or `tiered`; without one, say which mode the record holds (no `ci-mode` is
`tiered`) and ask. For one pull request, suggest the label `ci:full` instead, and only for a
risky change in shared code: it builds macOS, and the merge queue builds every platform anyway.

1. Read `.github/personal-rules.yml`. `ci` must be in `features`; else stop and say that
   `/personal-rules:add-ci` adds it. If `ci-mode` already matches, check step 2 and report; stop
   unless something is missing.
2. The mode works through `changes.yml` of this repository at v0.10.0 or newer, which reads the record.
   If the CI pins an older ref, or is `custom` without it, do the conversion in the reference
   ("Converting an existing CI") in the same worktree, after showing the edits and getting a yes.
3. In a worktree, set `ci-mode`, commit (`ci: test everything on every run`, or `ci: go back to
   tiered CI`) and merge it with `/personal-rules:mmp`. The protection needs no change: `CI result`
   stays the only required check.
4. Report the mode. Open pull requests follow it from their next push; documentation and version-only
   changes still build nothing. For `full`, say what it costs: every pull request waits for the
   slowest platform, and macOS jobs queue across all the account's repositories.
