# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [1.19.0] - 2027-01-01

### Added

- The record has a required `display-name`: the name people know a project by, such as `My App`, which tools
  such as rrapps show. Entries of `other-releases` have their own. `/personal-rules:check` reports a repository
  without one and proposes the name, and `/personal-rules:new-project` asks for it.

## [1.18.0] - 2027-01-01

### Added

- Every repository with an icon keeps a copy of it in `docs/icon.png` (512×512, or `docs/icon.svg`), not only
  Android apps, so that tools such as rrapps and favdir find it without guessing. `/personal-rules:check`
  reports when it is missing or older than the icon.

## [1.17.0] - 2026-12-31

### Added

- The `android` skill points to the shared Android guide, which names one set of versions for all apps. New apps start with it, and existing ones move only when asked.
- The `rust` skill says the same of its Rust version.

## [1.16.0] - 2026-12-30

### Added

- `/personal-rules:release <name>` releases a part of a repository that has versions and tags of its own,
  such as `my-app/v1.2.0`. The record lists these parts in `other-releases`, and `check` looks at them.
  Without a name, the command asks which one to release.
- `release-publish.yml` and `update-manifest.yml` add an optional `package`, the Android package
  name, to each `.apk` entry of `assets` in `update.json`. When it cannot be read, the release
  warns and leaves it out.

## [1.15.0] - 2026-12-29

### Added

- The session that is next in line for the merge turn can test on top of the work that merges before it, and then
  merges without testing again. `build-queue --merge-ahead` names the commit once the tests of that work run, and
  `build-queue --merge-tested` says whether what would merge is what passed. `/personal-rules:mmp` does both. A hook
  refuses to push the other session's work before it merged.
- `build-queue --report` says how many merges needed no second run.

## [1.14.0] - 2026-12-28

### Added

- One worktree at a time can test and merge, so that sessions do not test again after each other's merges. It is
  opt-in for each repository (`/personal-rules:build-queue merge-turn on`, `merge-turn: true` in
  `.github/personal-rules.yml`), for stage `early` or with an integration branch, on a computer whose build queue is
  on. `/personal-rules:mmp` takes the turn with `build-queue --merge-turn` and gives it back with
  `build-queue --merge-done`. The commands of the worktree that has it go before others that wait, and a hook refuses
  `gh pr merge` without it.
- `build-queue --report [days]` says how long commands waited and ran, how often they failed, and how often they ran
  again after they had passed.

## [1.13.0] - 2026-12-25

### Changed

- The always-on rules ask for US English spelling in the names in code too. Stored and protocol names stay as they are.

## [1.12.0] - 2026-12-25

### Added

- The always-on rules ask for US English spelling in everything written, unless the user asks otherwise.

### Fixed

- Quote `argument-hint` in `merge-queue/SKILL.md` so its YAML frontmatter parses cleanly in Antigravity.

## [1.11.0] - 2026-12-25

### Added

- Heavy commands, such as builds and test suites, can take turns on a computer, over all its sessions, worktrees and
  repositories. It is opt-in for each computer (`/personal-rules:build-queue on [places]`, one command at a time
  by default) and for each repository (`/personal-rules:build-queue repository`, a list in
  `.github/personal-rules.yml`). A session puts `build-queue` in front of such a command, and a hook refuses it
  without. Because the plugin now has a `bin/` folder, claude.ai and Cowork do not install it; Claude Code does.

## [1.10.0] - 2026-12-24

### Removed

- The always-on rules no longer ask for a push notification at each milestone. The skills that wait for something long, such as `promote`, `release` and `mmp`, still send one.

## [1.9.1] - 2026-12-23

### Fixed

- `changelog-check.yml` no longer refuses a promotion that brings a release along. With an integration branch, a
  fragment can be added and removed between two promotions, and then only the new version in `CHANGELOG.md`
  shows. Raise the workflow's version to get this. Without an integration branch nothing changes.

## [1.9.0] - 2026-12-23

### Added

- `/personal-rules:release` can release what `master` holds now in a repository with an integration branch: only
  the version change goes there, which builds nothing, and what waits in the integration branch comes
  with a later release. It asks which way to take. `/personal-rules:promote` no longer takes such a
  version change for a promotion.

## [1.8.0] - 2026-12-23

### Changed

- With an integration branch, `cpp-ci.yml` and `rust-ci.yml` save the compiler cache in every run, so that the
  next run of a promotion, after a fix, reads it, and `cpp-release.yml` downloads Qt each time and reads no
  cache. The workflows see the branch in `.github/personal-rules.yml`, so only their version needs raising.
  Without an integration branch nothing changes: only `master` saves caches, and a release reads Qt's. The new
  inputs `save-cache` and `qt-cache` overrule either.

## [1.7.0] - 2026-12-23

### Changed

- A repository with an integration branch no longer reads `CI_PAUSED`, so a promotion needs no change of a
  variable before or after it. A pause there would also have let an untested pull request into `master`. In
  an existing repository, `/personal-rules:check ci` removes the condition. Other repositories can still be
  paused as before.
- `/personal-rules:promote` opens its pull request so that CI starts once, instead of once more for each label.

## [1.6.0] - 2026-12-23

### Added

- `/personal-rules:ask-multiple [first ask]` collects several asks before any work starts. Claude keeps a
  numbered list, asks questions, reads the code and researches, but changes nothing until you say to
  implement, all of them or only the numbers you name.

## [1.5.1] - 2026-12-23

### Changed

- While CI is paused, a repository with an integration branch no longer asks for the Linux tests in Docker
  or the sanitizers on each change. The promotion tests Linux, and `untested.d/` lists what else is left.
  Other repositories keep the old rule.

## [1.5.0] - 2026-12-23

### Added

- With an integration branch, `untested.d/` lists what each pull request could not test, by system. `mmp`
  writes it, and `/personal-rules:promote` uses it to recommend which systems CI tests, then removes what
  was tested. The rest stays for the next promotion. New: `scripts/untested.sh` and the template of
  `untested.d/README.md`. An existing repository adds that file with `/personal-rules:check`.

## [1.4.0] - 2026-12-23

### Changed

- With an integration branch, pull requests into it run no CI at all: local tests are the only check before
  `/personal-rules:promote`, which tests the batch once. Nothing runs on a push to `master` or daily
  either; a release still tests everything. `ci.yml` needs `branches: [master]` under `pull_request`, and no
  `push` or `schedule`; the ruleset of the branch no longer requires a check.

## [1.3.0] - 2026-12-23

### Added

- With an integration branch, `CI result` fails on a pull request into `master` that is not a promotion, so
  nothing gets there by mistake. You can let an urgent fix through with the label `hotfix`, which agents never add. It needs `changes.yml` at
  this version.

## [1.2.0] - 2026-12-23

### Added

- An integration branch, for repositories that make many small changes: with
  `/personal-rules:integration-branch on`, pull requests go into `next` and test only Linux, and
  `/personal-rules:promote` brings a batch of them to `master` in one tested pull request, when you ask.
  It needs `changes.yml` at this version.
- The pull request labels `ci:<name>`, such as `ci:windows`, `ci:macos` or `ci:ios`, add one platform or
  component to what a pull request tests, in every CI mode.

## [1.1.0] - 2026-12-22

### Added

- `/personal-rules:ci-pause on|off [org | repository ...]` pauses CI with the Actions variable
  `CI_PAUSED`, for some repositories or a whole organization. No runner starts, so it works with no
  minutes left; pull requests and the merge queue go on, and a release still tests everything. Sessions
  are told at their start and test everything they can locally, Linux in Docker included. A repository
  obeys once `/personal-rules:check ci` has added the condition to its `ci.yml`.

## [1.0.0] - 2026-12-22

### Changed

- `/personal-rules:release` tags as soon as the version change is merged, also with
  `ci-mode: linux-first`: the release tests every platform on the tag, so the full CI run before it was
  a repeat. It tags that merge commit by its hash, so later merges stay out of the release.

## [0.23.2] - 2026-12-22

### Fixed

- `changelog-check.yml` no longer mixes a release merged while a pull request was open with the pull
  request's own changes: it could fail one that never touched `CHANGELOG.md`, or miss an edit of it.

## [0.23.1] - 2026-12-22

### Fixed

- `changes.yml` no longer counts files that other pull requests merged while a pull request was open,
  which started builds that the pull request did not need, such as Android's for a C++ change.

## [0.23.0] - 2026-12-22

### Added

- `cpp-ci.yml` has the input `tests`: `'false'` only builds. With `skip-after-queue: ''`, a push to
  master that the merge queue has tested keeps the compiler caches of every platform fresh without
  running the tests again, for repositories where a cache refreshed once a day falls behind.
- `/personal-rules:ci-mode linux-first`: pull requests, the merge queue and master test Linux, plus a
  platform whose own files changed, and a daily run tests every platform and component. For
  repositories where the merge queue mostly waits for macOS. It needs `changes.yml` at this version.

### Fixed

- The merge queue's ruleset asks every pull request of a group to pass (`ALLGREEN`). Before, a quick
  one, such as a change to documents, merged the one ahead of it while that was still being tested or
  had failed. `/personal-rules:merge-queue on` updates an existing queue.

## [0.22.0] - 2026-12-21

### Added

- A daily scheduled CI run refreshes the macOS caches on master when code reached it in the last
  26 hours, through `changes.yml`'s new `refresh` input. The CI templates (all but Android) add the
  `schedule` and a manual `refresh` input (`gh workflow run ci.yml -f refresh=true`).
- `/personal-rules:merge-queue` without an argument reports the queue's settings next to the
  recommended ones, and `on` brings an existing queue's settings up to them.

### Changed

- With a merge queue (`merge-queue: true`), a push to master no longer builds macOS (nor the `ios`
  component): the queue built that commit on every platform. Linux and Windows still build there,
  which keeps their caches fresh. `changes.yml`'s new `skip-after-queue` input picks what is left
  out (default `macos ios`; empty builds everything). Repositories without a queue are unchanged.
- The merge queue template builds two pull requests at once instead of three, and waits up to ten
  minutes for a second one so both merge as one push (`min_entries_to_merge` 2). GitHub still builds
  each queued pull request on its own; grouping saves the runs on master after the merge and the
  builds a failure throws away.
- The rules, `/personal-rules:mmp` and the CI templates say when the label `ci:full` is worth its
  cost: it builds macOS, and the merge queue builds every platform anyway, so it is only for a risky
  change in shared code, never added by default or out of caution.
- `cpp-ci.yml` saves its ccache cache from any run on the default branch, not only from pushes.

### Fixed

- New worktrees start from a freshly fetched `origin/master`, not the local `master`, which is often behind because merges happen on GitHub.

## [0.21.0] - 2026-12-20

### Added

- `/personal-rules:coordinate-prs` gets several open pull requests onto master, often each from its own
  session: it finds which ones conflict, proposes an order and asks once, then tells each session its
  place, queues them in turn, follows the queue and master, and says when each session can clean up.
- The always-on rules and `/personal-rules:mmp` leave merging to the session that coordinates.

## [0.20.0] - 2026-12-20

### Changed

- `cpp-ci.yml` drops from its ccache cache what a successful build did not use, so saved caches no longer
  grow with every push to master.

## [0.19.0] - 2026-12-20

### Added

- An entry of `cpp-ci.yml`'s `matrix` may name its ccache cache with `cache`, so that a larger Linux
  runner shares the cache that the standard one saves. On Windows the two cannot share one, as they
  keep the repository on different drives.
- `cpp-ci.yml` takes `test-jobs`, how many tests run at once: a number, or `cores` for one on each core
  of the runner and at least 4. The default stays 4.

## [0.18.0] - 2026-12-20

### Added

- `queue-cleanup.yml`, a workflow for repositories with a merge queue: it cancels the runs that the
  queue abandons after a failure. `/personal-rules:merge-queue on` adds it, and `check` looks for it.

## [0.17.0] - 2026-12-20

### Added

- The always-on rules say when to stack a pull request on an open one: only when the two change the
  same files. `/personal-rules:mmp` merges a stacked one only after the one below it.
- With the merge queue, a repository may leave the quick tier empty, so pull requests build only the
  platforms whose own code changed. `reference/features.md` has the edits, and `check` accepts them.

### Changed

- The merge queue tests up to three pull requests at once instead of one. `/personal-rules:check`
  reports a repository whose ruleset still builds one; `/personal-rules:merge-queue on` updates it.

## [0.16.0] - 2026-12-16

### Added

- `/personal-rules:add-update-check` sets up the `update-check` feature: `update.json` on every
  release, with `update-assets` worked out from the last release's files, and the client in each
  app. `reference/features.md` now gives the client's rules (once a day, the last manifest kept,
  semver with prereleases, one notice per version, a setting to turn it off, silent failures), and
  `check` audits the apps against them.
- `update-manifest.yml` attaches `update.json` to a release that the project's own job published,
  for releases in `custom`.
- `release-publish.yml` takes `generated-notes: append`, which puts GitHub's list of merged pull
  requests after the changelog section. The default, `fallback`, keeps today's notes.

## [0.15.0] - 2026-12-16

### Added

- The Android skill asks a standalone Android app (`language: android`) to commit a plain copy of
  its launcher icon at `docs/icon.png` (512×512, or `docs/icon.svg`), so tools outside Android can
  show it, and says how to make it from Android Studio's Image Asset wizard or the vector drawable.
  `/personal-rules:check` reports the file when it is missing or older than the launcher icon.

## [0.14.0] - 2026-12-13

### Added

- Every project `README.md` ends with an `## Author` section giving the author's name and email,
  taken from `git config user.name` and `user.email`. The always-on rules say so, and the `readme`
  item of `/personal-rules:check` reports a README without it and appends the section.

## [0.13.0] - 2026-12-11

### Added

- `library: true` in `.github/personal-rules.yml` marks a Rust or Go repository as a library: its
  release workflow is `templates/workflows/release-<language>-library.yml`, which checks the tag
  and publishes the GitHub release with the changelog notes and no files, instead of building
  binaries that a library does not have. `check` reports a library still on the binary template
  as `differs`.

## [0.12.0] - 2026-12-10

### Removed

- CI no longer fails a pull request that adds no changelog fragment, and the `no-changelog` label
  is gone. `changelog-check.yml` still checks that each fragment has a valid name and is not
  empty, and that `CHANGELOG.md` changes only in a release. Adding a fragment for every change
  that people who use the project would notice stays the rule, for the author to follow.
- **Breaking:** `changelog-check.yml` has no `kind` input any more, and a caller that still passes
  it fails. When a repository moves to this version (`/personal-rules:check` reports each item):
  - `.github/workflows/ci.yml`: raise every `@v…` ref to this version, and delete the `with:` block
    (`kind: ${{ needs.changes.outputs.kind }}`) under the `changelog` job. Keep the `labeled` and
    `unlabeled` pull request types: the label `ci:full` needs them.
  - `changelog.d/README.md`: replace the line about the `no-changelog` label with the one in
    `templates/repo/changelog.d-README.md`.
  - `.github/dependabot.yml`: delete `labels: [no-changelog]` and the comment above it.
  - Optionally delete the label: `gh label delete no-changelog --yes`.

## [0.11.0] - 2026-12-07

### Added

- `/personal-rules:split-platforms` moves code that only one platform compiles out of shared files
  (Rust `#[cfg]`, Go `runtime.GOOS`, C++ `#ifdef _WIN32`, CMake `if(WIN32)`) into files of its
  own, without changing behaviour, then refreshes the `platforms` path rules and says which
  platforms it could not compile locally.

### Changed

- `/personal-rules:check` reports platform code left in shared files
  (`⚠️ ci  differs: platform code in shared files`), and converting a CI to tiers, or `add-ci`,
  offers the split.
- The Rust, Go, C++ and Android skills say where code only one platform compiles goes.

## [0.10.0] - 2026-12-07

### Added

- Tiered CI is the default: pull requests build on Linux, and every platform runs on master, in the
  merge queue and, with the new release gate (`release-job-ci.yml`), on the tag before a release is
  published.
- `/personal-rules:ci-mode full` tests every platform and component on every run, and
  `/personal-rules:ci-mode tiered` goes back; recorded as `ci-mode` in `.github/personal-rules.yml`.
  The label `ci:full` does it for one pull request.
- `changes.yml` takes `platforms`, the code that only one platform compiles: a pull request that changes
  it also runs that platform, and no other. New outputs `platforms` and `shared`; `go-ci.yml`,
  `rust-ci.yml` and `cpp-ci.yml` take `platforms`.
- `/personal-rules:check` and `add-ci` convert an existing CI to tiered CI, custom workflows included.

### Changed

- Merge queue runs test every platform, not only Linux, and the queue waits up to 120 minutes for them.
- The Go and Rust CI templates run Windows and macOS in the full matrix; iOS and `other` components
  wait for a full run unless their own paths changed.

### Fixed

- CI runs on master no longer cancel each other while they wait, so each push gets its full run.

## [0.9.0] - 2026-12-07

### Added

- `/personal-rules:merge-queue on|off` turns GitHub's merge queue on or off for an established
  repository, recorded as `merge-queue` in `.github/personal-rules.yml`. With the queue on, `mmp`
  and `release` add the pull request to the queue and wait for GitHub to merge it.
- The CI templates run on `merge_group`, and `changes.yml` compares a merge queue run with its
  group's base, so it builds like a pull request.

## [0.8.0] - 2026-12-06

### Added

- `/personal-rules:mmp after PR 38` (also `after #38`, `after 38`, `after 38, 41`) waits for those pull requests to merge, merges master into the branch and runs the checks on the result before the usual merge and push. `after all` waits for every open pull request except drafts and the branch's own.

## [0.7.0] - 2026-12-05

### Added

- Antigravity plugin support (`plugins/personal-rules/plugin.json`, `rules/AGENTS.md`, and dual-compatible skill paths) so the same plugin works in both Claude Code and Antigravity.

### Fixed

- `android-release.yml` declares the four `ANDROID_*` signing secrets, and the Android release
  templates pass them by name instead of `secrets: inherit`, which does not reach this repository's
  workflows from a repository of another owner (an organization). `inherit` still works.

## [0.6.0] - 2026-11-28

### Added

- `release-publish.yml` can attach `update.json` to a release (`update-manifest: true`): the
  version, the changelog notes and one download per platform, with its sha256, for apps that check
  for a newer version at `releases/latest/download/update.json`. `update-assets` picks the files
  when the guess from the file names is wrong. The schema is
  `reference/update-manifest.schema.json`.
- New opt-in feature `update-check` in `.github/personal-rules.yml`, which `check` audits.

## [0.5.1] - 2026-11-25

### Fixed

- `/personal-rules:mmp` waits for a required check whose workflow is still queued, instead of
  reporting the pull request as blocked when only an optional check has reported so far.

## [0.5.0] - 2026-11-25

### Added

- `release-only: true` on a component in `.github/personal-rules.yml` says only the release builds
  it: `check` reports it as a note instead of asking for a CI job, while still expecting its paths
  to skip the main build and the release to build it.

## [0.4.0] - 2026-11-25

### Added

- `custom: [ci, release]` in `.github/personal-rules.yml` marks workflows a repository writes
  itself: `check` audits what the rules rely on (the required check, path rules, tag and version
  checks, every component built) and never replaces them with a template. A workflow without the
  personal-rules header is never replaced either.
- `ci-check` in the record names the required check when it is not `CI result`; `establish`,
  `release` and merging use it.
- Components of `language: other` (a TV, console or other platform port) with a `build` command
  and one or more paths, new `ci-component-other.yml` and `release-component-other.yml` jobs, and a
  survey that finds Tizen, webOS and other platform ports.

## [0.3.1] - 2026-11-25

### Fixed

- `/personal-rules:mmp` ignores the failed CI result a cancelled run leaves behind and waits for
  the newer run, instead of stopping as if a required check had failed.
- The changelog check allows adding CHANGELOG.md, so a repository can set up its changelog in a
  pull request.

## [0.3.0] - 2026-11-25

### Added

- `/personal-rules:check standard` also adds the standard features a repository lacks (release and
  changelog), and `check` ends its report with the features not opted in.

## [0.2.1] - 2026-11-25

### Fixed

- `/personal-rules:mmp` waits until every check of the pull request has finished, including checks
  that are not required, and stops at once when the pull request was merged or closed meanwhile.

## [0.2.0] - 2026-11-25

### Added

- `/personal-rules:mmp` merges the current worktree's work into master and pushes it, by the
  repository's stage: a local merge for early repositories, a pull request merged on a green CI result
  for established ones.

## [0.1.0] - 2026-11-25

### Added

- The `personal-ai-rules` marketplace with the `personal-rules` plugin.
- Always-on rules injected at session start: worktrees, Conventional Commits, merging by stage
  (early or established), releases, changelog fragments, no local paths, push notifications.
- Language skills for Android (Kotlin), Rust, Go and C++ (Qt/CMake).
- Faster CI: per-repository path rules (`ignore`, `components`, `groups`), Linux-only pull
  request builds with the full matrix on master and toolchain or lockfile changes, ccache for C++,
  and `cargo deny` only when dependencies change.
- Signing secrets in an optional GitHub environment, `release` by default in new repositories.
- Multi-language repositories: a main language plus Android and iOS components, each with its own
  CI and release job that runs when its folder or the main code changed.
- Commands: `new-project`, `check`, `establish`, `release`, `add-ci`, `add-release`,
  `add-changelog`, `add-dependabot`, `add-license`.
- Reusable workflows: `changes`, `go-ci`, `rust-ci`, `android-ci`, `cpp-ci`, `release-check`,
  `release-publish`, `go-release`, `rust-release`, `android-release`, `cpp-release`,
  `changelog-check`, with caller templates for each language.
