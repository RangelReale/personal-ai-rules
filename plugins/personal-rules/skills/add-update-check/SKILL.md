---
name: add-update-check
description: Make a repository's apps tell their users when a newer version is out - each release attaches update.json, and each app checks it once a day. Covers managed and custom release workflows and the app-side client. Idempotent and safe on an existing repository. Use when asked to add an update check, update notifications or "new version available" to a repository's apps.
disable-model-invocation: true
---

# Add `update-check`

1. Read the `update-check` section of [reference/features.md](../../reference/features.md)
   (`${CLAUDE_PLUGIN_ROOT}/reference/features.md`), and its "Custom workflows" section, and
   `.github/personal-rules.yml` (if the record is missing, create it as the reference says, after
   the user confirms the guess). `release` must be a feature: if it is not, stop and offer
   `/personal-rules:add-release` first.
2. Audit the `update-check` items, release side and app side, and show what is `ok`, `differs` or
   `missing`. List the platforms the release builds and the file each would link
   (`gh release view --json assets` on the latest release, else the release jobs' outputs), and
   propose the `update-assets` lines. With `release` in `custom`, show the two ways the reference
   gives (move the publish job to `release-publish.yml`, or add an `update-manifest.yml` job after
   it) with what each changes in the release (artifact names, notes, `SHA256SUMS.txt`), and ask
   which. Ask whether to write the app client now or only the release side. If all items are
   `ok`, say so and stop.
3. In a worktree, apply the fix for each item that is not `ok`, keeping the project's own
   additions:
   - Release side: the `with:` lines, or the custom release's edit, shown and agreed first.
   - App side: the client as the reference describes it, in the shared library when there is one
     and in each app's settings and UI, with unit tests for due, compare, pick and notes; the
     user-visible text in every language the app has. Load the language skill of each part you
     change, build each app, and look at the notice on a real screen where you can (a stored
     manifest with a higher version shows it without a release).
   - A changelog fragment when the apps change.
   Add `update-check` to `features` in the record and set its `version` to the plugin's.
4. Commit (`ci: attach update.json to releases` for the release side, `feat: tell the user when a
   newer version is out` for the apps) and merge by the repository's stage. Say that the first
   `update.json` comes with the next release, and offer to read it then.
