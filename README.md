# personal-ai-rules

<img src="docs/icon.png" alt="" width="96" align="right">

My reusable AI coding rules, so a new repository does not start with the same setup again. It is
two things:

- a **Claude Code and Antigravity plugin** (`personal-rules`, marketplace `personal-ai-rules`):
  always-on rules for every session, per-language skills, and commands that set up, audit and
  release a repository;
- **reusable GitHub Actions workflows** that project workflows call, pinned to a tag of this
  repository.

Other AI tools can read the same rules: see [AGENTS.md](AGENTS.md).

## Install on a new machine

In Claude Code:

```
/plugin install personal-rules --marketplace RangelReale/personal-ai-rules
```

(or `/plugin marketplace add RangelReale/personal-ai-rules`, then
`/plugin install personal-rules@personal-ai-rules`). Pick the **user** scope so it applies to
every project.

The same, in `~/.claude/settings.json`:

```json
{
  "extraKnownMarketplaces": {
    "personal-ai-rules": {
      "source": { "source": "github", "repo": "RangelReale/personal-ai-rules" },
      "autoUpdate": true
    }
  },
  "enabledPlugins": { "personal-rules@personal-ai-rules": true }
}
```

Updates arrive when the plugin's `version` changes (a release). Third-party marketplaces do not
auto-update by default: turn it on as above, or in `/plugin` → Marketplaces. Check that it works by
starting a session and asking "which personal rules are active?".

Move rules that used to live in `~/.claude/CLAUDE.md` into the plugin, and keep only
machine-specific notes there.

### In Antigravity

Register the cloned repository's `plugins/` folder globally in `~/.gemini/config/plugins.json` so
updates arrive automatically when you pull:

```json
{
  "entries": [
    { "path": "<your projects folder>/personal-ai-rules/plugins" }
  ]
}
```

Or install a copy directly via the Antigravity CLI:

```sh
agy plugin install ./plugins/personal-rules
```

Antigravity loads `plugins/personal-rules/plugin.json`, applies `rules/AGENTS.md` automatically in
every session, and exposes all skills in `skills/`.

## What applies where

| Kind | Where | How it reaches a project |
|---|---|---|
| Always-on rules | [`rules/AGENTS.md`](plugins/personal-rules/rules/AGENTS.md) | Loaded natively by Antigravity; a `SessionStart` hook prints it into every Claude Code session; nothing to do per project |
| Language rules | [`skills/{android,rust,go,cpp}`](plugins/personal-rules/skills) | Skills whose descriptions match the project's files; Claude loads them when it works on that kind of code |
| Optional features | [`reference/features.md`](plugins/personal-rules/reference/features.md) | Commands below, recorded per repository in `.github/personal-rules.yml` |

**Why a hook for the always-on rules:** a plugin cannot ship a `CLAUDE.md` that loads by itself,
and an `@import` from `~/.claude/CLAUDE.md` would point into the plugin cache, whose path changes
with every version. The hook needs no per-machine or per-project step and updates with the plugin.

### Main language and components

A repository has one **main language** (Android, Rust, Go, C++, or none) that holds the version and
gets the main CI and release jobs. Apps for other platforms in sub-folders are **components**: an
Android app (`apps/<name>-android`, `ports/android`) bundling a Rust or Go native library, or an iOS
port (`ports/ios`). Each component gets its own CI and release job, which runs when its folder or the
main code changed, and takes its version from the tag. iOS exists only as a component: it has no
skill of its own, and its build is the component's own script. `display-name` is the name people know the
project by; every repository has one.

```yaml
# .github/personal-rules.yml
display-name: My App
language: rust
components:
  - { name: android, language: android, path: apps/android, native: rust }
  - { name: ios, language: ios, path: ports/ios }
```

### Release environment

Signing secrets (the Android keystore, macOS certificates) live in the GitHub environment
`release` in new repositories: only jobs that declare it can read them, and it admits only `v*`
tags. Existing repositories can keep repository secrets: `release-environment: ''` in the record.
Secret values cannot be read back, so moving them means entering each one again
(`gh secret set NAME --env release`) and deleting the repository secret. The reusable signing
workflows declare the environment themselves (callers cannot pass environment secrets) and take
the secrets by name under `secrets:` (`secrets: inherit` does not reach them from a repository of
another owner, such as an organization).

### Stages

Each repository is in one of two stages, recorded in `.github/personal-rules.yml`:

- `early` (new projects): work in a worktree, merge locally into `master` (`--no-ff`) and push. No
  pull requests, no CI, no branch protection.
- `established`: `master` accepts only pull requests that pass the `CI result` check, merged with a
  merge commit.

`/personal-rules:establish` moves a repository from one to the other, only when you ask.

An established repository can also turn on GitHub's merge queue (`/personal-rules:merge-queue on`),
for times when many pull requests wait to merge at once. The queue builds two pull requests at
once, each on top of the ones before it, so branches need not be kept up to date by hand, tests
every platform before it merges, and merges pull requests queued close together as one push.
The push to master after it skips macOS, which the queue built; a daily run keeps the macOS cache
fresh. `/personal-rules:merge-queue` with no argument reports the queue's settings;
`/personal-rules:merge-queue off` goes back to merging each pull request directly.

To spend less on CI, it can use an integration branch instead (`/personal-rules:integration-branch on`):
pull requests go into `next` after local tests, with no CI at all, and `/personal-rules:promote` brings a batch of them to
`master` in one pull request, whose labels choose the other systems to test. `master` then holds only
what CI tested, and a whole batch costs one run: nothing runs on a push to `master`, or daily.
Each pull request lists in `untested.d/` what it could not test, such as a system that its author does not have. The
promotion chooses the labels from that list, and removes what CI then tested.

## Commands

| Command | What it does |
|---|---|
| `/personal-rules:new-project [name]` | Asks the main language (android, rust, go, cpp, none), the components (Android, iOS) and the features (release and changelog preselected), writes the base files and the record, stage `early` |
| `/personal-rules:check` | Audits the repository (base files, main language and components, opted-in features, stage) and lists each item as ok, differs or missing; fixes only what you pick. Proposes converting a CI that tests every platform on every pull request to tiered CI. Also finds unlisted components, upgrades pinned workflow refs, and lists the features not opted in |
| `/personal-rules:check standard` | The same, and also adds the **standard features** the repository lacks: `release` and `changelog` (CI comes with `establish`, or whenever you ask for `add-ci`) |
| `/personal-rules:establish` | Adds CI, then (after you confirm the JSON) creates the `master` ruleset: pull requests only, `CI result` required |
| `/personal-rules:ci-mode full\|linux-first\|tiered` | `full` tests every platform and component on every run; `linux-first` tests only Linux in the merge queue and on master too, plus a platform whose own files changed, and everything once a day; `tiered` goes back to the default. Recorded as `ci-mode` |
| `/personal-rules:ci-pause on\|off [org\|repository ...]` | Pauses CI for this repository, the ones you name or a whole organization (a repository's own value wins), with the Actions variable `CI_PAUSED`: only releases and runs by hand start a runner, and Claude tests everything it can on your computer instead. A repository with an integration branch ignores it. Without an argument, says whether CI is paused |
| `/personal-rules:build-queue [on [places]\|off\|repository\|merge-turn [on\|off]\|report [days]]` | Makes heavy commands (builds, test suites) of all sessions on this computer take turns, one at a time or as many as you say. Both the computer (`on`) and each repository (`repository`, a list in its record) opt in. `merge-turn on` lets one worktree at a time test and merge, so sessions do not test again after each other's merges (the next in line tests ahead, on top of what merges first), and `report` says how long commands waited and ran. Without an argument, says who runs and who waits ([how](plugins/personal-rules/reference/features.md#the-build-queue)) |
| `/personal-rules:split-platforms [paths]` | Finds code only one platform compiles inside shared files (Rust `#[cfg]`, Go `runtime.GOOS`, C++ `#ifdef _WIN32`, CMake `if(WIN32)`), lists it, and after you agree moves it into files of its own without changing behaviour; then refreshes the `platforms` path rules and says which platforms it could not compile locally |
| `/personal-rules:merge-queue on\|off` | Turns GitHub's merge queue on or off for an established repository (after you confirm the ruleset change), and records it as `merge-queue`; without an argument, reports its settings |
| `/personal-rules:integration-branch on [name]\|off` | Sends day-to-day pull requests into a branch such as `next`, with no CI, instead of `master` (after you confirm the ruleset changes), and records it as `integration-branch`; without an argument, reports its state |
| `/personal-rules:promote [windows] [macos] [<component>] [full]` | Brings the integration branch to `master` in one pull request: Linux is always tested, and each system you name; without names, it recommends which, from what `untested.d/` lists. Merges when CI passes, and takes fixes back to the integration branch |
| `/personal-rules:ask-multiple [first ask]` | Collects several asks, one message at a time: Claude keeps a numbered list, asks questions, reads the code and researches, but changes nothing until you say to implement (all, or only the numbers you name). Also runs when you say that more asks follow or to wait |
| `/personal-rules:mmp` | Merges the current worktree's work into master and pushes, by the repository's stage: a local `--no-ff` merge for `early`, a pull request merged on a green `CI result` for `established`. Commits, adds a missing changelog fragment, runs the checks, then removes the worktree and branch. `/personal-rules:mmp after PR 38` (or `after #38`, `after 38`, `after 38, 41`) first waits for those pull requests to merge, and `after all` for every open one except drafts and its own; then it merges master into the branch and always runs the checks on the result. Also runs when you say "mmp" |
| `/personal-rules:coordinate-prs [numbers]` | For several open pull requests, often each from its own session: finds which ones conflict, proposes a merge order and asks once, then tells each session its place, queues them in turn, follows the queue and master, and tells each session when it can clean up. Also runs when you ask in which order to merge, or to sync the sessions |
| `/personal-rules:release [patch\|minor\|major\|X.Y.Z]` | Raises the version, merges `changelog.d/`, lands the version change, pushes the `vX.Y.Z` tag, watches the release. With an integration branch, asks whether to release `master` as it is or to promote first |
| `/personal-rules:release <name> [patch\|minor\|major\|X.Y.Z]` | The same for a part of the repository with versions and tags of its own, such as `my-app/v1.2.0`, which the record lists in `other-releases` |
| `/personal-rules:add-ci` | The language's CI caller: `PR #<n>: <title>` run names, docs-only and version-only changes skip the build, one `CI result` check |
| `/personal-rules:add-release` | The release caller: a `vX.Y.Z` tag (or `vX.Y.Z-rc.N`, a prerelease) is checked against the manifest, built and published |
| `/personal-rules:add-changelog` | `changelog.d/` fragments and the CI check of their names and content |
| `/personal-rules:add-dependabot` | Monthly grouped GitHub Actions updates |
| `/personal-rules:add-license` | MIT license |
| `/personal-rules:add-update-check` | The apps tell their users when a newer version is out: each release attaches `update.json`, and each app checks it once a day (can be turned off) and shows what changed with a download link |

Every command is idempotent: on an existing repository it adds what is missing and keeps the
project's own changes.

## Reusable workflows

Project callers live in [`templates/workflows`](plugins/personal-rules/templates/workflows)
(`ci-<language>.yml`, `release-<language>.yml`, plus `-generic` for other languages,
`release-<language>-library.yml` for a Rust or Go library, which publishes no files, and
`ci-component-*.yml`/`release-component-*.yml`, the jobs a component adds). They call:

| Workflow | Purpose |
|---|---|
| `changes.yml` | Classifies a change as `docs`, `version` or `code`, and says whether the main code and which components and platforms changed; builds run only for what changed |
| `go-ci.yml`, `rust-ci.yml`, `android-ci.yml`, `cpp-ci.yml` | Language checks; `android-ci` also builds an Android component with its Rust or Go native library |
| `changelog-check.yml` | Fragment names and content, and that `CHANGELOG.md` changes only in a release, also one inside a promotion |
| `release-check.yml` | Tag format, manifest version equals the tag, tag on the default branch |
| `go-release.yml`, `rust-release.yml`, `android-release.yml`, `cpp-release.yml` | Release files, uploaded as `release-*` artifacts |
| `release-publish.yml` | Creates the GitHub release with the changelog section as notes (optionally followed by the merged pull requests) and attaches the files, and `update.json` for apps that check for a new version |
| `update-manifest.yml` | Attaches `update.json` to a release that the project's own release job published |

### Running only what a change needs

CI speed is the point of `changes.yml`; every caller gates its jobs on it:

- **Skipped entirely:** documentation and other files no build reads (built in: `*.md`, `docs/`,
  `LICENSE*`, `.claude/`, editor settings, issue templates, `dependabot.yml`; plus the repository's
  `ignore` paths such as `site/` or `tools/dev/`), and version-only changes (a release's version
  bump and changelog).
- **Per part:** a component's job runs when its folder or the main code changed; the main build
  runs only when the main code changed.
- **Per platform:** `platforms` lists the code that only one platform compiles (`*_windows.go`,
  `src/platform/*_macos.cpp`); a pull request that changes it also runs that platform, and no other.
  `/personal-rules:split-platforms` moves such code out of shared files so the rules can see it.
- **Per signal:** `groups` gate jobs that only some files need, such as `cargo deny` on
  `Cargo.lock`/`deny.toml`.
- **Tiered:** pull requests build on Linux (with the Android app, if there is one); every platform
  runs on pushes to master, in the merge queue, on the tag before a release is published, and on
  changes that can break one platform (workflows, toolchain pins, lockfiles, `CMakePresets.json`).
  With the merge queue, pushes to master skip macOS (the queue built the commit) and a daily
  scheduled run rebuilds it on master when code changed, to keep its cache fresh.
  To test everything: the label `ci:full` for one pull request, `/personal-rules:ci-mode full` for all.
  `ci:full` builds macOS, about ten times the cost of a Linux minute in a private repository, so it
  is only for a risky change in shared code, and rarely needed with the merge queue.
- **Linux first,** when you ask for it (`/personal-rules:ci-mode linux-first`): the merge queue and
  master test only Linux, plus a platform whose own files changed. A daily run tests everything, so
  what only Windows or macOS finds takes one fix, up to a day later.
- **Paused,** when the minutes run out (`/personal-rules:ci-pause on`, or `on org` for every private
  repository of an organization): the variable `CI_PAUSED` skips every job before a runner starts, so a
  pull request merges at no cost. Each session is told at its start, tests what your computer can
  ([how](plugins/personal-rules/reference/ci-paused.md)), and writes in the pull request what it could
  not. A release still tests everything. A repository obeys once its `ci.yml` has the condition, which
  `/personal-rules:check ci` adds. A repository with an integration branch ignores the variable: CI runs
  there only when you ask for a promotion or a release.
- **Caches** are written only from master (Rust, C++ ccache), so pull requests don't evict them. With an
  integration branch, promotions write them too, for their own later runs.
  The C++ one holds only what the last build used.

`/personal-rules:add-ci` and `/personal-rules:check` survey the tree and propose the path rules
for each repository.

Callers pin a tag: `uses: RangelReale/personal-ai-rules/.github/workflows/go-ci.yml@v0.1.0`. This
repository must stay public for repositories of other owners to call them.

## Add a language

1. Write `plugins/personal-rules/skills/<language>/SKILL.md`: a `description` naming the files that
   identify the project (so it triggers on its own), then the build, check, code and release rules.
2. Add `.github/workflows/<language>-ci.yml` (and `<language>-release.yml` if releases build files)
   with `on: workflow_call`.
3. Add the language to `LANGS` in `scripts/gen-templates.py` and regenerate the templates.
4. Add its items to "Language items" and the version files to `release` in
   `plugins/personal-rules/reference/features.md`, and the name to the `language` lists in the
   `new-project` skill and `templates/repo/personal-rules.yml`.
5. Add a changelog fragment, then release.

## Development

```sh
bash tests/run.sh                 # workflow shell logic and the changelog tool
actionlint                        # workflows (on Windows: bash scripts/lint-workflows.sh)
bash scripts/lint-templates.sh    # caller templates, including component jobs
claude plugin validate .          # marketplace and plugin
```

Releases follow these same rules: the tag `v<version>` must match `plugin.json`, and the notes come
from [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE)

## Author

Rangel Reale <realerangel@gmail.com>
