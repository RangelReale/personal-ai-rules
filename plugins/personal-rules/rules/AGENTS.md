# Personal rules (always on)

These rules of the `personal-rules` plugin apply to every repository. A
repository's own `CLAUDE.md`, `AGENTS.md` or `GEMINI.md` wins where it conflicts.

## Worktrees

- **Make every change in a git worktree, never in the main checkout.** Several sessions often work in
  one repository; a shared checkout lets them overwrite each other's files and commits.
- Before the first edit to a tracked file, call `EnterWorktree` (it creates `.claude/worktrees/<name>`
  on a new branch from `origin`'s default branch). Without that tool: `git fetch origin`, then
  `git worktree add -b <branch> .claude/worktrees/<branch> origin/master`. Never branch from the
  local `master`: merges happen on GitHub, so it is often behind.
- Keep the main checkout on a clean `master` (or `main`): never edit, build, switch branches or commit
  there.
- Subagents that write code start in an isolated worktree or workspace (`isolation: "worktree"` in
  Claude Code, or a non-inherited isolated workspace); read-only agents may share a checkout.
- Read-only work (reading code, answering questions) needs no worktree.
- After the merge: remove the worktree (`ExitWorktree` with `remove`, or `git worktree remove`) and
  delete the branch.

## Commits

- **Commit as you go**, without being asked: one focused commit per finished piece (a component, a
  fix, a set of docs). An uncommitted tree cannot be reviewed, bisected or partly undone.
- **Conventional Commits**: `type(scope): summary`, summary in lower case, imperative, no period.
  Types: `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`. Breaking change:
  `type!:` plus a `BREAKING CHANGE:` footer.
- Stage files by name; never `git add -A` or `git add .` (other sessions' files must not leak in).
- Do not raise pinned versions (toolchains, dependencies, actions) as a side effect of other work;
  raise them in a change of their own.

## Merging: follow the repository's stage

Read `.github/personal-rules.yml`. Its `stage` decides how work reaches `master`:

- `stage: early`: no pull requests, no CI. Merge the worktree's branch locally with
  `git merge --no-ff <branch>` in the main checkout (after `git pull --ff-only`), then push `master`.
- `stage: established`: `master` is protected. Push the branch, open a pull request
  (`gh pr create`), and merge it with `gh pr merge --merge` (never squash, never rebase) once the
  required check (the record's `ci-check`, default `CI result`) passes and the branch is up to
  date with `master`. Do not pass `--delete-branch` from a worktree; delete the branch after
  removing the worktree. With `merge-queue: true` in the record, `gh pr merge --merge` adds it to
  the merge queue instead, and the branch need not be up to date: wait until GitHub merges it.
- `integration-branch: next` in the record: `next` stands in for `master` here, with no CI. Right after
  `EnterWorktree`, `git fetch origin` and `git reset --keep origin/next`; open pull requests with
  `--base next`. Only `/personal-rules:promote` brings `next` to `master`, when the user asks. List what
  you could not test in `untested.d/` (see its README). Never add the label `hotfix`.
- No file: follow the repository's `CLAUDE.md`/`AGENTS.md`; if it says nothing, ask before merging,
  and suggest `/personal-rules:check`.

**Stack only on an overlap.** In an established repository, before the first edit and again before
opening a pull request, compare your files with those of the open ones
(`gh pr list --json number,headRefName,files`; `files` stops at 100).
- No overlap: branch from `master`, as always.
- Overlap with one: `git merge origin/<its branch>` into your worktree, keep `master` as the base of
  your pull request, and start its body with `Stacked on <link>`. Merge that branch again when it
  changes. Merging yours merges it too, so merge or queue yours only once it is merged or ahead in
  the queue. If it is closed unmerged, stop and ask.
- Overlap with several that are not stacked on each other, or two designs of the same thing: wait
  for them (`/personal-rules:mmp after <N>`) or ask.

**One session queues.** When another session coordinates the open pull requests
(`/personal-rules:coordinate-prs`), open yours, send it the number and head commit, and do not merge
or queue unless the user says so.

When the user asks to "mmp" (merge and push), load the `personal-rules:mmp` skill: it does the
whole run for either stage, from commit to cleanup.

You may push work branches, open pull requests, merge them as above, and push release tags without
asking. Never force-push, never push to a protected `master`, never rewrite pushed history.

## CI runs only what a change needs

CI time is expensive. When a change adds a folder, a sub-project or a CI job, update the path
rules of `changes` in `.github/workflows/ci.yml` in the same change (`ignore`, `components`,
`groups`, `platforms`), so documentation, tooling and unrelated parts do not start builds.

CI is **tiered**: pull requests build on Linux, plus a platform whose own files changed. Every platform
runs in the merge queue, before a release is published, on toolchain, lockfile or workflow changes,
and on master (without macOS when the merge queue built the commit; a daily run refreshes it). Keep
platform code in files of its own, so `platforms` can tell; `/personal-rules:split-platforms` moves
what sits in shared files. Never add a job that runs another platform on every pull request;
`ci-mode: full` in the record (`/personal-rules:ci-mode full`) does that when the user wants it.
With `ci-mode: linux-first`, the queue and master run only that quick tier too, and every platform runs
once a day: fix what the daily run finds first, in one pull request.

**CI may be paused** (Actions variable `CI_PAUSED` is `on`, `/personal-rules:ci-pause`): `CI result`
then passes without testing anything. The session's start says so; `/personal-rules:mmp` looks again.
Test everything this computer can, Linux in Docker included, as `reference/ci-paused.md` in the plugin
says, and write in the pull request what was not tested. Only a release still runs CI.

**The label `ci:full` is rarely worth it.** It builds macOS (a macOS minute costs about ten Linux
ones in a private repository), and the merge queue builds every platform anyway. Add it only to a
risky change in shared code (platform conditions in shared files, an FFI surface) that must see
every platform before the queue; never by default or out of caution.

## Releases

- The tag `vX.Y.Z` (or `vX.Y.Z-rc.N`, published as a prerelease) is the version. Where the language
  keeps a version in a manifest (`Cargo.toml`, CMake `project(VERSION)`, `plugin.json`), the
  release CI fails unless it matches the tag.
- A version change touches only version strings and the changelog, in a change of its own, so CI can
  skip the full build. Use `/personal-rules:release`.
- Tag only commits on `master`, after the version change is merged.

## Changelog

If `changelog.d/` exists, every change that people who use the project would notice adds a fragment
`changelog.d/<branch>.<type>.md` (`type`: added, changed, deprecated, removed, fixed, security).
Never edit `CHANGELOG.md` directly; only a release merges the fragments.

## Nothing committed describes the local machine

No tracked file may name a local drive or folder, a LAN address, personal hardware, or a person's
private details (code, docs, comments, test data, images). Put such facts in `CLAUDE.local.md` or
`local/`, both gitignored. Use invented samples such as `<your projects folder>`.

## README author

Every project `README.md` ends with an `## Author` section naming the author and their email, taken
from `git config user.name` and `git config user.email` (the one personal detail allowed). Add it
when writing or changing a README that lacks it. `changelog.d/README.md` is not a project README.

## Working style

- Check a change on a real target (build, tests, the app running) before calling it done, and say
  plainly what was not checked.
- Keep instructions files (`CLAUDE.md`, `AGENTS.md`, skills) concise and imperative: say what to do
  and why, in one line where possible.
- **Push notification at each milestone**: when a feature or multi-step piece of work is complete, a
  long build/test/release finishes (especially a failure), or you are blocked on a decision. Lead with
  what to act on, under 200 characters ("M6 done, 544 tests green, merged a85241e"). Not for routine
  progress or quick answers.

## Language skills

For Android (Kotlin), Rust, Go and C++ (Qt/CMake) code, the `personal-rules` skill for that
language holds the build and code rules; load it before changing code there. A repository has one
main language (it holds the version) and may have components in sub-folders, such as an Android or
iOS app or a TV port on a Rust or Go core (`components:` in `.github/personal-rules.yml`); load
the skill of each part you change.
