---
name: build-queue
description: Make the heavy commands of this computer (builds, test suites, packages) take turns, so that sessions in several worktrees and repositories do not run them all at once - opts the computer or the current repository in or out, and sets how many may run at once. Also lets one worktree at a time test and merge (the merge turn), and reports how long commands waited and ran, and what ran again. Without an argument, says who runs and who waits. Use when the user asks for a build queue or a merge turn, says that too many builds run at the same time, that the computer cannot handle them, or that sessions test again after each other's merges, or asks what the queue is doing or how long it takes.
argument-hint: "[on [places] | off | repository | merge-turn [on | off] | report [days]]"
---

# Heavy commands take turns

How it works: [reference/features.md](../../reference/features.md)
(`${CLAUDE_PLUGIN_ROOT}/reference/features.md`, "The build queue"). It acts only where **both** opted in:
the computer, and the repository. `build-queue` is on the PATH of every session (it is
`${CLAUDE_PLUGIN_ROOT}/bin/build-queue`).

- **No argument:** `build-queue --status`, and whether this repository's record has the list
  `build-queue`. Report both, and change nothing.
- **`on [places]`:** `build-queue --on [places]` opts this computer in, for every repository that opted in.
  `places` is how many commands run at once: 1 unless the user says otherwise. It writes one file in the
  user's own configuration, never in a repository. Then look at this repository's record, and offer
  `repository` when the list is missing.
- **`off`:** `build-queue --off`. What waits then starts at once.
- **`repository`:** add the list to `.github/personal-rules.yml`, in a change that lands by the
  repository's stage. Survey its heavy commands (`CLAUDE.md`, the Taskfile, the language skill's "Check a
  change"): what builds everything, runs the whole test suite, or makes a package, also when it is called
  without the Taskfile. Leave out what takes seconds, with a `!` line where a listed command would cover
  it. Show the list and ask before writing it.
- **`merge-turn on` or `off`:** set `merge-turn` in `.github/personal-rules.yml`, in a change that lands by
  the repository's stage. Only for stage `early` or a repository with an `integration-branch`, where the
  local tests are the only ones before the merge; for another one propose `/personal-rules:merge-queue`,
  which tests on GitHub. It needs the computer's opt-in too. The first in line for the turn can test on top
  of the work that merges before it (`build-queue --merge-ahead`, `--merge-tested`): `/personal-rules:mmp`
  does that by itself.
- **`report [days]`:** `build-queue --report [days]` (7). Say what stands out: the commands with the most
  total time, many runs `again`, long waits. A run `again` is not always a waste: the code may have changed.
  For merge turns it also says how many needed no second run, because the tests ran ahead of the turn.

A session reads the hooks at its start: one that was open before the plugin had the queue does not take part.
