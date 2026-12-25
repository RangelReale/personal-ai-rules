---
name: build-queue
description: Make the heavy commands of this computer (builds, test suites, packages) take turns, so that sessions in several worktrees and repositories do not run them all at once - opts the computer or the current repository in or out, and sets how many may run at once. Without an argument, says who runs and who waits. Use when the user asks for a build queue, says that too many builds run at the same time or that the computer cannot handle them, or asks what the queue is doing.
argument-hint: "[on [places] | off | repository]"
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

A session reads the hooks at its start: one that was open before the plugin had the queue does not take part.
