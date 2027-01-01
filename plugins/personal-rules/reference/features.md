# personal-rules: what a repository should hold

The single definition of "correct" for `/personal-rules:check`, `/personal-rules:new-project`,
`/personal-rules:establish` and the `add-*` commands. Each item has an id, what to check, and how
to fix it. Fixes are idempotent: they add what is missing and keep the project's own additions.

Paths: `${CLAUDE_PLUGIN_ROOT}` is this plugin's folder (`..` from this file, `../..` from any
`SKILL.md`); templates are in `${CLAUDE_PLUGIN_ROOT}/templates/`.

**Rules ref.** Caller workflows pin this repository's reusable workflows to a tag. The ref is
`v` + the `version` in `${CLAUDE_PLUGIN_ROOT}/plugin.json` (same as `.claude-plugin/plugin.json`);
replace every `__RULES_REF__` in a template with it (for example `v0.1.0`).

## The record: `.github/personal-rules.yml`

```yaml
version: 0.1.0        # personal-rules version last applied
display-name: My App  # required: the name people know the project by ("Display name")
stage: early          # early | established
language: rust        # the main language: android | rust | go | cpp | none
library: false        # rust or go: the repository is a library, so a release publishes no files
features: [release, changelog]   # any of: ci, release, changelog, dependabot, license, update-check
release-environment: release     # environment with the signing secrets; '' = repository secrets
custom: []            # features whose workflow the repository writes itself: ci, release
ci-check: CI result   # the check branch protection requires (default `CI result`)
ci-mode: tiered       # tiered (default): pull requests run a quick CI | full: every run tests everything
                      # | linux-first: the merge queue and master are quick too, everything runs daily
merge-queue: false    # established only: pull requests merge through GitHub's merge queue
integration-branch: next   # established only: pull requests go into this branch, and in batches from
                      # there to master (left out: straight into master)
build-queue:          # heavy commands, which take turns on a computer that opted in ("The build queue")
  - task test
  - cmake --build
  - '!cmake --build*--target*'   # not this one
merge-turn: true      # one worktree at a time tests and merges, on such a computer ("The merge turn")
components:           # other parts, each in its own folder, built on the main code
  - name: android
    language: android # android | ios | other
    path: apps/android
    native: rust      # android only: rust | go | none
  - name: tizen
    language: other   # any other platform: a TV, a console, a web front end
    path: ports/tizen tools/port/tizen   # one or more paths, separated by spaces
    build: bash tools/port/tizen/build.sh # other only: builds it without signing
    release-only: true # optional: only the release builds it; CI has no job for it
other-releases:       # parts with versions and tags of their own ("Other releases")
  - name: my-app      # what `/personal-rules:release my-app minor` calls it
    display-name: My App # required: the name people know this part by
    tag: my-app/v     # what stands before the version in its tags: my-app/v1.2.0
    old-tag: my-app-v # optional: the same for older tags, only to find the last version
    path: apps/my-app # its files: one or more paths, separated by spaces
    workflow: my-app-release.yml # the workflow that the tag starts
    after: Change the version in deploy/compose.yaml. # optional: what follows a release
```

**Display name.** `display-name` is the name that people see: spaces and capitals as the project writes
them (`Triage for ClassApp`, not `classapptriage`). Tools that list repositories, such as rrapps, show it
instead of guessing from file names. Every repository has one, also a library, whose name may equal the
repository's. Keep it on one line, without a version or a tagline, and not translated. Quote it when it
holds `: ` or ` #`, or starts with a character that YAML reserves. Components have none: they share the
project's. An entry of `other-releases` has its own.

**Main language and components.** Most repositories have one main language at the root: it holds
the version, its CI job is `build`, and its release job builds the main files. Apps for other
platforms in sub-folders (an Android app on a Rust library, an iOS port of a Go server, a TV app
packed in Docker) are components: each gets its own CI and release job, gated on its paths or the
main code changing, and takes its version from the tag. A component's `name` names its jobs and
artifacts; the first of its `path`s is its main folder. `other` covers every platform without a
skill of its own: the record names the one command that builds it (`build`), and the repository's
`CLAUDE.md` holds its specifics.

**Other releases.** A part of the repository that is released apart from it, with versions of its own, is
an entry of `other-releases`, and not a component: a component takes the version of the repository's tag.
The repository writes its workflow. `/personal-rules:release <name>` finds the last version by its tags,
tags `master` and watches the workflow. End `tag` with `/v`: rrapps reads only `vX.Y.Z` and
`<prefix>/vX.Y.Z`. The repository's own `v*` tags must not start its workflow, nor its tags the
repository's `release.yml`.

**Custom workflows.** A repository whose CI or release does more than the templates can (signing
for several stores, a platform matrix of its own, a release script) lists that feature in
`custom`: `check` then audits the contract in "Custom workflows" below instead of comparing the
file with the template, and no fix replaces the file. A workflow without the `# Managed by
personal-rules` header line was written by the project: never replace it with a template. Propose
`custom` for it, or a move to the template only when the template does everything it does.

Missing record: survey the repository and show the guess; write the file only after the user
confirms.
- Display name: what the app calls itself (Android `app_name`, `CFBundleDisplayName`, a `productName`),
  else the title of `README.md` without its icon and tagline, else the repository's name.
- Main language: the manifest at the root (`Cargo.toml`, `go.mod`, `CMakeLists.txt`, or
  `settings.gradle.kts`/`build.gradle.kts` for a standalone Android app).
- Components: every folder below the root with a `gradlew` (android; `native` from the main
  language when its build copies a library into `jniLibs`), or an iOS project (`*.xcodeproj`,
  `project.yml`, `Package.swift`) with a `build.sh` or a Taskfile task that builds it (ios).
  Typical folders: `android/`, `apps/<name>-android`, `ports/android`, `ports/ios`.
  Then `other`: a platform's project or manifest (`tizen-manifest.xml`, a Tizen `config.xml`,
  webOS `appinfo.json`, `*.csproj` of a port, a `Dockerfile` that cross-builds one), a build
  script per platform (`tools/port/<platform>/build.sh`, Taskfile tasks such as
  `build:<platform>`), and every platform a release job builds that no component covers. A
  platform may have no folder of its own (a `webos.rs` in the main code and its scripts): its
  `path` lists the scripts' folder and the files only it uses. Two products with ports of their
  own (`ports/<product>/<platform>`) get one component each, named `<product>-<platform>`.
- Features: from the files below. A workflow without the `# Managed by personal-rules` header is
  `custom` (see "Custom workflows"). `ci-check`: the check the protection requires, when it is
  not `CI result`. Stage: `established` if `master` has a ruleset or branch protection, else
  `early`.
- `library`: `true` for `rust` when no crate has a binary target (no `src/main.rs`, `src/bin/` or
  `[[bin]]`), for `go` when no package is `main`; else leave it out.
- `release-environment`: `release` if the repository has that environment
  (`gh api repos/{owner}/{repo}/environments`), else `''`. An existing repository keeps its
  repository secrets unless the user chooses to move them (see "Release environment").

**Release environment.** New repositories keep their signing secrets in the GitHub environment
`release` (the record's default): only jobs that declare it can read them, and it admits only
release tags. Existing repositories may keep repository secrets (`release-environment: ''`).
Secret values cannot be read back or copied, so moving them means entering each value again
(`gh secret set <NAME> --env release`) and then deleting the repository secret; only the user can
do that. A lost value cannot be moved: it must be rotated (for Android, a new signing key breaks
updates over installed apps).

## The build queue

Sessions in several worktrees and repositories each start their own builds, and together they can
overload the computer. With the build queue such commands take turns. It is opt-in twice, and does nothing
unless both did:

- **The computer:** `/personal-rules:build-queue on [places]` (`build-queue --on [places]`) writes
  `~/.config/personal-rules/build-queue`, with `places=1` by default: how many commands run at once, over
  all repositories. Never committed. CI never has it.
- **The repository:** the list `build-queue` in the record. A command belongs to it when it starts with the
  words of an entry; `*` stands for anything. An entry with `!` in front, in quotes, takes commands out
  again: quick ones should not wait behind long ones.

Then a session hears at its start which commands take turns, and a hook refuses one that it (or a subagent)
runs without `build-queue` in front: `build-queue task test`. Only Claude Code has the hooks. A person or a
script can use the command too, by its path. Without the opt-in of the computer, `build-queue` runs the
command at once.

A command that waits says for which ones, and starts in the order of asking. Its place is free as soon as it
ends, however it ends. Stopping `build-queue` stops the command and what it started. Killed with `SIGKILL`,
it frees the place, but what it started may run on. What a command leaves in the background, such as a
Gradle daemon, holds no place. It needs perl, which macOS, Git for Windows and most Linux systems have.

`build-queue --report [days]` says, for each command, how often it ran and failed, how often it ran again
after it had passed in the same worktree, and how long it waited and took. The history is
`~/.local/state/personal-rules/build-queue/history.tsv`, on this computer only.

Not an item of `check`: report it as not opted in, without a mark, only when the repository has a build.

### The merge turn

When local tests are the only ones before a merge, each merge makes the tests of the sessions that are
about to merge worthless: they bring their branches up to date and test again. With `merge-turn: true` in
the record, on a computer with the build queue on, one worktree at a time does that:

- `build-queue --merge-turn` waits until the turn of this repository is this worktree's. Each repository
  has its own. Asked again, it says that the turn is still there, and keeps it.
- The heavy commands of that worktree go before all others that wait for a place. What runs, runs on.
- `build-queue --merge-done` gives the turn back, after the merge or when a test fails. A turn also ends by
  itself after 20 minutes in which no `build-queue` command waited or ran in that worktree.
- The hook refuses `gh pr merge` in a worktree without the turn. `MERGE_TURN=none gh pr merge` is for a
  change that no build or test reads, and for a pull request into another branch.

**Testing ahead of the turn.** The first in line may test on top of the work that merges before it. When
that merges unchanged, the tree (all files of a commit, as git names them) is the one that was tested, and
nothing runs again. It makes the wait between merges shorter; it does not save computer time.

- `build-queue --merge-ahead` ends when this worktree is the first in line and the holder of the turn is
  ready, and names the holder's worktree, branch and commit. Ready means that a command of the list
  `build-queue` started in the holder's worktree during its turn, on a commit without uncommitted changes
  that has the target branch in it. The queue notes that itself, and takes it back when a run fails.
- Only the first in line gets it, and only for the holder's commit. A longer chain would lose more runs
  with each failure.
- The session merges the target branch and that commit into its own branch, does not push, and queues its
  full tests. The holder's commands still go first.
- Each run of a command of the list notes the tree that it tested, in the history. It counts only when
  nothing was uncommitted or new, and no tracked file was written and no commit made, from its start to its
  end. What a run writes itself must therefore be ignored by git.
- With the turn, `build-queue --merge-tested` fetches, waits for tests that still run, and exits with 0 when
  merging into the target branch gives a tree on which they passed. It lists them: the session compares
  the list with the checks that it must run.
- Equal trees are not enough. When the holder gives up, the target branch does not change, so the trees are
  equal although the holder's work is in the branch. So its commit must have merged too. Otherwise the
  command says how to go back to the branch's own last commit.
- Until that commit merged, the hook refuses `git push` and `gh pr merge` in the waiting worktree, and in
  every worktree into which its branch was merged. Only Claude Code has the hook.

`build-queue --report` says how many merges needed no second run. It needs git 2.38 or newer; with an older
one, or while the holder's session has a plugin without this, each session tests in its own turn.

Two computers do not see each other's turn, so `/personal-rules:mmp` looks once more, right before the
merge, whether the target branch moved. It is for stage `early` and for a repository with an
`integration-branch`. Where CI tests before the merge, use the merge queue: waiting for CI is no
`build-queue` command, so the turn would end meanwhile.

## Base items (every repository, every stage)

| id | check | fix |
|---|---|---|
| `record` | `.github/personal-rules.yml` exists and parses; `version` is not newer than the plugin | write it (see above) |
| `display-name` | the record has a `display-name` that is not empty, and so does each entry of `other-releases`; it is the name that the app or `README.md` shows ("Display name") | propose the name as for a missing record, and write it once the user confirms |
| `gitignore` | `.gitignore` has every line of `templates/repo/gitignore` | append the missing lines, with the comment |
| `gitattributes` | `.gitattributes` exists and starts with a `* text=auto` rule | copy `templates/repo/gitattributes`; if one exists, add only missing lines |
| `editorconfig` | `.editorconfig` exists | copy `templates/repo/editorconfig` |
| `claude-md` | `CLAUDE.md` (or `AGENTS.md` imported by it) exists with a Commands section | create from `templates/repo/CLAUDE.md`, filled from what the repository shows; ask the user for what you cannot tell |
| `readme` | `README.md` exists, says what the project is, and ends with an `## Author` section giving the name and email | write a short one: name, one paragraph, how to install or build, license, then `## Author` with `<git config user.name> <<git config user.email>>`; on an existing README, append only the missing Author section |
| `icon` | a project that has an icon anywhere (an app, a website's favicon, a logo) has it in the standard place too ("The icon file") | copy or render it there; a project without an icon needs none |
| `local-refs` | no tracked file names a local path, LAN address or personal detail (`git grep -nIE '[A-Za-z]:\\\\(Users\|prog)\|/Users/[a-z]\|/home/[a-z]\|192\\.168\\.'`) | report each hit; move the fact to `CLAUDE.local.md` or replace it with an invented sample |
| `default-branch` | the default branch is `master` or `main` | report only |
| `local-skills` | no `.claude/skills/<name>` duplicates a plugin command (`mmp`, `release`) | report it; the plugin's `/personal-rules:<name>` works by stage. Remove the local copy only on the user's yes, after carrying its repository-specific steps (extra checks, labels, required check names) into `CLAUDE.md` |

### The icon file

`docs/icon.png` is the icon of the repository, in every language and stage. Tools that show a
repository, such as rrapps and favdir, look there first and guess only without it.

- A square PNG of 512×512 px (at least 256). `docs/icon.svg` instead when the icon is drawn as an SVG;
  both only when the PNG is rendered from that SVG, and then tools take the PNG.
- It is a copy for people and tools. The files that the build needs (`.ico`, `.icns`, launcher icons,
  favicons) stay where the build wants them.
- One per repository, at its root: a component gets none of its own.
- Keep it in step: a change to the icon updates it in the same commit. `check` reports `missing`, or
  `differs: icon file older than the icon` when a commit touched the icon's source after it
  (`git log -1 --format=%ct`).
- CI treats `docs/` as documentation, so updating it starts no build.
- To make it, copy the 512 px image that the project already has, or render its SVG
  (`rsvg-convert -w 512 -h 512`), and look at the result. An Android icon made only of XML: the
  Android skill's "Icon file".

## Language items (the main language, and each component)

Check the basics the language skill (`skills/<language>/SKILL.md`) requires; report, do not rewrite
code. For a component, check inside its `path`.

- `android`: `gradle/libs.versions.toml`; `gradlew` executable in git (`git ls-files -s gradlew`
  shows `100755`); no hard-coded `versionName`/`versionCode` (they come from `-PappVersion`).
  As the main language, the base item `icon` always applies, and its source is the launcher icon:
  no commit touched that after the icon file (`git log -1 --format=%ct` of
  `app/src/main/res/mipmap-*/ic_launcher*`, `app/src/main/res/drawable*/ic_launcher*` and
  `app/src/main/ic_launcher-playstore.png` is not newer than that of `docs/icon.*`); otherwise
  `missing` or `differs: icon file older than the launcher icon`, fixed as the skill's "Icon file"
  says. As a component with `native`: the generated `jniLibs/` is gitignored, and a Taskfile task builds
  the native library and the APK in one go.
- `ios` (component only): one command that builds it without signing (a `build.sh` in its `path`
  or a Taskfile task; the CI job runs it); generated Xcode projects (`project.yml` with XcodeGen)
  and build outputs gitignored. There is no iOS skill: the repository's `CLAUDE.md` holds the iOS
  specifics.
- `other` (component only): `build` names a command that exists (the script, or the Taskfile task)
  and builds the component without signing or a device; a CI or release job runs it; its build
  outputs are gitignored; every `path` exists. The repository's `CLAUDE.md` (or the document it
  points to) says how to build, install and test it on the platform.
- `rust`: `rust-toolchain.toml` with an exact `channel`; `rust-version` equals it;
  `[workspace.package] version` (or `[package] version`); `Cargo.lock` committed for applications.
- `go`: `go.mod` with a `go` line; `gofmt -l .` prints nothing.
- `cpp`: `CMakePresets.json`; `scripts/setup.sh` and `scripts/setup.ps1`; `project(... VERSION ...)`.

## Features

**Standard features: `release` and `changelog`.** Every repository should have them;
`/personal-rules:check standard` adds the ones a repository lacks, and `new-project` preselects
them. `ci` is not standard in stage `early` (it comes with `/personal-rules:establish`, or whenever
the user asks for `/personal-rules:add-ci`); it is required in stage `established`. `license` and
`dependabot` are added only on request.

### `ci`

With `ci` in `custom`, audit "Custom workflows" below instead of this list, apart from the path
rules and the stage.

- `.github/workflows/ci.yml` equals `templates/workflows/ci-<language>.yml` (`ci-generic.yml` for
  `none`) with the rules ref filled in, apart from the options the project set in `with:` and the
  component jobs below.
- It follows "Tiered CI" below. The build job passes `full` and `platforms`; Rust also passes `deny`
  from the `deps` group.
- Must have: the `run-name` expression (`PR #<n>: <title>`), `pull_request` types including
  `labeled` and `unlabeled`, the daily `schedule` and the `workflow_dispatch` input `refresh`
  passed to `changes` as `refresh` (not in the Android template, which has no macOS),
  `changes` → `build` gated on `needs.changes.outputs.main == 'true'`,
  the `changelog` job (it passes when there is no `changelog.d/`), and the `ci-result` job named
  `CI result` with `if: always() && needs.changes.result != 'skipped'` needing every other job. The
  `changes` job has the `if` of "Pausing CI" below, but none with `integration-branch`.
- Components: `changes` gets `components:` with one `<name>: <path>` line per component, and each
  component has the job of `templates/workflows/ci-component-<language>.yml` (placeholders
  `__NAME__`, `__PATH__` (its first path), `__NATIVE__` and `__BUILD__` filled; the commented
  `pre-build` set from the repository's own native build, for example its Taskfile), listed in
  `ci-result`'s `needs`. An `other` component whose build needs a runner or tools the template
  lacks keeps the job's `if` and `needs`, and changes its steps.
- Android components run on every pull request that changes code they share (they build on Linux);
  `ios` and `other` ones run on full runs. Each also runs when its own paths change.
- A component with `release-only: true` has no CI job: its build costs more runner time than
  catching a break before the release is worth (a Docker toolchain, a store SDK). Its paths still
  go into `changes`'s `components:`, so changes there skip the main build, and the release must
  still build it. `check` reports it as `ℹ️` (a break there shows at the next release), never as
  `differs`; propose `release-only` only when the user chooses it, since the default is a job.
- The ref is a tag of this repository; an older tag than the plugin's is `differs` (offer the
  upgrade, and read this repository's `CHANGELOG.md` for what changed).
- Not allowed in stage `early` unless the user asks: early projects have no CI.

**Tiered CI: quick on a pull request, everything before a release.** The default for every
repository with CI.

| Run | What it tests |
|---|---|
| Pull request | Linux: lint, tests, and the Android app when there is one |
| ...that changes one platform's own code (`platforms`, below) | Linux and that platform |
| ...that changes a component's folder | that component |
| ...that changes a workflow, toolchain pin or lockfile, or has the label `ci:full` | every platform |
| Merge queue (`merge-queue: true`) | every platform, before the merge |
| Push to the default branch | every platform; with the merge queue, every platform but macOS |
| Daily refresh (`schedule`), with the merge queue | Linux and macOS, when code reached `master` that day |
| Release tag | every platform and component, before the release is published |

Documentation and version-only changes build nothing on any of these except the tag.

- **macOS is the expensive platform:** a macOS minute costs about ten Linux ones in a private
  repository (Windows about two). With the merge queue, the push to `master` that a merge brings is
  a commit the queue has built on every platform, so `changes.yml` leaves out of it the platforms
  and components in `skip-after-queue` (default `macos ios`): Linux and Windows build again, which
  keeps their caches fresh. The daily `schedule` run (`refresh`) builds Linux and macOS on `master`
  to keep the macOS cache fresh, and nothing when no code reached `master` in the last 26 hours;
  `gh workflow run ci.yml -f refresh=true` runs it by hand. Without the queue, every push to
  `master` builds every platform and the daily run builds nothing.
- **A C++ repository with several merges a day may build every platform on `master`, without tests.**
  A cache refreshed once a day falls behind with each merge, and every build of the queue and of pull
  requests then compiles the difference again, which can cost as much as the skipped builds saved. Set
  `skip-after-queue: ''` in `changes.yml`, `tests: 'false'` in `cpp-ci.yml` for pushes to `master`
  (the queue tested that commit), and leave out the daily `schedule` and `refresh`, which then build
  nothing. `check` reports it as `ℹ️ ci  master: builds only`, never as `differs`.
- **`ci:full` is rarely worth it:** it builds macOS, and the merge queue builds every platform
  anyway. Add it only to a risky change in shared code (platform conditions inside shared files,
  an FFI surface, a path or process API) that should see every platform before the queue, never
  by default or out of caution; with the queue, usually not at all.

- **Test everything all the time:** `ci-mode: full` in the record, set by
  `/personal-rules:ci-mode full` and undone by `/personal-rules:ci-mode tiered`. `changes.yml` reads
  it from the record, so the workflows stay as they are. `check` reports it as `ℹ️ ci  mode: full`,
  never as `differs`. The push to `master` after the merge queue still skips macOS: the queue built
  that commit.
- **Linux first:** `ci-mode: linux-first` in the record, set by `/personal-rules:ci-mode linux-first`,
  only when the user asks. For a repository with many merges, where the queue waits for macOS and
  rarely finds anything there. It needs `changes.yml` at v0.23.0 or newer (an older one reads it as
  `tiered`), which reads the record, so the workflows stay as they are:
  | Run | What it tests |
  |---|---|
  | Pull request, merge queue | Linux; a platform or component whose own code changed; everything for a workflow, toolchain pin, lockfile, `full-paths` or the label `ci:full` |
  | Push to the default branch | Linux |
  | Daily (`schedule` with `refresh`), with or without the queue | every platform and component, when code reached `master` that day |
  | By hand (`gh workflow run ci.yml --ref master`), release tag | everything |

  The cost: what only another platform finds in shared code is on `master` for up to a day, and a
  daily run that failed is not repeated until new code arrives. So it is fixed first, in one pull
  request. A release needs no run by hand before its tag: it tests everything on the tag, and
  publishes nothing when a platform fails. The template's title "Cache refresh" is this daily run.
  With the merge queue, its ruleset must have `ALLGREEN`, and `min_entries_to_merge` 1 (a run on `master` is cheap here, so a lone pull request need not wait).
  `check` reports the mode as `ℹ️ ci  mode: linux-first`, never as `differs`; a missing daily
  `schedule` is `differs`, as nothing else then tests the other platforms.
- **One more platform or component, once:** the label `ci:<name>` on a pull request adds a platform
  (`ci:windows`, `ci:macos`) or a component (`ci:ios`) to what it tests, in every mode (`changes.yml` at
  v1.2.0 or newer). Each label starts the run again, so give them when opening the pull request.
- **Integration branch:** `integration-branch` in the record has tiers of its own ("Stage `established`",
  "Integration branch").
- **Test everything once:** the label `ci:full` on the pull request (every path rule is off for it),
  or `gh workflow run ci.yml --ref <branch>`; see the cost above.
- **With the merge queue, the quick tier may be empty,** when the user wants shorter waits: the queue
  tests every platform anyway, so a pull request then builds only the platforms whose own code
  changed. Set `quick-matrix: '[]'` (`quick-os` in the other workflows), give Linux its own line in
  `platforms`, and gate the build job on `needs.changes.outputs.main == 'true' &&
  (needs.changes.outputs.full == 'true' || needs.changes.outputs.platforms != '[]')`, since an empty
  matrix fails. The cost: a break is first seen in the queue, where it holds up the others. `check`
  reports it as `ℹ️ ci  quick tier: empty`, never as `differs`; without the queue it is `differs`.
- **The cost of tiers:** without the merge queue, a break on another platform shows on `master`
  after the merge. A red `master` run is fixed first.

**Pausing CI.** For a time when the minutes ran out: the Actions variable `CI_PAUSED`, `on` for the
repository or its organization (`/personal-rules:ci-pause`). It is not in the record, as one change must
reach every repository at once, without a commit. Unset, or any other value, CI runs. **Not with
`integration-branch` in the record:** no workflow there reads the variable ("Integration branch" says why).
- The `changes` job has `if: vars.CI_PAUSED != 'on' || github.ref_type == 'tag' ||
  github.event_name == 'workflow_dispatch'`. GitHub decides that without a runner, every job that needs
  `changes` is skipped with it, and so is `CI result`, by its own `if`; a required check that was skipped
  passes. So a paused run costs nothing, also when the account has no minutes left to start a job.
- What still runs: the release (its tag, with the full CI), and a run by hand. The release workflows do
  not read the variable, so a `release-environment` and its secrets work as always. Set the variable on
  the repository or the organization, never in an environment, which these jobs do not see.
- What tests instead: the session that makes the change, as [ci-paused.md](ci-paused.md) says. The
  SessionStart hook tells it (`scripts/ci-paused.sh --notice`), and `mmp` and `release` look again.
- A repository whose tests need more than its Commands say (a container for Linux, a device) has a
  section "When CI is paused" in its `CLAUDE.md`, with the commands for each system.
- Every other workflow that starts by itself (a `schedule`, `workflow_run`, `merge_group`, its own
  `push`), releases apart, has the condition on each job that needs no other, and on each whose `if` has
  `always()` or `!cancelled()`, which starts although the job it needs was skipped:
  `vars.CI_PAUSED != 'on' || github.event_name == 'workflow_dispatch'`.

What to check, in a managed and in a `custom` CI:
- `pause`: "Pausing CI" above. With `integration-branch` it is the reverse: `⚠️ ci  differs: reads
  CI_PAUSED` when a workflow has the condition; list those, and remove it. Otherwise, without it, `⚠️ ci  differs: ignores CI_PAUSED`; list the workflows that
  lack it. When the variable is on, report `ℹ️ ci  paused by the <repository | organization>`
  (`scripts/ci-paused.sh`), and say first that merging this fix is what stops the minutes. A
  pull request uses its own `ci.yml`, so with the variable on already, the one that adds this is free.
- `tiers`: on an ordinary pull request no job needs a Windows or macOS runner, and no Linux job
  builds an `ios` or `other` component, unless that platform's or component's own paths changed. Jobs
  for other platforms are gated on `needs.changes.outputs.full` (a job-level `if`, or the matrix),
  never on workflow `paths`, which would leave the required check pending. A project that cannot
  build on Linux uses its cheapest platform as the quick tier.
- `full matrix`: the full matrix (`os`, or `matrix` for C++) holds every platform the release builds
  or the README names, and the quick one; a project for fewer platforms lists only its own.
- `platforms`: proposed for every platform with code of its own (see "Path rules").
- `platform code`: in a repository built for more than one platform, no shared file holds code
  that only some platforms compile ("Platform code in files of its own", below). Report
  `⚠️ ci  differs: platform code in shared files (<files>)`; the fix is
  `/personal-rules:split-platforms` (`${CLAUDE_PLUGIN_ROOT}/skills/split-platforms/SKILL.md`),
  which also refreshes `platforms`.
- `master runs finish`: only pull request runs share a `concurrency` group (see the template); a
  group shared by pushes cancels the ones that wait.
- `macOS refresh` (with `merge-queue: true`): `changes.yml` at v0.22.0 or newer (older refs build
  macOS on every push to `master`), and the daily `schedule` passing `refresh` as the template does.
  A `custom` CI gets both, and its own macOS jobs follow `full` and `platforms` (not
  `github.event_name == 'push'`), so the push after the queue leaves them out. Not for a repository
  whose `master` builds every platform without tests (above).
- `release gate` (with `release`): `release.yml` has the job of
  `templates/workflows/release-job-ci.yml`, in `publish`'s `needs`, and `ci.yml` has the
  `workflow_call` trigger. A CI that reads secrets is called with `secrets: inherit`.
- `label`: `ci:full` exists (`gh label list`); create it with
  `gh label create ci:full --description "Every platform, macOS included: only for a risky change in shared code"`; an older description is fine.
- `required checks`: the protection requires only `ci-check`. A platform's own check (`test
  (windows-2025)`) never reports on a quick run and would block every merge: take it out of the
  ruleset, through `/personal-rules:establish`, **before** merging the conversion.

**Converting an existing CI.** `check` and `add-ci` convert every CI that is not tiered, `custom`
ones included, without waiting to be asked about tiers: report `⚠️ ci  differs: not tiered (<what
runs on every pull request>)`, list it first among the fixes, marked recommended, and include it in
"all". Show a table of the jobs with the tier each gets, then:
- managed `ci.yml`: move to the current template and ref; set `os`/`matrix` and the path rules;
  replace each component job's `if` with the template's.
- `custom` `ci.yml`: edit it, never replace it. Add the `changes` job (`changes.yml` of this
  repository, at the rules ref) if it has none: `ci-mode`, `ci:full` and `platforms` come with it.
  Keep the Linux jobs; gate each other job with
  `needs.changes.outputs.main == 'true' && (needs.changes.outputs.full == 'true' || contains(fromJSON(needs.changes.outputs.platforms), '<platform>'))`,
  or pick the matrix from `full`. A job that others need, or that uploads what they use, moves
  with them. Add the triggers, the concurrency group and the release gate; every job stays in the
  `ci-check` job's `needs`.
- Platform code inside shared files leaves `platforms` blind to it: when the survey finds some,
  offer the split (`/personal-rules:split-platforms`) as part of the fix, in the same worktree and
  before the path rules are written. Without it, a pull request that changes those conditions
  tests only Linux: say so.
- Leave what the jobs do unchanged: a conversion changes only when they run.
- Not converted: a repository without CI (stage `early`), and `ci-mode: full`, which gets the same
  workflow edits but keeps its mode.

**Path rules: CI runs only what a change needs.** CI time is the main cost of these repositories,
so every CI setup gets path rules fitted to the repository, and they are kept up to date (`check`
compares them with the tree). Survey the tree and propose, for the user to confirm:
- `ignore`: folders and files that no build or test reads, beyond the built-in list (`*.md`,
  `docs/`, `LICENSE*`, `.claude/`, `.vscode/`, `.idea/`, `.editorconfig`, `.gitignore`, issue
  templates, `dependabot.yml`, `personal-rules.yml`): a web site (`site/`), screenshots, design
  notes, developer scripts no job runs (`tools/dev/`), `Taskfile.yml` when CI does not use it. Read
  the workflows and build files before ignoring a path: anything a job or the build reads is code.
- `components`: every sub-project in the record, so changes there skip the main build.
- `groups`: a signal for each job that only some files need (`deps: Cargo.lock deny.toml` for
  `cargo deny`; `assets: assets/` for an asset build; `web: web/` for a front end built apart), and
  gate that job on `contains(fromJSON(needs.changes.outputs.groups), '<name>')`.
- `platforms`: the code that only one platform compiles, as `<name>: <paths>` (`windows`, `macos`,
  `linux`). A pull request that changes it also runs that platform, and nothing that only shared code
  affects (the other platforms, the apps). Look for:
  - files the compiler or build selects by name: Go `*_windows.go`, `*_darwin.go`;
  - files and folders named after a platform: `src/platform/*_windows.cpp`, `src/windows/`,
    `src/platform/macos.rs`, `*.mm`, a Swift or C# folder;
  - files that start with a whole-file condition: Rust `#![cfg(windows)]` or a module declared
    `#[cfg(windows)] mod x;`, Go `//go:build windows`; CMake sources added only under `if(WIN32)`;
  - a platform's packaging: `packaging/windows/`, `*.rc`, `*.iss`, `Info.plist`.

  List only files that no other platform compiles: conditions inside a shared file do not qualify
  (move them with `/personal-rules:split-platforms`, below; until then a change there needs the
  label `ci:full`). Code two platforms share goes on both lines. Go's `*_linux.go` also builds on
  Android: give it no line when there is an Android component. A line named like a component runs
  that component: with an iOS app, `ios: *_darwin.go` next to the `macos` line. Files only one
  component uses go into its `path` instead.
- `full-paths`: files beyond the built-in list (workflows, toolchain pins, lockfiles,
  `CMakePresets.json`, `.gitattributes`) that can break one platform and not another.
- The build jobs pass `full: ${{ needs.changes.outputs.full }}` and
  `platforms: ${{ needs.changes.outputs.platforms }}`. A C++ project without a `linux` preset passes
  its Windows entry as `quick-matrix`.
- After a change adds a folder or a job, update the rules in the same change.
`check` reports a folder that no rule covers and no build reads (`⚠️ ci  differs: site/ triggers
builds`), and a rule whose paths no longer exist.

**Platform code in files of its own.** `platforms` can only name whole files, so code that only
some platforms compile lives in files or folders of its own, never inside a file that every
platform compiles. `/personal-rules:split-platforms` moves it, without changing behaviour.
- What moves: in a shared file, an item, block or branch under a platform condition: Rust
  `#[cfg(...)]` with `windows`, `unix`, `target_os`, `target_family`, `target_vendor`; Go
  `runtime.GOOS` branches with platform logic of their own (more than picking a value); C and
  C++ `#if`/`#ifdef` on `_WIN32`, `__APPLE__`, `__linux__`, `__ANDROID__`, `TARGET_OS_*`,
  `Q_OS_*`; CMake `if(WIN32)`, `if(APPLE)`, `if(ANDROID)` blocks beyond the line that adds a
  platform's sources.
- What stays: the selector itself (one `#[cfg] #[path] mod` line per platform, a CMake `if` that
  adds one file); expressions that compile everywhere and pick a value (`cfg!()`, a
  `runtime.GOOS` that picks a name); test gates (`#[cfg(test)]`); lint-only `#[cfg_attr(..., allow(...))]`; small examples; manifests
  (`[target.'cfg(...)'.dependencies]`); conditions that are not platforms (`feature = ...`,
  `debug_assertions`).
- Layout: one file per platform with the same API (Rust `#[cfg(windows)] #[path =
  "platform/windows.rs"] mod platform;` plus a `not(any(...))` fallback; Go `x_windows.go` and
  `x_other.go`; C++ `src/platform/<Thing>_<platform>.cpp` behind one header). A platform without
  the feature gets a no-op or a stub with the same API, so call sites and public types carry no
  condition. A backend every platform but one uses (cpal everywhere but Android) gets a file of
  its own too, on no `platforms` line.
- `platforms` lines: a file two platforms compile (`virtual_none.rs` for Windows and iOS) goes on
  both lines; a file only one component uses goes in that component's `path`; Linux needs no line
  when it is the quick tier; folders that only the release reads (desktop packaging scripts) go
  in `ignore`, not on a line.

### `release`

With `release` in `custom`, audit "Custom workflows" below instead of the first and third items.

- `.github/workflows/release.yml` equals `templates/workflows/release-<language>.yml`, ref filled
  and `__RELEASE_ENVIRONMENT__` set to the record's `release-environment`. With `library: true`
  (`rust`, `go`) it is `release-<language>-library.yml`: no build job, and the release publishes
  only the changelog notes, since users build from the tag.
- Version files: `rust` → `Cargo.toml`; `cpp` → `CMakeLists.txt` (or a `version-define`); `go` and
  `android` → none (the tag is the version). Components never hold a version of their own.
- Components: each has the job of `templates/workflows/release-component-<language>.yml`
  (placeholders as in `ci`), listed in `publish`'s `needs`. An `other` component uploads its
  package as an artifact named `release-<name>`, which `publish` attaches.
- With `ci`: the release gate (see `ci`, "Tiered CI").
- Other releases: for each entry of `other-releases`, every path of `path` exists, and so does
  `.github/workflows/<workflow>`, which starts on tags that begin with `tag` and not on `v*`. A `tag`
  that does not end with `/v` is `ℹ️`: rrapps does not see those releases. A workflow that starts on tags
  with a prefix, with no entry here, is `ℹ️` too: propose one. Never compare such a workflow with a template.
- Release environment (when `release-environment` is not empty and a release job signs): the
  environment exists; create it, after asking, with
  `gh api -X PUT repos/{owner}/{repo}/environments/release`, then limit it to release tags:
  `gh api -X PUT repos/{owner}/{repo}/environments/release -F "deployment_branch_policy[protected_branches]=false" -F "deployment_branch_policy[custom_branch_policies]=true"`
  and `gh api -X POST repos/{owner}/{repo}/environments/release/deployment-branch-policies -f name='v*' -f type=tag`.
- Android (main or component): the four `ANDROID_*` secrets exist where the record says
  (`gh secret list --env release`, or `gh secret list` for repository secrets). Report missing
  ones with the command to set them; never set or move secrets yourself. Secrets at the repository
  level while the record names an environment (or the reverse) are `differs`: explain the move in
  "Release environment" and let the user choose to move them or change the record.

### Custom workflows

A feature in `custom` keeps its own workflow file. `check` audits only what the other rules and
commands rely on; each fix is an edit to the project's file, shown and agreed first, never a
replacement. `differs` lines name the missing piece.

- `ci`: runs on pushes to the default branch, on pull requests and on `merge_group`; one job, named as `ci-check`,
  with `if: always()` (and skipped only when CI is paused), needs every other job and fails when any of them failed or was cancelled
  (skipped passes); the protection requires that name. Pull request runs are titled with the
  `run-name` expression (`⚠️` only). Path rules as in "Path rules" (by any means: `changes.yml`,
  `dorny/paths-filter`, a script): every top-level folder and every component path is covered,
  docs-only changes build nothing, a component's job is gated on its paths or the main code. Tiers
  as in "Tiered CI": a custom CI that tests every platform on every pull request is `differs: not
  tiered`, fixed by its conversion edits. Each
  component has a job that builds it on pull requests that touch it; a component that only the
  release builds is `⚠️ ci  differs: <name> built only at release`, unless the record marks it
  `release-only` (then `ℹ️`, and its paths need only skip the main build). With `changelog`: a
  job checks the fragments on pull requests.
- `release`: starts on `v*` tags; fails when the tag differs from the version in the manifest
  (when the language keeps one); builds every component; publishes the GitHub release (a
  prerelease for `-rc.N`), with the changelog section as its notes when `changelog` is a feature;
  signs only in jobs that use the record's `release-environment`; with `ci`, publishes only after
  the full CI passed on the tag (the release gate).
- Where a reusable workflow of this repository does the same job as the project's step (the
  changelog check, the version check, the publish job: `release-publish.yml`, with
  `generated-notes: append` for notes that list the merged pull requests), say so as a suggestion
  (`ℹ️`), not as `differs`.

### `changelog`

- `changelog.d/README.md` equals `templates/repo/changelog.d-README.md`; the project's own text is
  `ok` when it keeps the same file names (`<branch>.<type>.md`) and types.
- `CHANGELOG.md` exists (create the Keep a Changelog header when missing).
- With `ci`: the `changelog` job is in `ci.yml`, with no `with:` block. A leftover
  `kind: ${{ needs.changes.outputs.kind }}` (before 0.12.0) is `differs`: `changelog-check.yml`
  0.12.0 and later has no `kind` input, so a caller that passes it fails. Fix: delete the `with:`
  block together with raising the ref.
- CI never requires a fragment, so there is no `no-changelog` label. A leftover label
  (`gh label list`) is `ℹ️`: offer `gh label delete no-changelog --yes`. A repository without it is
  `ok`.

### `dependabot`

- `.github/dependabot.yml` has the `github-actions` entry of `templates/github/dependabot.yml`;
  keep other ecosystems the project added. A leftover `labels: [no-changelog]` (and its comment)
  is `differs`: delete it.

### `license`

- `LICENSE` is the MIT text of `templates/repo/LICENSE-MIT` (`__YEAR__`: the year of the first
  commit, or this year for a new repository). Rust: `license = "MIT"` in `[workspace.package]`.
- An existing different license: report only; never replace it.

### `update-check`

The app tells its users when a newer version is out, from a manifest that each release attaches
(`update.json`, schema in `reference/update-manifest.schema.json`; background in this repository's
`docs/research/update-check-via-github-releases.md`). Needs `release`. Added only on request, with
`/personal-rules:add-update-check`, which also adds the feature to the record's `features`. Leave it
out of the "Not opted in" line.

Release side:
- `release.yml`'s `publish` job passes `update-manifest: true` (and optionally `update-assets`)
  in its `with:`; `check` counts those lines as part of the template. Without them: add them.
- Each platform the release builds gets a key in `update.json` (`android`, `ios`,
  `<os>[-<arch>]`, guessed from the file names). Pin one installer per platform with
  `update-assets` lines `<key> <glob>` when a platform has several files (an installer and an
  archive), working the globs out from the last release's files (`gh release view --json assets`).
  After the first release with it, read the attached `update.json`
  (`gh release download <tag> -p update.json -O -`): a platform missing from `assets`, or linked
  to the wrong file (an archive where an installer exists), is `differs`; fix it with
  `update-assets`.
- Each entry of `assets` has `name`, `url`, `sha256` and `size`. An `.apk` entry also has
  `package`, the Android package name, when the release could read it. It is optional: a missing
  `package` is not `differs`.
- With `release` in `custom`: the release attaches an `update.json` that matches the schema, to
  the release that `releases/latest` points at. Two ways, chosen with the user:
  - the publish job moves to `release-publish.yml` (`update-manifest: true`, the release's own
    `title:`, and `generated-notes: append` when its notes listed the merged pull requests); the
    build jobs upload their files as artifacts named `release-*`;
  - the project's publish job stays, and a job after it calls `update-manifest.yml` (same `tag`,
    `version`, `prerelease`, `update-assets` inputs), which reads the files the release already
    has and attaches `update.json` to it.

App side: each app has a small client with the same behaviour in every language. Every rule below
that the code breaks is `⚠️ update-check  differs: <rule>`; no code that reads `update.json` is
`❌ update-check  missing: app client`.
- **Fetch** `https://github.com/<owner>/<repo>/releases/latest/download/update.json`
  (`releases/latest` never points at a prerelease), with a timeout and the app's name in the
  `User-Agent`.
- **At most once a day**: keep when the last check started (not when it succeeded, so an offline
  app does not retry on every start) and check again 24 hours later; a clock set back counts as
  due. A long-running app re-tests this while it runs (on each return to the foreground, or now and
  then), not only at start.
- **Keep the last manifest's text** and read it again at start, so a newer version found is still
  known after a restart without another fetch; compare it with the running version every time, so
  it is dropped once the user updates. Store only text that parses as a manifest.
- **Compare as semver**: numbers by value, a prerelease below its release (`1.9.0-rc.1` <
  `1.9.0`), prerelease parts as semver orders them. Ignore a manifest with `prerelease: true` or
  an unknown `schema`. The running version is the app's own (`CARGO_PKG_VERSION`, Android's
  `versionName`, the tag the build took), never a constant.
- **Pick the download**: `<os>-<arch>`, then `<os>`, then the release page `url`. Rust's
  `std::env::consts::OS`/`ARCH` and Go's `runtime.GOOS`/`GOARCH` (`darwin` read as `macos`,
  `amd64` as `x86_64`, `arm64` as `aarch64`) give the keys.
- **Tell the user once per version**: a notice with the version, the running version, the notes
  as plain text (heading marks, bullet marks and code marks removed), and two actions, Download
  (opens the download in the browser) and Later. Either one records the version as dismissed, and
  that version is not announced again.
- **A setting turns it off**, labelled "Check for updates" and on by default, in the app's
  settings. While it is on, the settings also offer the newest known version's download, so a
  dismissed notice is not the only way to it.
- **Failures stay silent**: no dialog and no error on screen; at most a line in the app's log.
- **iOS and store builds** (Play, App Store): off, or link to the store page; never offer an APK
  or installer to a store build.
- Keep the logic (due, compare, pick, notes) in the shared library where the repository has one
  (a Rust or Go core under its apps), with unit tests; each app keeps only storage and UI.

## Stage `established`

- `ci` is a feature.
- A ruleset protects the default branch with the content of `templates/github/ruleset-master.json`:
  `gh api repos/{owner}/{repo}/rulesets` lists it; compare its rules
  (`gh api repos/{owner}/{repo}/rulesets/<id>`). Classic branch protection with the same effect
  counts as `ok`. The required check is the record's `ci-check` (default `CI result`); fill it
  into the ruleset's `required_status_checks` in place of `CI result`.
- Repository settings allow merge commits (`gh api repos/{owner}/{repo} --jq .allow_merge_commit`).
- Apply or change a ruleset only through `/personal-rules:establish`, `/personal-rules:merge-queue` or
  `/personal-rules:integration-branch`, after showing the JSON and getting a yes.

**Merge queue.** Optional, for busy times such as a new repository with several sessions opening
pull requests at once; turn it off again when they settle. `/personal-rules:merge-queue on|off`
switches it and sets `merge-queue` in the record (default `false`).
- `merge-queue: true`: the ruleset also holds the rule of `templates/github/ruleset-merge-queue.json`,
  and `strict_required_status_checks_policy` is `false`. Its parameters:
  | Parameter | Value | Why |
  |---|---|---|
  | `max_entries_to_build` | 2 | entries built at once, each on top of the ones before it; a failure rebuilds every entry behind it, so fewer at once waste fewer macOS builds |
  | `min_entries_to_merge` | 2 | pull requests queued close together merge as one push, so `master` runs CI once for them |
  | `min_entries_to_merge_wait_minutes` | 10 | how long the queue waits for that second one: a lone pull request merges at most this much later |
  | `max_entries_to_merge` | 5 | up to five merged together |
  | `grouping_strategy` | `ALLGREEN` | every pull request of the group must pass. With `HEADGREEN` the newest one alone decides, and CI builds only what each one changed: a change to documents behind a broken one would merge both |
  | `merge_method` | `MERGE` | merge commits |
  GitHub builds every queued pull request on its own (on top of those ahead of it): grouping never
  merges two queue builds into one. What it saves is the runs on `master` after the merge, and the
  builds a failure throws away. Other values are `differs` only when they build more at once
  (`max_entries_to_build` above 2), merge each pull request alone (`min_entries_to_merge` 1, which
  is right with `ci-mode: linux-first`) or let the newest one decide (`HEADGREEN`);
  `check` reports them, and `/personal-rules:merge-queue on` sets them. The CI workflow runs on `merge_group` (the
  templates do; a `custom` CI needs the trigger), with every platform: the queue closes the gap that
  tiered CI leaves (not with `ci-mode: linux-first`, which leaves it to the daily run).
  `.github/workflows/queue-cleanup.yml` equals `templates/workflows/queue-cleanup.yml`: after a
  failure GitHub lets the old runs of the entries behind it go on, and this cancels them.
- `merge-queue: false`, or no key: no `queue-cleanup.yml`, no `merge_queue` rule, and `strict_required_status_checks_policy`
  is `true`.
- A ruleset that disagrees with the record is `differs`; fix it with `/personal-rules:merge-queue`.

**Integration branch.** Optional, to spend little CI on many small changes and still keep `master` to
what CI tested. `/personal-rules:integration-branch on [name]|off` switches it and sets
`integration-branch` in the record (no key: off). Day-to-day pull requests go into that branch
(`next`) after local tests only, and `/personal-rules:promote` brings a batch to `master` in one pull request, when the user
asks. It needs `changes.yml` at v1.3.0 or newer, which reads the record.

| Run | What it tests |
|---|---|
| Pull request into `next` | nothing: no job starts, and no runner is paid for |
| Promotion: pull request from `promote/<date>` into `master` | Linux, the components whose own code changed (without those in `skip-after-queue`), and each system that a label names (`ci:windows`, `ci:macos`, `ci:ios`; `ci:full` for all) |
| Version change of a release: pull request from `promote/release-<version>`, cut from `master` | nothing is built, as only the version and the changelog change |
| Push to `next` | nothing |
| Push to `master`, daily | nothing |
| By hand, release tag | everything |

- `ci.yml` has `branches: [master]` under `pull_request`, with `reopened` and without `edited` in its
  `types` (`promote` starts its one run by reopening, after it changed the base), and neither `push` nor `schedule`, which `check`
  counts as the template here; otherwise `⚠️ ci  differs: runs outside promotions (<triggers>)`. The same
  for every other workflow that tests.
- **Nothing reads `CI_PAUSED`:** the `changes` job has no `if`, and other workflows lack the condition of
  "Pausing CI". Only what the user asks for costs CI here, so there is nothing to pause: when the minutes
  ran out, do not promote. A promotion then cannot start its jobs, and does not merge. With the
  condition, a pause would skip `CI result`, which passes, and let any pull request into `master` untested.
- Caches follow the record by themselves, with the reusable workflows at v1.8.0 or newer. `rust-ci.yml` and
  `cpp-ci.yml` save the compiler cache in every run, so that a promotion's next run, after a fix, reads what
  its last one compiled. `cpp-release.yml` downloads Qt each time and reads no cache. Without an integration
  branch, only `master` saves caches, and a release reads Qt's. The inputs `save-cache` and `qt-cache`
  overrule that; the templates do not set them.
- Only runs on `master` save caches that another promotion can read, and none starts by itself now. So
  the first run of a promotion compiles more. A run by hand on `master` (`gh workflow run ci.yml --ref master`) fills them,
  at the cost of a full run; offer it, and never start it unasked.
- The local checks are all that tests a change before its promotion, so `mmp` always runs them, and the
  pull request says on which system.
- The cost: `next` can be broken, on Linux above all, until a promotion finds it. A system that no label named and nobody tested locally can even be broken on `master` until a
  release finds it, which publishes nothing then. The promotion says which ones those are.
- A platform's own code brings no run of that platform here, unlike in "Tiered CI".
- `next` has the ruleset of `templates/github/ruleset-integration.json`: pull requests only, and no
  required check, which would wait forever. `master` keeps its own, without
  `merge_queue`, and with `strict_required_status_checks_policy` `true`. The default branch stays
  `master`.
- `merge-queue: true` next to it is `differs`: the queue would test each promotion twice.
- `master` takes only promotions (`changes.yml` at v1.3.0 or newer): `CI result` fails on a pull request
  into it whose branch is not a `promote/` one of this repository. The label
  `hotfix` lets one through that CI passed. **Only the user adds it, by hand: an agent never does, also
  when asked.** It says that it thinks one is needed, and gives the link. GitHub cannot enforce that, as
  agents act through the user's account. The next promotion takes the fix back to `next`.
- A release needs no promotion of its own: `/personal-rules:release` can bring only the version change to
  `master`, and so release what a promotion tested there. It then takes the version back to `next`.
- Dependabot has `target-branch: next`.
- A `custom` CI: runs on pull requests into `master` only, and follows `full`,
  `platforms` and `components` of `changes.yml` rather than the event.
- The labels exist: `hotfix`, one for each platform but Linux that CI has, and for each component in
  `skip-after-queue`.
- `untested.d/` lists what merged into `next` without a test: one file for each pull request that left
  something, one bullet for each system (`scripts/untested.sh check` knows the names). `mmp` writes it,
  `promote` recommends labels from it and removes what CI then tests, so an entry stays until something
  tested it. `untested.d/README.md` equals `templates/repo/untested.d-README.md`; missing is `differs`. No
  CI job checks the files, as none runs on `next`. Markdown starts no build, so they need no path rule.
- `check` reports the mode as `ℹ️ ci  integration branch: next`, never as `differs: not tiered`.

## Report format

One line per item, grouped (Base, Language and components, Features, Stage):

```
✅ gitattributes        ok
❌ display-name         missing: README.md says "My App"
⚠️ ci                   differs: not tiered (windows, macos on every pull request); run-name missing; ref v0.1.0 < v0.3.0; webos built only at release; platform code in shared files (src/audio.rs)
✅ release              ok (custom: tag check, 9 platforms, notes from CHANGELOG.md)
➖ license              not a feature of this repository
❌ changelog            missing: changelog.d/README.md
➖ dependabot           not a feature of this repository
```

End the report with the features the repository has not opted into, standard ones first:
`Not opted in: changelog (standard), dependabot, license. Add with /personal-rules:check standard
or /personal-rules:add-<feature>.` With the argument `standard`, each missing standard feature is a
`❌ <feature>  missing (standard)` item instead, fixed by its `add-*` procedure, which also adds it
to the record's `features`.

Then ask which of the `⚠️`/`❌` items to fix (all, a list, or none). Fix, update `version` in the
record, and commit the fixes as `chore: apply personal-rules <version>` (or one commit per
feature when there are many).
