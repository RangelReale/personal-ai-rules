---
name: release
description: Cut a release - raises the version (patch, minor or major), merges the changelog fragments, gets the version change onto master by the repository's stage, then pushes the vX.Y.Z tag that starts the release workflow. Use when asked to release, cut a release or tag a version.
argument-hint: "patch | minor | major | X.Y.Z[-rc.N]"
disable-model-invocation: true
---

# Release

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
