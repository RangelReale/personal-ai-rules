---
name: release
description: Cut a release - raises the version (patch, minor or major), merges the changelog fragments, gets the version change onto master by the repository's stage, then pushes the vX.Y.Z tag that starts the release workflow. Also releases a part of the repository that has versions and tags of its own (other-releases in .github/personal-rules.yml). Use when asked to release, cut a release or tag a version.
argument-hint: "[<name of another release>] patch | minor | major | X.Y.Z[-rc.N]"
disable-model-invocation: true
---

# Release

**Which release?** When the record (`.github/personal-rules.yml`) has `other-releases`, the repository
releases more than itself, and each entry has versions and tags of its own. The first word of the
argument, or the user's words, may name one: follow "A release with tags of its own" below in place of
these steps. When nothing says which, ask, with the last version of each and what changed since. Never
take the repository's own by default.

1. Read `.github/personal-rules.yml` (stage, language, features). With `ci`, run
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/ci-paused.sh"` (resolved as in step 3): on `ci=paused` the
   release still tests everything on the tag, but nothing did before it. So first test `master`, as
   [reference/ci-paused.md](../../reference/ci-paused.md)
   (`${CLAUDE_PLUGIN_ROOT}/reference/ci-paused.md`) says; a failure stops the release here. Find the last version from the
   latest `v*` tag (`git describe --tags --abbrev=0 --match 'v[0-9]*'`), or `0.0.0`.
2. Work out the new version from the argument; with no argument, ask (patch / minor / major /
   exact), showing the fragments in `changelog.d/` to help choose. With `ci`, if the newest finished
   full run on `master` failed, stop and report it: the release would fail too. Refuse a version that is not
   greater than the last one.
3. In a worktree on branch `release-<version>`, make the version change, and nothing else:
   - `rust`: `[workspace.package] version` (or `[package] version`), then refresh `Cargo.lock`
     with `cargo metadata --format-version 1 > /dev/null`;
   - `cpp`: `project(... VERSION X.Y.Z ...)` in `CMakeLists.txt` (without the prerelease part),
     unless the release uses a `version-define`;
   - other manifests the release checks (`version-files` in `.github/workflows/release.yml`);
   - `go`, `android`: nothing, the tag is the version;
   - components: nothing, they take the tag's version;
   - `changelog`, final versions only: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/changelog.sh" release
     <version>` (without `${CLAUDE_PLUGIN_ROOT}`, resolve `../../scripts/changelog.sh` from this
     `SKILL.md`'s absolute path, not the repository root) merges the fragments into `CHANGELOG.md`
     and deletes them. A prerelease
     (`X.Y.Z-rc.N`) leaves the fragments for the final version; its notes are generated.
   If nothing changed (a prerelease of Go or Android), skip to step 6 and tag `master`.
4. Commit: `chore(release): v<version>`.
5. Get it onto `master` by stage: `early` → local `--no-ff` merge and push; `established` → push,
   `gh pr create --title "chore(release): v<version>"`, wait for the required check (`ci-check`,
   default `CI result`; version-only, so it is quick), `gh pr merge --merge`. With
   `merge-queue: true`, that queues it: wait with `scripts/wait-queue.sh <n>` as `mmp` does.
   With `integration-branch`, the section below replaces this step.
6. Tag at once, with no CI run of its own first, in any `ci-mode`: the release tests every platform on
   the tag. Update the main checkout (`git pull --ff-only`), then tag the version change's own merge
   commit by its hash, as `master` may have moved on, and push only the tag:
   `git tag -a v<version> <merge commit> -m "v<version>" && git push origin v<version>`.
7. With `ci`, the release runs the full CI on the tag before it publishes; a platform that fails there
   stops it (fix it on `master` and release the next version; re-run only a flaky job).
   Watch the `Release` run (`gh run watch`), then report the release URL
   (`gh release view v<version> --json url`) and send a push notification with the outcome.
8. Clean up the worktree and the branch.

## A release with tags of its own

An entry of `other-releases` in the record. Its fields are in
[reference/features.md](../../reference/features.md), "Other releases". The tag is the version: this
release changes no manifest, leaves `CHANGELOG.md` and `changelog.d/` to the repository's own releases,
and needs no worktree before the tag.

1. `git fetch origin --tags`. With `ci`, look at `ci-paused.sh` as in step 1 above.
2. Find the last version: the highest one among the tags that start with `tag` or `old-tag`
   (`git tag --list '<tag>[0-9]*'`, and the same for `old-tag`). A tag whose run failed counts too: its
   version is never used again. Without any tag it is `0.0.0`.
3. Show what changed since that tag:
   `git log --first-parent --format='- %s' <last tag>..origin/master -- <path>`. When it prints nothing,
   say so and ask whether to release anyway. Work out the new version as in step 2 above, and refuse one
   that is not greater than the last.
4. Look at `workflow` on `origin/master` (`git show origin/master:.github/workflows/<workflow>`): its
   `on: push: tags:` must match the new tag. If it does not, stop: the tag would start nothing.
5. Tag and push only the tag, always with `tag` and never with `old-tag`:
   `git tag -a <tag><version> origin/master -m "<name> v<version>"`, then `git push origin <tag><version>`.
   With `integration-branch`, `origin/master` holds only what was promoted: say what still waits.
6. Watch its run: `gh run list --workflow <workflow> --branch <tag><version>`, then `gh run watch <run>`.
   When it fails, re-run only a flaky job; a fix goes to `master` and gets the next version.
7. Read the release (`gh release view <tag><version> --json url,assets`) and compare its files with those
   of the last one. Report the URL and every file that is missing, also `update.json` when the workflow
   makes one. A warning of the run (`gh run view <run>`) goes into the report too.
8. Do what `after` says, as a change of its own in a worktree, merged by the repository's stage. When it
   changes something that runs, such as the version that a server deploys, show the change and ask before
   the merge. Skip it when the release failed.

## With an integration branch

`<name>` is the record's `integration-branch`. `master` takes only `promote/` branches, and there are
two ways to get the version change there. Show both and ask, before step 3, unless the user already said
which:

- **Version only:** release what `master` holds now. CI tested that already, and the version change builds
  nothing. Recommend this one when `master` holds something unreleased.
- **Promote first:** release what waits in `<name>` too, at the cost of a promotion's CI run. The only
  way when `master` holds nothing new since the last tag.

For the choice, show what `master` holds since the last tag, what waits
(`git log --first-parent --merges --format='- %s' origin/master..origin/<name>`), and what
`scripts/untested.sh list` says on `origin/master`: the release tests every platform on the tag, but not
`sanitizers` or `manual`.

**Version only**

1. An open promotion (`gh pr list --base master`) comes first: a version change merged before it puts it
   behind `master`, and its CI runs again. Finish it, or wait for it.
2. Do steps 3 and 4 on the branch `promote/release-<version>`, cut from `origin/master`. The fragments
   there are those of what `master` holds.
3. Push, and `gh pr create --base master --title "chore(release): v<version>"`. Look at its run at once:
   `changes` succeeds and every build is skipped. If a build starts, cancel the run
   (`gh run cancel <run>`) and find out why: the change holds more than the version. Merge it with
   `gh pr merge --merge` once `CI result` passes.
4. Go on with step 6, on this merge commit.
5. While the release runs, take the version back: `git merge origin/<name>` in the same worktree, then a
   pull request from the branch into `<name>`, merged with a merge commit. It starts no CI. The fragments
   of what still waits in `<name>` stay; a fragment that changed there after the promotion is a conflict:
   keep only what the release's notes lack.

**Promote first**

Do steps 3 and 4 on a branch cut from `origin/<name>`, merge it into `<name>` through a pull request, and
bring that to `master` with `/personal-rules:promote`. The merge commit to tag is the promotion's.

**After the release is published**, an entry of `untested.d/` that the tagged commit holds and that the
release tested can go. Look in the release's log for the tests that it names, then
`scripts/untested.sh clear <system>` on those entries only, with a pull request into `<name>`.
